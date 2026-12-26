import SwiftUI
import VelaCore

extension VelaSettings {
    /// Lets a control bind to one component wherever it is in the list.
    subscript(menuBar component: Component) -> MenuBarItem {
        get { menuBarItems.first { $0.component == component } ?? MenuBarItem(component: component) }
        set {
            guard let index = menuBarItems.firstIndex(where: { $0.component == component }) else { return }
            menuBarItems[index] = newValue
        }
    }

    subscript(panel component: Component) -> PanelItem {
        get { panelItems.first { $0.component == component } ?? PanelItem(component: component) }
        set {
            guard let index = panelItems.firstIndex(where: { $0.component == component }) else { return }
            panelItems[index] = newValue
        }
    }
}

extension MenuBarItem {
    /// Every field of the component: the shown ones in their order, then the rest.
    var orderedFields: [MetricField] {
        fields + component.fields.filter { !fields.contains($0) }
    }

    /// Upload and download speeds bring their own arrows.
    var showsArrows: Bool {
        showsText && component == .network && !fields.isEmpty
    }

    /// Whether anything is left to draw in the menu bar.
    var hasContent: Bool {
        showsIcon || (showsGraph && component.supportsGraph) || (showsText && !fields.isEmpty)
    }

    /// Lets a checkbox bind to one field. A field that is turned on goes to the end.
    subscript(shows field: MetricField) -> Bool {
        get { fields.contains(field) }
        set {
            fields.removeAll { $0 == field }
            if newValue {
                fields.append(field)
            }
        }
    }

    mutating func moveFields(from source: IndexSet, to destination: Int, where isListed: (MetricField) -> Bool) {
        var ordered = orderedFields
        ordered.move(from: source, to: destination, where: isListed)
        fields = ordered.filter(fields.contains)
    }
}

extension Array {
    /// Moves elements by their position among the listed ones, and leaves all unlisted elements where they are.
    mutating func move(from source: IndexSet, to destination: Int, where isListed: (Element) -> Bool) {
        let slots = indices.filter { isListed(self[$0]) }
        var listed = slots.map { self[$0] }
        listed.move(fromOffsets: source, toOffset: destination)
        for (slot, element) in zip(slots, listed) {
            self[slot] = element
        }
    }
}

extension SystemStore {
    /// Leaves out values this Mac doesn't have. The second fan stays listed until the fans have been read.
    func isAvailable(_ field: MetricField) -> Bool {
        field == .fan2 ? sensors?.fans.count != 1 : hasHardware(for: field)
    }
}
