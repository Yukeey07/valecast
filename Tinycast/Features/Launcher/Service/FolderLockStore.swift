import Foundation

/// Which folders are locked, the PIN that opens them, and the folders this run has opened *for
/// editing* in Settings. The launcher never remembers an unlock: opening a locked folder asks every
/// time, and quitting relocks everything.
@MainActor
@Observable
final class FolderLockStore {
    private static let scope = "folder-lock-pin"

    private let storage: any FolderPINStorage
    /// Folders unlocked for the Settings pane only; the launcher's own gate always asks.
    private(set) var editing: Set<UUID> = []
    private(set) var pinRecord: FolderPINHash.Record?
    /// `AppIndex` includes this in its result key, so a change re-answers the very next query.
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

    /// Settings may show a locked folder's contents once they have been opened here; the launcher may not.
    func mayEdit(_ folder: AppFolder) -> Bool {
        !folder.isLocked || editing.contains(folder.id)
    }

    func grantEditing(_ id: UUID) {
        guard editing.insert(id).inserted else { return }
        revision &+= 1
    }

    /// Locking the folder again, or quitting, forgets the editing unlock.
    func revokeEditing(_ id: UUID) {
        guard editing.remove(id) != nil else { return }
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
