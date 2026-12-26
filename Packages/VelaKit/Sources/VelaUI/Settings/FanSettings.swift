import SwiftUI
import VelaCore

private let sliderWidth: CGFloat = 300

struct FanSettings: View {
    @Bindable var settings: SettingsStore
    let store: SystemStore
    let control: FanControl

    @Environment(\.appearsActive) private var appearsActive
    @State private var confirmsRemoval = false

    private var policy: FanPolicy { settings.settings.fanPolicy }

    var body: some View {
        Form {
            if control.helper != .ready { helperSection }
            Section {
                Picker("Fan control", selection: $settings.settings.fanPolicy.mode) {
                    ForEach(FanMode.allCases, id: \.self) { Text($0.title) }
                }
                switch control.helper == .ready ? policy.mode : .automatic {
                case .automatic: EmptyView()
                case .fixed:
                    SettingsRow("Speed") {
                        FanSpeedSlider(level: $settings.settings.fanPolicy.fixedLevel).frame(width: sliderWidth)
                    }
                case .temperature: temperatureOptions
                }
                SettingsRow(
                    "Full Blast", description: "Runs the fans at full speed until you turn it off or quit Vela."
                ) {
                    Button(control.isFullBlast ? "Stop" : "Start") { control.isFullBlast.toggle() }
                }
                FanStatusNote(control: control)
            } footer: {
                Text(explanation)
            }
            .disabled(control.helper != .ready)
            Section("Now") {
                LabeledContent("CPU", value: temperature(store.sensors?.cpuTemperature))
                LabeledContent("GPU", value: temperature(store.sensors?.gpuTemperature))
                ForEach(Array((store.sensors?.fans ?? []).enumerated()), id: \.element.id) { index, fan in
                    LabeledContent("Fan \(index + 1)", value: Format.rpm(fan.speed))
                }
            }
            .monospacedDigit()
            if control.helper == .ready { helperSection }
        }
        .formStyle(.grouped)
        .onChange(of: appearsActive, initial: true) {
            if appearsActive { control.refresh() }
        }
    }

    private var helperSection: some View {
        Section {
            helperRow
            if let message = control.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
            }
        } footer: {
            Text("Only an administrator can change fan speeds, so Vela installs a small helper for it. It runs while Vela controls the fans, and for a moment when your Mac starts.")
        }
    }

    @ViewBuilder
    private var temperatureOptions: some View {
        Picker("Sensor", selection: $settings.settings.fanPolicy.sensor) {
            ForEach(FanSensor.allCases, id: \.self) { Text($0.title) }
        }
        TemperatureSlider("Speed up above", celsius: low, range: FanPolicy.lowTemperatures, unit: unit)
        TemperatureSlider("Full speed at", celsius: high, range: FanPolicy.highTemperatures, unit: unit)
    }

    private var helperRow: some View {
        SettingsRow("Fan helper", description: helperDescription) {
            HStack {
                switch control.helper {
                case .missing: Button("Install…") { control.install() }.disabled(!isOffered)
                case .outdated: Button("Update…") { control.install() }.disabled(!isOffered)
                case .ready: EmptyView()
                }
                if control.helper != .missing {
                    Button("Remove…") { confirmsRemoval = true }
                }
            }
        }
        .confirmationDialog("Remove the fan helper?", isPresented: $confirmsRemoval) {
            Button("Remove", role: .destructive) {
                settings.settings.fanPolicy.mode = .automatic
                control.uninstall()
            }
        } message: {
            Text("macOS will control the fans again.")
        }
    }

    private var isOffered: Bool { control.isOffered(for: store.sensors) }

    private var helperDescription: LocalizedStringKey {
        if store.sensors != nil, !isOffered { return FanControlFailure.temperatureUnavailable.explanation }
        return switch control.helper {
        case .missing: "Not installed"
        case .outdated: "Needs an update to work with this version of Vela"
        case .ready: "Installed"
        }
    }

    private var explanation: LocalizedStringKey {
        switch control.helper != .ready ? .automatic : control.isFullBlast ? .fixed : policy.mode {
        case .automatic:
            "macOS controls the fans, and can stop them when your Mac is cool."
        case .fixed, .temperature:
            "The fans never stop in this mode. If your Mac reaches \(temperature(FanPolicy.overheatingTemperature)), they run at full speed. macOS takes over again when you quit Vela."
        }
    }

    private var unit: TemperatureUnit { settings.settings.temperatureUnit }

    private func temperature(_ celsius: Double?) -> String {
        Format.temperature(celsius, unit: unit)
    }

    /// Moving one end pushes the other, so the range never becomes too narrow.
    private var low: Binding<Double> {
        Binding { policy.lowTemperature } set: { value in
            replaceRange(low: value, high: max(policy.highTemperature, value + FanPolicy.smallestTemperatureGap))
        }
    }

    private var high: Binding<Double> {
        Binding { policy.highTemperature } set: { value in
            replaceRange(low: min(policy.lowTemperature, value - FanPolicy.smallestTemperatureGap), high: value)
        }
    }

    private func replaceRange(low: Double, high: Double) {
        settings.settings.fanPolicy = FanPolicy(
            mode: policy.mode, fixedLevel: policy.fixedLevel, sensor: policy.sensor,
            lowTemperature: low, highTemperature: high
        )
    }
}

private struct TemperatureSlider: View {
    private let title: LocalizedStringKey
    @Binding private var celsius: Double
    private let range: ClosedRange<Double>
    private let unit: TemperatureUnit

    init(_ title: LocalizedStringKey, celsius: Binding<Double>, range: ClosedRange<Double>, unit: TemperatureUnit) {
        self.title = title
        _celsius = celsius
        self.range = range
        self.unit = unit
    }

    var body: some View {
        SettingsRow(title) {
            HStack {
                Slider(value: $celsius.rounded(to: 1), in: range) { Text(title) }
                    .labelsHidden()
                    .accessibilityValue(Format.temperature(celsius, unit: unit))
                Text(Format.temperature(celsius, unit: unit))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 48, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            .frame(width: sliderWidth)
        }
    }
}

#Preview("Fans") {
    let settings = SettingsStore.preview
    settings.settings.fanPolicy.mode = .temperature
    return FanSettings(settings: settings, store: .preview, control: FanControl(service: .fixed(.ready)))
        .frame(width: SettingsLayout.width)
}

#Preview("Fans, no helper") {
    FanSettings(settings: .preview, store: .preview, control: FanControl(service: .fixed(.missing)))
        .frame(width: SettingsLayout.width)
}
