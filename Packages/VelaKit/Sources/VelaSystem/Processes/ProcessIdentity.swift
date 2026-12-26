import Darwin
import Foundation

/// Finds out what a process is, because the tools cut its name to 16 characters.
enum ProcessIdentity {
    static func path(of pid: Int32) -> String? {
        let capacity = 4 * Int(MAXPATHLEN)
        let path = String(unsafeUninitializedCapacity: capacity) { buffer in
            Int(max(proc_pidpath(pid, buffer.baseAddress, UInt32(capacity)), 0))
        }
        return path.isEmpty ? nil : path
    }

    /// Whether the process is still running and is not one of Vela's own tools, such as `top` itself.
    /// A tool that just exited can still be in the next table, when its parent is no longer known.
    static func isWorthListing(_ pid: Int32) -> Bool {
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size else { return false }
        return info.pbsi_ppid != UInt32(getpid())
    }

    /// Prefers the app name, then the executable name. An executable that does not match the command
    /// was started through a link or a script, and then the command says more.
    static func name(command: String, path: String?) -> String {
        guard let path else { return command }
        let parts = path.split(separator: "/")
        guard let executable = parts.last else { return command }
        if parts.count >= 4, parts[parts.count - 2] == "MacOS", parts[parts.count - 3] == "Contents" {
            let bundle = parts[parts.count - 4]
            if bundle.hasSuffix(".app") {
                return String(bundle.dropLast(4))
            }
        }
        let visible = command.trimmingCharacters(in: ["\u{FFFD}"])
        return executable.hasPrefix(visible) ? String(executable) : command
    }
}
