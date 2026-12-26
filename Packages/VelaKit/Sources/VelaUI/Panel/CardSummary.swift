import Foundation
import VelaCore

/// A labelled value, such as "User 22%".
struct Stat: Identifiable, Equatable {
    var title: LocalizedStringResource
    var value: String
    /// Opacity of the matching bar segment, when the value has one.
    var swatch: Double?
    /// Fills a bar between the title and the value, from 0 to 1.
    var level: Double?

    var id: String { String(localized: title) }
}

/// The text of one card, kept apart from the views so VoiceOver and the screen always agree.
struct CardSummary {
    var component: Component
    var symbolName: String
    var headline = Format.placeholder
    /// Shown as two lines instead of the headline when upload and download matter equally.
    var rates: [MenuBarValue] = []
    /// A second value beside or under the title.
    var caption: String?
    var details: [Stat] = []
    /// Explains a limit of these numbers under the details.
    var note: String?
    var history: [Double] = []
    var hasData = false
    var canExpand = false

    @MainActor
    init(component: Component, settings: VelaSettings, store: SystemStore) {
        self.component = component
        symbolName = component.symbolName
        history = store.history[component] ?? []
        switch component {
        case .cpu: describeCPU(store, unit: settings.temperatureUnit)
        case .gpu: describeGPU(store, unit: settings.temperatureUnit)
        case .memory: describeMemory(store, unit: settings.temperatureUnit)
        case .network: describeNetwork(store, settings: settings)
        case .neuralEngine: describeNeuralEngine(store)
        case .disk: describeDisk(store, settings: settings)
        case .battery: describeBattery(store)
        case .fan: describeFans(store)
        case .bluetooth: describeBluetooth(store)
        }
        if !hasData {
            caption = store.checked.contains(component)
                ? String(localized: "Not available on this Mac") : String(localized: "No data yet")
        }
        canExpand = !details.isEmpty
    }

    var hasHeadline: Bool { hasData && component != .bluetooth }

    var accessibilityValue: String {
        let headlines = rates.isEmpty ? [headline] : rates.map(\.accessibilityText)
        return (headlines + [caption].compactMap(\.self))
            .filter { $0 != Format.placeholder }
            .joined(separator: ", ")
    }

    @MainActor
    private mutating func describeCPU(_ store: SystemStore, unit: TemperatureUnit) {
        guard let cpu = store.cpu else { return }
        hasData = true
        headline = Format.percent(cpu.usage)
        details = [
            Stat(title: "System", value: Format.percent(cpu.system)),
            Stat(title: "User", value: Format.percent(cpu.user + cpu.nice)),
        ]
        describeTemperature(store.sensors?.cpuTemperature, store, unit: unit)
        if let power = store.sensors?.systemPower {
            details.append(Stat(title: "System power", value: Format.watts(power)))
        }
        if !cpu.loadAverages.isEmpty {
            let loads = cpu.loadAverages.map { Format.load($0) }.joined(separator: "  ")
            details.append(Stat(title: "Load averages", value: loads))
        }
    }

    @MainActor
    private mutating func describeGPU(_ store: SystemStore, unit: TemperatureUnit) {
        guard let gpu = store.gpu else { return }
        hasData = true
        headline = Format.percent(gpu.usage)
        details = [Stat(title: "Overall", value: Format.percent(gpu.usage), level: gpu.usage)]
        if let renderer = gpu.renderer {
            details.append(Stat(title: "Rendering", value: Format.percent(renderer), level: renderer))
        }
        if let tiler = gpu.tiler {
            details.append(Stat(title: "Geometry", value: Format.percent(tiler), level: tiler))
        }
        details.append(Stat(title: "Chip", value: gpu.name))
        if let cores = gpu.coreCount {
            details.append(Stat(title: "Cores", value: cores.formatted()))
        }
        describeTemperature(store.sensors?.gpuTemperature, store, unit: unit)
        if let power = gpu.power {
            details.append(Stat(title: "Power", value: Format.watts(power)))
        }
        note = String(localized: "macOS reports the GPU as a whole, not each core.")
    }

    @MainActor
    private mutating func describeNeuralEngine(_ store: SystemStore) {
        guard let engine = store.neuralEngine, let activity = engine.activityText else { return }
        hasData = true
        headline = activity
        if let cores = engine.coreCount {
            caption = String(localized: "\(cores) cores")
        }
        if let isPowered = engine.isPowered {
            details.append(Stat(title: "Status", value: isPowered ? String(localized: "On") : String(localized: "Off")))
        }
        if let power = engine.power {
            details.append(Stat(title: "Power", value: Format.watts(power)))
        }
        note = engine.usage == nil
            ? String(localized: "This Mac doesn't report how busy the Neural Engine is.")
            : String(localized: "Estimated from how much of the time the Neural Engine needs fast memory.")
    }

    /// Says so when a temperature is estimated or missing, but only once the sensors have been read.
    @MainActor
    private mutating func describeTemperature(_ celsius: Double?, _ store: SystemStore, unit: TemperatureUnit) {
        if let celsius {
            let text = Format.temperature(celsius, unit: unit)
            let isEstimated = store.sensors?.estimatedTemperatures.contains(component) == true
            caption = text
            details.append(Stat(title: isEstimated ? "Temperature (estimated)" : "Temperature", value: text))
        } else if store.checked.contains(.fan) {
            details.append(Stat(title: "Temperature", value: String(localized: "Not available")))
        }
    }

    @MainActor
    private mutating func describeMemory(_ store: SystemStore, unit: TemperatureUnit) {
        guard let memory = store.memory else { return }
        hasData = true
        headline = Format.percent(memory.usage)
        caption = Format.memory(memory.used)
        details = [
            Stat(title: "Used", value: String(localized: "\(Format.memory(memory.used)) of \(Format.memory(memory.total))")),
            Stat(title: "App memory", value: Format.memory(memory.app), swatch: MemorySegment.app.opacity),
            Stat(title: "Wired", value: Format.memory(memory.wired), swatch: MemorySegment.wired.opacity),
            Stat(title: "Compressed", value: Format.memory(memory.compressed), swatch: MemorySegment.compressed.opacity),
            Stat(title: "Cached files", value: Format.memory(memory.cachedFiles)),
            Stat(title: "Swap used", value: Format.memory(memory.swapUsed)),
        ]
        if let temperature = store.sensors?.memoryTemperature {
            details.append(Stat(title: "Temperature", value: Format.temperature(temperature, unit: unit)))
        }
    }

    @MainActor
    private mutating func describeNetwork(_ store: SystemStore, settings: VelaSettings) {
        guard let network = store.network else { return }
        hasData = true
        rates = [MetricField.networkUpload, .networkDownload].map {
            MenuBarValue(field: $0, settings: settings, store: store)
        }
        caption = network.interface?.name ?? String(localized: "Offline")
        if let interface = network.interface {
            details.append(Stat(title: "Interface", value: "\(interface.name) (\(interface.id))"))
        }
        details += [
            Stat(title: "Total uploaded", value: Format.storage(network.totalUploaded)),
            Stat(title: "Total downloaded", value: Format.storage(network.totalDownloaded)),
        ]
    }

    @MainActor
    private mutating func describeDisk(_ store: SystemStore, settings: VelaSettings) {
        guard let volume = store.selectedVolume(settings.diskVolume) else { return }
        hasData = true
        headline = String(localized: "\(Format.percent(volume.usage)) used")
    }

    @MainActor
    private mutating func describeBattery(_ store: SystemStore) {
        guard let battery = store.battery else { return }
        hasData = true
        symbolName = battery.symbolName
        headline = Format.percent(battery.charge)
        caption = battery.stateText
        if let health = battery.health {
            details.append(Stat(title: "Maximum capacity", value: Format.percent(health)))
        }
        if let cycles = battery.cycleCount {
            details.append(Stat(title: "Cycle count", value: cycles.formatted()))
        }
        if let condition = battery.conditionText {
            details.append(Stat(title: "Condition", value: condition))
        }
        if let capacity = battery.currentCapacity {
            details.append(Stat(title: "Charge", value: Format.capacity(capacity)))
        }
    }

    @MainActor
    private mutating func describeFans(_ store: SystemStore) {
        guard let average = store.sensors?.fans.averageSpeed else { return }
        hasData = true
        headline = Format.fanSpeed(average)
        let speeds = store.sensors?.fans.map(\.speed) ?? []
        if speeds.count > 1, average > 0 {
            caption = speeds.map { Format.rpm($0) }.joined(separator: "  ")
        }
    }

    @MainActor
    private mutating func describeBluetooth(_ store: SystemStore) {
        hasData = true
        let count = store.bluetoothDevices.count
        headline = Format.placeholder
        caption = count == 0 ? String(localized: "No devices connected") : String(localized: "\(count) connected")
    }
}

extension BatteryReading {
    var stateText: String {
        if isCharged { return String(localized: "Fully charged") }
        if isCharging {
            guard let minutesToFull else { return String(localized: "Charging") }
            return String(localized: "Charging, \(Format.duration(minutes: minutesToFull)) until full")
        }
        if isPluggedIn { return String(localized: "Plugged in, not charging") }
        guard let minutesToEmpty else { return String(localized: "On battery power") }
        return String(localized: "\(Format.duration(minutes: minutesToEmpty)) remaining")
    }

    var conditionText: String? {
        switch condition {
        case .normal: String(localized: "Normal")
        case .serviceRecommended: String(localized: "Service recommended")
        case .unknown: nil
        }
    }
}
