import AppKit
import Testing
import VelaCore
@testable import VelaUI

@MainActor
struct MenuBarImageTests {
    private func settings(_ layout: MenuBarLayout, _ font: MenuBarFont, showsGraph: Bool = false) -> VelaSettings {
        let items = Component.menuBarCases.map {
            MenuBarItem(component: $0, isVisible: true, showsGraph: showsGraph, fields: $0.fields)
        }
        return VelaSettings(menuBarItems: items, menuBarLayout: layout, menuBarFont: font)
    }

    private func store(load: Double) -> SystemStore {
        let store = SystemStore.preview
        store.cpu = CPUReading(system: load, user: 0, nice: 0, loadAverages: [load * 20, load * 9, load])
        store.gpu?.usage = load
        store.memory?.app = UInt64(load * 30_000_000_000)
        store.network?.uploadRate = load * 999_000
        store.network?.downloadRate = load * 940_000_000
        store.volumes = [
            Volume(url: URL(filePath: "/"), name: "Disk", total: 994_000_000_000, free: UInt64(load * 900_000_000_000), isEjectable: false),
        ]
        store.battery?.charge = load
        store.battery?.minutesToEmpty = Int(load * 900)
        store.sensors?.cpuTemperature = load * 100
        store.sensors?.fans = [FanReading(id: 0, speed: load * 5_000), FanReading(id: 1, speed: load * 5_000)]
        return store
    }

    private func networkWidth(_ rate: Double, _ layout: MenuBarLayout, _ font: MenuBarFont) -> CGFloat {
        let store = SystemStore.preview
        store.network?.uploadRate = rate
        store.network?.downloadRate = rate
        let item = MenuBarItem(component: .network, isVisible: true)
        let settings = VelaSettings(menuBarItems: [item], menuBarLayout: layout, menuBarFont: font)
        return MenuBarImage.render(settings: settings, store: store, scale: 2).size.width
    }

    @Test(arguments: MenuBarLayout.allCases, MenuBarFont.allCases)
    func usualSpeedsKeepTheSameWidth(layout: MenuBarLayout, font: MenuBarFont) {
        let widths = [0, 5e3, 14e3, 88e3].map { networkWidth($0, layout, font) }
        #expect(Set(widths).count == 1)
        #expect(networkWidth(88.8e6, layout, font) > widths[0])
    }

    @Test(arguments: MenuBarLayout.allCases, MenuBarFont.allCases)
    func nothingIsLeftEmptyAfterTheLastValue(layout: MenuBarLayout, font: MenuBarFont) throws {
        let store = SystemStore.preview
        store.network?.uploadRate = 9e3
        store.network?.downloadRate = 14e3
        let content = MenuBarContent(settings: VelaSettings(menuBarLayout: layout, menuBarFont: font), store: store)
        let drawing = MenuBarDrawing(content: content, style: MenuBarStyle(layout: layout, font: font))
        let end = try #require(drawing.placements.map(\.frame.maxX).max())
        #expect(drawing.size.width - end < 2)
    }

    @Test(arguments: MenuBarLayout.allCases, MenuBarFont.allCases)
    func partsStayInsideTheImage(layout: MenuBarLayout, font: MenuBarFont) {
        let content = MenuBarContent(settings: settings(layout, font, showsGraph: true), store: .preview)
        let drawing = MenuBarDrawing(content: content, style: MenuBarStyle(layout: layout, font: font))
        let bounds = CGRect(origin: .zero, size: drawing.size)
        #expect(drawing.size.height <= 22)
        #expect(drawing.placements.allSatisfy { bounds.contains($0.frame) })
    }

    @Test func imageIsATemplateAtTheRequestedScale() {
        let image = MenuBarImage.render(settings: VelaSettings(), store: .preview, scale: 2)
        #expect(image.isTemplate)
        #expect(image.representations.first?.pixelsHigh == 44)
        #expect(image.accessibilityDescription?.hasPrefix("CPU") == true)
    }

    @Test func unchangedContentReusesTheImage() {
        let store = SystemStore.preview
        let first = MenuBarImage.render(settings: VelaSettings(), store: store, scale: 2)
        #expect(MenuBarImage.render(settings: VelaSettings(), store: store, scale: 2) === first)
        store.cpu?.user = 0.7
        #expect(MenuBarImage.render(settings: VelaSettings(), store: store, scale: 2) !== first)
    }

    @Test func nothingVisibleShowsTheVelaSymbol() {
        let image = MenuBarImage.render(settings: VelaSettings(showsMetricsInMenuBar: false), store: .preview, scale: 2)
        #expect(image === MenuBarImage.logo)
        #expect(image.isTemplate)
        #expect(image.size.height > 0)
    }

    @Test func rightToLeftMirrorsTheOrder() throws {
        let content = MenuBarContent(settings: VelaSettings(), store: .preview)
        let style = MenuBarStyle(layout: .compact, font: .standard, isRightToLeft: true)
        let drawing = MenuBarDrawing(content: content, style: style)
        let first = try #require(drawing.placements.first)
        let last = try #require(drawing.placements.last)
        #expect(drawing.resolvedFrame(of: first).minX > drawing.resolvedFrame(of: last).maxX)
        #expect(drawing.resolvedFrame(of: first).maxX == drawing.size.width)
    }
}
