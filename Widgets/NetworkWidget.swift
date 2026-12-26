import SwiftUI
import VelaCore
import VelaUI
import WidgetKit

struct NetworkWidget: Widget {
    private let source = LiveSource()

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: "network",
            provider: ReadingProvider(sample: SampleData.network, refreshInterval: 15 * 60) { [source] in await source.network() }
        ) { entry in
            NetworkWidgetView(entry: entry)
        }
        .configurationDisplayName("Network")
        .description("Display network information")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct NetworkWidgetView: View {
    let entry: ReadingEntry<NetworkReading>

    var body: some View {
        if let network = entry.reading, let interface = network.interface {
            WidgetLayout(component: .network, date: entry.date) {
                VStack(alignment: .leading, spacing: 8) {
                    RateRow(title: "Download", symbolName: "arrow.down", rate: network.downloadRate)
                    RateRow(title: "Upload", symbolName: "arrow.up", rate: network.uploadRate)
                }
            } details: {
                DetailRow(title: "Interface", value: interface.name)
                DetailRow(title: "Total downloaded", value: Format.storage(network.totalDownloaded))
                DetailRow(title: "Total uploaded", value: Format.storage(network.totalUploaded))
            }
        } else {
            UnavailableWidget(component: .network, message: "No network connection.")
        }
    }
}

struct RateRow: View {
    let title: LocalizedStringResource
    let symbolName: String
    let rate: Double

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
                .widgetAccentable()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(Format.rate(rate))
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Format.rate(rate))
    }
}

#Preview("Small", as: .systemSmall) {
    NetworkWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.network)
    ReadingEntry<NetworkReading>(date: .now, reading: nil)
}

#Preview("Medium", as: .systemMedium) {
    NetworkWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.network)
}
