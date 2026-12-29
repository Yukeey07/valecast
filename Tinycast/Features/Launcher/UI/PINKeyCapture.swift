import AppKit
import SwiftUI

/// Takes the keyboard for a code pad, so the code can be typed the moment it appears — no click first.
///
/// Focus alone is not enough: the palette hands focus around (its own field, its footer, the panel),
/// so an app-level key monitor is what actually gets the digits while this view is on screen. The view
/// still claims first responder, so Escape and Return keep reaching the panel.
struct PINKeyCapture: NSViewRepresentable {
    let onDigit: (Character) -> Void
    let onDelete: () -> Void

    func makeNSView(context: Context) -> KeyCatcherView {
        let view = KeyCatcherView()
        view.onDigit = onDigit
        view.onDelete = onDelete
        return view
    }

    func updateNSView(_ view: KeyCatcherView, context: Context) {
        view.onDigit = onDigit
        view.onDelete = onDelete
    }

    final class KeyCatcherView: NSView {
        var onDigit: ((Character) -> Void)?
        var onDelete: (() -> Void)?

        /// 51 is Delete, 117 is forward delete — both mean "one digit fewer".
        private static let deleteKeyCodes: Set<UInt16> = [51, 117]
        /// Escape, which stays with the panel: it is how the unlock page goes back.
        private static let escapeKeyCode: UInt16 = 53

        private var monitor: Any?
        private var keyObserver: (any NSObjectProtocol)?

        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else {
                teardown()
                return
            }
            installMonitor()
            claimFirstResponder()
            // The panel becomes key a moment after the page mounts; that is when the claim can stick.
            keyObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.claimFirstResponder() }
            }
        }

        /// Leaving the hierarchy takes the monitor with it: nothing here may outlive its screen.
        private func teardown() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            if let keyObserver { NotificationCenter.default.removeObserver(keyObserver) }
            keyObserver = nil
        }

        // MARK: - Keys

        /// A local monitor sees a key before the responder chain and before menu dispatch, which is the
        /// only place a screen that is not a text field can be sure of the digits.
        private func installMonitor() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, let window, event.window === window else { return event }
                // A real text field keeps its own typing: the Settings pane's PIN fields, say.
                guard !(window.firstResponder is NSTextView) else { return event }
                // A folded row's pad is still mounted; a hidden one must not eat anything.
                guard !isHiddenOrHasHiddenAncestor else { return event }
                if Self.deleteKeyCodes.contains(event.keyCode) {
                    guard onDelete != nil else { return event }
                    onDelete?()
                    return nil
                }
                if event.keyCode == Self.escapeKeyCode { return event }
                let digits = (event.charactersIgnoringModifiers ?? "").filter(\.isNumber)
                guard !digits.isEmpty else { return event }
                for digit in digits { onDigit?(digit) }
                return nil
            }
        }

        private func claimFirstResponder() {
            guard let window, window.isKeyWindow || window.isMainWindow else { return }
            guard window.firstResponder !== self else { return }
            window.makeFirstResponder(self)
        }

        /// Nothing here is clickable: the view exists only to hold the keyboard.
        override func mouseDown(with event: NSEvent) {}
    }
}
