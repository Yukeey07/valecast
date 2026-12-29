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

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else {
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
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, event.window === window else { return event }
                if Self.deleteKeyCodes.contains(event.keyCode) {
                    guard onDelete != nil else { return event }
                    onDelete?()
                    return nil
                }
                let digits = (event.charactersIgnoringModifiers ?? "").filter(\.isNumber)
                guard !digits.isEmpty else { return event }
                for digit in digits { onDigit?(digit) }
                return nil
            }
        }
    }
}
