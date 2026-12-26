import Testing
@testable import VelaSystem

struct CPUTicksTests {
    @Test func loadIsAveragedAcrossCores() throws {
        let previous = [CPUTicks(user: 100, system: 50, idle: 1000, nice: 0), CPUTicks()]
        let current = [CPUTicks(user: 140, system: 70, idle: 1030, nice: 10), CPUTicks(idle: 100)]
        let reading = try #require(CPUTicks.reading(from: previous, to: current, loadAverages: [1, 2, 3]))
        #expect(reading.user == 0.2)
        #expect(reading.system == 0.1)
        #expect(reading.nice == 0.05)
        #expect(reading.perCore == [0.7, 0])
        #expect(reading.loadAverages == [1, 2, 3])
    }

    @Test func countersWrapAround() {
        let delta = CPUTicks(user: 4, idle: 9).delta(since: CPUTicks(user: .max - 5, idle: .max))
        #expect(delta == CPUTicks(user: 10, idle: 10))
    }

    @Test func smallStepBackwardsIsNoChange() {
        #expect(CPUTicks(idle: 99).delta(since: CPUTicks(idle: 100)) == CPUTicks())
    }

    @Test func noElapsedTicksGivesNoReading() {
        let ticks = [CPUTicks(user: 5, system: 5, idle: 5, nice: 5)]
        #expect(CPUTicks.reading(from: ticks, to: ticks, loadAverages: []) == nil)
        #expect(CPUTicks.reading(from: [], to: [], loadAverages: []) == nil)
    }

    @Test func coreWithoutTicksIsIdle() throws {
        let current = [CPUTicks(), CPUTicks(user: 10)]
        let reading = try #require(CPUTicks.reading(from: [CPUTicks(), CPUTicks()], to: current, loadAverages: []))
        #expect(reading.perCore == [0, 1])
        #expect(reading.usage == 1)
    }

    @Test func parsesKernelOrder() {
        let info: [Int32] = [1, 2, 3, 4, -1, 6, 7, 8]
        let ticks = info.withUnsafeBufferPointer(CPUTicks.parse)
        #expect(ticks == [
            CPUTicks(user: 1, system: 2, idle: 3, nice: 4), CPUTicks(user: .max, system: 6, idle: 7, nice: 8),
        ])
    }
}
