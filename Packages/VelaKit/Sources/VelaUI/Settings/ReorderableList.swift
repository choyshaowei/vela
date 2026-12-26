import SwiftUI

/// The margin that the inset list style adds on every side, which would misalign the rows with the form around them.
private let listInset: CGFloat = 10

/// A list that fits its rows and can be reordered by dragging, from the keyboard, or with VoiceOver actions.
struct ReorderableList<Item: Identifiable, Row: View>: View where Item.ID: Sendable {
    private let items: [Item]
    private let rowHeight: CGFloat
    @Binding private var selection: Item.ID?
    private let canMove: (Item) -> Bool
    private let onMove: (IndexSet, Int) -> Void
    private let row: (Item) -> Row

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        _ items: [Item], selection: Binding<Item.ID?>, rowHeight: CGFloat = 32,
        canMove: @escaping (Item) -> Bool = { _ in true }, onMove: @escaping (IndexSet, Int) -> Void,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.items = items
        self.rowHeight = rowHeight
        _selection = selection
        self.canMove = canMove
        self.onMove = onMove
        self.row = row
    }

    var body: some View {
        List(selection: $selection) {
            ForEach(items) { item in
                row(item)
                    .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .moveDisabled(!canMove(item))
                    .contextMenu { moveButtons(for: item) }
                    .accessibilityActions { moveButtons(for: item) }
            }
            .onMove(perform: onMove)
        }
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.defaultMinListRowHeight, rowHeight)
        .frame(height: CGFloat(items.count) * rowHeight + 2 * listInset)
        .padding(-listInset)
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            guard press.modifiers.isSuperset(of: [.command, .option]),
                  let item = items.first(where: { $0.id == selection })
            else { return .ignored }
            move(item, by: press.key == .upArrow ? -1 : 1)
            return .handled
        }
    }

    @ViewBuilder
    private func moveButtons(for item: Item) -> some View {
        if canMove(item, by: -1) {
            Button("Move Up", systemImage: "arrow.up") { move(item, by: -1) }
        }
        if canMove(item, by: 1) {
            Button("Move Down", systemImage: "arrow.down") { move(item, by: 1) }
        }
    }

    private func canMove(_ item: Item, by step: Int) -> Bool {
        guard canMove(item), let index = items.firstIndex(where: { $0.id == item.id }),
              items.indices.contains(index + step)
        else { return false }
        return canMove(items[index + step])
    }

    private func move(_ item: Item, by step: Int) {
        guard canMove(item, by: step), let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation(reduceMotion ? nil : .default) {
            onMove([index], step > 0 ? index + 2 : index - 1)
        }
    }
}

/// Shows that a row can be dragged.
struct DragHandle: View {
    var body: some View {
        Image(systemName: "line.3.horizontal")
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}
