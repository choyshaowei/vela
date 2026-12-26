import Foundation
import IOKit
import IOKit.ps
import VelaCore

/// Reads the built-in battery. Desktop Macs have none and return nil.
public struct BatteryReader: Sendable {
    public init() {}

    public func read() async -> BatteryReading? {
        guard let source = Self.internalBattery() else { return nil }
        return BatteryProperties.reading(source: source, registry: Self.registryProperties())
    }

    private static func internalBattery() -> [String: Any]? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        return sources.lazy
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .first { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }
    }

    private static func registryProperties() -> [String: Any] {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return [:] }
        defer { IOObjectRelease(service) }
        return BatteryProperties.registryKeys.reduce(into: [:]) { properties, key in
            properties[key] = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue()
        }
    }
}

enum BatteryProperties {
    /// Raw capacities sit inside `BatteryData` on macOS 27 and beside it on earlier versions.
    static let registryKeys = [
        "BatteryData", "CycleCount", "DesignCapacity", "NominalChargeCapacity", "AppleRawMaxCapacity",
        "AppleRawCurrentCapacity",
    ]

    /// `MaxCapacity` is a percentage on Apple Silicon. The nominal capacity is the closest to System Settings.
    static func reading(source: [String: Any], registry: [String: Any]) -> BatteryReading? {
        guard source[kIOPSIsPresentKey] as? Bool != false,
              let current = source[kIOPSCurrentCapacityKey] as? Int,
              let maximum = source[kIOPSMaxCapacityKey] as? Int, maximum > 0
        else { return nil }
        let details = registry["BatteryData"] as? [String: Any] ?? [:]
        func capacity(_ key: String) -> Int? {
            [details[key], registry[key]].lazy.compactMap { $0 as? Int }.first { $0 > 0 }
        }
        let isPluggedIn = source[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
        let isCharging = source[kIOPSIsChargingKey] as? Bool ?? false
        return BatteryReading(
            charge: min(max(Double(current) / Double(maximum), 0), 1),
            isCharging: isCharging,
            isPluggedIn: isPluggedIn,
            isCharged: source[kIOPSIsChargedKey] as? Bool ?? false,
            minutesToEmpty: isPluggedIn ? nil : minutes(source[kIOPSTimeToEmptyKey]),
            minutesToFull: isCharging ? minutes(source[kIOPSTimeToFullChargeKey]) : nil,
            currentCapacity: capacity("AppleRawCurrentCapacity"),
            maxCapacity: capacity("NominalChargeCapacity") ?? capacity("AppleRawMaxCapacity"),
            designCapacity: capacity("DesignCapacity"),
            cycleCount: registry["CycleCount"] as? Int,
            condition: condition(source)
        )
    }

    /// macOS reports -1 while it is still calculating, and 0 when the time does not apply.
    private static func minutes(_ value: Any?) -> Int? {
        guard let minutes = value as? Int, minutes > 0 else { return nil }
        return minutes
    }

    private static func condition(_ source: [String: Any]) -> BatteryReading.Condition {
        if let problem = source[kIOPSBatteryHealthConditionKey] as? String, !problem.isEmpty {
            return .serviceRecommended
        }
        return switch source[kIOPSBatteryHealthKey] as? String {
        case kIOPSGoodValue: .normal
        case nil: .unknown
        default: .serviceRecommended
        }
    }
}
