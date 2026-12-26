import SwiftUI

/// Three equal buttons that share the cards' edges and spacing.
struct PanelFooter: View {
    let actions: PanelActions

    var body: some View {
        HStack(spacing: Design.cardSpacing) {
            Button("Settings…", action: actions.openSettings)
                .keyboardShortcut(",", modifiers: .command)
            Button("Activity Monitor", action: actions.openActivityMonitor)
            Button("Quit", action: actions.quit)
                .keyboardShortcut("q", modifiers: .command)
        }
        .buttonStyle(FooterButtonStyle())
        .padding(.horizontal, Design.panelPadding)
        .padding(.vertical, Design.cardSpacing)
    }
}

private struct FooterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        FooterButtonBody(configuration: configuration)
    }

    private struct FooterButtonBody: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            configuration.label
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 28)
                .background(.primary.opacity(configuration.isPressed ? 0.18 : isHovered ? 0.12 : 0.06), in: shape)
                .contentShape(shape)
                .contentShape(.focusEffect, shape)
                .onHover { isHovered = $0 }
        }
    }
}
