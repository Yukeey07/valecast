import AppKit
import SwiftUI

/// Takes the keyboard the moment it appears, so a code can be typed straight away — no click first.
///
/// The palette hides and defocuses its own field on a screen like the unlock page, which leaves the
/// first responder free for this view; the app's `AliasTextField` and shortcut recorder take the same
/// route for exactly the same reason.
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

        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // Deferred: the panel finishes making its own responder the first one just after we land.
            DispatchQueue.main.async { [weak self] in
                guard let self, let window else { return }
                window.makeFirstResponder(self)
            }
        }

        override func keyDown(with event: NSEvent) {
            if Self.deleteKeyCodes.contains(event.keyCode) {
                onDelete?()
                return
            }
            // Escape stays with the panel, which knows what going back means on this screen.
            if event.keyCode == 53 {
                super.keyDown(with: event)
                return
            }
            // Anything else is swallowed rather than passed on: `super` would beep at a stray letter.
            for character in event.charactersIgnoringModifiers ?? "" where character.isNumber {
                onDigit?(character)
            }
        }

        /// Nothing here is clickable: the view exists only to hold the keyboard.
        override func mouseDown(with event: NSEvent) {}
    }
}
