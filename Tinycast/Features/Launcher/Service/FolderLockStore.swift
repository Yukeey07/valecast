import Foundation

/// Which folders are locked, which of them this session has opened, and the PIN that opens them.
/// Unlocking is never persisted: quitting the app relocks everything that is locked.
@MainActor
@Observable
final class FolderLockStore {
    private static let scope = "folder-lock-pin"

    private let storage: any FolderPINStorage
    /// Folders opened since the app started; a lock, an edit or a quit takes them back out.
    private(set) var unlocked: Set<UUID> = []
    private(set) var pinRecord: FolderPINHash.Record?
    /// `AppIndex` includes this in its result key, so an unlock re-answers the very next query.
    private(set) var revision = 0

    init(storage: (any FolderPINStorage)? = nil) {
        self.storage = storage ?? KeychainSecretStore(scope: Self.scope)
        pinRecord = (try? self.storage.record()) ?? nil
    }

    /// Reloads from the keychain, for the one-time case where another process set the PIN.
    func reload() {
        let stored = (try? storage.record()) ?? pinRecord
        guard stored != pinRecord else { return }
        pinRecord = stored
        revision &+= 1
    }

    var hasPIN: Bool { pinRecord != nil }

    func isLocked(_ folder: AppFolder) -> Bool { folder.isLocked }

    /// A folder asks before it opens: unlocked folders always answer yes.
    func isOpen(_ folder: AppFolder) -> Bool {
        !folder.isLocked || unlocked.contains(folder.id)
    }

    func markOpen(_ id: UUID) {
        guard unlocked.insert(id).inserted else { return }
        revision &+= 1
    }

    /// Locking forgets the session's unlock, so the next open asks again.
    func forget(_ id: UUID) {
        guard unlocked.remove(id) != nil else { return }
        revision &+= 1
    }

    // MARK: - The PIN

    /// Verifies against the stored record; a PIN is never compared as text.
    func verify(_ pin: String) -> Bool {
        guard let pinRecord else { return false }
        return FolderPINHash.matches(pin, record: pinRecord)
    }

    /// Setting a PIN replaces the record — and every folder it was guarding stays locked.
    @discardableResult
    func setPIN(_ pin: String) -> Bool {
        let record = FolderPINHash.make(pin)
        do {
            try storage.setRecord(record)
            pinRecord = record
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    func removePIN() -> Bool {
        do {
            try storage.setRecord(nil)
            pinRecord = nil
            return true
        } catch {
            return false
        }
    }
}
