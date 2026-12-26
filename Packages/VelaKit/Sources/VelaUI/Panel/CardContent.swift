import SwiftUI
import VelaCore

struct StatRow: View {
    let stat: Stat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let swatch = stat.swatch {
                RoundedRectangle(cornerRadius: 2)
                    .fill(.tint.opacity(swatch))
                    .frame(width: 8, height: 8)
            }
            Text(stat.title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if let level = stat.level {
                CapacityBar(fraction: level)
                    .frame(width: Design.statBarWidth)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 2 }
            }
            Text(stat.value)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(minWidth: stat.level == nil ? nil : 34, alignment: .trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

/// A horizontal bar that fills from the leading edge.
struct CapacityBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                if fraction > 0 {
                    Capsule()
                        .fill(.tint)
                        .frame(width: max(proxy.size.width * min(fraction, 1), proxy.size.height))
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

/// The parts of used memory, told apart by strength of one tint and by order.
enum MemorySegment: CaseIterable {
    case app, wired, compressed

    var opacity: Double {
        switch self {
        case .app: 1
        case .wired: 0.65
        case .compressed: 0.35
        }
    }

    func bytes(in memory: MemoryReading) -> UInt64 {
        switch self {
        case .app: memory.app
        case .wired: memory.wired
        case .compressed: memory.compressed
        }
    }
}

struct MemoryBar: View {
    let memory: MemoryReading?

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 1.5) {
                ForEach(MemorySegment.allCases, id: \.self) { segment in
                    Rectangle()
                        .fill(.tint.opacity(segment.opacity))
                        .frame(width: proxy.size.width * fraction(of: segment))
                }
                Rectangle().fill(.quaternary)
            }
        }
        .frame(height: 6)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }

    private func fraction(of segment: MemorySegment) -> Double {
        guard let memory, memory.total > 0 else { return 0 }
        let share = Double(segment.bytes(in: memory)) / Double(memory.total)
        return min(share, 1) * 0.98
    }
}

struct CoreBars: View {
    let cores: [Double]
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(cores.enumerated()), id: \.offset) { _, usage in
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(contrast == .increased ? AnyShapeStyle(.primary.opacity(0.08)) : AnyShapeStyle(.quaternary))
                            .strokeBorder(.primary.opacity(contrast == .increased ? 0.6 : 0))
                        RoundedRectangle(cornerRadius: 2)
                            .fill(.tint)
                            .frame(height: proxy.size.height * min(max(usage, 0.04), 1))
                    }
                }
            }
        }
        .frame(height: 28)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Usage per core")
        .accessibilityValue(cores.map { Format.percent($0) }.joined(separator: ", "))
    }
}
