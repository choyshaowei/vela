import AppKit
import Darwin
import Foundation
import Security
import VelaUI

/// Installs the root helper where only an administrator can change it. The launchd file names the exact copy of
/// Vela that may connect, so an ad-hoc signed Vela must update the helper after every new version.
@MainActor
struct FanHelperInstaller {
    static let serviceName = (Bundle.main.bundleIdentifier ?? "com.shaoweichoy.vela") + ".fanhelper"

    private static let bundled = Bundle.main.bundleURL.appending(path: "Contents/Helpers/VelaFanHelper")
    private static let folder = "/Library/PrivilegedHelperTools"
    private static let tool = "\(folder)/\(serviceName)"
    private static let launchdFile = "/Library/LaunchDaemons/\(serviceName).plist"

    static func state() -> FanControl.Helper {
        let files = FileManager.default
        guard files.fileExists(atPath: tool), files.fileExists(atPath: launchdFile) else { return .missing }
        let isCurrent = files.contentsEqual(atPath: tool, andPath: bundled.path)
            && files.contents(atPath: launchdFile) == (try? launchdConfiguration())
        return isCurrent ? .ready : .outdated
    }

    /// Root copies Vela first and checks that copy against the code that is running now. Files that were changed
    /// on disk, or are swapped during the installation, therefore never run as root.
    static func install() throws {
        let configuration = try launchdConfiguration().base64EncodedString()
        try runAsAdministrator("""
            dir=$(mktemp -d /var/root/vela.XXXXXX)
            trap 'rm -rf "$dir"' EXIT
            ditto --noqtn --norsrc --noextattr --noacl \(shellQuoted(Bundle.main.bundlePath)) "$dir/Vela.app"
            codesign --verify --deep --strict -R '=cdhash H"\(try runningCodeHash())"' "$dir/Vela.app"
            echo \(configuration) | base64 -D > "$dir/plist"
            launchctl bootout system/\(serviceName) 2> /dev/null || true
            [ -d \(folder) ] || install -d -o root -g wheel -m 755 \(folder)
            rm -f \(tool) \(launchdFile)
            install -o root -g wheel -m 755 "$dir/Vela.app/Contents/Helpers/VelaFanHelper" \(tool)
            install -o root -g wheel -m 644 "$dir/plist" \(launchdFile)
            launchctl enable system/\(serviceName)
            for attempt in 1 2 3 4 5 6; do
                if launchctl bootstrap system \(launchdFile); then exit 0; fi
                sleep 1
            done
            exit 1
            """, prompt: String(localized: "Vela wants to install its fan helper."))
    }

    static func uninstall() throws {
        try runAsAdministrator("""
            launchctl bootout system/\(serviceName) 2> /dev/null || true
            rm -f \(tool) \(launchdFile)
            """, prompt: String(localized: "Vela wants to remove its fan helper."))
    }

    private static func launchdConfiguration() throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: [
            "Label": serviceName,
            "Program": tool,
            "ProgramArguments": [tool, serviceName, try ownRequirement()],
            "MachServices": [serviceName: true],
            "KeepAlive": ["SuccessfulExit": false],
            "ThrottleInterval": 5,
            "ExitTimeOut": 20,
        ] as [String: Any], format: .xml, options: 0)
    }

    /// The kernel's record of this process, which changing the files on disk can't affect.
    private static func runningCodeHash() throws -> String {
        typealias CodeSigningCall = @convention(c) (pid_t, UInt32, UnsafeMutableRawPointer, Int) -> Int32
        let codeHashOperation: UInt32 = 5
        var hash = [UInt8](repeating: 0, count: 20)
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "csops"),
              unsafeBitCast(symbol, to: CodeSigningCall.self)(getpid(), codeHashOperation, &hash, hash.count) == 0
        else { throw FanHelperError.unsigned }
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    /// Describes this copy of Vela to the helper: its exact code when ad-hoc signed, or its developer otherwise.
    private static func ownRequirement() throws -> String {
        var code: SecCode?
        var staticCode: SecStaticCode?
        var requirement: SecRequirement?
        var text: CFString?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCheckValidity(code, [], nil) == errSecSuccess,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopyDesignatedRequirement(staticCode, [], &requirement) == errSecSuccess, let requirement,
              SecRequirementCopyString(requirement, [], &text) == errSecSuccess, let text
        else { throw FanHelperError.unsigned }
        return text as String
    }

    /// Shows the standard password dialog. It blocks the main thread, which AppleScript requires.
    private static func runAsAdministrator(_ script: String, prompt: String) throws {
        guard serviceName.wholeMatch(of: /[A-Za-z0-9.-]+/) != nil else { throw FanHelperError.unsigned }
        let command = "PATH=/usr/bin:/bin:/usr/sbin:/sbin; export PATH; umask 077; set -e\n" + script
        let source = "do shell script \(appleScriptQuoted(command)) "
            + "with prompt \(appleScriptQuoted(prompt)) with administrator privileges"
        var error: NSDictionary?
        NSApp.activate()
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        guard let error else { return }
        if error[NSAppleScript.errorNumber] as? Int == userCanceledErr { throw CancellationError() }
        throw FanHelperError.script(error[NSAppleScript.errorMessage] as? String ?? "")
    }

    private static func shellQuoted(_ text: String) -> String {
        "'" + text.replacing("'", with: "'\\''") + "'"
    }

    private static func appleScriptQuoted(_ text: String) -> String {
        "\"" + text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
    }
}

enum FanHelperError: LocalizedError {
    case unsigned
    case script(String)
    case unreachable

    var errorDescription: String? {
        switch self {
        case .unsigned: String(localized: "This copy of Vela has no valid signature, so it can't install the helper.")
        case .script(let message): String(localized: "The helper could not be changed. \(message)")
        case .unreachable: String(localized: "Vela can't reach its fan helper.")
        }
    }
}
