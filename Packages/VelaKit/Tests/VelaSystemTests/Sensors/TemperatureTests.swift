import Testing
import VelaCore
@testable import VelaSystem

struct TemperatureTests {
    @Test(arguments: [
        ("Apple M1", Chip(.m1, .base)),
        ("Apple M2 Ultra", Chip(.m2, .ultra)),
        ("Apple M3 Max", Chip(.m3, .max)),
        ("Apple M4 Pro", Chip(.m4, .pro)),
        ("Apple A18 Pro", Chip(.a18, .pro)),
    ])
    func recognizesChips(brand: String, chip: Chip) {
        #expect(Chip(brand: brand) == chip)
    }

    @Test(arguments: ["", "Apple", "Apple M99", "Apple M3 Mega", "Apple M1 (Virtual)", "Intel(R) Core(TM) i7", "Apple M3 Max Plus"])
    func ignoresUnknownChips(brand: String) {
        #expect(Chip(brand: brand) == nil)
    }

    @Test(arguments: [
        Chip(.a18, .pro), Chip(.m1, .base), Chip(.m1, .pro), Chip(.m1, .max), Chip(.m1, .ultra),
        Chip(.m2, .base), Chip(.m2, .pro), Chip(.m2, .max), Chip(.m2, .ultra),
        Chip(.m3, .base), Chip(.m3, .pro), Chip(.m3, .max), Chip(.m3, .ultra),
        Chip(.m4, .base), Chip(.m4, .pro), Chip(.m4, .max),
        Chip(.m5, .base), Chip(.m5, .pro), Chip(.m5, .max), Chip(.m5, .ultra),
        Chip(.m6, .base), Chip(.m6, .pro), Chip(.m6, .max),
    ])
    func everyKnownChipHasUniqueValidKeys(chip: Chip) throws {
        let keys = try #require(TemperatureKeys(chip: chip))
        #expect(!keys.cpu.isEmpty && !keys.gpu.isEmpty)
        let all = keys.cpu + keys.gpu + keys.memory
        #expect(Set(all).count == all.count)
        #expect(all.allSatisfy { FourCharCode($0) != nil && $0.hasPrefix("T") })
    }

    @Test func unconfirmedChipsHaveNoKeys() {
        #expect(TemperatureKeys(chip: Chip(.m6, .ultra)) == nil)
    }

    @Test func rejectsFillerAndImplausibleValues() {
        for value in [-4, 0, 4.9, 10.1, 40, 130.5, .nan, .infinity] {
            #expect(!Temperature.isPlausible(value))
        }
        for value in [19.4, 39.9, 40.1, 105, 130] {
            #expect(Temperature.isPlausible(value))
        }
    }

    @Test func averagesOnlyLiveSensors() {
        #expect(Temperature.average([50, 60, 40, 1.9, -4, 200]) == 55)
        #expect(Temperature.average([40, 0]) == nil)
        #expect(Temperature.average([]) == nil)
    }

    @Test func dieTemperatureReplacesOnlyTheMissingPart() {
        var missingGPU = SensorReading(cpuTemperature: 70)
        missingGPU.fillMissingTemperatures { 50 }
        #expect(missingGPU.estimatedTemperatures == [.gpu])
        missingGPU.estimatedTemperatures = []
        #expect(missingGPU == SensorReading(cpuTemperature: 70, gpuTemperature: 50))

        var missingCPU = SensorReading(gpuTemperature: 60)
        missingCPU.fillMissingTemperatures { 50 }
        #expect(missingCPU.estimatedTemperatures == [.cpu])
        missingCPU.estimatedTemperatures = []
        #expect(missingCPU == SensorReading(cpuTemperature: 50, gpuTemperature: 60))

        var missingBoth = SensorReading()
        missingBoth.fillMissingTemperatures { 50 }
        #expect(missingBoth.estimatedTemperatures == [.cpu, .gpu])
        missingBoth.estimatedTemperatures = []
        #expect(missingBoth == SensorReading(cpuTemperature: 50, gpuTemperature: 50))
    }

    @Test func dieTemperatureIsReadOnlyWhenNeeded() {
        var reading = SensorReading(cpuTemperature: 70, gpuTemperature: 60)
        reading.fillMissingTemperatures {
            Issue.record("The die sensors should not be read")
            return 50
        }
        #expect(reading == SensorReading(cpuTemperature: 70, gpuTemperature: 60))
    }

    @Test func missingDieTemperatureLeavesTheGap() {
        var reading = SensorReading(cpuTemperature: 70)
        reading.fillMissingTemperatures { nil }
        #expect(reading == SensorReading(cpuTemperature: 70))
    }
}
