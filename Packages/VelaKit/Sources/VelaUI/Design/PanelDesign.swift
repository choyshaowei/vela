import SwiftUI
import VelaCore

extension Design {
    static let panelPadding: CGFloat = 12
    static let tileHeight: CGFloat = 108
    static let tileGraphHeight: CGFloat = 40
    static let statBarWidth: CGFloat = 150
    static let rowHeight: CGFloat = 42
    static let rowSymbolWidth: CGFloat = 20
    /// Where a row's text starts, so dividers and controls line up with it.
    static let rowTextInset: CGFloat = cardPadding + rowSymbolWidth + 8
    /// Tallest scrolling area of the panel, chosen to fit a 13 inch laptop with the Dock visible.
    public static let panelMaxHeight: CGFloat = 740
    /// Rows in a process list. Ask the system for at least `topProcessLimit` so an expanded card is full.
    public static let topProcessCompactLimit = 3
    public static let topProcessLimit = 5
}

extension Component {
    /// Scale for graphs. Network has no natural maximum, so a floor keeps idle traffic from looking busy.
    func graphRange(for values: [Double]) -> ClosedRange<Double> {
        self == .network ? 0...max(values.max() ?? 0, 100_000) : 0...1
    }

    /// Zooms in on quiet processor graphs, which would otherwise be a flat line. The number beside them is exact.
    func panelRange(for values: [Double]) -> ClosedRange<Double> {
        switch self {
        case .cpu, .gpu, .neuralEngine: 0...min(max((values.max() ?? 0) * 1.25, 0.25), 1)
        default: graphRange(for: values)
        }
    }
}

extension BatteryReading {
    var symbolName: String {
        if isCharging { return "battery.100percent.bolt" }
        return switch charge {
        case ..<0.13: "battery.0percent"
        case ..<0.38: "battery.25percent"
        case ..<0.63: "battery.50percent"
        case ..<0.88: "battery.75percent"
        default: "battery.100percent"
        }
    }
}

extension View {
    /// The shared look of every tile and card.
    func cardBackground(isHighlighted: Bool = false) -> some View {
        modifier(CardBackground(isHighlighted: isHighlighted))
    }
}

private struct CardBackground: ViewModifier {
    let isHighlighted: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Design.cardCornerRadius, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isHighlighted ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.fill.quaternary))
            .clipShape(shape)
            .overlay { shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.5 : 0.06)) }
    }
}
