import SwiftUI
import VelaCore

struct PanelSettings: View {
    @Bindable var settings: SettingsStore
    let store: SystemStore

    @State private var selection: Component?

    var body: some View {
        Form {
            Section {
                list.listRowInsets(EdgeInsets())
            } header: {
                Text("Show in panel")
            } footer: {
                ReorderFooter(missing: Component.allCases.filter { !store.isAvailable($0) })
            }
        }
        .formStyle(.grouped)
    }

    private var list: some View {
        ReorderableList(
            settings.settings.panelItems.filter { store.isAvailable($0.component) },
            selection: $selection, rowHeight: 36
        ) { source, destination in
            settings.settings.panelItems.move(from: source, to: destination) { store.isAvailable($0.component) }
        } row: { item in
            HStack(spacing: 12) {
                Toggle(isOn: $settings.settings[panel: item.component].isVisible) {
                    ComponentLabel(component: item.component)
                }
                .toggleStyle(.checkbox)
                Spacer()
                if item.component.hasTopProcesses {
                    Text("Show top processes")
                        .foregroundStyle(item.isVisible ? .primary : .tertiary)
                        .accessibilityHidden(true)
                    Toggle("Show top processes", isOn: $settings.settings[panel: item.component].showsTopProcesses)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .fixedSize()
                        .accessibilityLabel("Show top processes for \(String(localized: item.component.title))")
                        .disabled(!item.isVisible)
                }
                DragHandle()
            }
        }
        .padding(.horizontal, 6)
        .centeredInRow()
        .accessibilityLabel("Components in the panel")
    }
}

extension Component {
    var hasTopProcesses: Bool {
        [.cpu, .memory, .network].contains(self)
    }
}

#Preview("Panel") {
    PanelSettings(settings: .preview, store: .preview)
        .frame(width: SettingsLayout.width)
}
