import SwiftUI
import VelaCore

/// Shared spacing and sizes for the panel, settings and widgets.
public enum Design {
    public static let panelWidth: CGFloat = 340
    public static let cardPadding: CGFloat = 12
    public static let cardSpacing: CGFloat = 8
    public static let cardCornerRadius: CGFloat = 12
}

extension Component {
    /// Accent used for graphs and gauges. System colors adapt to dark mode and Increase Contrast.
    public var tint: Color {
        switch self {
        case .cpu: .blue
        case .gpu: .purple
        case .memory: .green
        case .network: .teal
        case .neuralEngine: .pink
        case .disk: .orange
        case .battery: .mint
        case .fan: .cyan
        case .bluetooth: .indigo
        }
    }
}

/// A small line graph of recent values, scaled to the given range or to its own maximum.
public struct Sparkline: View {
    private let values: [Double]
    private let range: ClosedRange<Double>
    private let fills: Bool

    public init(values: [Double], range: ClosedRange<Double>? = nil, fills: Bool = true) {
        self.values = values
        self.range = range ?? 0...max(values.max() ?? 1, .leastNonzeroMagnitude)
        self.fills = fills
    }

    public var body: some View {
        ZStack {
            if fills {
                SparklineShape(values: values, range: range, closes: true)
                    .fill(.tint.opacity(0.3))
                    .mask { LinearGradient(colors: [.black, .black.opacity(0.15)], startPoint: .top, endPoint: .bottom) }
            }
            SparklineShape(values: values, range: range, closes: false)
                .stroke(.tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// Draws from the newest value at the trailing edge. The first few values grow in instead of being stretched.
/// The curve is monotone: it never rises above a peak or dips below a low.
struct SparklineShape: Shape {
    private static let shortestSpan = 8

    var values: [Double]
    var range: ClosedRange<Double>
    var closes: Bool

    func path(in rect: CGRect) -> Path {
        guard values.count > 1 else { return Path() }
        let area = rect.insetBy(dx: 0, dy: 1)
        let span = max(range.upperBound - range.lowerBound, .leastNonzeroMagnitude)
        let step = area.width / CGFloat(max(values.count, Self.shortestSpan) - 1)
        let points = values.enumerated().map { index, value in
            let fraction = min(max((value - range.lowerBound) / span, 0), 1)
            return CGPoint(
                x: area.maxX - CGFloat(values.count - 1 - index) * step, y: area.maxY - area.height * fraction
            )
        }
        var path = Path()
        path.move(to: points[0])
        let slopes = zip(points, points.dropFirst()).map { $1.y - $0.y }
        let tangents = points.indices.map { index in
            guard index > 0, index < slopes.count, slopes[index - 1] * slopes[index] > 0 else { return CGFloat.zero }
            return 2 * slopes[index - 1] * slopes[index] / (slopes[index - 1] + slopes[index])
        }
        for index in slopes.indices {
            let (start, end) = (points[index], points[index + 1])
            path.addCurve(
                to: end,
                control1: CGPoint(x: start.x + step / 3, y: start.y + tangents[index] / 3),
                control2: CGPoint(x: end.x - step / 3, y: end.y - tangents[index + 1] / 3)
            )
        }
        if closes {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: points[0].x, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}
