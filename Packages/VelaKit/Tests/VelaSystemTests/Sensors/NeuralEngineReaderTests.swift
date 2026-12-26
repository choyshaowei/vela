import Foundation
import Testing
import VelaCore
@testable import VelaSystem

struct NeuralEngineReaderTests {
    private typealias Channel = PerformanceReport.Channel

    private func states(_ subgroup: String, _ name: String, _ times: [Int64]) -> Channel {
        let states = times.enumerated().map { Channel.State(name: "S\($0.offset)", time: $0.element) }
        return Channel(group: "PMP0", subgroup: subgroup, name: name, value: .states(states))
    }

    private func energy(_ amount: Int64, _ unit: String) -> Channel {
        Channel(group: "Energy Model", subgroup: "", name: "ANE0", value: .count(amount, unit: unit))
    }

    @Test func usageIsTheBusiestMemoryLink() {
        let reading = NeuralEngineReader.reading(from: [
            states("Cluster Power States", "ANE0", [0, 100]),
            states("FAB Floor", "ANE-LNK0-FAST-A", [75, 25, 0]),
            states("FAB Floor", "ANE-LNK1-FAST-A", [40, 20, 40]),
            states("SOC Floor", "ANE", [0, 0, 0]),
        ], seconds: 1)
        #expect(reading == NeuralEngineReading(usage: 0.6, isPowered: true))
    }

    @Test func beingOnIsNotReportedAsLoad() {
        let reading = NeuralEngineReader.reading(from: [states("Cluster Power States", "ANE0", [0, 100])], seconds: 1)
        #expect(reading == NeuralEngineReading(isPowered: true))
    }

    @Test(arguments: [("mJ", 3_000), ("uJ", 3_000_000), ("nJ", 3_000_000_000)] as [(String, Int64)])
    func energyBecomesPower(unit: String, amount: Int64) throws {
        let power = try #require(NeuralEngineReader.reading(from: [energy(amount, unit)], seconds: 2).power)
        #expect(abs(power - 1.5) < 0.001)
    }

    @Test func unknownUnitsAndEmptyReportsGiveNothing() {
        #expect(NeuralEngineReader.reading(from: [energy(5, "events")], seconds: 1) == NeuralEngineReading())
        #expect(NeuralEngineReader.reading(from: [], seconds: 0) == NeuralEngineReading())
    }

    @Test func theControllerTellsWhetherItIsOnWhenClustersAreMissing() {
        func controller(_ off: Int64, _ running: Int64) -> Channel {
            Channel(group: "ANE", subgroup: "IOP State", name: "status", value: .states([
                .init(name: "unused", time: 0), .init(name: "Off", time: off), .init(name: "Running", time: running),
            ]))
        }
        #expect(NeuralEngineReader.reading(from: [controller(100, 0)], seconds: 1).isPowered == false)
        #expect(NeuralEngineReader.reading(from: [controller(40, 60)], seconds: 1).isPowered == true)
    }

    @Test(arguments: [
        ("PMP0", "FAB Floor", "ANE-LNK0-FAST-A", true), ("PMP", "SOC Floor", "ANE-AF-BW", true),
        ("SoC Stats", "Cluster Power States", "DIE_1_ANE0", true), ("ANE1", "IOP State", "status", true),
        ("SMC", "IOP State", "status", false), ("PMP", "DCS Floor", "ANE-DCS-BW", false),
        ("SoC Stats", "Events", "ANE_PPT_TRG", false), ("PMP0", "FAB Floor", "IOA6-AFNC-BW", false),
        ("SoC Stats", "Cluster Power States", "ANEMONE", false),
    ])
    func picksOnlyUsefulNeuralEngineChannels(group: String, subgroup: String, name: String, isIncluded: Bool) {
        #expect(NeuralEngineReader.isIncluded(group: group, subgroup: subgroup, name: name) == isIncluded)
    }

    @Test func estimatedTemperaturesAreMarked() {
        var reading = SensorReading(cpuTemperature: 60)
        reading.fillMissingTemperatures { 48 }
        #expect(reading.gpuTemperature == 48 && reading.estimatedTemperatures == [.gpu])
    }
}
