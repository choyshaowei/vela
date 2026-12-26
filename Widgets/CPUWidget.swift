import SwiftUI
import VelaCore
import VelaUI
import WidgetKit

struct CPUWidget: Widget {
    private let source = LiveSource()

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: "cpu",
            provider: ReadingProvider(sample: SampleData.cpu, refreshInterval: 15 * 60) { [source] in await source.cpu() }
        ) { entry in
            CPUWidgetView(entry: entry)
        }
        .configurationDisplayName("CPU")
        .description("Display CPU information")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CPUWidgetView: View {
    let entry: ReadingEntry<CPUReading>

    var body: some View {
        if let cpu = entry.reading {
            WidgetLayout(component: .cpu, date: entry.date) {
                UsageSummary(label: "CPU usage", fraction: cpu.usage, tint: Component.cpu.tint) {
                    if let load = cpu.loadAverages.first {
                        HStack {
                            Text("Load average")
                            Spacer(minLength: 4)
                            Text(Format.load(load)).monospacedDigit()
                        }
                    }
                }
            } details: {
                if !cpu.perCore.isEmpty {
                    CoreBars(values: cpu.perCore)
                        .padding(.bottom, 4)
                }
                DetailRow(title: "User", value: Format.percent(cpu.user + cpu.nice))
                DetailRow(title: "System", value: Format.percent(cpu.system))
            }
        } else {
            UnavailableWidget(component: .cpu, message: "CPU usage is not available.")
        }
    }
}

/// One bar per core, so an uneven load is visible at a glance.
struct CoreBars: View {
    let values: [Double]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(values.indices, id: \.self) { index in
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 2).fill(.tint.opacity(0.2))
                        RoundedRectangle(cornerRadius: 2)
                            .fill(.tint)
                            .frame(height: proxy.size.height * min(max(values[index], 0), 1))
                    }
                }
            }
        }
        .widgetAccentable()
        .accessibilityHidden(true)
    }
}

#Preview("Small", as: .systemSmall) {
    CPUWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.cpu)
    ReadingEntry<CPUReading>(date: .now, reading: nil)
}

#Preview("Medium", as: .systemMedium) {
    CPUWidget()
} timeline: {
    ReadingEntry(date: .now, reading: SampleData.cpu)
}
