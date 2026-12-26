import Darwin
import VelaCore

/// Measures CPU load from the change in kernel tick counters between two reads.
public actor CPUReader {
    private static let firstSampleGap = Duration.milliseconds(200)
    /// Shorter gaps hold too few ticks to compare, and longer ones would average over a sleeping display.
    private static let usableGap = Duration.milliseconds(190)...Duration.seconds(30)

    private var previous: [CPUTicks] = []
    private var previousTime = ContinuousClock.now
    private var latest: CPUReading?

    public init() {}

    public func read() async -> CPUReading? {
        let gap = ContinuousClock.now - previousTime
        if previous.isEmpty || gap > Self.usableGap.upperBound {
            previous = Self.sample()
            previousTime = .now
            try? await Task.sleep(for: Self.firstSampleGap)
        } else if gap < Self.usableGap.lowerBound, let latest {
            return latest
        }
        let current = Self.sample()
        guard let reading = CPUTicks.reading(from: previous, to: current, loadAverages: Self.loadAverages()) else {
            return latest
        }
        previous = current
        previousTime = .now
        latest = reading
        return reading
    }

    private static func sample() -> [CPUTicks] {
        var coreCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let result = host_processor_info(HostInfo.port, PROCESSOR_CPU_LOAD_INFO, &coreCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else { return [] }
        defer {
            let size = vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }
        return CPUTicks.parse(UnsafeBufferPointer(start: info, count: Int(infoCount)))
    }

    private static func loadAverages() -> [Double] {
        var values = [Double](repeating: 0, count: 3)
        let count = getloadavg(&values, Int32(values.count))
        return Array(values.prefix(Int(max(count, 0))))
    }
}

/// Time one core has spent in each state since boot. The kernel counters are 32-bit and wrap.
struct CPUTicks: Equatable {
    var user: UInt32 = 0
    var system: UInt32 = 0
    var idle: UInt32 = 0
    var nice: UInt32 = 0

    var busy: UInt64 { UInt64(user) + UInt64(system) + UInt64(nice) }
    var total: UInt64 { busy + UInt64(idle) }

    static func parse(_ info: UnsafeBufferPointer<integer_t>) -> [CPUTicks] {
        let stride = Int(CPU_STATE_MAX)
        return (0..<info.count / stride).map { core in
            func ticks(_ state: Int32) -> UInt32 { UInt32(bitPattern: info[core * stride + Int(state)]) }
            return CPUTicks(
                user: ticks(CPU_STATE_USER), system: ticks(CPU_STATE_SYSTEM),
                idle: ticks(CPU_STATE_IDLE), nice: ticks(CPU_STATE_NICE)
            )
        }
    }

    func delta(since previous: CPUTicks) -> CPUTicks {
        CPUTicks(
            user: Self.advance(from: previous.user, to: user), system: Self.advance(from: previous.system, to: system),
            idle: Self.advance(from: previous.idle, to: idle), nice: Self.advance(from: previous.nice, to: nice)
        )
    }

    /// Returns nil when no ticks have passed, because a load cannot be computed.
    static func reading(from previous: [CPUTicks], to current: [CPUTicks], loadAverages: [Double]) -> CPUReading? {
        let deltas = zip(current, previous).map { $0.delta(since: $1) }
        let total = Double(deltas.reduce(0) { $0 + $1.total })
        guard total > 0 else { return nil }
        return CPUReading(
            system: Double(deltas.reduce(0) { $0 + UInt64($1.system) }) / total,
            user: Double(deltas.reduce(0) { $0 + UInt64($1.user) }) / total,
            nice: Double(deltas.reduce(0) { $0 + UInt64($1.nice) }) / total,
            perCore: deltas.map { $0.total == 0 ? 0 : Double($0.busy) / Double($0.total) },
            loadAverages: loadAverages
        )
    }

    /// Handles wraparound, and treats a small step backwards as no change instead of a huge jump.
    private static func advance(from previous: UInt32, to current: UInt32) -> UInt32 {
        let delta = current &- previous
        return delta > UInt32(Int32.max) ? 0 : delta
    }
}
