import Foundation
import Testing
@testable import VelaCore

struct SettingsDecodingTests {
    @Test func survivesARoundTrip() throws {
        var settings = VelaSettings(
            showsMetricsInMenuBar: false, temperatureUnit: .kelvin, menuBarLayout: .singleLine, menuBarFont: .monospaced,
            appearance: .light, refreshInterval: 10, networkInterface: "en7", diskVolume: "/Volumes/Backup"
        )
        settings.menuBarItems.reverse()
        settings.menuBarItems[0].fields = []
        settings.panelItems[2].isVisible = false
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(VelaSettings.self, from: data) == settings)
    }

    @Test func missingKeysUseDefaults() throws {
        #expect(try decode("{}") == VelaSettings())
        #expect(try decode(#"{"temperatureUnit":"kelvin"}"#) == VelaSettings(temperatureUnit: .kelvin))
    }

    @Test func unreadableValuesUseDefaultsAndKeepTheRest() throws {
        let settings = try decode("""
        {"temperatureUnit":"rankine","menuBarLayout":4,"appearance":"dark","refreshInterval":"fast",
         "menuBarItems":"none","networkInterface":7,"futureSetting":{"a":1}}
        """)
        #expect(settings == VelaSettings(appearance: .dark))
    }

    @Test func dropsUnknownComponentsAndFields() throws {
        let settings = try decode("""
        {"menuBarItems":[
          {"component":"npu","isVisible":true,"showsIcon":true,"showsGraph":true,"showsText":true,"fields":["npuUsage"]},
          {"component":"memory","isVisible":true,"fields":["memoryPressure","memoryFree","cpuUsage","memoryFree"]},
          {"component":"gpu","isVisible":true,"fields":["gpuPower"]},
          {"component":"disk","fields":[]}
        ]}
        """)
        #expect(settings.visibleMenuBarItems.map(\.component) == [.memory, .gpu])
        let saved = [Component.memory, .gpu, .disk].map { component in
            settings.menuBarItems.first { $0.component == component }?.fields
        }
        #expect(saved == [[.memoryFree], [.gpuUsage], []])
    }

    @Test func removesDuplicatesAndAppendsMissingComponents() throws {
        let settings = try decode("""
        {"menuBarItems":[{"component":"gpu","isVisible":true},{"component":"gpu","isVisible":false},
          {"component":"bluetooth","isVisible":true}],
         "panelItems":[{"component":"disk","isVisible":false},{"component":"disk"},{"component":"npu"}]}
        """)
        #expect(settings.menuBarItems.map(\.component) == [.gpu, .memory, .network, .neuralEngine, .disk, .battery, .fan, .cpu])
        #expect(settings.visibleMenuBarItems.map(\.component) == [.gpu])
        #expect(settings.panelItems.map(\.component) == [.disk, .battery, .fan, .bluetooth, .cpu, .gpu, .memory, .network, .neuralEngine])
        #expect(settings.panelItems.first?.isVisible == false)
    }

    @Test func newComponentsAppearWhereNewUsersSeeThem() throws {
        let order = ["bluetooth", "network", "cpu", "gpu", "memory", "disk", "battery", "fan"]
        let items = order.map { "{\"component\":\"\($0)\"}" }.joined(separator: ",")
        let settings = try decode("{\"panelItems\":[\(items)],\"menuBarItems\":[\(items)]}")
        let expected = [Component.bluetooth, .network, .neuralEngine, .cpu, .gpu, .memory, .disk, .battery, .fan]
        #expect(settings.panelItems.map(\.component) == expected)
        #expect(settings.menuBarItems.map(\.component) == Array(expected.dropFirst()))
        #expect(settings.menuBarItems[1].isVisible == false)
    }

    @Test(arguments: [(0, 1), (-9, 1), (4, 3), (60, 10), (5, 5), (Int.min, 1)])
    func refreshIntervalStaysWithinTheChoices(saved: Int, expected: Int) throws {
        #expect(try decode("{\"refreshInterval\":\(saved)}").refreshInterval == expected)
    }

    private func decode(_ json: String) throws -> VelaSettings {
        try JSONDecoder().decode(VelaSettings.self, from: Data(json.utf8))
    }
}
