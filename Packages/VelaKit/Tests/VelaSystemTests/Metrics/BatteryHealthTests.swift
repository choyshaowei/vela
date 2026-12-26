import Foundation
import Testing
import VelaCore
@testable import VelaSystem

struct BatteryHealthTests {
    private func health(_ info: String) -> BatteryHealthReader.Health? {
        let report = #"{"SPPowerDataType":[{"_name":"other"},{"sppower_battery_health_info":{\#(info)}}]}"#
        return BatteryHealthReader.health(in: Data(report.utf8))
    }

    @Test func readsTheSystemReport() {
        let info = #""sppower_battery_health":"Good","sppower_battery_health_maximum_capacity":"94%""#
        #expect(health(info) == .init(condition: .normal, maximumCapacity: 0.94))
        #expect(health(#""sppower_battery_health":"Check Battery""#)?.condition == .serviceRecommended)
        #expect(health(#""sppower_battery_health":"Gut""#) == .init(condition: .unknown))
    }

    @Test func aMacWithoutBatteryHasNoHealth() {
        #expect(BatteryHealthReader.health(in: Data(#"{"SPPowerDataType":[{"_name":"sppower_ups"}]}"#.utf8)) == nil)
        #expect(BatteryHealthReader.health(in: Data()) == nil)
    }

    @Test func theReportWinsOverTheCalculatedCapacity() {
        var reading = BatteryReading(charge: 1, isCharging: false, isPluggedIn: true, maxCapacity: 92, designCapacity: 100)
        #expect(reading.health == 0.92)
        reading.apply(.init(condition: .normal, maximumCapacity: 0.94))
        #expect(reading.health == 0.94 && reading.condition == .normal)
    }
}
