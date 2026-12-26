import SwiftUI
import VelaCore

/// Which readings this Mac can't give, or gives only as an estimate. Empty until the first readings arrive.
struct Compatibility: Equatable {
    var estimated: [String] = []
    var unavailable: [String] = []

    @MainActor
    init(store: SystemStore) {
        let missing: [(Component, Bool)] = [
            (.cpu, store.cpu == nil), (.gpu, store.gpu == nil), (.memory, store.memory == nil),
            (.neuralEngine, store.neuralEngine?.activityText == nil),
        ]
        unavailable = missing.filter { store.checked.contains($0.0) && $0.1 }.map { String(localized: $0.0.title) }

        guard store.checked.contains(.fan) else { return }
        let temperatures: [(Component, Double?, String)] = [
            (.cpu, store.sensors?.cpuTemperature, String(localized: "CPU temperature")),
            (.gpu, store.sensors?.gpuTemperature, String(localized: "GPU temperature")),
        ]
        for (component, value, name) in temperatures {
            if value == nil { unavailable.append(name) }
            if store.sensors?.estimatedTemperatures.contains(component) == true { estimated.append(name) }
        }
        if store.sensors?.systemPower == nil { unavailable.append(String(localized: "system power")) }
    }

    var lines: [String] {
        [
            unavailable.isEmpty ? nil : String(localized: "Not available on this Mac: \(unavailable.formatted())"),
            estimated.isEmpty ? nil : String(localized: "Estimated on this Mac: \(estimated.formatted())"),
        ].compactMap(\.self)
    }

    var notice: String? { lines.isEmpty ? nil : lines.joined(separator: "\n") }
}

/// Tells people once, in the panel, what to expect on a Mac that Vela can't fully read.
struct CompatibilityNotice: View {
    let text: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "info.circle").foregroundStyle(.secondary).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Dismiss", systemImage: "xmark", action: dismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .padding(.horizontal, Design.cardPadding)
        .padding(.vertical, 10)
        .cardBackground()
        .accessibilityElement(children: .contain)
    }
}

struct CompatibilityRow: View {
    let compatibility: Compatibility

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                if let notice = compatibility.notice {
                    Text("Some readings are limited on this Mac.")
                    Text(notice).font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text("Vela can read everything it needs on this Mac.")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: compatibility.notice == nil ? "checkmark.circle.fill" : "info.circle")
                .symbolRenderingMode(.multicolor)
        }
        .accessibilityElement(children: .combine)
    }
}
