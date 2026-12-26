import VelaCore

/// Applies a fan policy and enforces the safety rules. It runs inside the root helper, so the rules still hold
/// when the Vela app hangs or crashes.
public actor FanController {
    private static let toleratedMisses = 3
    private static let shutdownRetries = 3
    /// Fans speed up at once but slow down gradually, so short dips in temperature do not make them surge.
    private static let largestDecrease = 0.03

    private let hardware: any FanHardware
    private let readSensors: @Sendable () async -> SensorReading?
    private let isUnderPressure: @Sendable () -> Bool
    private let interval: Duration

    private var policy = FanPolicy()
    private var status = FanControlStatus.automatic
    private var loop: Task<Void, Never>?
    private var level: Double?
    private var isOverheating = false
    private var misses = 0
    private var isShutDown = false

    public init(
        hardware: sending any FanHardware, interval: Duration = .seconds(2),
        isUnderPressure: @escaping @Sendable () -> Bool = { false },
        readSensors: @escaping @Sendable () async -> SensorReading?
    ) {
        self.hardware = hardware
        self.interval = interval
        self.isUnderPressure = isUnderPressure
        self.readSensors = readSensors
    }

    /// Safe to call repeatedly with the same policy. After a failure, only a different policy starts again.
    public func apply(_ newPolicy: FanPolicy) async -> FanControlStatus {
        guard !isShutDown else { return status }
        let isNew = newPolicy != policy
        policy = newPolicy
        if newPolicy.mode == .automatic {
            if status != .automatic { await stop() }
        } else if loop == nil, isNew || status == .automatic {
            status = .starting
            loop = Task { await run() }
        }
        return status
    }

    /// Refuses new policies and gives the fans back for good. Returns false if the hardware never confirmed it.
    public func shutDown() async -> Bool {
        isShutDown = true
        await stop()
        for _ in 0..<Self.shutdownRetries where status != .automatic {
            try? await Task.sleep(for: interval)
            await stop()
        }
        loop?.cancel()
        return status == .automatic
    }

    /// Gives the fans back to macOS, after any takeover in progress has been cancelled.
    public func stop() async {
        policy = FanPolicy()
        let running = loop
        loop = nil
        running?.cancel()
        await running?.value
        guard loop == nil else { return }
        release(then: .automatic)
    }

    private func run() async {
        while !Task.isCancelled {
            do {
                try await update()
                try await Task.sleep(for: interval)
            } catch let failure as FanControlFailure {
                guard !Task.isCancelled else { return }
                loop = nil
                return release(then: .failed(failure))
            } catch {
                return
            }
        }
    }

    /// Needs a real CPU temperature even for a fixed speed, because it could not notice overheating otherwise.
    private func update() async throws {
        guard let reading = await readSensors(), reading.cpuTemperature != nil,
              let hottest = FanSensor.hottest.temperature(in: reading),
              let temperature = policy.sensor.temperature(in: reading)
        else {
            misses += 1
            if misses >= Self.toleratedMisses { throw FanControlFailure.temperatureUnavailable }
            return
        }
        misses = 0
        if !hardware.isInControl {
            level = nil
            status = .starting
            try await hardware.takeControl(isolation: self)
        }
        try Task.checkCancellation()

        let limit = isOverheating ? FanPolicy.cooledDownTemperature : FanPolicy.overheatingTemperature
        let peakLimit = isOverheating ? FanPolicy.cooledDownPeak : FanPolicy.overheatingPeak
        isOverheating = hottest >= limit || (reading.peakTemperature ?? hottest) >= peakLimit || isUnderPressure()
        let wanted = isOverheating ? 1 : policy.level(at: temperature)
        let next = policy.mode == .temperature ? max(wanted, (level ?? 0) - Self.largestDecrease) : wanted
        try hardware.setLevel(next)
        level = next
        status = isOverheating ? .overheating : .active
    }

    private func release(then next: FanControlStatus) {
        level = nil
        misses = 0
        isOverheating = false
        do {
            try hardware.release()
            status = next
        } catch {
            status = .failed(.notReleased)
            loop = Task { await retryRelease(then: next) }
        }
    }

    /// Runs the fans at full speed for as long as macOS can't have them back.
    private func retryRelease(then next: FanControlStatus) async {
        while !Task.isCancelled {
            try? hardware.setLevel(1)
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled else { return }
            if (try? hardware.release()) != nil {
                status = next
                loop = nil
                return
            }
        }
    }
}
