import Foundation
import Testing
@testable import VelaCore

@MainActor
struct SettingsStoreTests {
    @Test func startsWithTheDefaults() {
        #expect(SettingsStore(defaults: MemoryDefaults([:])).settings == VelaSettings())
    }

    @Test func keepsChangesAfterARestart() {
        let defaults = MemoryDefaults([:])
        let store = SettingsStore(defaults: defaults)
        store.settings.refreshInterval = 10
        store.settings.temperatureUnit = .fahrenheit
        store.settings.menuBarItems.reverse()

        let restarted = SettingsStore(defaults: defaults)
        #expect(restarted.settings == store.settings)
        #expect(restarted.settings != VelaSettings())
    }

    @Test func usesTheDefaultsWhenTheSavedSettingsAreUnreadable() {
        let defaults = MemoryDefaults([SettingsStore.defaultsKey: "not json"])
        #expect(SettingsStore(defaults: defaults).settings == VelaSettings())
    }
}
