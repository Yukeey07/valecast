import Foundation

/// Where a folder's PIN record lives. The app's implementation is the keychain; tests keep it in a
/// dictionary, so no test can touch — or leave anything in — the real keychain.
protocol FolderPINStorage: Sendable {
    func record() throws -> FolderPINHash.Record?
    func setRecord(_ record: FolderPINHash.Record?) throws
}

extension KeychainSecretStore: FolderPINStorage {
    /// The one account every PIN record is filed under: the app has a single PIN, not one per folder.
    static let folderPINAccount = UUID(uuidString: "6F12A9C4-6B4E-4F3A-9E1B-2C7D5A8E4F01")!

    func record() throws -> FolderPINHash.Record? {
        guard let stored = try secret(for: Self.folderPINAccount) else { return nil }
        return try? JSONDecoder().decode(FolderPINHash.Record.self, from: Data(stored.utf8))
    }

    func setRecord(_ record: FolderPINHash.Record?) throws {
        guard let record else { return try removeSecret(for: Self.folderPINAccount) }
        guard let encoded = String(bytes: try JSONEncoder().encode(record), encoding: .utf8) else {
            throw StoreError.invalidEncoding
        }
        try setSecret(encoded, for: Self.folderPINAccount)
    }
}

/// A keychain that never leaves memory, for tests and for a typed store to run against.
final class InMemoryPINStorage: FolderPINStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: FolderPINHash.Record?

    init(record: FolderPINHash.Record? = nil) {
        stored = record
    }

    func record() throws -> FolderPINHash.Record? {
        lock.withLock { stored }
    }

    func setRecord(_ record: FolderPINHash.Record?) throws {
        lock.withLock { stored = record }
    }
}
