import Foundation
import VelaCore

/// Controls real fans through the SMC. M1 to M4 chips refuse until a test flag tells macOS to stop managing the
/// fans, and M5 chips have no such flag. The sequence was documented by macos-smc-fan, see THIRD_PARTY_NOTICES.md.
public final class SMCFanHardware: FanHardware {
    private struct Fan {
        let mode: SMCConnection.Sensor
        let target: SMCConnection.Sensor
        let minimum: Double
        let maximum: Double
    }

    private static let automatic = 0.0
    private static let manual = 1.0
    private static let takeoverLimit = Duration.seconds(12)
    private static let releaseAttempts = 40

    private let smc: SMCConnection
    private let fans: [Fan]
    private let testFlag: SMCConnection.Sensor?

    /// Returns nil when this Mac has no fans that can be controlled, and throws when the SMC does not answer.
    public init?() throws {
        guard let smc = SMCConnection() else { throw FanControlFailure.rejected }
        let count = smc.sensor("FNum").flatMap(smc.value).map { Int($0) } ?? 0
        let fans = (0..<min(count, 10)).compactMap { id -> Fan? in
            guard let mode = smc.sensor("F\(id)Md") ?? smc.sensor("F\(id)md"),
                  let target = smc.sensor("F\(id)Tg"),
                  let minimum = smc.sensor("F\(id)Mn").flatMap(smc.value),
                  let maximum = smc.sensor("F\(id)Mx").flatMap(smc.value),
                  minimum > 0, maximum > minimum
            else { return nil }
            return Fan(mode: mode, target: target, minimum: minimum, maximum: maximum)
        }
        guard !fans.isEmpty, fans.count == count else { return nil }
        self.smc = smc
        self.fans = fans
        testFlag = smc.sensor("Ftst")
    }

    public var isInControl: Bool {
        fans.allSatisfy { smc.value(of: $0.mode) == Self.manual }
    }

    /// True when a previous helper stopped without giving the fans back.
    public var hasLeftovers: Bool {
        fans.contains { smc.value(of: $0.mode) == Self.manual } || testFlag.flatMap(smc.value) == 1
    }

    public func takeControl(isolation _: isolated (any Actor)?) async throws {
        for fan in fans where !setMode(Self.manual, of: fan) {
            guard let testFlag else { throw FanControlFailure.rejected }
            let deadline = ContinuousClock.now + Self.takeoverLimit
            var isManual = false
            while !isManual, ContinuousClock.now < deadline {
                if smc.value(of: testFlag) != 1 { smc.write(1, to: testFlag) }
                try await Task.sleep(for: .milliseconds(100))
                isManual = setMode(Self.manual, of: fan)
            }
            guard isManual else { throw FanControlFailure.rejected }
        }
    }

    public func setLevel(_ level: Double) throws {
        let level = min(max(level, 0), 1)
        for fan in fans {
            let speed = fan.minimum + (fan.maximum - fan.minimum) * level
            guard smc.write(speed.rounded(), to: fan.target) else { throw FanControlFailure.rejected }
        }
    }

    public func release() throws {
        for attempt in 0..<Self.releaseAttempts {
            if attempt > 0 { usleep(50_000) }
            for fan in fans where smc.value(of: fan.mode) == Self.manual {
                smc.write(Self.automatic, to: fan.mode)
            }
            if let testFlag, smc.value(of: testFlag) != 0 {
                smc.write(0, to: testFlag)
            }
            if isReleased { return }
        }
        throw FanControlFailure.notReleased
    }

    /// An unreadable value counts as not released.
    private var isReleased: Bool {
        let modes = fans.map { smc.value(of: $0.mode) }
        return modes.allSatisfy { $0 != nil && $0 != Self.manual }
            && (testFlag == nil || testFlag.flatMap(smc.value) == 0)
    }

    private func setMode(_ mode: Double, of fan: Fan) -> Bool {
        if smc.value(of: fan.mode) == mode { return true }
        return smc.write(mode, to: fan.mode) && smc.value(of: fan.mode) == mode
    }
}
