import VelaCore

/// Reads temperatures, fans and system power. Sensors are looked up on the first read and reused after that.
public actor SensorReader {
    private struct Fan {
        let id: Int
        let speed: SMCConnection.Sensor
        let minimum: Double?
        let maximum: Double?
    }

    private struct Sensors {
        let smc: SMCConnection
        var cpu: [SMCConnection.Sensor] = []
        var gpu: [SMCConnection.Sensor] = []
        var memory: [SMCConnection.Sensor] = []
        var power: SMCConnection.Sensor?
        var fans: [Fan] = []
    }

    private lazy var sensors = Self.findSensors()
    private lazy var dieThermometer = DieThermometer()

    private let estimatesMissing: Bool

    /// Pass false to leave out temperatures estimated from the die sensors, which read cooler than the cores.
    public init(estimatesMissing: Bool = true) {
        self.estimatesMissing = estimatesMissing
    }

    /// Returns nil when no sensor can be read, for example in a virtual machine.
    public func read() async -> SensorReading? {
        var reading = SensorReading()
        if let sensors {
            reading.cpuTemperature = average(sensors.cpu, from: sensors.smc)
            reading.gpuTemperature = average(sensors.gpu, from: sensors.smc)
            reading.memoryTemperature = average(sensors.memory, from: sensors.smc)
            reading.peakTemperature = Temperature.highest((sensors.cpu + sensors.gpu).compactMap(sensors.smc.value))
            reading.systemPower = sensors.power.flatMap(sensors.smc.value).flatMap { $0 > 0 ? $0 : nil }
            reading.fans = sensors.fans.compactMap { fan in
                guard let speed = sensors.smc.value(of: fan.speed), speed >= 0 else { return nil }
                return FanReading(id: fan.id, speed: speed, minimum: fan.minimum, maximum: fan.maximum)
            }
        }
        if estimatesMissing {
            reading.fillMissingTemperatures { dieThermometer?.read() }
        }
        return reading == SensorReading() ? nil : reading
    }

    private func average(_ sensors: [SMCConnection.Sensor], from smc: SMCConnection) -> Double? {
        Temperature.average(sensors.compactMap(smc.value))
    }

    private static func findSensors() -> Sensors? {
        guard let smc = SMCConnection() else { return nil }
        var sensors = Sensors(smc: smc)
        if let keys = Chip.current.flatMap(TemperatureKeys.init) {
            sensors.cpu = keys.cpu.compactMap(smc.sensor)
            sensors.gpu = keys.gpu.compactMap(smc.sensor)
            sensors.memory = keys.memory.compactMap(smc.sensor)
        }
        sensors.power = smc.sensor("PSTR")
        sensors.fans = findFans(in: smc)
        return sensors
    }

    /// Speed limits never change, so they are read once here.
    private static func findFans(in smc: SMCConnection) -> [Fan] {
        let count = smc.sensor("FNum").flatMap(smc.value).map { Int($0) } ?? 0
        return (0..<min(count, 10)).compactMap { id in
            guard let speed = smc.sensor("F\(id)Ac") else { return nil }
            return Fan(
                id: id, speed: speed,
                minimum: smc.sensor("F\(id)Mn").flatMap(smc.value),
                maximum: smc.sensor("F\(id)Mx").flatMap(smc.value)
            )
        }
    }
}

extension SensorReading {
    /// Covers the CPU and GPU separately, and skips the slower die sensors when both are already known.
    mutating func fillMissingTemperatures(from readDie: () -> Double?) {
        guard cpuTemperature == nil || gpuTemperature == nil, let die = readDie() else { return }
        if cpuTemperature == nil {
            cpuTemperature = die
            estimatedTemperatures.insert(.cpu)
        }
        if gpuTemperature == nil {
            gpuTemperature = die
            estimatedTemperatures.insert(.gpu)
        }
    }
}
