import Foundation
import Testing
import VelaCore
@testable import VelaSystem

struct BluetoothReaderTests {
    private func fixture() throws -> Data {
        let url = try #require(
            Bundle.module.url(forResource: "bluetooth", withExtension: "json", subdirectory: "Fixtures")
        )
        return try Data(contentsOf: url)
    }

    @Test func listsConnectedDevicesOnly() throws {
        let devices = BluetoothReader.devices(in: try fixture(), accessories: AccessoryBatteries())
        #expect(devices == [
            BluetoothDevice(id: "00:00:00:00:00:0A", name: "Example Mouse"),
            BluetoothDevice(
                id: "00:00:00:00:00:02", name: "Example AirPods",
                batteries: [.left: 0.68, .right: 0.66, .chargingCase: 0.97]
            ),
            BluetoothDevice(id: "00:00:00:00:00:03", name: "Example Keyboard", batteries: [.main: 0.85]),
        ])
    }

    @Test func fillsMissingLevelsFromTheRegistry() throws {
        let accessories = AccessoryBatteries(levels: ["00-00-00-00-00-0a": 0.4, "00-00-00-00-00-03": 0.1])
        let devices = BluetoothReader.devices(in: try fixture(), accessories: accessories)
        #expect(devices.map { $0.batteries[.main] } == [0.4, nil, 0.85])
    }

    @Test(arguments: [
        "", "not json", "[]", "{}", #"{"SPBluetoothDataType": 5}"#, #"{"SPBluetoothDataType": []}"#,
        #"{"SPBluetoothDataType": [{"device_not_connected": []}]}"#,
        #"{"SPBluetoothDataType": [{"device_connected": [{"Example": "text"}]}]}"#,
    ])
    func returnsNothingWithoutConnectedDevices(report: String) {
        #expect(BluetoothReport.connectedDevices(in: Data(report.utf8)).isEmpty)
    }

    @Test func keepsDevicesWithUnreadableValues() {
        let report = """
            {"SPBluetoothDataType": [{"device_connected": [
                {"Example": {"device_address": 7, "device_batteryLevelMain": "full", "device_batteryLevelLeft": "900%"}}
            ]}]}
            """
        #expect(BluetoothReport.connectedDevices(in: Data(report.utf8)) == [
            BluetoothDevice(id: "Example", name: "Example"),
        ])
    }
}
