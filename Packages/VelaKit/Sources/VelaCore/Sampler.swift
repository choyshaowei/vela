import Foundation

/// Reads the Mac on a timer and writes the results to a `SystemStore`.
/// It reads only what the menu bar, panel or Settings window needs, to keep Vela's own load low.
@MainActor
public final class Sampler {
    public var isPanelOpen = false {
        didSet {
            guard isPanelOpen != oldValue else { return }
            restart()
        }
    }

    public var isSettingsOpen = false {
        didSet {
            guard isSettingsOpen != oldValue else { return }
            restart()
        }
    }

    /// Set while the Mac or its display sleeps.
    public var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }
            restart()
        }
    }

    public var settings: VelaSettings {
        didSet {
            guard settings != oldValue else { return }
            restart()
        }
    }

    private let source: any SystemSource
    private let store: SystemStore
    private let clock = ContinuousClock()
    private var loop: Task<Void, Never>?
    private var processTasks: [Component: Task<Void, Never>] = [:]
    private var lastRead: [Component: ContinuousClock.Instant] = [:]
    private var isStarted = false
    private var volumeRefreshes = 0

    public init(source: any SystemSource, store: SystemStore, settings: VelaSettings) {
        self.source = source
        self.store = store
        self.settings = settings
    }

    public func start() {
        isStarted = true
        restart()
    }

    public func stop() {
        isStarted = false
        restart()
    }

    private func restart() {
        loop?.cancel()
        loop = nil
        updateProcessStreams()
        guard isStarted, !isPaused else { return }
        let interval = Duration.seconds(max(settings.refreshInterval, 1))
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.sample()
                try? await Task.sleep(for: interval, tolerance: interval / 10)
            }
        }
    }

    /// Takes one round of readings, then publishes them together. macOS redraws the menu bar item for every
    /// display after each change, so publishing one at a time would cost several times more.
    func sample() async {
        let demand = Demand(settings: settings, isPanelOpen: isPanelOpen, isSettingsOpen: isSettingsOpen)
        let readsSensors = demand.needsSensors || isDue(.fan, every: .seconds(60))
        let readsBattery = isDue(.battery, every: demand.isInteractive ? .seconds(5) : .seconds(30))
        let readsDisks = isDue(.disk, every: demand.isInteractive ? .seconds(5) : .seconds(60))

        let refreshesBefore = volumeRefreshes

        let cpu = demand.contains(.cpu) ? await source.cpu() : nil
        let gpu = demand.contains(.gpu) ? await source.gpu() : nil
        let neuralEngine = demand.contains(.neuralEngine) ? await source.neuralEngine() : nil
        let memory = demand.contains(.memory) ? await source.memory() : nil
        let network = demand.contains(.network) ? await source.network(interface: settings.networkInterface) : nil
        let sensors = readsSensors ? await source.sensors() : nil
        let battery = readsBattery ? await source.battery() : nil
        let volumes = readsDisks ? await source.volumes() : []
        let interfaces = isSettingsOpen ? await source.networkInterfaces() : nil
        guard !Task.isCancelled else { return }

        if let cpu {
            store.cpu = cpu
            store.record(cpu.usage, for: .cpu)
        }
        if let gpu {
            store.gpu = gpu
            store.record(gpu.usage, for: .gpu)
        }
        if let neuralEngine {
            store.neuralEngine = neuralEngine
            if let usage = neuralEngine.usage { store.record(usage, for: .neuralEngine) }
        }
        if let memory {
            store.memory = memory
            store.record(memory.usage, for: .memory)
        }
        if demand.contains(.network) {
            store.network = network
            store.record((network?.uploadRate ?? 0) + (network?.downloadRate ?? 0), for: .network)
        }
        if readsSensors {
            store.sensors = sensors
            lastRead[.fan] = clock.now
        }
        if readsBattery {
            store.battery = battery
            lastRead[.battery] = clock.now
        }
        if readsDisks, volumeRefreshes == refreshesBefore {
            store.volumes = volumes
            lastRead[.disk] = clock.now
        }
        if let interfaces {
            store.networkInterfaces = interfaces
        }
        demand.components.subtracting([.disk, .battery, .fan, .bluetooth]).forEach(store.markChecked)
        if readsSensors { store.markChecked(.fan) }
        if readsBattery { store.markChecked(.battery) }
        if readsDisks { store.markChecked(.disk) }
        if isPanelOpen, demand.contains(.bluetooth), isDue(.bluetooth, every: .seconds(60)) {
            await sampleBluetooth()
        }
    }

    /// Separate because this report takes much longer than the others.
    private func sampleBluetooth() async {
        let devices = await source.bluetoothDevices()
        guard !Task.isCancelled else { return }
        store.bluetoothDevices = devices
        lastRead[.bluetooth] = clock.now
    }

    /// Reads volumes again right away, for example after ejecting a disk. A sample that is already running
    /// must not publish its older list afterwards.
    public func refreshVolumes() async {
        volumeRefreshes += 1
        store.volumes = await source.volumes()
        lastRead[.disk] = clock.now
    }

    private func isDue(_ component: Component, every interval: Duration) -> Bool {
        guard let last = lastRead[component] else { return true }
        return clock.now - last >= interval
    }

    private func updateProcessStreams() {
        let wanted: Set<Component> = isStarted && !isPaused && isPanelOpen
            ? Set(settings.visiblePanelItems.filter(\.showsTopProcesses).map(\.component))
            : []
        for (component, task) in processTasks where !wanted.contains(component) {
            task.cancel()
            processTasks[component] = nil
            store.topProcesses[component] = nil
        }
        for component in wanted where processTasks[component] == nil {
            let stream = source.topProcesses(by: component, limit: 5, interval: .seconds(3))
            processTasks[component] = Task { [store] in
                for await processes in stream where !Task.isCancelled {
                    store.topProcesses[component] = processes
                }
            }
        }
    }
}

/// Works out which readings are needed right now. Components with graphs are always read when shown in the
/// panel, so their history is ready when it opens.
struct Demand {
    let components: Set<Component>
    let needsSensors: Bool
    let isInteractive: Bool

    init(settings: VelaSettings, isPanelOpen: Bool, isSettingsOpen: Bool) {
        let menuBar = settings.visibleMenuBarItems
        let panel = settings.visiblePanelItems.map(\.component)
        isInteractive = isPanelOpen || isSettingsOpen

        if isSettingsOpen {
            components = Set(Component.allCases)
            needsSensors = true
            return
        }
        let graphs = panel.filter(\.supportsGraph)
        components = Set(menuBar.map(\.component) + (isPanelOpen ? panel : graphs))
        let sensorFields: Set<MetricField> = [.cpuTemperature, .gpuTemperature, .memoryTemperature, .fan1, .fan2, .fanAverage]
        needsSensors = isPanelOpen || menuBar.contains { $0.showsText && !sensorFields.isDisjoint(with: $0.fields) }
    }

    func contains(_ component: Component) -> Bool {
        components.contains(component)
    }
}
