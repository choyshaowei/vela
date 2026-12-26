import SwiftUI
import VelaCore
import VelaSystem
import VelaUI

@main
struct VelaApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    private var model: AppModel { delegate.model }

    var body: some Scene {
        MenuBarExtra {
            PanelScene(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(
                settings: model.settings, store: model.store,
                launchAtLogin: model.launchAtLogin, updates: model.updates, fanControl: model.fanControl
            ) {
                MenuBarPreview(settings: model.settings.settings, store: model.store)
            }
            .background(WindowVisibility { model.sampler.isSettingsOpen = $0 })
        }
    }
}

/// Stays alive for the whole session, so it can open Settings on behalf of the app delegate.
private struct MenuBarLabel: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Image(nsImage: MenuBarImage.render(
            settings: model.settings.settings, store: model.store, scale: displayScale
        ))
        .onReceive(NotificationCenter.default.publisher(for: .showSettings)) { _ in
            NSApp.activate()
            openSettings()
        }
    }
}

private struct PanelScene: View {
    let model: AppModel

    var body: some View {
        PanelView(
            settings: model.settings.settings, store: model.store, actions: model.panelActions,
            fanControl: model.fanControl
        )
            .background(WindowVisibility { model.sampler.isPanelOpen = $0 })
    }
}

extension Notification.Name {
    static let showSettings = Notification.Name("VelaShowSettings")
}
