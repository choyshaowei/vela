import SwiftUI
import VelaCore
import VelaUI
import WidgetKit

/// The frame that all Vela widgets share: a summary, plus a column of details in the medium size.
struct WidgetLayout<Summary: View, Details: View>: View {
    @Environment(\.widgetFamily) private var family

    let component: Component
    let date: Date
    var symbolName: String?
    @ViewBuilder let summary: Summary
    @ViewBuilder let details: Details

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 0) {
                WidgetHeader(component: component, symbolName: symbolName)
                Spacer(minLength: 4)
                summary
                Spacer(minLength: 4)
                Text("Updated \(date, style: .time)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: family == .systemSmall ? .infinity : 130, maxHeight: .infinity, alignment: .leading)

            if family != .systemSmall {
                VStack(spacing: 0) { details }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .tint(component.tint)
        .containerBackground(.background, for: .widget)
    }
}

/// Shown instead of the values when a reading is missing, for example on a Mac without a battery.
struct UnavailableWidget: View {
    let component: Component
    var symbolName: String?
    let message: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(component: component, symbolName: symbolName)
            Spacer(minLength: 4)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .tint(component.tint)
        .containerBackground(.background, for: .widget)
    }
}

struct WidgetHeader: View {
    let component: Component
    let symbolName: String?

    var body: some View {
        Label {
            Text(component.title)
        } icon: {
            Image(systemName: symbolName ?? component.symbolName)
                .foregroundStyle(component.tint)
                .widgetAccentable()
        }
        .font(.headline)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A large percentage over a capacity bar. VoiceOver reads it as one element.
struct UsageSummary<Caption: View>: View {
    let label: LocalizedStringResource
    let fraction: Double
    let tint: Color
    @ViewBuilder let caption: Caption

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Format.percent(fraction))
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .accessibilityLabel(Text(label))
                .accessibilityValue(Format.percent(fraction))
            Gauge(value: min(max(fraction, 0), 1)) { Text(label) }
                .gaugeStyle(CapacityBarStyle())
                .tint(tint)
                .widgetAccentable()
                .accessibilityHidden(true)
            caption
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Draws with plain shapes, because the system's linear styles do not render outside a window on macOS.
struct CapacityBarStyle: GaugeStyle {
    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.tint.opacity(0.2))
                Capsule()
                    .fill(.tint)
                    .frame(width: proxy.size.width * configuration.value)
            }
            .clipShape(.capsule)
        }
        .frame(height: 8)
    }
}

struct DetailRow: View {
    let title: LocalizedStringResource
    let value: String
    var markerOpacity: Double?

    var body: some View {
        HStack(spacing: 5) {
            if let markerOpacity {
                Circle()
                    .fill(.tint.opacity(markerOpacity))
                    .frame(width: 7, height: 7)
                    .widgetAccentable()
            }
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value).monospacedDigit()
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxHeight: 26)
        .accessibilityElement(children: .combine)
    }
}
