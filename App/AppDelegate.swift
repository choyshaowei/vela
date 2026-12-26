import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationDidFinishLaunching(_: Notification) {
        model.start()
    }

    func applicationWillTerminate(_: Notification) {
        model.sampler.stop()
    }

    /// Opening Vela again shows Settings, which is the only way in when macOS hides the menu bar item.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        NotificationCenter.default.post(name: .showSettings, object: nil)
        return false
    }
}
