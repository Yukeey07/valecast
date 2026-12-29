import Foundation
import Testing

@testable import Tinycast

/// A folder's lock: what the PIN hashes to, and which folders this run of the app has opened.
@MainActor
@Suite struct FolderLockTests {
    @Test func aPINIsKeptAsASaltedHashAndMatchesOnlyItself() {
        let record = FolderPINHash.make("4821")
        #expect(record.salt.count == 16)
        #expect(!record.hash.isEmpty)
        #expect(FolderPINHash.matches("4821", record: record))
        #expect(!FolderPINHash.matches("4822", record: record))
        #expect(!FolderPINHash.matches("", record: record))
        #expect(!FolderPINHash.matches("48210", record: record))

        // The same PIN twice gives two different records, so the hash never leaks the digits.
        let again = FolderPINHash.make("4821")
        #expect(again.salt != record.salt)
        #expect(again.hash != record.hash)
        #expect(FolderPINHash.matches("4821", record: again))
    }

    @Test func theStoreSetsVerifiesAndRemovesAPIN() {
        let store = FolderLockStore(storage: InMemoryPINStorage())
        #expect(!store.hasPIN)
        #expect(!store.verify("1234"), "with no PIN set nothing verifies")

        #expect(store.setPIN("1234"))
        #expect(store.hasPIN)
        #expect(store.verify("1234"))
        #expect(!store.verify("1235"))

        #expect(store.setPIN("5678"))
        #expect(!store.verify("1234"), "a changed PIN retires the old one")
        #expect(store.verify("5678"))

        #expect(store.removePIN())
        #expect(!store.hasPIN)
        #expect(!store.verify("5678"))
    }

    @Test func aPINSurvivesIntoAStoreReadingTheSameStorage() {
        let storage = InMemoryPINStorage()
        let first = FolderLockStore(storage: storage)
        #expect(first.setPIN("90210"))

        let second = FolderLockStore(storage: storage)
        #expect(second.hasPIN)
        #expect(second.verify("90210"))
    }

    @Test func anEditingUnlockIsRememberedAndALockForgetsIt() {
        let store = FolderLockStore(storage: InMemoryPINStorage())
        let locked = AppFolder(name: "Private", alias: "private", isLocked: true)
        let open = AppFolder(name: "Public", alias: "public")

        #expect(!store.mayEdit(locked))
        #expect(store.isLocked(locked))
        #expect(!store.isLocked(open))
        #expect(store.mayEdit(open), "an unlocked folder needs no key to edit")

        store.grantEditing(locked.id)
        #expect(store.mayEdit(locked), "once opened in Settings, its contents stay visible for the run")
        store.revokeEditing(locked.id)
        #expect(!store.mayEdit(locked), "locking it again hides them at once")
    }

    @Test func aFolderStoredBeforeLocksExistedIsNotLocked() throws {
        let legacy = Data(
            #"[{"name":"dev","id":"9FFD490B-1F4B-419A-A731-986C880B20AF","alias":"dev","apps":[]}]"#.utf8)
        let folders = try JSONDecoder().decode([AppFolder].self, from: legacy)
        #expect(folders.count == 1)
        #expect(folders.first?.isLocked == false)
    }
}
