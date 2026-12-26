import Foundation
import Testing
import VelaCore

struct FanPolicyTests {
    @Test func followsTheTemperatureRange() {
        let policy = FanPolicy(mode: .temperature, lowTemperature: 50, highTemperature: 80)
        #expect(policy.level(at: 30) == 0)
        #expect(policy.level(at: 65) == 0.5)
        #expect(policy.level(at: 100) == 1)
    }

    @Test func limitsUnsafeValuesFromOutside() throws {
        let json = #"{"mode":"temperature","fixedLevel":-9,"sensor":"cpu","lowTemperature":500,"highTemperature":2}"#
        let policy = try JSONDecoder().decode(FanPolicy.self, from: Data(json.utf8))
        #expect(policy.fixedLevel == 0)
        #expect(policy.lowTemperature == 80)
        #expect(policy.highTemperature == 90)
        #expect(FanPolicy(fixedLevel: .nan).fixedLevel == 0.4)
    }

    @Test func settingsKeepThePolicyAndTolerateABadOne() throws {
        var settings = VelaSettings()
        settings.fanPolicy = FanPolicy(mode: .fixed, fixedLevel: 0.7)
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(VelaSettings.self, from: data) == settings)
        let damaged = Data(#"{"fanPolicy":{"mode":"turbo"}}"#.utf8)
        #expect(try JSONDecoder().decode(VelaSettings.self, from: damaged).fanPolicy == FanPolicy())
    }
}
