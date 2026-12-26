import Observation
import ServiceManagement

/// Controls whether Vela opens when the user logs in.
/// macOS owns this setting and the user can change it elsewhere, so call `refresh()` when the window becomes active.
@MainActor
@Observable
public final class LaunchAtLogin {
    public enum Status: Equatable, Sendable {
        case disabled, enabled
        /// Vela asked to launch at login, but the user must allow it in System Settings.
        case requiresApproval
    }

    public private(set) var status: Status
    public private(set) var errorMessage: String?

    /// True while approval is pending, so the switch shows what the user asked for.
    public var isOn: Bool {
        get { status != .disabled }
        set { setEnabled(newValue) }
    }

    @ObservationIgnored private let service: LoginItemService

    public init(service: LoginItemService = .mainApp) {
        self.service = service
        status = service.status()
    }

    public func refresh() {
        let current = service.status()
        guard current != status else { return }
        status = current
        errorMessage = nil
    }

    public func openSystemSettings() {
        service.openSystemSettings()
    }

    private func setEnabled(_ enabled: Bool) {
        errorMessage = nil
        do {
            try enabled ? service.register() : service.unregister()
            status = service.status()
        } catch {
            status = service.status()
            errorMessage = status == .requiresApproval ? nil : error.localizedDescription
        }
    }
}

/// The system calls behind `LaunchAtLogin`, replaceable so that tests and previews never change real login items.
@MainActor
public struct LoginItemService {
    public var status: () -> LaunchAtLogin.Status
    public var register: () throws -> Void
    public var unregister: () throws -> Void
    public var openSystemSettings: () -> Void

    public init(
        status: @escaping () -> LaunchAtLogin.Status, register: @escaping () throws -> Void,
        unregister: @escaping () throws -> Void, openSystemSettings: @escaping () -> Void
    ) {
        self.status = status
        self.register = register
        self.unregister = unregister
        self.openSystemSettings = openSystemSettings
    }

    /// macOS reports `notFound` for an app that has never been registered, so it counts as disabled.
    public static let mainApp = LoginItemService(
        status: {
            switch SMAppService.mainApp.status {
            case .enabled: .enabled
            case .requiresApproval: .requiresApproval
            case .notRegistered, .notFound: .disabled
            @unknown default: .disabled
            }
        },
        register: { try SMAppService.mainApp.register() },
        unregister: { try SMAppService.mainApp.unregister() },
        openSystemSettings: { SMAppService.openSystemSettingsLoginItems() }
    )

    /// Always reports the given status and changes nothing.
    public static func fixed(_ status: LaunchAtLogin.Status) -> LoginItemService {
        LoginItemService(status: { status }, register: {}, unregister: {}, openSystemSettings: {})
    }
}
