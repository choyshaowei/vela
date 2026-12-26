import SwiftUI
import VelaCore

/// Shows the real menu bar rendering. The Settings window adds the strip behind it.
public struct MenuBarPreview: View {
    @Environment(\.displayScale) private var displayScale
    private let settings: VelaSettings
    private let store: SystemStore

    public init(settings: VelaSettings, store: SystemStore) {
        self.settings = settings
        self.store = store
    }

    public var body: some View {
        let image = MenuBarImage.render(settings: settings, store: store, scale: displayScale)
        Image(nsImage: image)
            .renderingMode(.template)
            .foregroundStyle(.primary)
            .accessibilityLabel("Menu bar preview")
            .accessibilityValue(image.accessibilityDescription ?? "")
    }
}

#Preview("Compact") {
    MenuBarPreview(settings: VelaSettings(), store: .preview)
        .frame(width: 440)
        .padding()
}

#Preview("Empty store") {
    MenuBarPreview(settings: VelaSettings(menuBarLayout: .singleLine), store: SystemStore())
        .frame(width: 440)
        .padding()
}
