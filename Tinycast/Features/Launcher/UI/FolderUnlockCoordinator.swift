import AppKit
import LocalAuthentication
import SwiftUI

/// The question a locked folder asks, and the two ways to answer it. The challenge is a Valecast page,
/// never a system dialog: `present` hands the folder to whoever shows it — the palette, from the
/// launcher — and the Settings pane shows the same pad inline.
///
/// The digits are taken by an app-level key monitor, installed the moment a request starts and removed
/// the moment it ends. A view in the palette's tree was never going to hear a key on this page: the
/// palette's hidden search field holds the first responder there, so the keys never reach a child.
@MainActor
@Observable
final class FolderUnlockCoordinator {
    /// The folder being asked about, why the last attempt failed, and what has been typed so far.
    private(set) var folder: AppFolder?
    private(set) var failure: String?
    private(set) var digits = ""
    /// True while the system's own Touch ID prompt is up.
    private(set) var isAuthenticating = false

    @ObservationIgnored private let locks: FolderLockStore
    @ObservationIgnored private let present: (AppFolder) -> Void
    @ObservationIgnored private var pending: (() -> Void)?
    @ObservationIgnored private var keyMonitor: Any?

    init(locks: FolderLockStore, present: @escaping (AppFolder) -> Void) {
        self.locks = locks
        self.present = present
    }

    /// A PIN exists to type; without one there is nothing to type, so Touch ID goes first.
    var pinAvailable: Bool { locks.hasPIN }

    /// What the launcher calls: an unlocked folder is answered at once, a locked one asks — every time.
    /// The Valecast page always comes first; the system's prompt waits for its own button.
    func open(_ folder: AppFolder, action: @escaping () -> Void) {
        guard locks.isLocked(folder) else { return action() }
        pending = action
        self.folder = folder
        failure = nil
        digits = ""
        startListening()
        present(folder)
    }

    /// The page's PIN path: the four digits, checked against the record.
    func submitPIN(_ pin: String) {
        guard locks.verify(pin) else {
            failure = String(localized: "That PIN doesn't match.")
            digits = ""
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
        digits = ""
        stopListening()
    }

    // MARK: - The keypad

    /// A local monitor sees a key before the responder chain and before menu dispatch, so the digits
    /// arrive whatever holds the responder. It only runs while a request is open, so nothing else in
    /// the app loses a key to it.
    private func startListening() {
        stopListening()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return handle(event)
        }
    }

    private func stopListening() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        let responder = event.window?.firstResponder.map { String(describing: type(of: $0)) }
        Self.debugLog(
            "key \(event.keyCode) chars=\(event.charactersIgnoringModifiers ?? "nil") "
                + "window=\(event.window?.title ?? "none") responder=\(responder ?? "nil")")
        // 51 and 117 are the two deletes; 53 is Escape, which goes back through the palette.
        if event.keyCode == 51 || event.keyCode == 117 {
            if !digits.isEmpty { digits.removeLast() }
            return nil
        }
        if event.keyCode == 53 { return event }
        let typed = (event.charactersIgnoringModifiers ?? "").filter(\.isNumber)
        guard !typed.isEmpty else { return event }
        for digit in typed {
            guard digits.count < FolderPINDots.length else { break }
            digits.append(digit)
        }
        Self.debugLog("digits now \(digits)")
        if digits.count == FolderPINDots.length { submitPIN(digits) }
        return nil
    }

    /// TEMPORARY, with the keypad's own log: `VALECAST_KEY_DEBUG=1` makes it write every key it sees to
    /// `/tmp/valecast-keys.log`, so a pad that stays empty can be told apart from keys that never land.
    static func debugLog(_ message: String) {
        guard ProcessInfo.processInfo.environment["VALECAST_KEY_DEBUG"] != nil else { return }
        NSLog("[valecast-keys] \(message)")
        let url = URL(fileURLWithPath: "/tmp/valecast-keys.log")
        let line = Data("\(Date().formatted(.iso8601)) \(message)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(line)
            try? handle.close()
        } else {
            try? line.write(to: url)
        }
    }

    private func succeeded() {
        let action = pending
        cancel()
        action?()
    }
}
