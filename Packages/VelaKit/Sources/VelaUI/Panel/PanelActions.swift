import VelaCore

/// Everything the panel can ask the app to do. The panel itself never touches the system.
@MainActor
public struct PanelActions {
    public var openSettings: @MainActor () -> Void
    public var quit: @MainActor () -> Void
    public var openActivityMonitor: @MainActor () -> Void
    public var eject: @MainActor (Volume) async throws -> Void
    public var revealProcess: @MainActor (ProcessReading) -> Void
    public var terminateProcess: @MainActor (ProcessReading, _ force: Bool) throws -> Void
    public var setFanPolicy: @MainActor (FanPolicy) -> Void

    public init(
        openSettings: @escaping @MainActor () -> Void,
        quit: @escaping @MainActor () -> Void,
        openActivityMonitor: @escaping @MainActor () -> Void,
        eject: @escaping @MainActor (Volume) async throws -> Void,
        revealProcess: @escaping @MainActor (ProcessReading) -> Void,
        terminateProcess: @escaping @MainActor (ProcessReading, _ force: Bool) throws -> Void,
        setFanPolicy: @escaping @MainActor (FanPolicy) -> Void = { _ in }
    ) {
        self.openSettings = openSettings
        self.quit = quit
        self.openActivityMonitor = openActivityMonitor
        self.eject = eject
        self.revealProcess = revealProcess
        self.terminateProcess = terminateProcess
        self.setFanPolicy = setFanPolicy
    }

    /// Does nothing, for previews and tests.
    public static let preview = PanelActions(
        openSettings: {}, quit: {}, openActivityMonitor: {}, eject: { _ in },
        revealProcess: { _ in }, terminateProcess: { _, _ in }
    )
}
