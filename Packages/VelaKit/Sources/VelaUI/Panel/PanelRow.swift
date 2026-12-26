import SwiftUI
import VelaCore

/// One line of the list. Every row shares the same columns: symbol, text, level and value.
/// The accessory follows the title, so all values end on the same edge.
struct PanelRow<Accessory: View>: View {
    let symbolName: String
    let title: Text
    var caption: String?
    var value: String?
    var level: Double?
    var levelTint = Color.primary.opacity(0.55)
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: Design.rowSymbolWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    title
                    accessory
                }
                if let caption {
                    Text(caption).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let level {
                CapacityBar(fraction: level).tint(levelTint).frame(width: 48)
            }
            if let value {
                Text(value)
                    .fontWeight(.medium)
                    .monospacedDigit()
                    .fixedSize()
                    .frame(minWidth: 38, alignment: .trailing)
            }
        }
        .frame(minHeight: Design.rowHeight)
        .contentShape(.rect)
    }
}

/// The rows of one component, plus its controls and details.
struct ComponentRows: View {
    let summary: CardSummary
    let store: SystemStore
    let actions: PanelActions
    let fanControl: FanControl?
    @Binding var fanPolicy: FanPolicy
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch summary.component {
            case .disk where summary.hasData:
                ForEach(store.volumes) { volume in
                    if volume.id != store.volumes.first?.id { divider }
                    VolumeRow(volume: volume, eject: actions.eject)
                }
            case .bluetooth where !store.bluetoothDevices.isEmpty:
                ForEach(store.bluetoothDevices) { device in
                    if device.id != store.bluetoothDevices.first?.id { divider }
                    DeviceRow(device: device)
                }
            case .battery:
                componentRow(level: store.battery?.charge, tint: store.battery?.levelTint)
            default:
                componentRow()
            }
            if summary.component == .fan, let fanControl, fanControl.isOffered(for: store.sensors) {
                FanControlBar(policy: $fanPolicy, control: fanControl, openSettings: actions.openSettings)
                    .padding(.leading, Design.rowTextInset - Design.cardPadding)
                    .padding(.top, summary.caption == nil ? -4 : 2)
                    .padding(.bottom, 10)
            }
            if isExpanded, summary.canExpand {
                VStack(spacing: 4) {
                    ForEach(summary.details) { StatRow(stat: $0) }
                }
                .padding(.leading, Design.rowTextInset - Design.cardPadding)
                .padding(.bottom, 10)
            }
        }
        .padding(.horizontal, Design.cardPadding)
        .accessibilityElement(children: .contain)
    }

    private var divider: some View {
        Divider()
            .padding(.leading, Design.rowTextInset - Design.cardPadding)
            .padding(.trailing, -Design.cardPadding)
    }

    @ViewBuilder
    private func componentRow(level: Double? = nil, tint: Color? = nil) -> some View {
        let row = PanelRow(
            symbolName: summary.symbolName, title: Text(summary.component.title), caption: summary.caption,
            value: summary.hasHeadline ? summary.headline : nil, level: level,
            levelTint: tint ?? .primary.opacity(0.55)
        ) {
            if summary.canExpand { DisclosureChevron(isExpanded: isExpanded) }
        }
        if summary.canExpand {
            Button(action: toggle) { row }
                .buttonStyle(.plain)
                .contentShape(.focusEffect, .rect(cornerRadius: 6))
                .accessibilityLabel(Text(summary.component.title))
                .accessibilityValue(summary.accessibilityValue)
                .accessibilityHint(isExpanded ? Text("Hides details") : Text("Shows details"))
        } else {
            row
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(summary.component.title))
                .accessibilityValue(summary.accessibilityValue)
        }
    }
}

/// Points down while the details show.
struct DisclosureChevron: View {
    let isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(.secondary)
            .rotationEffect(.degrees(isExpanded ? 90 : 0))
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isExpanded)
    }
}

private struct DeviceRow: View {
    let device: BluetoothDevice

    var body: some View {
        PanelRow(
            symbolName: Component.bluetooth.symbolName, title: Text(device.name), caption: device.partsText,
            value: device.lowestCharge.map { Format.percent($0) }, level: device.lowestCharge,
            levelTint: device.lowestCharge.map { $0 <= 0.2 ? .red : .primary.opacity(0.55) } ?? .primary
        ) { EmptyView() }
            .accessibilityElement(children: .combine)
    }
}

extension BluetoothDevice {
    /// The part that runs out first. The case only counts when nothing else reports.
    var lowestCharge: Double? {
        batteries.filter { $0.key != .chargingCase }.values.min() ?? batteries[.chargingCase]
    }

    /// Names each part when there are several, such as both earbuds.
    var partsText: String? {
        guard batteries.count > 1 else { return nil }
        return BatteryPart.allCases.compactMap { part in
            guard let charge = batteries[part], let letter = part.shortTitle else { return nil }
            return String(localized: letter) + " " + Format.percent(charge)
        }.joined(separator: " ")
    }
}

extension BluetoothDevice.BatteryPart {
    var shortTitle: LocalizedStringResource? {
        switch self {
        case .main: nil
        case .left: "L"
        case .right: "R"
        case .chargingCase: "Case"
        }
    }
}

extension BatteryReading {
    /// Colour only when it says something: charging, or running low.
    var levelTint: Color {
        if isCharging { return .green }
        return charge <= 0.2 && !isPluggedIn ? .red : .primary.opacity(0.55)
    }
}
