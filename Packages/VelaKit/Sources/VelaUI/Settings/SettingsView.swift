import SwiftUI
import VelaCore

enum SettingsLayout {
    static let width: CGFloat = 580
}

/// The content of the Settings window. Pass the real menu bar items as `menuBarPreview` to show live changes.
public struct SettingsView<MenuBarPreview: View>: View {
    private let settings: SettingsStore
    private let store: SystemStore
    private let launchAtLogin: LaunchAtLogin
    private let updates: UpdateChecker
    private let fanControl: FanControl
    private let menuBarPreview: MenuBarPreview

    public init(
        settings: SettingsStore, store: SystemStore, launchAtLogin: LaunchAtLogin, updates: UpdateChecker,
        fanControl: FanControl, @ViewBuilder menuBarPreview: () -> MenuBarPreview
    ) {
        self.settings = settings
        self.store = store
        self.launchAtLogin = launchAtLogin
        self.updates = updates
        self.fanControl = fanControl
        self.menuBarPreview = menuBarPreview()
    }

    public var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") {
                GeneralSettings(settings: settings, store: store, launchAtLogin: launchAtLogin).settingsTab()
            }
            Tab("Menu Bar", systemImage: "menubar.rectangle") {
                MenuBarSettings(settings: settings, store: store, preview: menuBarPreview).settingsTab()
            }
            Tab("Panel", systemImage: "list.bullet.rectangle") {
                PanelSettings(settings: settings, store: store).settingsTab()
            }
            if store.isAvailable(.fan) {
                Tab("Fans", systemImage: "fan") {
                    FanSettings(settings: settings, store: store, control: fanControl).settingsTab()
                }
            }
            Tab("About", systemImage: "info.circle") {
                AboutSettings(updates: updates, store: store).settingsTab()
            }
        }
    }
}

extension SettingsView where MenuBarPreview == MenuBarPlaceholder {
    public init(
        settings: SettingsStore, store: SystemStore, launchAtLogin: LaunchAtLogin, updates: UpdateChecker,
        fanControl: FanControl
    ) {
        self.init(
            settings: settings, store: store, launchAtLogin: launchAtLogin, updates: updates, fanControl: fanControl
        ) {
            MenuBarPlaceholder(settings: settings)
        }
    }
}

extension View {
    /// Gives each tab its natural height, so the window resizes to fit like other Mac settings windows.
    func settingsTab() -> some View {
        frame(width: SettingsLayout.width).fixedSize(horizontal: false, vertical: true).scrollIndicators(.never)
    }
}

extension SettingsStore {
    /// Starts from the default settings and saves nothing.
    static var preview: SettingsStore {
        SettingsStore(defaults: PreviewDefaults())
    }
}

/// Ignores all reads and writes, so previews never touch the real settings.
private final class PreviewDefaults: UserDefaults {
    override func data(forKey _: String) -> Data? { nil }
    override func set(_: Any?, forKey _: String) {}
}

#Preview("Settings") {
    SettingsView(
        settings: .preview, store: .preview, launchAtLogin: LaunchAtLogin(service: .fixed(.disabled)),
        updates: UpdateChecker(currentVersion: "1.0.0"),
        fanControl: FanControl(service: .fixed(.ready))
    )
}
