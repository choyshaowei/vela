import Foundation
import VelaCore

/// The app's side of the XPC connection to the root helper. While it is open the helper keeps running.
@MainActor
public final class FanHelperConnection {
    private struct NoReply: Error {}

    private let serviceName: String
    private var connection: NSXPCConnection?

    public init(serviceName: String) {
        self.serviceName = serviceName
    }

    /// Throws when the helper isn't running, refuses this copy of Vela, or stops before it answers.
    public func apply(_ policy: FanPolicy) async throws -> FanControlStatus {
        let data = try JSONEncoder().encode(policy)
        let connection = connection ?? connect()
        self.connection = connection
        do {
            let reply = try await Self.send(data, over: connection)
            return try JSONDecoder().decode(FanControlStatus.self, from: reply)
        } catch {
            if self.connection === connection { disconnect() }
            throw error
        }
    }

    public func disconnect() {
        connection?.invalidate()
        connection = nil
    }

    /// XPC answers on its own queue. Both closures must be `@Sendable`, or Swift expects the main thread and crashes.
    private static func send(_ data: Data, over connection: NSXPCConnection) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let proxy = connection.remoteObjectProxyWithErrorHandler { @Sendable error in
                continuation.resume(throwing: error)
            }
            guard let helper = proxy as? any FanHelperProtocol else {
                return continuation.resume(throwing: NoReply())
            }
            helper.apply(data) { @Sendable reply in
                continuation.resume(with: reply.map(Result.success) ?? .failure(NoReply()))
            }
        }
    }

    private func connect() -> NSXPCConnection {
        let connection = NSXPCConnection(machServiceName: serviceName, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.resume()
        return connection
    }
}
