import Foundation
import Testing

@testable import Tinycast

/// Folders are the launcher's own name → apps list: a query that is exactly the name lists what the
/// folder holds, and the store keeps that list in order and on disk.
@MainActor
@Suite struct AppFolderTests {
    @Test func aQueryAnswersTheFolderThatOwnsItsName() {
        let folders = [
            AppFolder(name: "dev", apps: ["com.apple.dt.Xcode"]),
            AppFolder(name: "Games", apps: ["com.unity3d.UnityHub"]),
        ]
        #expect(AppFolder.folder(named: "dev", in: folders)?.name == "dev")
        #expect(AppFolder.folder(named: " DEV ", in: folders)?.name == "dev")
        #expect(AppFolder.folder(named: "Games", in: folders)?.name == "Games")
        // Only the whole name opens a folder: a prefix is an ordinary search.
        #expect(AppFolder.folder(named: "de", in: folders) == nil)
        #expect(AppFolder.folder(named: "", in: folders) == nil)
        #expect(AppFolder.folder(named: "   ", in: folders) == nil)
    }

    @Test func unnamedFoldersAndRepeatedNamesAreDropped() {
        let folders = [
            AppFolder(name: "  ", apps: ["a"]),
            AppFolder(name: "dev", apps: ["a", "a", "b"]),
            AppFolder(name: "DEV", apps: ["c"]),
        ]
        let usable = AppFolder.usable(folders)
        #expect(usable.count == 1, "only the named, first-of-its-name folder survives")
        #expect(usable.first?.name == "dev")
        #expect(usable.first?.apps == ["a", "b"], "an app appears once, in the order it was added")
    }

    @Test func theStoreKeepsItsOrderAndComesBackFromDisk() {
        let scratch = try? ScratchDefaults("app-folders")
        let defaults = scratch?.defaults ?? .standard
        let store = FolderStore(defaults: defaults)

        let folder = store.add()
        #expect(store.folders.count == 1)
        #expect(!folder.name.isEmpty, "a new folder is named at once, so it is usable")

        store.rename(folder.id, to: "dev")
        store.add("com.apple.dt.Xcode", to: folder.id)
        store.add("com.apple.dt.Xcode", to: folder.id)
        store.add("com.google.Chrome", to: folder.id)
        #expect(
            store.folder(id: folder.id)?.apps == ["com.apple.dt.Xcode", "com.google.Chrome"],
            "adding twice does not repeat an app")

        store.move("com.google.Chrome", in: folder.id, by: -1)
        #expect(store.folder(id: folder.id)?.apps.first == "com.google.Chrome")
        store.move("com.google.Chrome", in: folder.id, by: -1)
        #expect(store.folder(id: folder.id)?.apps.first == "com.google.Chrome", "the first place holds")

        let reloaded = FolderStore(defaults: defaults)
        #expect(reloaded.folders == store.folders, "what one store writes, the next reads")

        store.remove("com.google.Chrome", from: folder.id)
        #expect(store.folder(id: folder.id)?.apps == ["com.apple.dt.Xcode"])
        store.remove(folder.id)
        #expect(store.folders.isEmpty)

        if let scratch { scratch.defaults.removePersistentDomain(forName: scratch.name) }
    }

    @Test func aSecondFolderNeverSharesTheFirstOnesName() {
        let scratch = try? ScratchDefaults("app-folders-names")
        let defaults = scratch?.defaults ?? .standard
        let store = FolderStore(defaults: defaults)

        let first = store.add()
        let second = store.add()
        #expect(first.name != second.name, "two folders cannot answer to one query")
        #expect(AppFolder.folder(named: second.name, in: store.folders)?.id == second.id)

        if let scratch { scratch.defaults.removePersistentDomain(forName: scratch.name) }
    }
}
