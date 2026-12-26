import AppKit
import VelaCore
import VelaSystem
import VelaUI

/// The app's side of the XPC connection to the root helper. While it is open the helper keeps running.
@MainActor
final class FanHelperConnection {
    private static let otherFanApps: Set = [
        "com.crystalidea.macsfancontrol", "com.tunabellysoftware.tgpro",
    ]

    private var connection: NSXPCConnection?

    var client: FanHelperClient {
        FanHelperClient(
            state: FanHelperInstaller.state,
            conflictingApp: {
                NSWorkspace.shared.runningApplications
                    .first { Self.otherFanApps.contains($0.bundleIdentifier?.lowercased() ?? "") }?.localizedName
            },
            install: FanHelperInstaller.install, uninstall: FanHelperInstaller.uninstall,
            apply: { try await self.apply($0) }, disconnect: { self.disconnect() }
        )
    }

    private func apply(_ policy: FanPolicy) async throws -> FanControlStatus {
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

    private static func send(_ data: Data, over connection: NSXPCConnection) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let proxy = connection.remoteObjectProxyWithErrorHandler { continuation.resume(throwing: $0) }
            guard let helper = proxy as? any FanHelperProtocol else {
                return continuation.resume(throwing: FanHelperError.unreachable)
            }
            helper.apply(data) { reply in
                continuation.resume(with: reply.map(Result.success) ?? .failure(FanHelperError.unreachable))
            }
        }
    }

    private func connect() -> NSXPCConnection {
        let connection = NSXPCConnection(machServiceName: FanHelperInstaller.serviceName, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.resume()
        return connection
    }

    private func disconnect() {
        connection?.invalidate()
        connection = nil
    }
}
