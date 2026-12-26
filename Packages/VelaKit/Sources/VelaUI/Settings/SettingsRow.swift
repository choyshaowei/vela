import SwiftUI

/// A form row with a control centred beside its title and optional description. `LabeledContent` lines the two up
/// by their first line of text, which leaves buttons, sliders and switches off centre.
struct SettingsRow<Title: View, Control: View>: View {
    private let description: LocalizedStringKey?
    private let title: Title
    private let control: Control

    init(description: LocalizedStringKey? = nil, @ViewBuilder control: () -> Control, @ViewBuilder title: () -> Title) {
        self.description = description
        self.title = title()
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                title
                if let description {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            control
        }
        .centeredInRow()
        .accessibilityElement(children: .contain)
    }
}

extension SettingsRow where Title == Text {
    init(_ title: LocalizedStringKey, description: LocalizedStringKey? = nil, @ViewBuilder control: () -> Control) {
        self.init(description: description, control: control) { Text(title) }
    }
}

extension View {
    /// Forms position a row by its first line of text, which pushes taller content away from the middle.
    func centeredInRow() -> some View {
        alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
            .alignmentGuide(.lastTextBaseline) { $0[VerticalAlignment.center] }
    }
}
