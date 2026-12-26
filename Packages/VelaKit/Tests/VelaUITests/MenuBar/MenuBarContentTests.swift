import Testing
import VelaCore
@testable import VelaUI

@MainActor
struct MenuBarContentTests {
    @Test func defaultItemsShowTheirDefaultValues() {
        let content = MenuBarContent(settings: VelaSettings(), store: .preview)
        #expect(content.segments.map(\.component) == [.cpu, .memory, .network])
        #expect(content.segments.map { $0.values.map(\.text) } == [
            [Format.percent(0.3), Format.temperature(52, unit: .celsius)],
            [Format.percent(SystemStore.preview.memory?.usage)],
            [Format.rate(84_000), Format.rate(2_460_000)],
        ])
    }

    @Test func itemsKeepTheOrderFromSettings() {
        let settings = VelaSettings(menuBarItems: [.network, .fan, .cpu].map { MenuBarItem(component: $0, isVisible: true) })
        let content = MenuBarContent(settings: settings, store: .preview)
        #expect(content.segments.map(\.component) == [.network, .fan, .cpu])
    }

    @Test func networkArrowsReplaceTheIcon() {
        var item = MenuBarItem(component: .network, isVisible: true)
        let withText = MenuBarContent(settings: VelaSettings(menuBarItems: [item]), store: .preview)
        #expect(withText.segments.first?.symbolName == nil)
        item.showsText = false
        let iconOnly = MenuBarContent(settings: VelaSettings(menuBarItems: [item]), store: .preview)
        #expect(iconOnly.segments.first?.symbolName == Component.network.symbolName)
    }

    @Test func missingHardwareIsSkipped() {
        let store = SystemStore.preview
        store.battery = nil
        store.sensors?.fans = []
        let settings = VelaSettings(menuBarItems: [.battery, .fan, .cpu].map { MenuBarItem(component: $0, isVisible: true) })
        #expect(MenuBarContent(settings: settings, store: store).segments.map(\.component) == [.cpu])
    }

    @Test func secondFanIsSkippedOnMacsWithOneFan() {
        let store = SystemStore.preview
        store.sensors?.fans = [FanReading(id: 0, speed: 0)]
        let item = MenuBarItem(component: .fan, isVisible: true, fields: [.fan1, .fan2])
        let content = MenuBarContent(settings: VelaSettings(menuBarItems: [item]), store: store)
        #expect(content.segments.first?.values.map(\.text) == ["Off"])
    }

    @Test func itemsWithNothingToDrawAreSkipped() {
        let item = MenuBarItem(component: .cpu, isVisible: true, showsIcon: false, showsText: false)
        #expect(MenuBarContent(settings: VelaSettings(menuBarItems: [item]), store: .preview).segments.isEmpty)
    }

    @Test func graphsAppearOnlyWhereHistoryExists() {
        let items = [Component.cpu, .disk].map { MenuBarItem(component: $0, isVisible: true, showsGraph: true) }
        let content = MenuBarContent(settings: VelaSettings(menuBarItems: items), store: .preview)
        #expect(content.segments.map { $0.graph?.count } == [SystemStore.historyLimit, nil])
    }

    @Test func accessibilityTextNamesEveryItem() {
        let items = [Component.cpu, .memory].map {
            MenuBarItem(component: $0, isVisible: true, fields: [$0 == .cpu ? .cpuUsage : .memoryUsage])
        }
        let store = SystemStore.preview
        let content = MenuBarContent(settings: VelaSettings(menuBarItems: items), store: store)
        #expect(content.accessibilityText == "CPU \(Format.percent(0.3)), Memory \(Format.percent(store.memory?.usage))")
    }

    @Test func accessibilityTextSpeaksValuesThatAreOnlyDrawn() {
        let item = MenuBarItem(component: .gpu, isVisible: true, showsGraph: true, showsText: false)
        let settings = VelaSettings(menuBarItems: [item])
        #expect(MenuBarContent(settings: settings, store: .preview).accessibilityText == "GPU \(Format.percent(0.37))")
        #expect(MenuBarContent(settings: settings, store: SystemStore()).accessibilityText == "GPU not available")
    }
}
