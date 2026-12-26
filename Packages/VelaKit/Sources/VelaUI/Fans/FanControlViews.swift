import SwiftUI
import VelaCore

extension FanMode {
    var title: LocalizedStringResource {
        switch self {
        case .automatic: "Automatic"
        case .fixed: "Fixed speed"
        case .temperature: "By temperature"
        }
    }
}

extension FanSensor {
    var title: LocalizedStringResource {
        switch self {
        case .hottest: "Hottest of CPU and GPU"
        case .cpu: "CPU"
        case .gpu: "GPU"
        }
    }
}

/// The quick controls in the panel's fan card. The temperature range is set in Settings.
struct FanControlBar: View {
    @Binding var policy: FanPolicy
    @Bindable var control: FanControl
    let openSettings: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if control.helper == .ready {
                HStack {
                    Picker("Fan control", selection: $policy.mode) {
                        ForEach(FanMode.allCases, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    Spacer()
                    Toggle(isOn: $control.isFullBlast) {
                        Label("Full Blast", systemImage: control.isFullBlast ? "stop.fill" : "wind").labelStyle(.titleAndIcon)
                    }
                    .toggleStyle(.button)
                    .help("Runs the fans at full speed until you turn it off or quit Vela.")
                }
                .controlSize(.small)
                if policy.mode == .fixed, !control.isFullBlast {
                    FanSpeedSlider(level: $policy.fixedLevel)
                }
                FanStatusNote(control: control)
            } else {
                Button("Set Up Fan Control…", action: openSettings)
                    .controlSize(.small)
            }
        }
        .font(.subheadline)
        .onAppear { control.refresh() }
    }
}

struct FanSpeedSlider: View {
    @Binding var level: Double

    var body: some View {
        HStack {
            Slider(value: $level.rounded(to: 0.01), in: 0...1) {
                Text("Speed")
            } minimumValueLabel: {
                Image(systemName: "tortoise").foregroundStyle(Color.secondary).accessibilityHidden(true)
            } maximumValueLabel: {
                Image(systemName: "hare").foregroundStyle(Color.secondary).accessibilityHidden(true)
            }
            .labelsHidden()
            .accessibilityValue(Format.percent(level))
            Text(Format.percent(level))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 38, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }
}

extension Binding<Double> {
    /// Rounds what a slider writes. Its own `step` would draw a tick mark for every value.
    func rounded(to step: Double) -> Binding<Double> {
        Binding { wrappedValue } set: { wrappedValue = ($0 / step).rounded() * step }
    }
}

/// Says what the fans are doing when it differs from what the user chose.
struct FanStatusNote: View {
    let control: FanControl

    var body: some View {
        if control.isUnreachable {
            problem("Vela can't reach its fan helper.")
        } else {
            switch control.status {
            case .automatic, .active:
                if let app = control.conflictingApp, control.status == .active {
                    problem("\(app) is also open. Quit it, or the two will keep changing each other's speeds.")
                }
            case .starting:
                HStack {
                    ProgressView().controlSize(.small)
                    Text("Taking over the fans…").foregroundStyle(.secondary)
                }
            case .overheating:
                problem("Your Mac is very hot, so the fans run at full speed.")
            case .failed(let failure):
                VStack(alignment: .leading, spacing: 6) {
                    problem(failure.explanation)
                    Button("Try Again") { control.retry() }.controlSize(.small)
                }
            }
        }
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension FanControlFailure {
    var explanation: LocalizedStringKey {
        switch self {
        case .rejected: "macOS kept control of the fans."
        case .temperatureUnavailable: "Vela can't measure this Mac's CPU temperature exactly, so it leaves the fans to macOS."
        case .notReleased: "Vela couldn't give the fans back to macOS yet, and keeps trying. Restart your Mac if this stays."
        case .inUse: "Another user's copy of Vela controls the fans."
        }
    }
}
