import SwiftUI
import VelaCore

/// Fits the component with the most options, so the window keeps its size when the selection changes.
private let optionsHeight: CGFloat = 270

struct MenuBarSettings<Preview: View>: View {
    @Bindable var settings: SettingsStore
    let store: SystemStore
    let preview: Preview

    @State private var selection: Component = .cpu

    var body: some View {
        VStack(spacing: 0) {
            MenuBarStrip { preview }
                .padding([.horizontal, .top], 20)
            Form {
                Section {
                    Toggle("Show metrics in menu bar", isOn: $settings.settings.showsMetricsInMenuBar)
                    Group {
                        Picker("Layout", selection: $settings.settings.menuBarLayout) {
                            ForEach(MenuBarLayout.allCases, id: \.self) { Text($0.title) }
                        }
                        Picker("Font", selection: $settings.settings.menuBarFont) {
                            ForEach(MenuBarFont.allCases, id: \.self) { Text($0.title) }
                        }
                    }
                    .disabled(!settings.settings.showsMetricsInMenuBar)
                }
                Section {
                    HStack(alignment: .top, spacing: 0) {
                        componentList.frame(width: 215)
                        Divider()
                        MenuBarItemOptions(
                            item: $settings.settings[menuBar: selection], isAvailable: store.isAvailable
                        )
                        .id(selection)
                    }
                    .frame(minHeight: optionsHeight, alignment: .top)
                    .centeredInRow()
                    .listRowInsets(EdgeInsets())
                } footer: {
                    ReorderFooter(missing: Component.menuBarCases.filter { !store.isAvailable($0) })
                }
                .disabled(!settings.settings.showsMetricsInMenuBar)
            }
            .formStyle(.grouped)
        }
    }

    private var componentList: some View {
        ReorderableList(
            settings.settings.menuBarItems.filter { store.isAvailable($0.component) },
            selection: Binding { selection } set: { selection = $0 ?? selection }
        ) { source, destination in
            settings.settings.menuBarItems.move(from: source, to: destination) { store.isAvailable($0.component) }
        } row: { item in
            HStack {
                Toggle(isOn: $settings.settings[menuBar: item.component].isVisible) {
                    ComponentLabel(component: item.component)
                }
                .toggleStyle(.checkbox)
                .onChange(of: item.isVisible) { selection = item.component }
                Spacer()
                DragHandle()
            }
        }
        .padding(6)
        .accessibilityLabel("Components in the menu bar")
    }
}

/// Everything that can be changed about one component in the menu bar.
struct MenuBarItemOptions: View {
    @Binding var item: MenuBarItem
    let isAvailable: (MetricField) -> Bool

    @State private var selection: MetricField.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.component.title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            OptionToggle("Icon", isOn: $item.showsIcon)
                .disabled(item.showsArrows)
                .help(item.showsArrows ? Text("The arrows next to the speeds take the place of the icon.") : Text(verbatim: ""))
            if item.component.supportsGraph {
                OptionToggle("Graph", isOn: $item.showsGraph)
            }
            OptionToggle("Text", isOn: $item.showsText)
            fieldList
            if item.isVisible, !item.hasContent {
                Label {
                    item.showsText
                        ? Text("Choose at least one value to show.")
                        : Text("Turn on the icon, graph or text to see this in the menu bar.")
                } icon: {
                    Image(systemName: "info.circle")
                }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fieldList: some View {
        ReorderableList(
            item.orderedFields.filter(isAvailable), selection: $selection, rowHeight: 26,
            canMove: item.fields.contains
        ) { source, destination in
            item.moveFields(from: source, to: destination, where: isAvailable)
        } row: { field in
            HStack {
                Toggle(isOn: $item[shows: field]) {
                    Text(field.title).lineLimit(1).minimumScaleFactor(0.75)
                }
                .toggleStyle(.checkbox)
                Spacer(minLength: 4)
                if item.fields.contains(field) {
                    DragHandle()
                }
            }
        }
        .padding(.horizontal, -6)
        .disabled(!item.showsText)
        .accessibilityLabel("Text shown in the menu bar")
    }
}

/// A switch with its label at the leading edge, as in a grouped form.
private struct OptionToggle: View {
    private let title: LocalizedStringKey
    @Binding private var isOn: Bool

    init(_ title: LocalizedStringKey, isOn: Binding<Bool>) {
        self.title = title
        _isOn = isOn
    }

    var body: some View {
        HStack {
            Text(title).accessibilityHidden(true)
            Spacer()
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
        }
    }
}

/// Frames the preview like a piece of the menu bar, and shrinks it when many components are shown.
private struct MenuBarStrip<Content: View>: View {
    @ViewBuilder let content: Content

    @State private var contentWidth: CGFloat = 0
    @State private var availableWidth: CGFloat = 0

    var body: some View {
        content
            .fixedSize()
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { contentWidth = $0 }
            .scaleEffect(scale)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 40)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { availableWidth = $0 }
            .padding(.horizontal, 12)
            .background(.quaternary, in: .rect(cornerRadius: 10))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Menu bar preview")
    }

    private var scale: CGFloat {
        contentWidth > availableWidth && availableWidth > 0 ? availableWidth / contentWidth : 1
    }
}

/// Explains how to reorder, and why a component that this Mac lacks is not listed.
struct ReorderFooter: View {
    let missing: [Component]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Drag to reorder, or select a row and press ⌥⌘↑ or ⌥⌘↓.")
            if !missing.isEmpty {
                Text("Not available on this Mac: \(missing.map { String(localized: $0.title) }.formatted())")
            }
        }
    }
}

/// Stands in for the real menu bar items, for previews and for callers that do not provide them.
public struct MenuBarPlaceholder: View {
    let settings: SettingsStore

    public var body: some View {
        HStack(spacing: 14) {
            if settings.settings.visibleMenuBarItems.isEmpty {
                Image(systemName: "waveform.path.ecg")
            }
            ForEach(settings.settings.visibleMenuBarItems) { item in
                Label { Text(item.component.title) } icon: { Image(systemName: item.component.symbolName) }
            }
        }
        .font(.callout)
    }
}

#Preview("Menu Bar") {
    MenuBarSettings(settings: .preview, store: .preview, preview: MenuBarPlaceholder(settings: .preview))
        .frame(width: SettingsLayout.width)
}
