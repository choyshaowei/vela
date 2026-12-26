import AppKit
import VelaSystem
import VelaUI

private let otherFanApps: Set = ["com.crystalidea.macsfancontrol", "com.tunabellysoftware.tgpro"]

extension FanHelperClient {
    /// Talks to the installed root helper.
    static var live: FanHelperClient {
        let connection = FanHelperConnection(serviceName: FanHelperInstaller.serviceName)
        return FanHelperClient(
            state: FanHelperInstaller.state,
            conflictingApp: {
                NSWorkspace.shared.runningApplications
                    .first { otherFanApps.contains($0.bundleIdentifier?.lowercased() ?? "") }?.localizedName
            },
            install: FanHelperInstaller.install, uninstall: FanHelperInstaller.uninstall,
            apply: { try await connection.apply($0) }, disconnect: { connection.disconnect() }
        )
    }
}
