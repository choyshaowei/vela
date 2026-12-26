import Foundation
import Testing
@testable import VelaUI

@MainActor
struct LaunchAtLoginTests {
    @Test func turnsOnAndOff() {
        let system = FakeLoginItem()
        let launch = LaunchAtLogin(service: system.service)
        #expect(!launch.isOn)
        launch.isOn = true
        #expect(launch.status == .enabled)
        launch.isOn = false
        #expect(launch.status == .disabled)
        #expect(system.calls == ["register", "unregister"])
    }

    @Test func pendingApprovalStaysOnWithoutAnError() {
        let system = FakeLoginItem()
        system.statusAfterRegister = .requiresApproval
        system.error = CocoaError(.featureUnsupported)
        let launch = LaunchAtLogin(service: system.service)
        launch.isOn = true
        #expect(launch.status == .requiresApproval)
        #expect(launch.isOn)
        #expect(launch.errorMessage == nil)
        launch.openSystemSettings()
        #expect(system.calls == ["register", "open"])
    }

    @Test func failureShowsAnErrorUntilTheNextTry() {
        let system = FakeLoginItem()
        system.statusAfterRegister = .disabled
        system.error = CocoaError(.fileNoSuchFile)
        let launch = LaunchAtLogin(service: system.service)
        launch.isOn = true
        #expect(!launch.isOn)
        #expect(launch.errorMessage?.isEmpty == false)
        launch.refresh()
        #expect(launch.errorMessage != nil)

        system.error = nil
        system.statusAfterRegister = .enabled
        launch.isOn = true
        #expect(launch.isOn)
        #expect(launch.errorMessage == nil)
    }

    @Test func refreshFollowsChangesMadeInSystemSettings() {
        let system = FakeLoginItem()
        let launch = LaunchAtLogin(service: system.service)
        system.status = .enabled
        #expect(!launch.isOn)
        launch.refresh()
        #expect(launch.isOn)
        #expect(system.calls.isEmpty)
    }
}

/// Behaves like the login items of macOS, without changing the ones on this Mac.
@MainActor
private final class FakeLoginItem {
    var status = LaunchAtLogin.Status.disabled
    var statusAfterRegister = LaunchAtLogin.Status.enabled
    var error: (any Error)?
    var calls: [String] = []

    var service: LoginItemService {
        LoginItemService(
            status: { self.status },
            register: {
                self.calls.append("register")
                self.status = self.statusAfterRegister
                if let error = self.error { throw error }
            },
            unregister: {
                self.calls.append("unregister")
                self.status = .disabled
            },
            openSystemSettings: { self.calls.append("open") }
        )
    }
}
