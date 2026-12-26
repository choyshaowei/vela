import Foundation

/// Turns readings into short text. All output keeps a stable width where possible to stop the menu bar moving.
public enum Format {
    public static let placeholder = "–"

    public static func percent(_ fraction: Double?) -> String {
        guard let fraction, fraction.isFinite else { return placeholder }
        return fraction.formatted(.percent.precision(.fractionLength(0)))
    }

    public static func temperature(_ celsius: Double?, unit: TemperatureUnit) -> String {
        guard let celsius, celsius.isFinite else { return placeholder }
        return switch unit {
        case .celsius: "\(whole(celsius))°C"
        case .fahrenheit: "\(whole(celsius * 9 / 5 + 32))°F"
        case .kelvin: "\(whole(celsius + 273.15)) K"
        }
    }

    /// Memory uses 1024-based units, as in Activity Monitor.
    public static func memory(_ bytes: UInt64?) -> String {
        guard let bytes else { return placeholder }
        return scaled(Double(bytes), base: 1024)
    }

    /// Storage uses 1000-based units, as in Finder.
    public static func storage(_ bytes: UInt64?) -> String {
        guard let bytes else { return placeholder }
        return scaled(Double(bytes), base: 1000)
    }

    public static func rate(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond, bytesPerSecond.isFinite else { return placeholder }
        return scaled(max(bytesPerSecond, 0), base: 1000) + "/s"
    }

    public static func load(_ value: Double?) -> String {
        guard let value else { return placeholder }
        return value.formatted(.number.precision(.fractionLength(2)))
    }

    public static func watts(_ value: Double?) -> String {
        guard let value else { return placeholder }
        return value.formatted(.number.precision(.fractionLength(1))) + " W"
    }

    public static func rpm(_ value: Double?) -> String {
        guard let value else { return placeholder }
        return whole(value) + " rpm"
    }

    /// Formats minutes as `7:05`.
    public static func duration(minutes: Int?) -> String {
        guard let minutes, minutes >= 0 else { return placeholder }
        return Duration.seconds(minutes * 60).formatted(.time(pattern: .hourMinute))
    }

    private static func whole(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)).grouping(.never))
    }

    private static func scaled(_ bytes: Double, base: Double) -> String {
        let units = ["KB", "MB", "GB", "TB", "PB"]
        var value = bytes / base
        var index = 0
        while value >= 999.5, index < units.count - 1 {
            value /= base
            index += 1
        }
        let digits = index == 0 || value >= 99.95 ? 0 : 1
        return value.formatted(.number.precision(.fractionLength(digits)).grouping(.never)) + " " + units[index]
    }
}
