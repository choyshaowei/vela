import Foundation

public enum FanMode: String, Codable, CaseIterable, Sendable {
    /// macOS decides. Every other mode needs the fan helper.
    case automatic
    case fixed
    case temperature
}

public enum FanSensor: String, Codable, CaseIterable, Sendable {
    case hottest, cpu, gpu

    public func temperature(in reading: SensorReading) -> Double? {
        switch self {
        case .hottest: [reading.cpuTemperature, reading.gpuTemperature].compactMap(\.self).max()
        case .cpu: reading.cpuTemperature
        case .gpu: reading.gpuTemperature
        }
    }
}

/// How the fans should run. It covers all fans, because macOS stops managing every fan once one is controlled.
/// A level is a position between a fan's slowest (0) and fastest (1) rated speed.
public struct FanPolicy: Equatable, Sendable {
    public var mode: FanMode
    public var fixedLevel: Double
    public var sensor: FanSensor
    /// The fans leave their slowest speed above this many degrees Celsius.
    public var lowTemperature: Double
    /// The fans reach full speed here.
    public var highTemperature: Double

    public static let lowTemperatures = 40.0...80.0
    public static let highTemperatures = 50.0...90.0
    public static let smallestTemperatureGap = 10.0
    /// Fans run at full speed from here, whatever the user chose.
    public static let overheatingTemperature = 95.0
    public static let cooledDownTemperature = 85.0
    /// A single core runs hotter than the average, so it has its own limits.
    public static let overheatingPeak = 105.0
    public static let cooledDownPeak = 95.0

    public init(
        mode: FanMode = .automatic, fixedLevel: Double = 0.4, sensor: FanSensor = .hottest,
        lowTemperature: Double = 50, highTemperature: Double = 85
    ) {
        self.mode = mode
        self.sensor = sensor
        self.fixedLevel = Self.clamp(fixedLevel, to: 0...1, or: 0.4)
        let low = Self.clamp(lowTemperature, to: Self.lowTemperatures, or: 50)
        self.lowTemperature = low
        self.highTemperature = max(
            Self.clamp(highTemperature, to: Self.highTemperatures, or: 85), low + Self.smallestTemperatureGap
        )
    }

    public func level(at temperature: Double) -> Double {
        switch mode {
        case .automatic: 0
        case .fixed: fixedLevel
        case .temperature: min(max((temperature - lowTemperature) / (highTemperature - lowTemperature), 0), 1)
        }
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>, or fallback: Double) -> Double {
        value.isFinite ? min(max(value, range.lowerBound), range.upperBound) : fallback
    }
}

extension FanPolicy: Codable {
    private enum CodingKeys: CodingKey {
        case mode, fixedLevel, sensor, lowTemperature, highTemperature
    }

    /// Goes through `init`, so values from a file or another process are always within safe limits.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            mode: container.decode(FanMode.self, forKey: .mode),
            fixedLevel: container.decode(Double.self, forKey: .fixedLevel),
            sensor: container.decode(FanSensor.self, forKey: .sensor),
            lowTemperature: container.decode(Double.self, forKey: .lowTemperature),
            highTemperature: container.decode(Double.self, forKey: .highTemperature)
        )
    }
}

public enum FanControlFailure: String, Codable, Error, Sendable {
    /// The hardware refused, or macOS kept control.
    case rejected
    case temperatureUnavailable
    /// The fans may still be under manual control. The helper keeps trying.
    case notReleased
    /// Another user's copy of Vela controls the fans.
    case inUse
}

/// What the fan helper is doing.
public enum FanControlStatus: Codable, Equatable, Sendable {
    case automatic
    /// Taking over from macOS, which lasts several seconds on most chips.
    case starting
    case active
    case overheating
    case failed(FanControlFailure)
}
