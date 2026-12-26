import Foundation
import IOKit

/// Battery levels that Apple keyboards, mice and trackpads publish in the IOKit registry,
/// because `system_profiler` does not always report them.
struct AccessoryBatteries: Equatable {
    private var levels: [String: Double] = [:]

    init(levels: [String: Double] = [:]) {
        for (address, level) in levels {
            self.levels[Self.normalized(address)] = level
        }
    }

    /// Finds a level by Bluetooth address, in any notation.
    subscript(address: String) -> Double? {
        levels[Self.normalized(address)]
    }

    static func current() -> AccessoryBatteries {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("AppleDeviceManagementHIDEventService")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return AccessoryBatteries()
        }
        defer { IOObjectRelease(iterator) }
        var levels: [String: Double] = [:]
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let address = property("DeviceAddress", of: service) as? String,
                  let percent = property("BatteryPercent", of: service) as? Int, (0...100).contains(percent)
            else { continue }
            levels[address] = Double(percent) / 100
        }
        return AccessoryBatteries(levels: levels)
    }

    private static func property(_ key: String, of service: io_service_t) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    /// The registry writes `00-00-00-00-00-01` where `system_profiler` writes `00:00:00:00:00:01`.
    private static func normalized(_ address: String) -> String {
        address.filter(\.isHexDigit).uppercased()
    }
}
