import Foundation
import VelaCore

/// Lists connected Bluetooth devices. It avoids the Bluetooth frameworks, which would ask for permission.
public struct BluetoothReader: Sendable {
    public init() {}

    /// Returns an empty list if the system report fails or takes more than 10 seconds.
    public func read() async -> [BluetoothDevice] {
        let profiler = ChildProcess(
            executable: "/usr/sbin/system_profiler", arguments: ["SPBluetoothDataType", "-json"]
        )
        guard let report = await profiler.collectOutput(timeout: .seconds(10)) else { return [] }
        return Self.devices(in: report, accessories: .current())
    }

    static func devices(in report: Data, accessories: AccessoryBatteries) -> [BluetoothDevice] {
        BluetoothReport.connectedDevices(in: report).map { device in
            var device = device
            if device.batteries.isEmpty, let level = accessories[device.id] {
                device.batteries[.main] = level
            }
            return device
        }
    }
}
