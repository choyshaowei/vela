import SwiftUI
import Testing
import VelaCore
@testable import VelaUI

@MainActor
struct PanelTests {
    private func height(of view: some View) -> CGFloat {
        NSHostingView(rootView: view.frame(width: Design.panelWidth)).fittingSize.height
    }

    @Test(arguments: Component.allCases)
    func everyComponentRendersWithAndWithoutData(component: Component) {
        let item = PanelItem(component: component, showsTopProcesses: true)
        for store in [SystemStore(), .preview] {
            let panel = PanelView(settings: VelaSettings(panelItems: [item]), store: store, actions: .preview)
            #expect(height(of: panel) > 60)
        }
    }

    @Test func itemsFollowSettingsAndSkipMissingHardware() {
        let settings = VelaSettings(panelItems: [
            PanelItem(component: .fan), PanelItem(component: .memory), PanelItem(component: .gpu, isVisible: false),
            PanelItem(component: .battery), PanelItem(component: .cpu),
        ])
        let all = PanelView.visibleItems(settings: settings, store: .preview).map(\.component)
        let available = PanelView.visibleItems(settings: settings, store: SystemStore()).map(\.component)
        #expect(all == [.fan, .memory, .battery, .cpu])
        #expect(available == [.memory, .cpu])
    }

    @Test func neighboursShareASectionInTheOrderTheUserChose() {
        let items = [Component.cpu, .gpu, .disk, .battery, .memory].map { PanelItem(component: $0) }
        let sections = PanelSection.sections(for: items)
        #expect(sections == [.tiles(Array(items[0...1])), .list(Array(items[2...3])), .tiles([items[4]])])
        #expect(PanelSection.pairs(Array(items[0...2])).map(\.count) == [2, 1])
    }

    @Test func graphsStayInsideTheirFrame() {
        let rect = CGRect(x: 0, y: 0, width: 150, height: 40)
        for values in [[0, 1, 0, 1, 0.5], [0, 0, 1], Array(repeating: 1.0, count: 60)] {
            let bounds = SparklineShape(values: values, range: 0...1, closes: false).path(in: rect).boundingRect
            #expect(rect.contains(bounds) && abs(bounds.maxX - rect.maxX) < 0.01)
        }
    }

    @Test func processListKeepsItsHeight() {
        let processes = SystemStore.preview.topProcesses[.cpu] ?? []
        let heights = (0...processes.count).map { count in
            height(of: TopProcessList(processes: Array(processes.prefix(count)), rowCount: 3, actions: .preview))
        }
        let confirming = processes.first.map { process in
            height(of: TopProcessList(
                processes: processes, rowCount: 3, actions: .preview, confirmation: .init(process: process, force: true)
            ))
        }
        #expect(Set(heights).count == 1)
        #expect(confirming == heights.first)
    }

    @Test func helperProcessesUseTheOutermostApp() {
        let helper = "/Applications/Browser.app/Contents/Frameworks/Helper.app/Contents/MacOS/Helper"
        #expect(ProcessIcon.applicationPath(containing: helper) == "/Applications/Browser.app")
        #expect(ProcessIcon.applicationPath(containing: "/usr/sbin/daemon") == nil)
    }
}

@MainActor
struct CardSummaryTests {
    private func summary(_ component: Component, _ store: SystemStore = .preview) -> CardSummary {
        CardSummary(component: component, settings: VelaSettings(), store: store)
    }

    @Test func cardsSpeakWhatTheyShow() {
        #expect(summary(.cpu).accessibilityValue
            == "\(Format.percent(0.3)), \(Format.temperature(52, unit: .celsius))")
        #expect(summary(.network).accessibilityValue
            == "Upload \(Format.rate(84_000)), Download \(Format.rate(2_460_000)), Wi-Fi")
        #expect(summary(.bluetooth).accessibilityValue == "2 connected")
    }

    @Test func missingDataIsSaidOnce() {
        #expect(summary(.cpu, SystemStore()).accessibilityValue == "No data yet")
        #expect(summary(.bluetooth, SystemStore()).accessibilityValue == "No devices connected")
        #expect(!summary(.cpu, SystemStore()).canExpand)
    }

    @Test func missingSensorsHideTheirRows() {
        let store = SystemStore.preview
        store.sensors = nil
        #expect(summary(.cpu, store).details.map(\.title.key) == ["System", "User", "Load averages"])
        #expect(summary(.gpu, store).caption == nil)
        #expect(summary(.gpu, store).details.map(\.title.key) == ["Overall", "Rendering", "Geometry", "Chip", "Cores", "Power"])
    }

    @Test func missingValuesAreExplainedOnceChecked() {
        let store = SystemStore.preview
        store.sensors = nil
        store.gpu = nil
        store.markChecked(.fan)
        store.markChecked(.gpu)
        #expect(summary(.gpu, store).caption == "Not available on this Mac")
        #expect(summary(.cpu, store).details.first { $0.title.key == "Temperature" }?.value == "Not available")
        #expect(Compatibility(store: store).unavailable == ["GPU", "CPU temperature", "GPU temperature", "system power"])
    }

    @Test func estimatesAreLabelled() {
        let store = SystemStore.preview
        store.sensors?.estimatedTemperatures = [.cpu]
        #expect(Compatibility(store: store).notice == nil)
        store.markChecked(.fan)
        #expect(Compatibility(store: store).lines == ["Estimated on this Mac: CPU temperature"])
        #expect(summary(.cpu, store).details.contains { $0.title.key == "Temperature (estimated)" })
        #expect(!summary(.gpu, store).details.contains { $0.title.key == "Temperature (estimated)" })
    }

    @Test func neuralEngineShowsTheBestMeasureTheChipOffers() {
        let store = SystemStore.preview
        #expect(summary(.neuralEngine, store).headline == Format.percent(0.24))
        store.neuralEngine = NeuralEngineReading(coreCount: 16, isPowered: true, power: 1.5)
        #expect(summary(.neuralEngine, store).headline == Format.watts(1.5))
        store.neuralEngine = NeuralEngineReading(coreCount: 16, isPowered: false)
        #expect(summary(.neuralEngine, store).headline == "Off")
        #expect(summary(.neuralEngine, store).note?.contains("doesn't report") == true)
        store.neuralEngine = NeuralEngineReading(coreCount: 16)
        store.markChecked(.neuralEngine)
        #expect(summary(.neuralEngine, store).caption == "Not available on this Mac")
        #expect(Compatibility(store: store).unavailable == ["Neural Engine"])
    }

    @Test func stoppedFansReadAsOff() {
        let store = SystemStore.preview
        store.sensors?.fans = [FanReading(id: 0, speed: 0, minimum: 1_350, maximum: 5_349)]
        #expect(summary(.fan, store).headline == "Off")
        #expect(summary(.fan, store).caption == nil)
    }

    @Test func colourOnlyMarksWhatMatters() {
        let normal = Color.primary.opacity(0.55)
        #expect(BatteryReading(charge: 0.5, isCharging: false, isPluggedIn: false).levelTint == normal)
        #expect(BatteryReading(charge: 0.1, isCharging: false, isPluggedIn: true).levelTint == normal)
        #expect(BatteryReading(charge: 0.1, isCharging: false, isPluggedIn: false).levelTint == .red)
        #expect(BatteryReading(charge: 0.1, isCharging: true, isPluggedIn: true).levelTint == .green)
    }

    @Test func devicesShowThePartThatRunsOutFirst() {
        let buds = BluetoothDevice(id: "1", name: "Buds", batteries: [.left: 0.9, .right: 0.4, .chargingCase: 0.1])
        let mouse = BluetoothDevice(id: "2", name: "Mouse", batteries: [.main: 0.7])
        #expect(buds.lowestCharge == 0.4)
        #expect(mouse.lowestCharge == 0.7)
        #expect(mouse.partsText == nil)
        #expect(BluetoothDevice(id: "3", name: "Case", batteries: [.chargingCase: 0.3]).lowestCharge == 0.3)
    }

    @Test func batteryStateCoversEveryPowerSource() {
        var battery = BatteryReading(charge: 0.5, isCharging: true, isPluggedIn: true, minutesToFull: 45)
        #expect(battery.stateText == "Charging, \(Format.duration(minutes: 45)) until full")
        battery.minutesToFull = nil
        #expect(battery.stateText == "Charging")
        battery.isCharging = false
        #expect(battery.stateText == "Plugged in, not charging")
        battery.isCharged = true
        #expect(battery.stateText == "Fully charged")
        battery = BatteryReading(charge: 0.5, isCharging: false, isPluggedIn: false, minutesToEmpty: 90)
        #expect(battery.stateText == "\(Format.duration(minutes: 90)) remaining")
    }
}
