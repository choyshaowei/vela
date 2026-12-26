import Foundation
import VelaCore

/// Battery health as System Settings shows it. Apps can no longer read it directly, so it comes from a system report.
actor BatteryHealthReader {
    struct Health: Equatable, Sendable {
        var condition: BatteryReading.Condition
        var maximumCapacity: Double?
    }

    private static let lifetime = Duration.seconds(6 * 60 * 60)

    private var latest: Health?
    private var lastStart: ContinuousClock.Instant?

    /// Returns what is known now and refreshes it in the background, because the report takes a moment.
    func current() -> Health? {
        if lastStart.map({ .now - $0 > Self.lifetime }) ?? true {
            lastStart = .now
            Task { await refresh() }
        }
        return latest
    }

    private func refresh() async {
        let profiler = ChildProcess(executable: "/usr/sbin/system_profiler", arguments: ["SPPowerDataType", "-json"])
        guard let report = await profiler.collectOutput(timeout: .seconds(20)) else { return }
        latest = Self.health(in: report) ?? latest
    }

    static func health(in report: Data) -> Health? {
        let root = try? JSONSerialization.jsonObject(with: report) as? [String: Any]
        let sections = root?["SPPowerDataType"] as? [[String: Any]] ?? []
        guard let info = sections.lazy.compactMap({ $0["sppower_battery_health_info"] as? [String: Any] }).first
        else { return nil }
        let percent = (info["sppower_battery_health_maximum_capacity"] as? String)
            .flatMap { Double($0.filter(\.isNumber)) }
        return Health(
            condition: condition(info["sppower_battery_health"] as? String),
            maximumCapacity: percent.flatMap { (1...100).contains($0) ? $0 / 100 : nil }
        )
    }

    /// Unknown words stay unknown instead of raising a false alarm.
    private static func condition(_ text: String?) -> BatteryReading.Condition {
        switch text {
        case "Good", "Normal": .normal
        case "Fair", "Poor", "Check Battery", "Service Recommended", "Service Battery": .serviceRecommended
        default: .unknown
        }
    }
}

extension BatteryReading {
    mutating func apply(_ health: BatteryHealthReader.Health) {
        if condition == .unknown { condition = health.condition }
        reportedHealth = health.maximumCapacity
    }
}
