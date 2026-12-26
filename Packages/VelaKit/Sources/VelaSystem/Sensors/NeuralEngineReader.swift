import Foundation
import IOKit
import VelaCore

/// Reads how busy the Neural Engine is. macOS has no such figure, so usage is estimated from the share of time that
/// the Neural Engine needs more than the slowest memory speed. It follows real work and reaches 100% at full load.
public actor NeuralEngineReader {
    private static let groups = ["PMP", "PMP0", "PMP1", "SoC Stats", "Energy Model", "ANE", "ANE1"]
    private static let clusterStates = "Cluster Power States"
    private static let controllerStates = "IOP State"

    private lazy var report = PerformanceReport(groups: Self.groups, isIncluded: Self.isIncluded)
    private lazy var coreCount = Self.readCoreCount()
    private var hasSeenDemand = false
    private var hasSeenEnergy = false

    public init() {}

    /// The first call takes a moment, because activity is measured between two samples.
    public func read() async -> NeuralEngineReading? {
        var changes = report?.changes()
        if changes == nil, report != nil {
            try? await Task.sleep(for: .milliseconds(200))
            changes = report?.changes()
        }
        var reading = Self.reading(from: changes?.channels ?? [], seconds: changes?.seconds ?? 0)
        reading.coreCount = coreCount
        hideDeadCounters(in: &reading)
        return reading == NeuralEngineReading() ? nil : reading
    }

    /// Some chips list counters that never move. They count only once they have shown a value.
    private func hideDeadCounters(in reading: inout NeuralEngineReading) {
        hasSeenDemand = hasSeenDemand || (reading.usage ?? 0) > 0
        hasSeenEnergy = hasSeenEnergy || (reading.power ?? 0) > 0
        if !hasSeenDemand, reading.isPowered == true { reading.usage = nil }
        if !hasSeenEnergy { reading.power = nil }
    }

    /// Memory (DCS) speeds are left out, because the M6 rests above the lowest one.
    static func isIncluded(group: String, subgroup: String, name: String) -> Bool {
        if subgroup == controllerStates { return group.hasPrefix("ANE") && name == "status" }
        guard name.prefixMatch(of: /(DIE_\d+_)?ANE(?![A-Za-z])/) != nil else { return false }
        if group == "Energy Model" || subgroup == "Energy Counters" { return hasLiveEnergyCounter }
        return subgroup == clusterStates || (subgroup.hasSuffix(" Floor") && subgroup != "DCS Floor")
    }

    /// From macOS 27 this counter stands still for apps and then jumps, which would show absurd power.
    private static let hasLiveEnergyCounter = ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27

    static func reading(from channels: [PerformanceReport.Channel], seconds: Double) -> NeuralEngineReading {
        let clusters = channels.filter { $0.subgroup == clusterStates }.compactMap(\.shareAboveLowest)
        let controllers = channels.filter { $0.subgroup == controllerStates }.compactMap { $0.share(of: "Running") }
        let isPowered = (clusters + controllers).max().map { $0 > 0 }
        let demand = channels.filter { $0.subgroup.hasSuffix(" Floor") }.compactMap(\.shareAboveLowest).max()
        let power = channels.compactMap { $0.watts(over: seconds) }
        return NeuralEngineReading(
            usage: isPowered == false ? demand.map { _ in 0 } : demand,
            isPowered: isPowered,
            power: power.isEmpty ? nil : power.reduce(0, +)
        )
    }

    /// Adds up all engines, because the largest chips have two.
    private static func readCoreCount() -> Int? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("H11ANEIn"), &iterator) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(iterator) }
        var total = 0
        while case let service = IOIteratorNext(iterator), service != IO_OBJECT_NULL {
            let properties = IORegistryEntryCreateCFProperty(service, "DeviceProperties" as CFString, kCFAllocatorDefault, 0)
            total += (properties?.takeRetainedValue() as? [String: Any])?["ANEDevicePropertyNumANECores"] as? Int ?? 0
            IOObjectRelease(service)
        }
        return total > 0 ? total : nil
    }
}
