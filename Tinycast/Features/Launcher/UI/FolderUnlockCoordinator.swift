import AppKit
import LocalAuthentication
import SwiftUI

/// What a locked folder asks of its owner before it opens: Touch ID — which the system backs with the
/// Mac's own password — or the PIN set in App Folders. Whichever answers, nothing is remembered: the
/// unlock lasts for this run of the app only.
@MainActor
@Observable
final class FolderUnlockCoordinator {
    /// The folder being asked about, and why the last attempt failed. Both are the window's content.
    private(set) var folder: AppFolder?
    private(set) var failure: String?
    /// True while a system prompt is up, so the window can say what it is waiting on.
    private(set) var isAuthenticating = false

    @ObservationIgnored private let locks: FolderLockStore
    @ObservationIgnored private let activation: ActivationPolicy
    @ObservationIgnored private var pending: (() -> Void)?
    @ObservationIgnored private lazy var window = AppWindowController(
        title: String(localized: "Unlock Folder"), contentSize: FolderUnlockView.size,
        resizable: false, activation: activation, closesOnEscape: true,
        onClose: { [weak self] in self?.closed() })

    init(locks: FolderLockStore, activation: ActivationPolicy) {
        self.locks = locks
        self.activation = activation
    }

    /// A PIN exists to type; without one there is nothing to type, so Touch ID goes first.
    var pinAvailable: Bool { locks.hasPIN }

    /// Runs `action` now when the folder is open, and after unlocking when it is not.
    func open(_ folder: AppFolder, action: @escaping () -> Void) {
        guard locks.isLocked(folder), !locks.isOpen(folder) else { return action() }
        pending = action
        self.folder = folder
        failure = nil
        if locks.hasPIN {
            window.show { FolderUnlockView(coordinator: self) }
        } else {
            authenticateWithBiometrics()
        }
    }

    /// Touch ID, or the Mac's password when the raised prompt offers it — one policy covers both.
    func authenticateWithBiometrics() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            failure = String(
                localized: "Touch ID and the Mac’s password are both unavailable. Set a PIN in App Folders.")
            showWindow()
            return
        }
        isAuthenticating = true
        let reason = String(localized: "Unlock “\(folder?.name ?? "")”")
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                isAuthenticating = false
                guard success else {
                    failure = String(localized: "Not unlocked.")
                    showWindow()
                    return
                }
                succeeded()
            }
        }
    }

    func submitPIN(_ pin: String) {
        guard locks.verify(pin) else {
            failure = String(localized: "That PIN doesn’t match.")
            return
        }
        succeeded()
    }

    func cancel() {
        window.close()
    }

    /// Called from the Settings pane, where the folder behind the question is the one being edited.
    func confirm(_ folder: AppFolder, onSuccess: @escaping () -> Void) {
        open(folder, action: onSuccess)
    }

    private func showWindow() {
        window.show { FolderUnlockView(coordinator: self) }
    }

    private func succeeded() {
        guard let folder else { return }
        locks.markOpen(folder.id)
        let action = pending
        pending = nil
        self.folder = nil
        failure = nil
        window.close()
        action?()
    }

    private func closed() {
        folder = nil
        pending = nil
        failure = nil
        isAuthenticating = false
    }
}
