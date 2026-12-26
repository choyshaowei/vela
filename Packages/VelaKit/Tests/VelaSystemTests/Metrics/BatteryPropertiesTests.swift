import IOKit.ps
import Testing
@testable import VelaSystem

struct BatteryPropertiesTests {
    private func source(_ changes: [String: Any] = [:]) -> [String: Any] {
        let values: [String: Any] = [
            kIOPSCurrentCapacityKey: 80, kIOPSMaxCapacityKey: 100, kIOPSIsPresentKey: true, kIOPSIsChargingKey: false,
            kIOPSPowerSourceStateKey: kIOPSBatteryPowerValue, kIOPSTimeToEmptyKey: 300, kIOPSTimeToFullChargeKey: 0,
        ]
        return values.merging(changes) { $1 }
    }

    @Test func readsNestedCapacities() throws {
        let details = [
            "DesignCapacity": 8_579, "NominalChargeCapacity": 7_893, "AppleRawMaxCapacity": 7_649,
            "AppleRawCurrentCapacity": 6_881, "MaxCapacity": 100,
        ]
        let registry: [String: Any] = ["BatteryData": details, "CycleCount": 108]
        let reading = try #require(BatteryProperties.reading(source: source(), registry: registry))
        #expect(reading.charge == 0.8)
        #expect(reading.maxCapacity == 7_893)
        #expect(reading.currentCapacity == 6_881)
        #expect(reading.designCapacity == 8_579)
        #expect(reading.cycleCount == 108)
        #expect(reading.minutesToEmpty == 300)
        #expect(reading.minutesToFull == nil)
    }

    @Test func readsTopLevelCapacitiesAndFallsBackToRawMaximum() throws {
        let registry = ["DesignCapacity": 5_000, "AppleRawMaxCapacity": 4_500, "MaxCapacity": 100]
        let reading = try #require(BatteryProperties.reading(source: source(), registry: registry))
        #expect(reading.maxCapacity == 4_500)
        #expect(reading.health == 0.9)
    }

    @Test func missingRegistryKeepsTheCharge() throws {
        let reading = try #require(BatteryProperties.reading(source: source(), registry: [:]))
        #expect(reading.charge == 0.8)
        #expect(reading.health == nil)
        #expect(reading.cycleCount == nil)
        #expect(reading.condition == .unknown)
    }

    @Test func timesAreMissingWhileCalculating() throws {
        let discharging = source([kIOPSTimeToEmptyKey: -1])
        #expect(try #require(BatteryProperties.reading(source: discharging, registry: [:])).minutesToEmpty == nil)
        let charging = source([
            kIOPSPowerSourceStateKey: kIOPSACPowerValue, kIOPSIsChargingKey: true, kIOPSTimeToFullChargeKey: 45,
        ])
        let reading = try #require(BatteryProperties.reading(source: charging, registry: [:]))
        #expect(reading.isPluggedIn && reading.isCharging)
        #expect(reading.minutesToFull == 45)
        #expect(reading.minutesToEmpty == nil)
    }

    @Test func missingOrAbsentBatteryGivesNoReading() {
        #expect(BatteryProperties.reading(source: [:], registry: [:]) == nil)
        #expect(BatteryProperties.reading(source: source([kIOPSMaxCapacityKey: 0]), registry: [:]) == nil)
        #expect(BatteryProperties.reading(source: source([kIOPSIsPresentKey: false]), registry: [:]) == nil)
    }

    @Test func conditionFollowsPublishedHealth() throws {
        func condition(_ changes: [String: Any]) throws -> String {
            try #require(BatteryProperties.reading(source: source(changes), registry: [:])).condition.rawValue
        }
        #expect(try condition([kIOPSBatteryHealthKey: kIOPSGoodValue]) == "normal")
        #expect(try condition([kIOPSBatteryHealthKey: kIOPSPoorValue]) == "serviceRecommended")
        #expect(try condition([kIOPSBatteryHealthConditionKey: kIOPSPermanentFailureValue]) == "serviceRecommended")
    }
}
