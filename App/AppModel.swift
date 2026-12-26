import AppKit
import Observation
import VelaCore
import VelaSystem
import VelaUI

/// Owns the app's long-lived objects and keeps the sampler in step with settings and sleep.
@MainActor
final class AppModel {
    let settings = SettingsStore()
    let store = SystemStore()
    let launchAtLogin = LaunchAtLogin()
    let updates = UpdateChecker()
    let fanControl = FanControl(service: FanHelperConnection().client)
    let sampler: Sampler

    init() {
        sampler = Sampler(source: LiveSystem(), store: store, settings: settings.settings)
    }

    func start() {
        applySettings()
        observeSleep()
        sampler.start()
    }

    /// Applies settings that live outside SwiftUI, then waits for the next change.
    private func applySettings() {
        let current = withObservationTracking {
            settings.settings
        } onChange: { [weak self] in
            Task { @MainActor in self?.applySettings() }
        }
        sampler.settings = current
        fanControl.update(current.fanPolicy)
        NSApp.appearance = switch current.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    private func observeSleep() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(releaseFans), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(controlFans), name: NSWorkspace.didWakeNotification, object: nil)
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            center.addObserver(self, selector: #selector(pause), name: name, object: nil)
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            center.addObserver(self, selector: #selector(resume), name: name, object: nil)
        }
    }

    @objc private func releaseFans() {
        fanControl.suspend()
    }

    @objc private func controlFans() {
        fanControl.resume()
    }

    @objc private func pause() {
        sampler.isPaused = true
    }

    @objc private func resume() {
        sampler.isPaused = false
    }
}
