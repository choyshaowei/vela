import Foundation
import Testing
import VelaCore
@testable import VelaUI

struct SettingsEditingTests {
    @Test func movingSkipsUnlistedElements() {
        var letters = ["a", "B", "c", "d", "E"]
        letters.move(from: [2], to: 0) { $0 == $0.lowercased() }
        #expect(letters == ["d", "B", "a", "c", "E"])
        letters.move(from: [0], to: 3) { $0 == $0.lowercased() }
        #expect(letters == ["a", "B", "c", "d", "E"])
    }

    @Test func fieldsKeepTheirOrderAndNewOnesGoLast() {
        var item = MenuBarItem(component: .cpu, fields: [.cpuTemperature])
        #expect(item.orderedFields == [.cpuTemperature, .cpuUsage, .cpuLoad1, .cpuLoad5, .cpuLoad15])
        item[shows: .cpuLoad5] = true
        item[shows: .cpuUsage] = true
        #expect(item.fields == [.cpuTemperature, .cpuLoad5, .cpuUsage])
        item.moveFields(from: [2], to: 0) { _ in true }
        #expect(item.fields == [.cpuUsage, .cpuTemperature, .cpuLoad5])
        item[shows: .cpuTemperature] = false
        #expect(item.fields == [.cpuUsage, .cpuLoad5])
    }

    @Test func movingFieldsKeepsAnUnlistedOne() {
        var item = MenuBarItem(component: .fan, fields: [.fan1, .fan2, .fanAverage])
        item.moveFields(from: [1], to: 0) { $0 != .fan2 }
        #expect(item.fields == [.fanAverage, .fan2, .fan1])
    }

    @Test func knowsWhenNothingIsLeftToShow() {
        var item = MenuBarItem(component: .disk, showsIcon: false, showsGraph: true, fields: [])
        #expect(!item.hasContent)
        item[shows: .diskFree] = true
        #expect(item.hasContent)
        item.showsText = false
        #expect(!item.hasContent)
    }

    @Test func subscriptsEditInPlace() {
        var settings = VelaSettings()
        settings[menuBar: .disk].isVisible = true
        settings[panel: .memory].showsTopProcesses = true
        #expect(settings.menuBarItems.map(\.component) == VelaSettings.defaultMenuBarItems.map(\.component))
        #expect(settings.menuBarItems.first { $0.component == .disk }?.isVisible == true)
        #expect(settings.panelItems.first { $0.component == .memory }?.showsTopProcesses == true)
    }

    @MainActor
    @Test func secondFanIsHiddenOnlyWithASingleFan() {
        let store = SystemStore.preview
        #expect(store.isAvailable(.fan2))
        store.sensors?.fans.removeLast()
        #expect(!store.isAvailable(.fan2))
        #expect(store.isAvailable(.fan1))
    }
}
