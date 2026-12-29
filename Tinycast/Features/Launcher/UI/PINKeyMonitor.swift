import AppKit
import SwiftUI

/// Takes the keypad for a screen that is not a text field.
///
/// A local monitor sees a key before the responder chain and before menu dispatch, so this works no
/// matter which view the palette has made first responder — which is exactly the problem on the unlock
/// page, where the hidden search field holds the responder and a child view never hears a key. It only
/// ever acts on events for its own window, so a pad in the Settings pane and one in the palette can't
/// answer each other's typing.
struct PINKeyMonitor: NSViewRepresentable {
    let onDigit: (Character) -> Void
    let onDelete: () -> Void

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView()
        view.onDigit = onDigit
        view.onDelete = onDelete
        return view
    }

    func updateNSView(_ view: MonitorView, context: Context) {
        view.onDigit = onDigit
        view.onDelete = onDelete
    }

    final class MonitorView: NSView {
        var onDigit: ((Character) -> Void)?
        var onDelete: (() -> Void)?

        /// 51 is Delete, 117 is forward delete — both mean "one digit fewer".
        private static let deleteKeyCodes: Set<UInt16> = [51, 117]

        private var monitor: Any?

        /// TEMPORARY: `VALECAST_KEY_DEBUG=1` in the environment logs every key this monitor sees, so a
        /// keypad that stays empty can be told apart from keys that never arrive. Remove with the log.
        private static var debugEnabled: Bool {
            ProcessInfo.processInfo.environment["VALECAST_KEY_DEBUG"] != nil
        }

        private static func log(_ message: String) {
            guard debugEnabled else { return }
            NSLog("[valecast-keys] \(message)")
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else {
                Self.log("monitor view left its window")
                teardown()
                return
            }
            installMonitor(for: window)
        }

        /// Leaving the hierarchy takes the monitor with it: nothing here outlives its screen.
        private func teardown() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        private func installMonitor(for window: NSWindow) {
            guard monitor == nil else { return }
            Self.log("monitor installed in '\(window.title)' (key=\(window.isKeyWindow))")
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                let mine = event.window === window
                let responder = event.window?.firstResponder.map { String(describing: type(of: $0)) }
                Self.log(
                    "key \(event.keyCode) chars=\(event.charactersIgnoringModifiers ?? "nil") "
                        + "mine=\(mine) responder=\(responder ?? "nil")")
                guard mine else { return event }
                if Self.deleteKeyCodes.contains(event.keyCode) {
                    guard onDelete != nil else { return event }
                    onDelete?()
                    return nil
                }
                let digits = (event.charactersIgnoringModifiers ?? "").filter(\.isNumber)
                guard !digits.isEmpty else { return event }
                Self.log("taking \(digits)")
                for digit in digits { onDigit?(digit) }
                return nil
            }
        }
    }
}
