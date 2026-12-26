import Foundation

/// CPU load as fractions from 0 to 1 of all cores.
public struct CPUReading: Equatable, Sendable {
    public var system: Double
    public var user: Double
    public var nice: Double
    public var perCore: [Double]
    public var loadAverages: [Double]

    public var usage: Double { min(system + user + nice, 1) }

    public init(system: Double, user: Double, nice: Double, perCore: [Double] = [], loadAverages: [Double] = []) {
        self.system = system
        self.user = user
        self.nice = nice
        self.perCore = perCore
        self.loadAverages = loadAverages
    }
}

/// GPU load as fractions from 0 to 1. macOS reports the GPU as a whole, never its separate cores.
public struct GPUReading: Equatable, Sendable {
    public var name: String
    public var coreCount: Int?
    public var usage: Double
    /// Share of time spent drawing pixels.
    public var renderer: Double?
    /// Share of time spent preparing shapes before they are drawn.
    public var tiler: Double?
    /// Watts.
    public var power: Double?

    public init(
        name: String, coreCount: Int? = nil, usage: Double,
        renderer: Double? = nil, tiler: Double? = nil, power: Double? = nil
    ) {
        self.name = name
        self.coreCount = coreCount
        self.usage = usage
        self.renderer = renderer
        self.tiler = tiler
        self.power = power
    }
}

/// Neural Engine activity. Each value is missing on chips that don't report it.
public struct NeuralEngineReading: Equatable, Sendable {
    public var coreCount: Int?
    /// An estimate from 0 to 1.
    public var usage: Double?
    public var isPowered: Bool?
    /// Watts.
    public var power: Double?

    public init(coreCount: Int? = nil, usage: Double? = nil, isPowered: Bool? = nil, power: Double? = nil) {
        self.coreCount = coreCount
        self.usage = usage
        self.isPowered = isPowered
        self.power = power
    }
}

/// Memory in bytes, split the same way as Activity Monitor.
public struct MemoryReading: Equatable, Sendable {
    public var total: UInt64
    public var app: UInt64
    public var wired: UInt64
    public var compressed: UInt64
    public var cachedFiles: UInt64
    public var swapUsed: UInt64

    public var used: UInt64 { min(app + wired + compressed, total) }
    public var free: UInt64 { total - used }
    public var usage: Double { total == 0 ? 0 : Double(used) / Double(total) }

    public init(total: UInt64, app: UInt64, wired: UInt64, compressed: UInt64, cachedFiles: UInt64, swapUsed: UInt64) {
        self.total = total
        self.app = app
        self.wired = wired
        self.compressed = compressed
        self.cachedFiles = cachedFiles
        self.swapUsed = swapUsed
    }
}

public struct NetworkInterface: Equatable, Identifiable, Sendable {
    /// BSD name, such as `en0`.
    public var id: String
    public var name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// Transfer rates in bytes per second for one interface.
public struct NetworkReading: Equatable, Sendable {
    public var interface: NetworkInterface?
    public var uploadRate: Double
    public var downloadRate: Double
    public var totalUploaded: UInt64
    public var totalDownloaded: UInt64

    public init(
        interface: NetworkInterface?, uploadRate: Double, downloadRate: Double,
        totalUploaded: UInt64, totalDownloaded: UInt64
    ) {
        self.interface = interface
        self.uploadRate = uploadRate
        self.downloadRate = downloadRate
        self.totalUploaded = totalUploaded
        self.totalDownloaded = totalDownloaded
    }
}

public struct Volume: Equatable, Identifiable, Sendable {
    public var url: URL
    public var name: String
    public var total: UInt64
    public var free: UInt64
    public var isEjectable: Bool

    public var id: String { url.path }
    public var used: UInt64 { total - min(free, total) }
    public var usage: Double { total == 0 ? 0 : Double(used) / Double(total) }

    public init(url: URL, name: String, total: UInt64, free: UInt64, isEjectable: Bool) {
        self.url = url
        self.name = name
        self.total = total
        self.free = free
        self.isEjectable = isEjectable
    }
}

public struct BatteryReading: Equatable, Sendable {
    public enum Condition: String, Sendable {
        case normal, serviceRecommended, unknown
    }

    /// Charge from 0 to 1.
    public var charge: Double
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var isCharged: Bool
    public var minutesToEmpty: Int?
    public var minutesToFull: Int?
    /// Capacities in mAh.
    public var currentCapacity: Int?
    public var maxCapacity: Int?
    public var designCapacity: Int?
    public var cycleCount: Int?
    public var condition: Condition

    /// The share of the original capacity that macOS reports, which is smoother than the measured one.
    public var reportedHealth: Double?

    public var health: Double? {
        if let reportedHealth { return reportedHealth }
        guard let maxCapacity, let designCapacity, designCapacity > 0 else { return nil }
        return min(Double(maxCapacity) / Double(designCapacity), 1)
    }

    public init(
        charge: Double, isCharging: Bool, isPluggedIn: Bool, isCharged: Bool = false,
        minutesToEmpty: Int? = nil, minutesToFull: Int? = nil,
        currentCapacity: Int? = nil, maxCapacity: Int? = nil, designCapacity: Int? = nil,
        cycleCount: Int? = nil, condition: Condition = .unknown
    ) {
        self.charge = charge
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.isCharged = isCharged
        self.minutesToEmpty = minutesToEmpty
        self.minutesToFull = minutesToFull
        self.currentCapacity = currentCapacity
        self.maxCapacity = maxCapacity
        self.designCapacity = designCapacity
        self.cycleCount = cycleCount
        self.condition = condition
    }
}

/// Fan speeds in RPM. A speed of 0 is normal: Apple Silicon Macs stop their fans when cool.
public struct FanReading: Equatable, Identifiable, Sendable {
    public var id: Int
    public var speed: Double
    public var minimum: Double?
    public var maximum: Double?

    public init(id: Int, speed: Double, minimum: Double? = nil, maximum: Double? = nil) {
        self.id = id
        self.speed = speed
        self.minimum = minimum
        self.maximum = maximum
    }
}

/// Temperatures in Celsius and power in watts. Any value can be missing on a given Mac.
public struct SensorReading: Equatable, Sendable {
    public var cpuTemperature: Double?
    public var gpuTemperature: Double?
    public var memoryTemperature: Double?
    /// The hottest single CPU or GPU sensor. The other temperatures are averages.
    public var peakTemperature: Double?
    public var systemPower: Double?
    public var fans: [FanReading]
    /// Components whose temperature comes from general sensors, because the chip's own ones aren't known.
    public var estimatedTemperatures: Set<Component> = []

    public init(
        cpuTemperature: Double? = nil, gpuTemperature: Double? = nil, memoryTemperature: Double? = nil,
        peakTemperature: Double? = nil, systemPower: Double? = nil, fans: [FanReading] = []
    ) {
        self.cpuTemperature = cpuTemperature
        self.gpuTemperature = gpuTemperature
        self.memoryTemperature = memoryTemperature
        self.peakTemperature = peakTemperature
        self.systemPower = systemPower
        self.fans = fans
    }
}

/// One running process and its share of a resource.
public struct ProcessReading: Equatable, Identifiable, Sendable {
    public enum Usage: Equatable, Sendable {
        /// Fraction of one core, so it can exceed 1.
        case cpu(Double)
        case memory(bytes: UInt64)
        /// Bytes per second.
        case network(upload: Double, download: Double)
    }

    public var pid: Int32
    public var name: String
    public var path: String?
    public var usage: Usage

    public var id: Int32 { pid }

    public init(pid: Int32, name: String, path: String? = nil, usage: Usage) {
        self.pid = pid
        self.name = name
        self.path = path
        self.usage = usage
    }
}

public struct BluetoothDevice: Equatable, Identifiable, Sendable {
    public enum BatteryPart: String, CaseIterable, Sendable {
        case main, left, right, chargingCase
    }

    /// Bluetooth address.
    public var id: String
    public var name: String
    /// Charge from 0 to 1 for each part that reports one.
    public var batteries: [BatteryPart: Double]

    public init(id: String, name: String, batteries: [BatteryPart: Double] = [:]) {
        self.id = id
        self.name = name
        self.batteries = batteries
    }
}
