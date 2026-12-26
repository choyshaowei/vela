import Testing
@testable import VelaCore

struct FormatTests {
    @Test func missingValuesShowPlaceholder() {
        #expect(Format.percent(nil) == Format.placeholder)
        #expect(Format.temperature(.nan, unit: .celsius) == Format.placeholder)
        #expect(Format.duration(minutes: -1) == Format.placeholder)
    }

    @Test func temperatureConverts() {
        #expect(Format.temperature(100, unit: .fahrenheit) == "212°F")
        #expect(Format.temperature(0, unit: .kelvin) == "273 K")
    }

    @Test func memoryAndStorageUseDifferentBases() {
        #expect(Format.memory(38_654_705_664).hasSuffix("GB"))
        #expect(Format.memory(1024 * 1024 * 1024 * 36).hasPrefix("36"))
        #expect(Format.storage(500_000_000_000).hasPrefix("500"))
    }

    @Test func ratesNeverGoNegative() {
        #expect(Format.rate(-50) == "0 KB/s")
    }
}
