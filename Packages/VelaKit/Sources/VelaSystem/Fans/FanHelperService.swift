import Foundation
import VelaCore

/// The only request the root helper accepts. The data is a `FanPolicy`, and the reply a `FanControlStatus`.
@objc public protocol FanHelperProtocol {
    func apply(_ policy: Data, reply: @escaping @Sendable (Data?) -> Void)
}

/// Serves the Vela app over XPC. The fans go back to macOS as soon as the app that controls them disconnects.
public final class FanHelperService: NSObject, NSXPCListenerDelegate, Sendable {
    private let sessions: FanSessions

    /// `onIdle` runs once no app is connected, after the fans went back to macOS or refused to.
    public init(controller: FanController, onIdle: @escaping @Sendable (_ isReleased: Bool) -> Void) {
        sessions = FanSessions(controller: controller, onIdle: onIdle)
    }

    public func listener(_: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        let id = UUID()
        connection.exportedInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.exportedObject = FanRequests(id: id, sessions: sessions)
        connection.invalidationHandler = { [sessions] in
            Task { await sessions.close(id) }
        }
        Task { [sessions] in await sessions.open(id) }
        connection.resume()
        return true
    }

    /// Returns false when the fans may still be under manual control.
    public func shutDown() async -> Bool {
        await sessions.shutDown()
    }

    public func stopIfIdle() async {
        await sessions.stopIfIdle()
    }
}

private final class FanRequests: NSObject, FanHelperProtocol, Sendable {
    private let id: UUID
    private let sessions: FanSessions

    init(id: UUID, sessions: FanSessions) {
        self.id = id
        self.sessions = sessions
    }

    func apply(_ data: Data, reply: @escaping @Sendable (Data?) -> Void) {
        guard data.count < 4096, let policy = try? JSONDecoder().decode(FanPolicy.self, from: data) else {
            return reply(nil)
        }
        Task { [id, sessions] in
            let status = await sessions.apply(policy, from: id)
            reply(status.flatMap { try? JSONEncoder().encode($0) })
        }
    }
}

/// Remembers which connection controls the fans.
private actor FanSessions {
    private static let idleDelay = Duration.seconds(5)

    private let controller: FanController
    private let onIdle: @Sendable (Bool) -> Void
    private var open: Set<UUID> = []
    private var closed: Set<UUID> = []
    private var owner: UUID?

    init(controller: FanController, onIdle: @escaping @Sendable (Bool) -> Void) {
        self.controller = controller
        self.onIdle = onIdle
    }

    func open(_ id: UUID) {
        guard !closed.contains(id) else { return }
        open.insert(id)
    }

    /// A request can arrive before `open` or after `close`, because each runs in its own task. The first app to
    /// control the fans keeps them until it lets go, so two users' copies don't overrule each other.
    func apply(_ policy: FanPolicy, from id: UUID) async -> FanControlStatus? {
        guard !closed.contains(id) else { return nil }
        open.insert(id)
        guard owner == nil || owner == id else {
            return policy.mode == .automatic ? .automatic : .failed(.inUse)
        }
        owner = policy.mode == .automatic ? nil : id
        return await controller.apply(policy)
    }

    func close(_ id: UUID) async {
        open.remove(id)
        closed.insert(id)
        if owner == id {
            owner = nil
            await controller.stop()
        }
        try? await Task.sleep(for: Self.idleDelay)
        await stopIfIdle()
    }

    func stopIfIdle() async {
        guard open.isEmpty else { return }
        await controller.stop()
        guard open.isEmpty else { return }
        onIdle(await controller.shutDown())
    }

    func shutDown() async -> Bool {
        await controller.shutDown()
    }
}
