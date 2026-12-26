import Foundation
import VelaCore

/// Reads the output of `system_profiler SPBluetoothDataType -json`.
enum BluetoothReport {
    private static let batteryKeys: [String: BluetoothDevice.BatteryPart] = [
        "device_batteryLevelMain": .main,
        "device_batteryLevelLeft": .left,
        "device_batteryLevelRight": .right,
        "device_batteryLevelCase": .chargingCase,
    ]

    /// Skips anything it does not understand, so one odd device does not hide the others.
    static func connectedDevices(in json: Data) -> [BluetoothDevice] {
        let report = try? JSONSerialization.jsonObject(with: json) as? [String: Any]
        let sections = report?["SPBluetoothDataType"] as? [[String: Any]] ?? []
        return sections.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }.flatMap { devicesByName in
            devicesByName.sorted { $0.key < $1.key }.compactMap { name, value in
                (value as? [String: Any]).map { device(name: name, details: $0) }
            }
        }
    }

    private static func device(name: String, details: [String: Any]) -> BluetoothDevice {
        var batteries: [BluetoothDevice.BatteryPart: Double] = [:]
        for (key, part) in batteryKeys {
            batteries[part] = (details[key] as? String).flatMap(fraction)
        }
        return BluetoothDevice(id: details["device_address"] as? String ?? name, name: name, batteries: batteries)
    }

    /// Reads a level such as `85%`.
    private static func fraction(_ level: String) -> Double? {
        let number = level.trimmingCharacters(in: .whitespaces.union(["%"]))
        guard let percent = Double(number), (0...100).contains(percent) else { return nil }
        return percent / 100
    }
}
