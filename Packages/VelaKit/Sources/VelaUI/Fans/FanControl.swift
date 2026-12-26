import Observation
import VelaCore

/// Connects the fan settings with the root helper that carries them out.
@MainActor
@Observable
public final class FanControl {
    public enum Helper: Equatable, Sendable {
        case missing
        /// Installed by another version of Vela, so it would refuse this one.
        case outdated
        case ready
    }

    public private(set) var helper: Helper
    public private(set) var status = FanControlStatus.automatic
    public private(set) var isUnreachable = false
    public private(set) var errorMessage: String?
    /// The name of a running app that also controls fans, because the two would keep overruling each other.
    public private(set) var conflictingApp: String?

    /// Runs the fans at full speed until it is turned off, then goes back to the saved policy. It isn't saved, so
    /// the fans never start loudly by themselves.
    public var isFullBlast = false {
        didSet {
            if isFullBlast != oldValue { restart() }
        }
    }

    @ObservationIgnored private let service: FanHelperClient
    @ObservationIgnored private var policy = FanPolicy()
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var isSuspended = false
    /// Set before the first request leaves, because the helper can act on it long before Vela sees the reply.
    @ObservationIgnored private var mayControlFans = false

    public init(service: FanHelperClient) {
        self.service = service
        helper = service.state()
        conflictingApp = service.conflictingApp()
    }

    /// The helper refuses to work with an estimated CPU temperature, so on such a Mac installing it would be pointless.
    func isOffered(for sensors: SensorReading?) -> Bool {
        guard helper != .ready else { return true }
        guard let sensors else { return false }
        return sensors.cpuTemperature != nil && !sensors.estimatedTemperatures.contains(.cpu)
    }

    /// Call when Settings or the panel appears, because the helper can change outside Vela.
    public func refresh() {
        let current = service.state()
        conflictingApp = service.conflictingApp()
        guard current != helper else { return }
        helper = current
        restart()
    }

    /// Choosing something else also ends full blast.
    public func update(_ policy: FanPolicy) {
        guard policy != self.policy else { return }
        self.policy = policy
        isFullBlast = false
        restart()
    }

    /// Hands the fans to macOS while the Mac sleeps. The hardware forgets manual control during sleep anyway.
    public func suspend() {
        isSuspended = true
        restart(after: .zero)
    }

    public func resume() {
        isSuspended = false
        restart()
    }

    public func install() {
        perform(service.install)
    }

    public func uninstall() {
        isFullBlast = false
        perform(service.uninstall)
    }

    /// The helper restarts a failed policy only after a different one.
    public func retry() {
        updates?.cancel()
        updates = Task {
            _ = try? await service.apply(FanPolicy())
            guard !Task.isCancelled else { return }
            restart()
        }
    }

    private func perform(_ change: () throws -> Void) {
        errorMessage = nil
        service.disconnect()
        do {
            try change()
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
        helper = service.state()
        restart()
    }

    /// Sends the policy, then keeps sending it to follow the helper's status and to recover if it restarts.
    private func restart(after delay: Duration = .milliseconds(100)) {
        updates?.cancel()
        updates = nil
        isUnreachable = false
        let wanted = isSuspended ? FanPolicy() : isFullBlast ? FanPolicy(mode: .fixed, fixedLevel: 1) : policy
        guard helper == .ready, wanted.mode != .automatic || mayControlFans else {
            if helper != .ready {
                service.disconnect()
                status = .automatic
                mayControlFans = false
            }
            return
        }
        updates = Task {
            if delay > .zero { try? await Task.sleep(for: delay) }
            while !Task.isCancelled {
                await send(wanted)
                if !mayControlFans { return finish() }
                try? await Task.sleep(for: status == .starting ? .seconds(1) : .seconds(4))
            }
        }
    }

    private func send(_ policy: FanPolicy) async {
        if policy.mode != .automatic { mayControlFans = true }
        do {
            let reply = try await service.apply(policy)
            guard !Task.isCancelled else { return }
            if status != reply { status = reply }
            if isUnreachable { isUnreachable = false }
            if policy.mode == .automatic, reply == .automatic { mayControlFans = false }
        } catch {
            guard !Task.isCancelled else { return }
            if !isUnreachable { isUnreachable = true }
        }
    }

    /// Disconnecting lets the helper quit, so nothing runs as root while macOS manages the fans.
    private func finish() {
        guard !Task.isCancelled else { return }
        service.disconnect()
    }
}

/// The system calls behind `FanControl`, replaceable so that tests and previews never touch real fans.
@MainActor
public struct FanHelperClient {
    public var state: () -> FanControl.Helper
    public var conflictingApp: () -> String?
    /// Both ask for an administrator password, and throw `CancellationError` when the user declines.
    public var install: () throws -> Void
    public var uninstall: () throws -> Void
    public var apply: @MainActor (FanPolicy) async throws -> FanControlStatus
    public var disconnect: () -> Void

    public init(
        state: @escaping () -> FanControl.Helper, conflictingApp: @escaping () -> String?,
        install: @escaping () throws -> Void, uninstall: @escaping () throws -> Void,
        apply: @escaping @MainActor (FanPolicy) async throws -> FanControlStatus, disconnect: @escaping () -> Void
    ) {
        self.state = state
        self.conflictingApp = conflictingApp
        self.install = install
        self.uninstall = uninstall
        self.apply = apply
        self.disconnect = disconnect
    }

    /// Always reports the given state and changes nothing.
    public static func fixed(
        _ helper: FanControl.Helper, status: FanControlStatus = .active, conflictingApp: String? = nil
    ) -> FanHelperClient {
        FanHelperClient(
            state: { helper }, conflictingApp: { conflictingApp }, install: {}, uninstall: {},
            apply: { $0.mode == .automatic ? .automatic : status }, disconnect: {}
        )
    }
}
