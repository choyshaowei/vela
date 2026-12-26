import SwiftUI
import VelaCore
import VelaUI
import WidgetKit

struct BatteryWidget: Widget {
    private let source = LiveSource()

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: "battery",
            provider: ReadingProvider(sample: SampleData.battery, refreshInterval: 5 * 60) { [source] in await source.battery() }
        ) { entry in
            BatteryWidgetView(entry: entry)
        }
        .configurationDisplayName("Battery")
        .description("Display battery information")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct BatteryWidgetView: View {
    let entry: ReadingEntry<BatteryReading>

    var body: some View {
        if let battery = entry.reading {
            WidgetLayout(component: .battery, date: entry.date, symbolName: battery.symbolName) {
                UsageSummary(
                    label: "Charge", fraction: battery.charge, tint: battery.isLow ? .red : Component.battery.tint
                ) {
                    Text(battery.status)
                }
            } details: {
                DetailRow(title: "Power source", value: String(localized: battery.powerSource))
                if let health = battery.health {
                    DetailRow(title: "Maximum capacity", value: Format.percent(health))
                }
                if let cycleCount = battery.cycleCount {
                    DetailRow(title: "Cycle count", value: cycleCount.formatted())
                }
                if let condition = battery.condition.title {
                    DetailRow(title: "Condition", value: String(localized: condition))
                }
            }
        } else {
            UnavailableWidget(component: .battery, symbolName: "battery.0percent", message: "This Mac has no battery.")
        }
    }
}

extension BatteryReading {
    fileprivate var isLow: Bool { charge <= 0.2 && !isPluggedIn }

    fileprivate var symbolName: String {
        if isCharging { return "battery.100percent.bolt" }
        return switch charge {
        case ..<0.13: "battery.0percent"
        case ..<0.38: "battery.25percent"
        case ..<0.63: "battery.50percent"
        case ..<0.88: "battery.75percent"
        default: "battery.100percent"
        }
    }

    fileprivate var powerSource: LocalizedStringResource {
        isPluggedIn ? "Power adapter" : "Battery"
    }

    fileprivate var status: LocalizedStringResource {
        if isCharged { return "Fully charged" }
        if isCharging {
            guard let minutesToFull else { return "Charging" }
            return "\(Format.duration(minutes: minutesToFull)) until full"
        }
        if isPluggedIn { return "Plugged in, not charging" }
        guard let minutesToEmpty else { return "On battery power" }
        return "\(Format.duration(minutes: minutesToEmpty)) remaining"
    }
}

extension BatteryReading.Condition {
    fileprivate var title: LocalizedStringResource? {
        switch self {
        case .normal: "Normal"
        case .serviceRecommended: "Service recommended"
        case .unknown: nil
        }
    }
}

#Preview("Small", as: .systemSmall) {
    BatteryWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.battery)
    ReadingEntry(date: .now, reading: SampleData.chargingBattery)
    ReadingEntry<BatteryReading>(date: .now, reading: nil)
}

#Preview("Medium", as: .systemMedium) {
    BatteryWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.battery)
    ReadingEntry(date: .now, reading: SampleData.chargingBattery)
}
