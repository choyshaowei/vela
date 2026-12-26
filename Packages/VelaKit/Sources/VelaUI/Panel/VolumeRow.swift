import SwiftUI
import VelaCore

struct VolumeRow: View {
    enum EjectState: Equatable {
        case idle, ejecting
        case failed(String)
    }

    let volume: Volume
    let eject: @MainActor (Volume) async throws -> Void
    @State var ejectState = EjectState.idle

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelRow(
                symbolName: volume.isEjectable ? "externaldrive" : "internaldrive",
                title: Text(volume.name), caption: String(localized: "\(Format.storage(volume.free)) free"),
                value: Format.percent(volume.usage), level: volume.usage,
                levelTint: volume.usage >= 0.9 ? .orange : .primary.opacity(0.55)
            ) {
                if volume.isEjectable { ejectButton }
            }
            .help("\(Format.storage(volume.used)) of \(Format.storage(volume.total)) used")
            .accessibilityElement(children: volume.isEjectable ? .contain : .combine)
            if case .failed(let message) = ejectState {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, Design.rowTextInset - Design.cardPadding)
                    .padding(.bottom, 8)
            }
        }
    }

    private var ejectButton: some View {
        Button(action: startEjecting) {
            ZStack {
                Image(systemName: "eject.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .opacity(ejectState == .ejecting ? 0 : 1)
                if ejectState == .ejecting {
                    ProgressView().controlSize(.mini)
                }
            }
        }
        .buttonStyle(QuietButtonStyle())
        .padding(.vertical, -5)
        .padding(.leading, -5)
        .disabled(ejectState == .ejecting)
        .help("Eject \(volume.name)")
        .accessibilityLabel("Eject \(volume.name)")
        .accessibilityValue(ejectState == .ejecting ? Text("Ejecting") : Text(verbatim: ""))
    }

    private func startEjecting() {
        ejectState = .ejecting
        Task {
            do {
                try await eject(volume)
                ejectState = .idle
            } catch {
                ejectState = .failed(error.localizedDescription)
                AccessibilityNotification.Announcement(error.localizedDescription).post()
            }
        }
    }
}

/// A borderless button that shows a soft highlight on hover, like the rows in system menus.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        QuietButtonBody(configuration: configuration)
    }

    private struct QuietButtonBody: View {
        let configuration: Configuration
        @State private var isHovered = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .padding(.horizontal, 6)
                .frame(minWidth: 24, minHeight: 24)
                .background(.primary.opacity(highlight), in: .rect(cornerRadius: 6, style: .continuous))
                .contentShape(.rect)
                .contentShape(.focusEffect, .rect(cornerRadius: 6))
                .onHover { isHovered = $0 }
        }

        private var highlight: Double {
            guard isEnabled else { return 0 }
            return configuration.isPressed ? 0.16 : isHovered ? 0.08 : 0
        }
    }
}

#Preview("Eject states") {
    let volume = Volume(
        url: URL(filePath: "/Volumes/Backup"), name: "Backup", total: 2_000_000_000_000, free: 1_200_000_000_000,
        isEjectable: true
    )
    VStack(spacing: 12) {
        VolumeRow(volume: volume, eject: { _ in })
        VolumeRow(volume: volume, eject: { _ in }, ejectState: .ejecting)
        VolumeRow(volume: volume, eject: { _ in }, ejectState: .failed("Backup is in use by another app."))
    }
    .padding()
    .frame(width: Design.panelWidth)
}
