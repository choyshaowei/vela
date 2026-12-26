import SwiftUI
import VelaCore

struct GeneralSettings: View {
    @Bindable var settings: SettingsStore
    let store: SystemStore
    @Bindable var launchAtLogin: LaunchAtLogin

    @Environment(\.appearsActive) private var appearsActive
    @State private var confirmsReset = false

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $launchAtLogin.isOn)
                if launchAtLogin.status == .requiresApproval {
                    approvalNotice
                }
                if let message = launchAtLogin.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .symbolRenderingMode(.multicolor)
                }
            }
            Section {
                Picker("Appearance", selection: $settings.settings.appearance) {
                    ForEach(Appearance.allCases, id: \.self) { Text($0.title) }
                }
                Picker("Temperature", selection: $settings.settings.temperatureUnit) {
                    ForEach(TemperatureUnit.allCases, id: \.self) { Text($0.title) }
                }
                Picker("Update every", selection: $settings.settings.refreshInterval) {
                    ForEach(VelaSettings.refreshIntervals, id: \.self) { seconds in
                        Text(Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .wide)))
                    }
                }
            } footer: {
                Text("Less frequent updates use less energy.")
            }
            Section {
                networkPicker
                diskPicker
            }
            Section {
                Button("Reset to Defaults…", role: .destructive) { confirmsReset = true }
                    .confirmationDialog("Reset all settings to their defaults?", isPresented: $confirmsReset) {
                        Button("Reset", role: .destructive) { settings.reset() }
                    } message: {
                        Text("Your menu bar and panel layout will be lost. Launch at login does not change.")
                    }
            }
        }
        .formStyle(.grouped)
        .onChange(of: appearsActive, initial: true) {
            if appearsActive {
                launchAtLogin.refresh()
            }
        }
    }

    private var approvalNotice: some View {
        SettingsRow {
            Button("Open Login Items…") { launchAtLogin.openSystemSettings() }
        } title: {
            Label("Allow Vela in System Settings to finish.", systemImage: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
        }
    }

    private var networkPicker: some View {
        Picker("Network interface", selection: $settings.settings.networkInterface) {
            Text("Automatic").tag(String?.none)
            Divider()
            ForEach(store.networkInterfaces) { interface in
                Text(verbatim: "\(interface.name) (\(interface.id))").tag(Optional(interface.id))
            }
            if let missing = missingInterface {
                Text("\(missing) (not connected)").tag(Optional(missing))
            }
        }
    }

    private var diskPicker: some View {
        Picker("Disk", selection: $settings.settings.diskVolume) {
            Text(store.selectedVolume(nil)?.name ?? String(localized: "Startup disk")).tag(String?.none)
            ForEach(store.volumes.filter { $0.id != "/" }) { volume in
                Text(volume.name).tag(Optional(volume.id))
            }
            if let missing = missingVolume {
                Text("\(URL(filePath: missing).lastPathComponent) (not connected)").tag(Optional(missing))
            }
        }
    }

    /// Keeps a saved choice visible while its hardware is unplugged.
    private var missingInterface: String? {
        settings.settings.networkInterface.flatMap { id in
            store.networkInterfaces.contains { $0.id == id } ? nil : id
        }
    }

    private var missingVolume: String? {
        settings.settings.diskVolume.flatMap { path in
            store.volumes.contains { $0.id == path } ? nil : path
        }
    }
}

#Preview("General") {
    GeneralSettings(
        settings: .preview, store: .preview, launchAtLogin: LaunchAtLogin(service: .fixed(.requiresApproval))
    )
        .frame(width: SettingsLayout.width)
}
