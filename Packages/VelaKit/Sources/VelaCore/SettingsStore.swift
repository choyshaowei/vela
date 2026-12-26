import Foundation
import Observation

/// Holds the user's settings and saves every change to UserDefaults.
@MainActor
@Observable
public final class SettingsStore {
    public static let defaultsKey = "settings.v2"

    public var settings: VelaSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
        }
    }

    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey),
           let saved = try? JSONDecoder().decode(VelaSettings.self, from: data) {
            settings = saved
        } else {
            settings = VelaSettings()
        }
    }

    public func reset() {
        settings = VelaSettings()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
