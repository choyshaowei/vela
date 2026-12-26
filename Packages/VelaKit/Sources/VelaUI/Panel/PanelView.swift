import SwiftUI
import VelaCore

/// The window that opens from the menu bar item: tiles for live metrics, then a list for everything else.
public struct PanelView: View {
    private let settings: VelaSettings
    private let store: SystemStore
    private let actions: PanelActions
    private let fanControl: FanControl?
    @State private var contentHeight: CGFloat?
    @AppStorage("panel.expanded") private var expandedNames = ""
    @AppStorage("panel.dismissedNotice") private var dismissedNotice = ""

    /// Without `fanControl` the fan row only shows speeds.
    public init(
        settings: VelaSettings, store: SystemStore, actions: PanelActions, fanControl: FanControl? = nil
    ) {
        self.settings = settings
        self.store = store
        self.actions = actions
        self.fanControl = fanControl
    }

    public var body: some View {
        let items = Self.visibleItems(settings: settings, store: store)
        VStack(spacing: 0) {
            if items.isEmpty {
                EmptyPanel(openSettings: actions.openSettings)
            } else {
                content(PanelSection.sections(for: items))
            }
            Divider()
            PanelFooter(actions: actions)
        }
        .frame(width: Design.panelWidth)
    }

    static func visibleItems(settings: VelaSettings, store: SystemStore) -> [PanelItem] {
        settings.visiblePanelItems.filter { store.isAvailable($0.component) }
    }

    /// Hides the scroll bar because the permanent one, shown when a mouse is connected, covers the cards' edge.
    private func content(_ sections: [PanelSection]) -> some View {
        ScrollView {
            VStack(spacing: Design.cardSpacing) {
                if let notice = Compatibility(store: store).notice, notice != dismissedNotice {
                    CompatibilityNotice(text: notice) { dismissedNotice = notice }
                }
                ForEach(sections) { section in
                    switch section {
                    case .tiles(let items): tiles(items)
                    case .list(let items): list(items)
                    }
                }
            }
            .padding(Design.panelPadding)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: contentHeight.map { min($0, maxHeight) })
        .frame(maxHeight: maxHeight)
    }

    @ViewBuilder
    private func tiles(_ items: [PanelItem]) -> some View {
        ForEach(PanelSection.pairs(items), id: \.first?.component) { pair in
            HStack(spacing: Design.cardSpacing) {
                ForEach(pair) { item in
                    MetricTile(summary: summary(item), isExpanded: isExpanded(item.component)) { toggle(item.component) }
                }
            }
            ForEach(pair.filter { isExpanded($0.component) }) { item in
                MetricDetails(summary: summary(item), store: store)
            }
        }
        ForEach(items.filter { $0.showsTopProcesses && $0.component.supportsTopProcesses }) { item in
            TopProcessCard(
                component: item.component, processes: store.topProcesses[item.component],
                rowCount: isExpanded(item.component) ? Design.topProcessLimit : Design.topProcessCompactLimit,
                actions: actions
            )
        }
    }

    private func list(_ items: [PanelItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                if item.id != items.first?.id { Divider().padding(.leading, Design.rowTextInset) }
                ComponentRows(
                    summary: summary(item), store: store, actions: actions, fanControl: fanControl,
                    fanPolicy: Binding { settings.fanPolicy } set: { actions.setFanPolicy($0) },
                    isExpanded: isExpanded(item.component)
                ) { toggle(item.component) }
            }
        }
        .padding(.vertical, 4)
        .cardBackground()
    }

    private func summary(_ item: PanelItem) -> CardSummary {
        CardSummary(component: item.component, settings: settings, store: store)
    }

    private var expanded: Set<String> { Set(expandedNames.split(separator: ",").map(String.init)) }

    private func isExpanded(_ component: Component) -> Bool { expanded.contains(component.rawValue) }

    private func toggle(_ component: Component) {
        expandedNames = expanded.symmetricDifference([component.rawValue]).sorted().joined(separator: ",")
    }

    /// Leaves room for the footer when a scaled display is shorter than the usual limit.
    private var maxHeight: CGFloat {
        let available = NSScreen.main.map { $0.visibleFrame.height - 60 } ?? Design.panelMaxHeight
        return max(min(available, Design.panelMaxHeight), 200)
    }
}

/// Neighbouring components of the same kind, which keeps the user's order while sharing one layout.
enum PanelSection: Identifiable, Equatable {
    case tiles([PanelItem])
    case list([PanelItem])

    var id: Component? { items.first?.component }

    var items: [PanelItem] {
        switch self {
        case .tiles(let items), .list(let items): items
        }
    }

    static func sections(for items: [PanelItem]) -> [PanelSection] {
        items.reduce(into: []) { sections, item in
            switch (sections.last, item.component.isTile) {
            case (.tiles(let items), true): sections[sections.count - 1] = .tiles(items + [item])
            case (.list(let items), false): sections[sections.count - 1] = .list(items + [item])
            case (_, true): sections.append(.tiles([item]))
            case (_, false): sections.append(.list([item]))
            }
        }
    }

    /// Two tiles per line. An odd one at the end takes the whole line.
    static func pairs(_ items: [PanelItem]) -> [[PanelItem]] {
        stride(from: 0, to: items.count, by: 2).map { Array(items[$0..<min($0 + 2, items.count)]) }
    }
}

extension Component {
    /// Components with a live graph.
    var isTile: Bool {
        switch self {
        case .cpu, .gpu, .memory, .network, .neuralEngine: true
        case .disk, .battery, .fan, .bluetooth: false
        }
    }

    var supportsTopProcesses: Bool {
        switch self {
        case .cpu, .memory, .network: true
        case .gpu, .neuralEngine, .disk, .battery, .fan, .bluetooth: false
        }
    }
}

private struct EmptyPanel: View {
    let openSettings: @MainActor () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Nothing to show", systemImage: "waveform.path.ecg")
        } description: {
            Text("Choose what appears here in Settings.")
        } actions: {
            Button("Open Settings", action: openSettings)
        }
        .frame(height: 240)
    }
}

#Preview("Panel") {
    PanelView(settings: VelaSettings(), store: .preview, actions: .preview)
}

#Preview("Empty store") {
    PanelView(settings: VelaSettings(), store: SystemStore(), actions: .preview)
}

#Preview("Nothing visible") {
    PanelView(settings: VelaSettings(panelItems: []), store: .preview, actions: .preview)
}

#Preview("German, right to left") {
    PanelView(settings: VelaSettings(), store: .preview, actions: .preview)
        .environment(\.locale, Locale(identifier: "de"))
        .environment(\.layoutDirection, .rightToLeft)
}
