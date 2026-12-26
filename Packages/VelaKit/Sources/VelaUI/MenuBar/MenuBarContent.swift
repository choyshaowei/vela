import Foundation
import VelaCore

/// What the menu bar item says, separate from how it is drawn. Equal content needs no new image.
struct MenuBarContent: Equatable {
    var segments: [MenuBarSegment]

    @MainActor
    init(settings: VelaSettings, store: SystemStore) {
        segments = settings.visibleMenuBarItems
            .filter { store.isAvailable($0.component) }
            .compactMap { MenuBarSegment(item: $0, settings: settings, store: store) }
    }

    var accessibilityText: String {
        segments.isEmpty ? "Vela" : segments.map(\.accessibilityText).joined(separator: ", ")
    }
}

struct MenuBarSegment: Equatable {
    var component: Component
    /// Nil next to network speeds, because their arrows would repeat the network icon.
    var symbolName: String?
    var graph: [Double]?
    var values: [MenuBarValue]
    var accessibilityText: String

    @MainActor
    init?(item: MenuBarItem, settings: VelaSettings, store: SystemStore) {
        component = item.component
        graph = item.showsGraph && item.component.supportsGraph ? store.history[item.component] ?? [] : nil
        let fields = item.fields.filter { store.hasHardware(for: $0) }
        values = item.showsText ? fields.map { MenuBarValue(field: $0, settings: settings, store: store) } : []
        let showsIcon = item.showsIcon && !values.contains { $0.arrowSymbolName != nil }
        symbolName = showsIcon ? Self.symbolName(for: item.component, store: store) : nil
        guard symbolName != nil || graph != nil || !values.isEmpty else { return nil }

        let spokenFields = values.isEmpty ? item.component.defaultFields : fields
        let spokenValues = spokenFields.map {
            MenuBarValue(field: $0, settings: settings, store: store).accessibilityText
        }
        accessibilityText = String(localized: item.component.title) + " " + spokenValues.joined(separator: ", ")
    }

    @MainActor
    private static func symbolName(for component: Component, store: SystemStore) -> String {
        component == .battery ? store.battery?.symbolName ?? component.symbolName : component.symbolName
    }
}

struct MenuBarValue: Equatable {
    var field: MetricField
    var text: String
    var unit: TemperatureUnit

    @MainActor
    init(field: MetricField, settings: VelaSettings, store: SystemStore) {
        self.field = field
        unit = settings.temperatureUnit
        text = field.text(settings: settings, store: store)
    }

    var arrowSymbolName: String? {
        switch field {
        case .networkUpload: "arrow.up"
        case .networkDownload: "arrow.down"
        default: nil
        }
    }

    /// Usage needs no name after the component title; every other value does.
    var accessibilityText: String {
        let spoken = text == Format.placeholder ? String(localized: "not available") : text
        return switch field {
        case .cpuUsage, .gpuUsage, .memoryUsage, .neuralEngineUsage, .diskUsage, .batteryPercentage: spoken
        default: String(localized: field.title) + " " + spoken
        }
    }
}

extension SystemStore {
    /// Hides the second fan on Macs that have one, and temperatures that this Mac turned out not to report.
    func hasHardware(for field: MetricField) -> Bool {
        switch field {
        case .fan2: (sensors?.fans.count ?? 0) > 1
        case .cpuTemperature: sensors?.cpuTemperature != nil || !checked.contains(.fan)
        case .gpuTemperature: sensors?.gpuTemperature != nil || !checked.contains(.fan)
        case .memoryTemperature: sensors?.memoryTemperature != nil || !checked.contains(.fan)
        default: true
        }
    }
}

extension MetricField {
    @MainActor
    func text(settings: VelaSettings, store: SystemStore) -> String {
        let unit = settings.temperatureUnit
        let volume = store.selectedVolume(settings.diskVolume)
        let fans = store.sensors?.fans ?? []
        return switch self {
        case .cpuUsage: Format.percent(store.cpu?.usage)
        case .cpuTemperature: Format.temperature(store.sensors?.cpuTemperature, unit: unit)
        case .cpuLoad1: Format.load(store.cpu?.loadAverages.first)
        case .cpuLoad5: Format.load(store.cpu?.loadAverages.dropFirst().first)
        case .cpuLoad15: Format.load(store.cpu?.loadAverages.dropFirst(2).first)
        case .gpuUsage: Format.percent(store.gpu?.usage)
        case .gpuTemperature: Format.temperature(store.sensors?.gpuTemperature, unit: unit)
        case .memoryUsage: Format.percent(store.memory?.usage)
        case .memoryUsed: Format.memory(store.memory?.used)
        case .memoryFree: Format.memory(store.memory?.free)
        case .memoryTotal: Format.memory(store.memory?.total)
        case .memoryTemperature: Format.temperature(store.sensors?.memoryTemperature, unit: unit)
        case .networkUpload: Format.rate(store.network?.uploadRate)
        case .networkDownload: Format.rate(store.network?.downloadRate)
        case .neuralEngineUsage: neuralEngineText(store.neuralEngine)
        case .diskUsage: Format.percent(volume?.usage)
        case .diskUsed: Format.storage(volume?.used)
        case .diskFree: Format.storage(volume?.free)
        case .diskTotal: Format.storage(volume?.total)
        case .batteryPercentage: Format.percent(store.battery?.charge)
        case .batteryCapacity: Format.capacity(store.battery?.currentCapacity)
        case .batteryTimeRemaining: Format.duration(minutes: store.battery?.minutesRemaining)
        case .fan1: Format.fanSpeed(fans.first?.speed)
        case .fan2: Format.fanSpeed(fans.dropFirst().first?.speed)
        case .fanAverage: Format.fanSpeed(fans.averageSpeed)
        }
    }

    private func neuralEngineText(_ reading: NeuralEngineReading?) -> String {
        reading?.activityText ?? Format.placeholder
    }

    /// A usual text for this value, whose width is always reserved. Longer texts widen the item, so it stays still
    /// most of the time without leaving a gap after short values.
    func usualText(unit: TemperatureUnit) -> String {
        switch self {
        case .cpuUsage, .gpuUsage, .memoryUsage, .neuralEngineUsage, .diskUsage, .batteryPercentage: Format.percent(0.88)
        case .cpuTemperature, .gpuTemperature, .memoryTemperature: Format.temperature(88, unit: unit)
        case .cpuLoad1, .cpuLoad5, .cpuLoad15: Format.load(8.88)
        case .memoryUsed, .memoryFree, .memoryTotal: Format.memory(UInt64(8.8 * Double(1 << 30)))
        case .networkUpload, .networkDownload: Format.rate(88e3)
        case .diskUsed, .diskFree, .diskTotal: Format.storage(888_000_000_000)
        case .batteryCapacity: Format.capacity(8_888)
        case .batteryTimeRemaining: Format.duration(minutes: 8 * 60)
        case .fan1, .fan2, .fanAverage: Format.fanSpeed(0)
        }
    }
}

extension NeuralEngineReading {
    /// The best measure this chip offers: load, then power, then whether it is on.
    var activityText: String? {
        if let usage { return Format.percent(usage) }
        if let power { return Format.watts(power) }
        return isPowered.map { $0 ? String(localized: "On") : String(localized: "Off") }
    }
}

extension BatteryReading {
    var minutesRemaining: Int? { isCharging ? minutesToFull : minutesToEmpty }
}

extension [FanReading] {
    var averageSpeed: Double? {
        isEmpty ? nil : reduce(0) { $0 + $1.speed } / Double(count)
    }
}

extension Format {
    /// A stopped fan is normal on Apple Silicon, so "Off" reads better than "0 rpm".
    static func fanSpeed(_ speed: Double?) -> String {
        speed == 0 ? String(localized: "Off") : rpm(speed)
    }

    static func capacity(_ milliampHours: Int?) -> String {
        guard let milliampHours else { return placeholder }
        return milliampHours.formatted(.number.grouping(.never)) + " mAh"
    }
}
