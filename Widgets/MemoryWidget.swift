import SwiftUI
import VelaCore
import VelaUI
import WidgetKit

struct MemoryWidget: Widget {
    private let source = LiveSource()

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: "memory",
            provider: ReadingProvider(sample: SampleData.memory, refreshInterval: 15 * 60) { [source] in await source.memory() }
        ) { entry in
            MemoryWidgetView(entry: entry)
        }
        .configurationDisplayName("Memory")
        .description("Display memory information")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct MemoryWidgetView: View {
    let entry: ReadingEntry<MemoryReading>

    var body: some View {
        if let memory = entry.reading {
            WidgetLayout(component: .memory, date: entry.date) {
                UsageSummary(label: "Memory usage", fraction: memory.usage, tint: Component.memory.tint) {
                    Text("\(Format.memory(memory.used)) of \(Format.memory(memory.total))")
                }
            } details: {
                MemoryBar(memory: memory)
                    .frame(height: 10)
                    .padding(.bottom, 6)
                DetailRow(title: "App memory", value: Format.memory(memory.app), markerOpacity: MemoryBar.appOpacity)
                DetailRow(title: "Wired", value: Format.memory(memory.wired), markerOpacity: MemoryBar.wiredOpacity)
                DetailRow(
                    title: "Compressed", value: Format.memory(memory.compressed), markerOpacity: MemoryBar.compressedOpacity
                )
                DetailRow(title: "Cached files", value: Format.memory(memory.cachedFiles))
                DetailRow(title: "Swap used", value: Format.memory(memory.swapUsed))
            }
        } else {
            UnavailableWidget(component: .memory, message: "Memory usage is not available.")
        }
    }
}

/// Splits used memory by opacity instead of hue, so it still reads in the accented and vibrant modes.
struct MemoryBar: View {
    static let appOpacity = 1.0
    static let wiredOpacity = 0.65
    static let compressedOpacity = 0.4

    let memory: MemoryReading

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                segment(memory.app, opacity: Self.appOpacity, width: proxy.size.width)
                segment(memory.wired, opacity: Self.wiredOpacity, width: proxy.size.width)
                segment(memory.compressed, opacity: Self.compressedOpacity, width: proxy.size.width)
                Spacer(minLength: 0)
            }
            .background(.tint.opacity(0.15))
            .clipShape(.capsule)
        }
        .widgetAccentable()
        .accessibilityHidden(true)
    }

    private func segment(_ bytes: UInt64, opacity: Double, width: CGFloat) -> some View {
        Rectangle()
            .fill(.tint.opacity(opacity))
            .frame(width: memory.total == 0 ? 0 : width * Double(bytes) / Double(memory.total))
    }
}

#Preview("Small", as: .systemSmall) {
    MemoryWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.memory)
}

#Preview("Medium", as: .systemMedium) {
    MemoryWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.memory)
}
