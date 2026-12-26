import Foundation
import IOKit
import VelaCore

/// Reads GPU load from the graphics driver's own statistics, and GPU power from the chip's energy counter.
public actor GPUReader {
    private lazy var report = PerformanceReport(groups: ["Energy Model", "GPU Stats"]) { _, subgroup, name in
        name == "GPU Energy" || (subgroup == "GPU Performance States" && name == "GPUPH")
    }

    public init() {}

    public func read() async -> GPUReading? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        func property(_ name: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, name as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }

        guard let statistics = property("PerformanceStatistics") as? [String: Any],
              let usage = Self.share("Device", in: statistics)
        else { return nil }
        let changes = report?.changes()
        let active = changes?.channels.first { $0.name == "GPUPH" }?.shareAboveLowest
        let watts = changes.map { changes in changes.channels.compactMap { $0.watts(over: changes.seconds) } } ?? []
        return GPUReading(
            name: property("model") as? String ?? "GPU",
            coreCount: property("gpu-core-count") as? Int,
            usage: Self.corrected(usage, active: active),
            renderer: Self.share("Renderer", in: statistics),
            tiler: Self.share("Tiler", in: statistics),
            power: watts.isEmpty ? nil : watts.reduce(0, +)
        )
    }

    /// Some M5 Ultra drivers report 0 under full load. The share of time the GPU was awake shows when that is wrong.
    static func corrected(_ usage: Double, active: Double?) -> Double {
        guard usage == 0, let active, active > 0.25 else { return usage }
        return active
    }

    static func share(_ part: String, in statistics: [String: Any]) -> Double? {
        guard let percent = statistics["\(part) Utilization %"] as? Double else { return nil }
        return min(max(percent / 100, 0), 1)
    }
}
