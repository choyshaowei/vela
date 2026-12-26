import AppKit
import Darwin
import VelaCore
import VelaUI

extension AppModel {
    var panelActions: PanelActions {
        PanelActions(
            openSettings: { NotificationCenter.default.post(name: .showSettings, object: nil) },
            quit: { NSApp.terminate(nil) },
            openActivityMonitor: {
                let url = URL(filePath: "/System/Applications/Utilities/Activity Monitor.app")
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            },
            eject: { [sampler] volume in
                try await Self.eject(volume.url)
                await sampler.refreshVolumes()
            },
            revealProcess: { process in
                guard let path = process.path else { return }
                NSWorkspace.shared.activateFileViewerSelecting([Self.bundleURL(for: path)])
            },
            terminateProcess: { process, force in try Self.terminate(process, force: force) },
            setFanPolicy: { [settings] in settings.settings.fanPolicy = $0 }
        )
    }

    /// Ejecting blocks until the disk is idle, so it must not run on the main actor.
    @concurrent
    private static func eject(_ url: URL) async throws {
        try NSWorkspace.shared.unmountAndEjectDevice(at: url)
    }

    /// Stops a process only if its ID still belongs to the same program, because macOS reuses IDs.
    private static func terminate(_ process: ProcessReading, force: Bool) throws {
        guard process.pid > 1, let path = process.path, path == currentPath(of: process.pid) else {
            throw TerminationError.notRunning(process.name)
        }
        let isAccepted = if let app = NSRunningApplication(processIdentifier: process.pid) {
            force ? app.forceTerminate() : app.terminate()
        } else {
            kill(process.pid, force ? SIGKILL : SIGTERM) == 0
        }
        if !isAccepted { throw TerminationError.notAllowed(process.name) }
    }

    private static func currentPath(of pid: Int32) -> String? {
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(decoding: buffer.prefix(Int(length)), as: UTF8.self) : nil
    }

    /// Finder should select the app itself, not the executable buried inside it.
    private static func bundleURL(for path: String) -> URL {
        guard let range = path.range(of: ".app/") else { return URL(filePath: path) }
        return URL(filePath: String(path[..<range.lowerBound]) + ".app")
    }
}

private enum TerminationError: LocalizedError {
    case notRunning(String)
    case notAllowed(String)

    var errorDescription: String? {
        switch self {
        case .notRunning(let name): String(localized: "\(name) is no longer running.")
        case .notAllowed(let name): String(localized: "macOS did not let Vela quit \(name).")
        }
    }
}
