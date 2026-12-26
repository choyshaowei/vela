import SwiftUI
import VelaCore

/// A live metric: its name, current value and a graph along the bottom edge. Clicking it shows the details.
struct MetricTile: View {
    let summary: CardSummary
    let isExpanded: Bool
    let toggle: () -> Void
    @State private var isHovered = false

    var body: some View {
        if summary.canExpand {
            Button(action: toggle) { label }
                .buttonStyle(.plain)
                .contentShape(.focusEffect, .rect(cornerRadius: Design.cardCornerRadius))
                .onHover { isHovered = $0 }
                .accessibilityLabel(Text(summary.component.title))
                .accessibilityValue(summary.accessibilityValue)
                .accessibilityHint(isExpanded ? Text("Hides details") : Text("Shows details"))
        } else {
            label
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(summary.component.title))
                .accessibilityValue(summary.accessibilityValue)
        }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(summary.component.title).fontWeight(.medium)
                Spacer(minLength: 4)
                if summary.hasData, let caption = summary.caption {
                    Text(caption).foregroundStyle(.secondary).monospacedDigit()
                }
                if summary.canExpand { DisclosureChevron(isExpanded: isExpanded) }
            }
            .font(.subheadline)
            .lineLimit(1)
            .padding(.top, 10)
            value
                .frame(height: 32, alignment: summary.hasData ? .leading : .topLeading)
                .padding(.top, 2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Design.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Design.tileHeight)
        .background(alignment: .bottom) {
            Sparkline(values: summary.history, range: summary.component.panelRange(for: summary.history))
                .frame(height: Design.tileGraphHeight)
                .tint(summary.component.tint)
        }
        .cardBackground(isHighlighted: isHovered && summary.canExpand)
        .contentShape(.rect)
    }

    @ViewBuilder
    private var value: some View {
        if !summary.hasData {
            Text(summary.caption ?? Format.placeholder)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        } else if summary.rates.isEmpty {
            Text(summary.headline)
                .font(.system(size: 24, weight: .semibold))
                .monospacedDigit()
        } else {
            RatesView(rates: summary.rates)
        }
    }
}

private struct RatesView: View {
    let rates: [MenuBarValue]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 5, verticalSpacing: 1) {
            ForEach(rates, id: \.field) { rate in
                GridRow {
                    if let arrow = rate.arrowSymbolName {
                        Image(systemName: arrow)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    Text(rate.text).lineLimit(1)
                }
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .monospacedDigit()
    }
}

/// The full numbers behind a tile, shown under its line.
struct MetricDetails: View {
    let summary: CardSummary
    let store: SystemStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(summary.component.title).font(.subheadline.weight(.medium))
            switch summary.component {
            case .cpu:
                if let cores = store.cpu?.perCore, !cores.isEmpty { CoreBars(cores: cores) }
            case .memory: MemoryBar(memory: store.memory)
            default: EmptyView()
            }
            VStack(spacing: 4) {
                ForEach(summary.details) { StatRow(stat: $0) }
            }
            if let note = summary.note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Design.cardPadding)
        .padding(.vertical, 10)
        .cardBackground()
        .tint(summary.component.tint)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(summary.component.title))
    }
}

struct TopProcessCard: View {
    let component: Component
    let processes: [ProcessReading]?
    let rowCount: Int
    let actions: PanelActions

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Top processes").fontWeight(.medium)
                Spacer()
                Text(component.title).foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .accessibilityElement(children: .combine)
            TopProcessList(processes: processes, rowCount: rowCount, actions: actions)
        }
        .padding(.horizontal, Design.cardPadding)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .cardBackground()
        .accessibilityElement(children: .contain)
    }
}
