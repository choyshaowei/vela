import AppKit
import SwiftUI

/// Reports when the hosting window is on screen. `onAppear` isn't reliable for this, because SwiftUI keeps
/// menu bar panels and Settings alive after they close.
struct WindowVisibility: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context _: Context) -> ObserverView {
        ObserverView(onChange: onChange)
    }

    func updateNSView(_: ObserverView, context _: Context) {}

    final class ObserverView: NSView {
        private let onChange: @MainActor (Bool) -> Void

        init(onChange: @escaping @MainActor (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("init(coder:) is not used")
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            super.viewWillMove(toWindow: newWindow)
            NotificationCenter.default.removeObserver(self)
            guard let newWindow else { return onChange(false) }
            NotificationCenter.default.addObserver(
                self, selector: #selector(visibilityChanged),
                name: NSWindow.didChangeOcclusionStateNotification, object: newWindow
            )
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            visibilityChanged()
        }

        @objc private func visibilityChanged() {
            onChange(window?.occlusionState.contains(.visible) == true)
        }
    }
}
