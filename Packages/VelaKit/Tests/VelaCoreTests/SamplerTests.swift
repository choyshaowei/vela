import Foundation
import Synchronization
import Testing
@testable import VelaCore

/// Counts calls so tests can check that Vela reads only what it needs.
final class CountingSource: SystemSource {
    private let counts = Mutex<[String: Int]>([:])
    private let whileReadingVolumes: @Sendable () async -> Void

    init(whileReadingVolumes: @escaping @Sendable () async -> Void = {}) {
        self.whileReadingVolumes = whileReadingVolumes
    }

    func count(_ name: String) -> Int { counts.withLock { $0[name, default: 0] } }
    private func hit(_ name: String) { counts.withLock { $0[name, default: 0] += 1 } }

    func cpu() async -> CPUReading? { hit("cpu"); return CPUReading(system: 0.1, user: 0.2, nice: 0) }
    func gpu() async -> GPUReading? { hit("gpu"); return nil }
    func neuralEngine() async -> NeuralEngineReading? { hit("neuralEngine"); return NeuralEngineReading(isPowered: true) }
    func memory() async -> MemoryReading? {
        hit("memory")
        return MemoryReading(total: 100, app: 20, wired: 10, compressed: 10, cachedFiles: 0, swapUsed: 0)
    }
    func network(interface _: String?) async -> NetworkReading? { hit("network"); return nil }
    func networkInterfaces() async -> [NetworkInterface] { hit("interfaces"); return [] }
    func volumes() async -> [Volume] {
        hit("volumes")
        let isFirst = count("volumes") == 1
        if isFirst { await whileReadingVolumes() }
        let name = isFirst ? "Ejected" : "Current"
        return [Volume(url: URL(filePath: "/"), name: name, total: 1, free: 1, isEjectable: false)]
    }
    func battery() async -> BatteryReading? { hit("battery"); return nil }
    func sensors() async -> SensorReading? { hit("sensors"); return SensorReading() }
    func bluetoothDevices() async -> [BluetoothDevice] { hit("bluetooth"); return [] }
    func topProcesses(by _: Component, limit _: Int, interval _: Duration) -> AsyncStream<[ProcessReading]> {
        hit("processes")
        return AsyncStream { $0.finish() }
    }
}

@MainActor
struct SamplerTests {
    private func hiddenSettings() -> VelaSettings {
        var settings = VelaSettings()
        for index in settings.menuBarItems.indices { settings.menuBarItems[index].isVisible = false }
        for index in settings.panelItems.indices { settings.panelItems[index].isVisible = false }
        return settings
    }

    @Test func readsNothingFastWhenEverythingIsHidden() async {
        let source = CountingSource()
        let sampler = Sampler(source: source, store: SystemStore(), settings: hiddenSettings())
        await sampler.sample()
        await sampler.sample()
        #expect(source.count("cpu") == 0)
        #expect(source.count("network") == 0)
        #expect(source.count("sensors") == 1)
        #expect(source.count("volumes") == 1)
        #expect(source.count("bluetooth") == 0)
    }

    @Test func recordsHistoryForPanelGraphsWhileClosed() async {
        let store = SystemStore()
        let sampler = Sampler(source: CountingSource(), store: store, settings: VelaSettings())
        for _ in 0..<(SystemStore.historyLimit + 5) { await sampler.sample() }
        #expect(store.history[.cpu]?.count == SystemStore.historyLimit)
        #expect(store.memory?.usage == 0.4)
    }

    @Test func remembersWhatWasCheckedEvenWhenItIsMissing() async {
        let store = SystemStore()
        let sampler = Sampler(source: CountingSource(), store: store, settings: VelaSettings())
        #expect(store.checked.isEmpty)
        await sampler.sample()
        #expect(store.checked.isSuperset(of: [.cpu, .gpu, .neuralEngine, .fan, .battery]))
        #expect(store.gpu == nil && store.history[.neuralEngine] == nil)
    }

    @Test func readsSensorsEachTimeOnlyWhenAFieldNeedsThem() async {
        let source = CountingSource()
        var settings = hiddenSettings()
        settings.menuBarItems[0].isVisible = true
        settings.menuBarItems[0].fields = [.cpuUsage]
        let sampler = Sampler(source: source, store: SystemStore(), settings: settings)
        await sampler.sample()
        await sampler.sample()
        #expect(source.count("sensors") == 1)
        sampler.settings.menuBarItems[0].fields = [.cpuTemperature]
        await sampler.sample()
        await sampler.sample()
        #expect(source.count("sensors") == 3)
    }

    @Test func startsProcessListsOnlyWhileThePanelIsOpen() {
        let source = CountingSource()
        let sampler = Sampler(source: source, store: SystemStore(), settings: VelaSettings())
        sampler.start()
        #expect(source.count("processes") == 0)
        sampler.isPanelOpen = true
        #expect(source.count("processes") == 1)
        sampler.stop()
    }

    @Test func olderSampleDoesNotBringBackAnEjectedDisk() async {
        let store = SystemStore()
        let holder = Mutex<Sampler?>(nil)
        let source = CountingSource { await holder.withLock { $0 }?.refreshVolumes() }
        let sampler = Sampler(source: source, store: store, settings: VelaSettings())
        holder.withLock { $0 = sampler }
        await sampler.sample()
        #expect(store.volumes.map(\.name) == ["Current"])
    }
}
