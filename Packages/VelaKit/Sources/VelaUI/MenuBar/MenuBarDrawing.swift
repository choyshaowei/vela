import AppKit
import VelaCore

/// Positions every part of the menu bar image from the leading edge, then draws it.
@MainActor
struct MenuBarDrawing {
    enum Part {
        case symbol(NSImage)
        case graph([Double], ClosedRange<Double>)
        case text(MenuBarLine)
    }

    struct Placement {
        var component: Component
        var part: Part
        var frame: CGRect
    }

    private(set) var placements: [Placement] = []
    private(set) var size: CGSize = .zero
    private let isRightToLeft: Bool

    init(content: MenuBarContent, style: MenuBarStyle) {
        isRightToLeft = style.isRightToLeft
        var x: CGFloat = 0
        for (index, segment) in content.segments.enumerated() {
            if index > 0 { x += MenuBarStyle.segmentSpacing }
            x = place(segment, at: x, style: style)
        }
        size = CGSize(width: x.rounded(.up), height: MenuBarStyle.height)
    }

    private mutating func place(_ segment: MenuBarSegment, at start: CGFloat, style: MenuBarStyle) -> CGFloat {
        var x = start
        if let name = segment.symbolName, let symbol = MenuBarCache.symbol(name, size: 13, weight: .regular) {
            add(.symbol(symbol), segment, at: x, centerY: MenuBarStyle.height / 2, size: symbol.size)
            x += symbol.size.width
        }
        if let graph = segment.graph {
            if x > start { x += MenuBarStyle.partSpacing }
            let range = segment.component.graphRange(for: graph)
            add(.graph(graph, range), segment, at: x, centerY: MenuBarStyle.height / 2, size: MenuBarStyle.graphSize)
            x += MenuBarStyle.graphSize.width
        }
        guard !segment.values.isEmpty else { return x }
        if x > start { x += MenuBarStyle.partSpacing }
        for (index, column) in columns(of: segment.values, layout: style.layout).enumerated() {
            if index > 0 { x += MenuBarStyle.fieldSpacing }
            let isStacked = style.layout == .compact && segment.values.count > 1
            x += place(column, segment, at: x, isStacked: isStacked, style: style)
        }
        return x
    }

    /// Compact layout stacks values in pairs; a single line gives each value its own column.
    private func columns(of values: [MenuBarValue], layout: MenuBarLayout) -> [[MenuBarValue]] {
        let height = layout == .compact ? 2 : 1
        return stride(from: 0, to: values.count, by: height).map {
            Array(values[$0..<min($0 + height, values.count)])
        }
    }

    private mutating func place(
        _ column: [MenuBarValue], _ segment: MenuBarSegment, at x: CGFloat, isStacked: Bool, style: MenuBarStyle
    ) -> CGFloat {
        let size: MenuBarStyle.TextSize = isStacked ? .small : .regular
        let font = style.font(size)
        let lines = column.map { MenuBarLine($0.text, font: font) }
        let arrowWidth = column.contains { $0.arrowSymbolName != nil } ? size.rawValue * 1.15 : 0
        let textWidth = zip(column, lines).map { value, line in
            max(MenuBarCache.reservedWidth(of: value, style: style, size: size), line.width)
        }.max() ?? 0

        for (row, (value, line)) in zip(column, lines).enumerated() {
            let offset = isStacked ? MenuBarStyle.lineHeight * (0.5 - CGFloat(row)) : 0
            let centerY = MenuBarStyle.height / 2 + offset
            if let name = value.arrowSymbolName,
               let arrow = MenuBarCache.symbol(name, size: size.rawValue * 0.75, weight: .bold) {
                add(.symbol(arrow), segment, at: x, centerY: centerY, size: arrow.size)
            }
            let lineSize = CGSize(width: line.width, height: line.capHeight)
            add(.text(line), segment, at: x + arrowWidth, centerY: centerY, size: lineSize)
        }
        return arrowWidth + textWidth
    }

    private mutating func add(_ part: Part, _ segment: MenuBarSegment, at x: CGFloat, centerY: CGFloat, size: CGSize) {
        let origin = CGPoint(x: x, y: centerY - size.height / 2)
        placements.append(Placement(component: segment.component, part: part, frame: CGRect(origin: origin, size: size)))
    }

    /// Mirrors a frame for right-to-left languages, where the first item sits on the right.
    func resolvedFrame(of placement: Placement) -> CGRect {
        guard isRightToLeft else { return placement.frame }
        return placement.frame.offsetBy(dx: size.width - placement.frame.minX - placement.frame.maxX, dy: 0)
    }

    func draw(in context: CGContext) {
        for placement in placements {
            let frame = resolvedFrame(of: placement)
            switch placement.part {
            case .symbol(let image):
                image.draw(in: frame)
            case .text(let line):
                context.textPosition = frame.origin
                CTLineDraw(line.line, context)
            case .graph(let values, let range):
                drawGraph(values, range: range, in: frame, context: context)
            }
        }
    }

    /// Anchors the newest value to the right edge, so a short history grows instead of stretching.
    private func drawGraph(_ values: [Double], range: ClosedRange<Double>, in frame: CGRect, context: CGContext) {
        context.setFillColor(NSColor.black.withAlphaComponent(0.15).cgColor)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 3, cornerHeight: 3, transform: nil))
        context.fillPath()

        let area = frame.insetBy(dx: 1, dy: 1.5)
        let step = area.width / CGFloat(SystemStore.historyLimit - 1)
        let points = values.suffix(SystemStore.historyLimit).reversed().enumerated().map { index, value in
            let fraction = min(max((value - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
            return CGPoint(x: area.maxX - CGFloat(index) * step, y: area.minY + area.height * fraction)
        }
        guard let newest = points.first, let oldest = points.last, points.count > 1 else { return }

        context.saveGState()
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 3, cornerHeight: 3, transform: nil))
        context.clip()
        context.addLines(between: points + [CGPoint(x: oldest.x, y: frame.minY), CGPoint(x: newest.x, y: frame.minY)])
        context.setFillColor(NSColor.black.withAlphaComponent(0.3).cgColor)
        context.fillPath()
        context.addLines(between: points)
        context.setStrokeColor(NSColor.black.cgColor)
        context.setLineWidth(1)
        context.setLineJoin(.round)
        context.strokePath()
        context.restoreGState()
    }
}
