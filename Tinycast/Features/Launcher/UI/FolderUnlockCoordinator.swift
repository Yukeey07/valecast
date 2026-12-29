import AppKit
import LocalAuthentication
import SwiftUI

/// The question a locked folder asks, and the two ways to answer it. The challenge is a Valecast page,
/// never a system dialog: `present` hands the folder to whoever shows it — the palette, from the
/// launcher — and the Settings pane shows the same pad inline.
@MainActor
@Observable
final class FolderUnlockCoordinator {
    /// The folder being asked about, and why the last attempt failed. Both are the page's content.
    private(set) var folder: AppFolder?
    private(set) var failure: String?
    /// True while the system's own Touch ID prompt is up.
    private(set) var isAuthenticating = false

    @ObservationIgnored private let locks: FolderLockStore
    @ObservationIgnored private let present: (AppFolder) -> Void
    @ObservationIgnored private var pending: (() -> Void)?

    init(locks: FolderLockStore, present: @escaping (AppFolder) -> Void) {
        self.locks = locks
        self.present = present
    }

    /// A PIN exists to type; without one there is nothing to type, so Touch ID goes first.
    var pinAvailable: Bool { locks.hasPIN }

    /// What the launcher calls: an unlocked folder is answered at once, a locked one asks — every time.
    func open(_ folder: AppFolder, action: @escaping () -> Void) {
        guard locks.isLocked(folder) else { return action() }
        pending = action
        self.folder = folder
        failure = nil
        if locks.hasPIN {
            present(folder)
        } else {
            authenticate(with: folder) { [weak self] unlocked in
                guard unlocked else { return }
                self?.succeeded()
            }
        }
    }

    /// The page's PIN path: the four digits, checked against the record.
    func submitPIN(_ pin: String) {
        guard locks.verify(pin) else {
            failure = String(localized: "That PIN doesn't match.")
            return
        }
        succeeded()
    }

    /// Touch ID, or the Mac's password when the raised prompt offers it — one policy covers both.
    /// The answer arrives on the main actor; `then` runs either way.
    func authenticate(with folder: AppFolder, then: @escaping @MainActor (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            failure = String(
                localized: "Touch ID and the Mac's password are both unavailable. Set a PIN in App Folders.")
            then(false)
            return
        }
        isAuthenticating = true
        let name = folder.name.isEmpty ? folder.alias : folder.name
        let reason = String(localized: "Unlock “\(name)”")
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
            Task { @MainActor in
                self.isAuthenticating = false
                if !success { self.failure = String(localized: "Not unlocked.") }
                then(success)
            }
        }
    }

    /// The page's Touch ID button: the folder opens once the system says yes.
    func authenticateFromPage() {
        guard let folder else { return }
        authenticate(with: folder) { [weak self] unlocked in
            guard unlocked else { return }
            self?.succeeded()
        }
    }

    /// Leaving the page — Esc, or another screen pushed over it — drops the request with it.
    func cancel() {
        folder = nil
        pending = nil
        failure = nil
    }

    private func succeeded() {
        let action = pending
        cancel()
        action?()
    }
}
