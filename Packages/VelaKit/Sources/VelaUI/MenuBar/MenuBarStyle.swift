import AppKit
import VelaCore

/// Fonts and measurements for the menu bar image.
struct MenuBarStyle: Equatable {
    static let height: CGFloat = 22
    static let segmentSpacing: CGFloat = 11
    static let partSpacing: CGFloat = 4
    static let fieldSpacing: CGFloat = 6
    static let lineHeight: CGFloat = 10
    static let graphSize = CGSize(width: 28, height: 14)

    enum TextSize: CGFloat {
        case small = 9
        case regular = 12
    }

    var layout: MenuBarLayout
    var font: MenuBarFont
    var isRightToLeft = false

    static let systemIsRightToLeft: Bool = {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.Language(identifier: language).characterDirection == .rightToLeft
    }()

    func font(_ size: TextSize) -> NSFont {
        switch font {
        case .standard: .monospacedDigitSystemFont(ofSize: size.rawValue, weight: .medium)
        case .monospaced: .monospacedSystemFont(ofSize: size.rawValue, weight: .medium)
        }
    }
}

/// Caches the reserved text widths and symbols, which never change while Vela runs.
@MainActor
enum MenuBarCache {
    private struct WidthKey: Hashable {
        var field: MetricField
        var unit: TemperatureUnit
        var font: MenuBarFont
        var size: MenuBarStyle.TextSize
    }

    private struct SymbolKey: Hashable {
        var name: String
        var size: CGFloat
        var weight: CGFloat
    }

    private static var widths: [WidthKey: CGFloat] = [:]
    private static var symbols: [SymbolKey: NSImage] = [:]

    static func reservedWidth(of value: MenuBarValue, style: MenuBarStyle, size: MenuBarStyle.TextSize) -> CGFloat {
        let key = WidthKey(field: value.field, unit: value.unit, font: style.font, size: size)
        if let width = widths[key] { return width }
        let font = style.font(size)
        let width = MenuBarLine(value.field.usualText(unit: value.unit), font: font).width
        widths[key] = width.rounded(.up)
        return width.rounded(.up)
    }

    static func symbol(_ name: String, size: CGFloat, weight: NSFont.Weight) -> NSImage? {
        let key = SymbolKey(name: name, size: size, weight: weight.rawValue)
        if let symbol = symbols[key] { return symbol }
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        symbols[key] = symbol
        return symbol
    }
}

/// One laid-out line of text, measured and drawn without building it twice.
struct MenuBarLine {
    let line: CTLine
    let width: CGFloat
    let capHeight: CGFloat

    init(_ text: String, font: NSFont) {
        let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black])
        line = CTLineCreateWithAttributedString(string)
        width = CTLineGetTypographicBounds(line, nil, nil, nil)
        capHeight = font.capHeight
    }
}
