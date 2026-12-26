import SwiftUI
import VelaCore

/// The busiest processes, at a fixed height while rows come and go or a confirmation shows.
/// Closing the panel drops the confirmation, so an old question never greets the next visit.
struct TopProcessList: View {
    struct Confirmation: Equatable {
        var process: ProcessReading
        var force: Bool
    }

    /// Nil until the first list arrives. An empty list means nothing is active.
    let processes: [ProcessReading]?
    let rowCount: Int
    let actions: PanelActions
    @State var confirmation: Confirmation?
    @State private var failure: String?
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        ZStack {
            rows
                .opacity(isCovered ? 0 : 1)
                .accessibilityHidden(isCovered)
                .disabled(isCovered)
            if let confirmation {
                ConfirmationView(confirmation: confirmation, cancel: cancel, confirm: confirm)
            } else if let failure {
                FailureView(message: failure) { self.failure = nil }
            } else if listed.isEmpty {
                (processes == nil ? Text("Loading…") : Text("No activity")).foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
        .onChange(of: appearsActive) { _, isActive in
            if !isActive {
                cancel()
                failure = nil
            }
        }
    }

    private var isCovered: Bool { confirmation != nil || failure != nil }
    private var listed: [ProcessReading] { processes ?? [] }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(listed.prefix(rowCount)) { process in
                ProcessRow(process: process, reveal: { actions.revealProcess(process) }) { force in
                    confirmation = Confirmation(process: process, force: force)
                }
            }
            ForEach(0..<max(rowCount - listed.count, 0), id: \.self) { _ in
                Color.clear.frame(height: ProcessRow.height)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Top processes")
    }

    private func cancel() {
        confirmation = nil
    }

    private func confirm() {
        guard let confirmation else { return }
        self.confirmation = nil
        do {
            try actions.terminateProcess(confirmation.process, confirmation.force)
        } catch {
            failure = error.localizedDescription
            AccessibilityNotification.Announcement(error.localizedDescription).post()
        }
    }
}

private struct ProcessRow: View {
    static let height: CGFloat = 24

    let process: ProcessReading
    let reveal: () -> Void
    let requestTermination: (_ force: Bool) -> Void
    @State private var isHovered = false
    @FocusState private var isMenuFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            icon
                .frame(width: Design.rowSymbolWidth)
                .accessibilityHidden(true)
            Text(process.name).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 8)
            Menu { menuItems } label: { Image(systemName: "ellipsis") }
                .menuStyle(.button)
                .buttonStyle(QuietButtonStyle())
                .menuIndicator(.hidden)
                .foregroundStyle(.secondary)
                .fixedSize()
                .focused($isMenuFocused)
                .opacity(isHovered || isMenuFocused ? 1 : 0)
                .accessibilityHidden(true)
            Text(process.usage.text).monospacedDigit().foregroundStyle(.secondary)
        }
        .frame(height: Self.height)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .contextMenu { menuItems }
        .accessibilityElement(children: .combine)
        .accessibilityActions { menuItems }
    }

    @ViewBuilder
    private var icon: some View {
        if let image = ProcessIcon.image(for: process.path) {
            Image(nsImage: image).resizable().frame(width: 16, height: 16)
        } else {
            Image(systemName: "gearshape.fill").foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        Button("Reveal in Finder", systemImage: "folder", action: reveal)
            .disabled(process.path == nil)
        Divider()
        Button("Quit", systemImage: "xmark.circle") { requestTermination(false) }
        Button("Force Quit", systemImage: "xmark.octagon", role: .destructive) { requestTermination(true) }
    }
}

/// Replaces the rows instead of using an alert, because an alert would close the panel.
private struct ConfirmationView: View {
    let confirmation: TopProcessList.Confirmation
    let cancel: () -> Void
    let confirm: () -> Void
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 2) {
                title.fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                if confirmation.force {
                    Text("Unsaved changes will be lost.").foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityFocused($isFocused)
            HStack(spacing: 8) {
                Button("Cancel", role: .cancel, action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button(role: .destructive, action: confirm) {
                    confirmation.force ? Text("Force Quit") : Text("Quit")
                }
            }
            .controlSize(.small)
        }
        .onAppear { isFocused = true }
    }

    private var title: Text {
        confirmation.force ? Text("Force quit \(confirmation.process.name)?") : Text("Quit \(confirmation.process.name)?")
    }
}

private struct FailureView: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
                .multilineTextAlignment(.center)
            Button("OK", action: dismiss)
                .keyboardShortcut(.defaultAction)
                .controlSize(.small)
        }
    }
}

extension ProcessReading.Usage {
    var text: String {
        switch self {
        case .cpu(let fraction): Format.percent(fraction)
        case .memory(let bytes): Format.memory(bytes)
        case .network(let upload, let download): Format.rate(upload + download)
        }
    }
}

#Preview("Confirmation") {
    let process = ProcessReading(pid: 501, name: "Xcode", usage: .cpu(0.84))
    TopProcessList(
        processes: [process], rowCount: 3, actions: .preview, confirmation: .init(process: process, force: true)
    )
    .padding()
    .frame(width: Design.panelWidth)
}
