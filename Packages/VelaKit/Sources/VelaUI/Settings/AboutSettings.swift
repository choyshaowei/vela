import SwiftUI
import VelaCore

struct AboutSettings: View {
    let updates: UpdateChecker
    let store: SystemStore

    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                VStack(spacing: 6) {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable()
                        .frame(width: 96, height: 96)
                        .accessibilityHidden(true)
                    Text(verbatim: "Vela").font(.title.weight(.semibold))
                    Text("Version \(updates.currentVersion)")
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Text("See how your Mac is doing, right from the menu bar.")
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            Section {
                updateRow
            } footer: {
                Text("Vela contacts GitHub only when you check for updates.")
            }
            Section {
                CompatibilityRow(compatibility: Compatibility(store: store))
                LinkRow("Report a missing or wrong reading", url: ProjectLink.issues)
            }
            Section {
                LinkRow("Source code", url: ProjectLink.source)
                LinkRow("License", url: ProjectLink.license)
                LinkRow("Third-party notices", url: ProjectLink.notices)
            }
        }
        .formStyle(.grouped)
        .onChange(of: updates.state) { announceResult() }
    }

    /// VoiceOver doesn't notice the row changing by itself.
    private func announceResult() {
        let message: String? = switch updates.state {
        case .idle, .checking: nil
        case .upToDate: String(localized: "Vela is up to date.")
        case let .available(version, _): String(localized: "Vela \(version) is available.")
        case .noReleases: String(localized: "Vela has no public releases yet.")
        case .failed: String(localized: "Could not check for updates. Try again later.")
        }
        if let message {
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private var updateRow: some View {
        SettingsRow {
            if case let .available(_, url) = updates.state {
                Button("View Release") { openURL(url) }
                    .buttonStyle(.borderedProminent)
            } else {
                Button("Check for Updates") {
                    Task { await updates.check() }
                }
                .disabled(updates.state == .checking)
            }
        } title: {
            updateStatus
        }
    }

    @ViewBuilder
    private var updateStatus: some View {
        switch updates.state {
        case .idle:
            Text("Updates")
        case .checking:
            HStack {
                ProgressView().controlSize(.small)
                Text("Checking for updates…")
            }
        case .upToDate:
            Label("Vela is up to date.", systemImage: "checkmark.circle.fill")
                .symbolRenderingMode(.multicolor)
        case let .available(version, _):
            Label("Vela \(version) is available.", systemImage: "arrow.down.circle.fill")
        case .noReleases:
            Label("Vela has no public releases yet.", systemImage: "info.circle")
        case .failed:
            Label("Could not check for updates. Try again later.", systemImage: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
        }
    }
}

private struct LinkRow: View {
    private let title: LocalizedStringKey
    private let url: URL?

    init(_ title: LocalizedStringKey, url: URL?) {
        self.title = title
        self.url = url
    }

    var body: some View {
        if let url {
            Link(destination: url) {
                HStack {
                    Text(title).foregroundStyle(Color.primary)
                    Spacer()
                    Image(systemName: "arrow.up.forward").foregroundStyle(Color.secondary).accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .help(url.absoluteString)
        }
    }
}

#Preview("About") {
    AboutSettings(updates: UpdateChecker(currentVersion: "1.0.0"), store: .preview)
        .frame(width: SettingsLayout.width)
}
