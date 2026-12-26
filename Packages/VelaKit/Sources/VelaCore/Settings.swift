import Foundation

public enum TemperatureUnit: String, Codable, CaseIterable, Sendable {
    case celsius, fahrenheit, kelvin
}

public enum MenuBarLayout: String, Codable, CaseIterable, Sendable {
    /// Two small lines of text per component.
    case compact
    case singleLine
}

public enum MenuBarFont: String, Codable, CaseIterable, Sendable {
    case standard, monospaced
}

public enum Appearance: String, Codable, CaseIterable, Sendable {
    case system, light, dark
}

/// How one component looks in the menu bar. The order of these in `VelaSettings` is the display order.
public struct MenuBarItem: Codable, Equatable, Identifiable, Sendable {
    public var component: Component
    public var isVisible: Bool
    public var showsIcon: Bool
    public var showsGraph: Bool
    public var showsText: Bool
    public var fields: [MetricField]

    public var id: Component { component }

    public init(
        component: Component, isVisible: Bool = false, showsIcon: Bool = true, showsGraph: Bool = false,
        showsText: Bool = true, fields: [MetricField]? = nil
    ) {
        self.component = component
        self.isVisible = isVisible
        self.showsIcon = showsIcon
        self.showsGraph = showsGraph
        self.showsText = showsText
        self.fields = fields ?? component.defaultFields
    }
}

public struct PanelItem: Codable, Equatable, Identifiable, Sendable {
    public var component: Component
    public var isVisible: Bool
    /// Only used by CPU, memory and network.
    public var showsTopProcesses: Bool

    public var id: Component { component }

    public init(component: Component, isVisible: Bool = true, showsTopProcesses: Bool = false) {
        self.component = component
        self.isVisible = isVisible
        self.showsTopProcesses = showsTopProcesses
    }
}

public struct VelaSettings: Codable, Equatable, Sendable {
    public var menuBarItems: [MenuBarItem]
    public var panelItems: [PanelItem]
    /// When off, the menu bar shows only the Vela icon.
    public var showsMetricsInMenuBar: Bool
    public var temperatureUnit: TemperatureUnit
    public var menuBarLayout: MenuBarLayout
    public var menuBarFont: MenuBarFont
    public var appearance: Appearance
    /// Seconds between updates.
    public var refreshInterval: Int
    /// BSD name, or nil to follow the active interface.
    public var networkInterface: String?
    /// Volume path, or nil for the startup disk.
    public var diskVolume: String?
    public var fanPolicy: FanPolicy

    public static let refreshIntervals = [1, 2, 3, 5, 10]

    public init(
        menuBarItems: [MenuBarItem] = Self.defaultMenuBarItems, panelItems: [PanelItem] = Self.defaultPanelItems,
        showsMetricsInMenuBar: Bool = true, temperatureUnit: TemperatureUnit = .celsius,
        menuBarLayout: MenuBarLayout = .compact, menuBarFont: MenuBarFont = .standard,
        appearance: Appearance = .system, refreshInterval: Int = 3,
        networkInterface: String? = nil, diskVolume: String? = nil,
        fanPolicy: FanPolicy = FanPolicy()
    ) {
        self.menuBarItems = menuBarItems
        self.panelItems = panelItems
        self.showsMetricsInMenuBar = showsMetricsInMenuBar
        self.temperatureUnit = temperatureUnit
        self.menuBarLayout = menuBarLayout
        self.menuBarFont = menuBarFont
        self.appearance = appearance
        self.refreshInterval = refreshInterval
        self.networkInterface = networkInterface
        self.diskVolume = diskVolume
        self.fanPolicy = fanPolicy
    }

    public static let defaultMenuBarItems = Component.menuBarCases.map {
        MenuBarItem(component: $0, isVisible: [.cpu, .memory, .network].contains($0))
    }

    public static let defaultPanelItems = Component.allCases.map {
        PanelItem(component: $0, showsTopProcesses: $0 == .cpu)
    }

    public var visibleMenuBarItems: [MenuBarItem] {
        showsMetricsInMenuBar ? menuBarItems.filter(\.isVisible) : []
    }

    public var visiblePanelItems: [PanelItem] {
        panelItems.filter(\.isVisible)
    }
}

extension MenuBarItem {
    /// Fails only when the component is unknown, so a newer or damaged value never costs the user the whole item.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let component = try container.decode(Component.self, forKey: .component)
        let fallback = MenuBarItem(component: component)
        self.init(
            component: component,
            isVisible: container.value(for: .isVisible, or: fallback.isVisible),
            showsIcon: container.value(for: .showsIcon, or: fallback.showsIcon),
            showsGraph: container.value(for: .showsGraph, or: fallback.showsGraph),
            showsText: container.value(for: .showsText, or: fallback.showsText),
            fields: container.fields(of: component, for: .fields)
        )
    }

    /// Removes duplicates and unsupported components, then adds missing ones as hidden to keep the menu bar unchanged.
    static func complete(_ items: [MenuBarItem]) -> [MenuBarItem] {
        let supported = items.filter { Component.menuBarCases.contains($0.component) }
        return supported.uniqued(by: \.component).adding(Component.menuBarCases.map { MenuBarItem(component: $0) }, by: \.component)
    }
}

extension PanelItem {
    /// Fails only when the component is unknown.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let component = try container.decode(Component.self, forKey: .component)
        let fallback = PanelItem(component: component)
        self.init(
            component: component,
            isVisible: container.value(for: .isVisible, or: fallback.isVisible),
            showsTopProcesses: container.value(for: .showsTopProcesses, or: fallback.showsTopProcesses)
        )
    }

    /// Removes duplicates and adds missing components with their default options.
    static func complete(_ items: [PanelItem]) -> [PanelItem] {
        items.uniqued(by: \.component).adding(VelaSettings.defaultPanelItems, by: \.component)
    }
}

extension VelaSettings {
    /// Reads settings saved by an older or newer version, and uses the default for each value it cannot read.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = VelaSettings()
        self.init(
            menuBarItems: container.elements(of: MenuBarItem.self, for: .menuBarItems)
                .map(MenuBarItem.complete) ?? fallback.menuBarItems,
            panelItems: container.elements(of: PanelItem.self, for: .panelItems)
                .map(PanelItem.complete) ?? fallback.panelItems,
            showsMetricsInMenuBar: container.value(for: .showsMetricsInMenuBar, or: fallback.showsMetricsInMenuBar),
            temperatureUnit: container.value(for: .temperatureUnit, or: fallback.temperatureUnit),
            menuBarLayout: container.value(for: .menuBarLayout, or: fallback.menuBarLayout),
            menuBarFont: container.value(for: .menuBarFont, or: fallback.menuBarFont),
            appearance: container.value(for: .appearance, or: fallback.appearance),
            refreshInterval: Self.nearestRefreshInterval(
                to: container.value(for: .refreshInterval, or: fallback.refreshInterval)
            ),
            networkInterface: container.value(for: .networkInterface, or: nil),
            diskVolume: container.value(for: .diskVolume, or: nil),
            fanPolicy: container.value(for: .fanPolicy, or: fallback.fanPolicy)
        )
    }

    /// Keeps a saved interval within the choices that Settings offers.
    static func nearestRefreshInterval(to seconds: Int) -> Int {
        let bounded = min(max(seconds, refreshIntervals.first ?? 1), refreshIntervals.last ?? 10)
        return refreshIntervals.min { abs($0 - bounded) < abs($1 - bounded) } ?? bounded
    }
}

/// Holds nil instead of failing, so one unreadable element does not lose the rest of a list.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

extension KeyedDecodingContainer {
    fileprivate func value<Value: Decodable>(for key: Key, or fallback: Value) -> Value {
        (try? decodeIfPresent(Value.self, forKey: key)) ?? fallback
    }

    /// Returns the readable elements, or nil when there is no list at all.
    fileprivate func elements<Element: Decodable>(of _: Element.Type, for key: Key) -> [Element]? {
        (try? decode([Lossy<Element>].self, forKey: key))?.compactMap(\.value)
    }

    /// An empty list is a valid choice, but a list with only unknown fields returns nil.
    fileprivate func fields(of component: Component, for key: Key) -> [MetricField]? {
        guard let saved = try? decode([Lossy<MetricField>].self, forKey: key) else { return nil }
        let known = saved.compactMap(\.value).filter { $0.component == component }.uniqued(by: \.self)
        return known.isEmpty && !saved.isEmpty ? nil : known
    }
}

extension Array {
    /// Inserts each missing default after the item it follows by default, so a component added by an update
    /// appears where new users see it. It goes last when that item is missing from the list.
    func adding(_ defaults: [Element], by key: (Element) -> Component) -> [Element] {
        var result = self
        for (index, item) in defaults.enumerated() where !result.contains(where: { key($0) == key(item) }) {
            let previous = index > 0 ? key(defaults[index - 1]) : nil
            let position = result.firstIndex { key($0) == previous }.map { $0 + 1 } ?? result.endIndex
            result.insert(item, at: position)
        }
        return result
    }
}

extension Sequence {
    /// Keeps the first element for each key.
    func uniqued<Key: Hashable>(by key: (Element) -> Key) -> [Element] {
        var seen = Set<Key>()
        return filter { seen.insert(key($0)).inserted }
    }
}
