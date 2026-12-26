import AppKit
import VelaCore

/// Draws all visible components into one template image, which macOS then tints for the menu bar.
@MainActor
public enum MenuBarImage {
    private struct Key: Equatable {
        var content: MenuBarContent
        var style: MenuBarStyle
        var scale: CGFloat
    }

    private static var latest: (key: Key, image: NSImage)?

    /// Called on every update, so unchanged content returns the previous image.
    public static func render(settings: VelaSettings, store: SystemStore, scale: CGFloat) -> NSImage {
        let content = MenuBarContent(settings: settings, store: store)
        let style = MenuBarStyle(
            layout: settings.menuBarLayout, font: settings.menuBarFont, isRightToLeft: MenuBarStyle.systemIsRightToLeft
        )
        let key = Key(content: content, style: style, scale: scale)
        if let latest, latest.key == key { return latest.image }
        let image = draw(content, style: style, scale: scale) ?? logo
        latest = (key, image)
        return image
    }

    static let logo: NSImage = {
        let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        let symbol = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "Vela")
        let image = symbol?.withSymbolConfiguration(configuration) ?? NSImage()
        image.isTemplate = true
        image.accessibilityDescription = "Vela"
        return image
    }()

    static func draw(_ content: MenuBarContent, style: MenuBarStyle, scale: CGFloat) -> NSImage? {
        guard !content.segments.isEmpty else { return nil }
        let drawing = MenuBarDrawing(content: content, style: style)
        let scale = max(scale, 1)
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int((drawing.size.width * scale).rounded(.up)),
            pixelsHigh: Int((drawing.size.height * scale).rounded(.up)),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        bitmap.size = drawing.size
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        drawing.draw(in: context.cgContext)
        NSGraphicsContext.restoreGraphicsState()

        let image = NSImage(size: drawing.size)
        image.addRepresentation(bitmap)
        image.isTemplate = true
        image.accessibilityDescription = content.accessibilityText
        return image
    }
}
