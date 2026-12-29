import Foundation
import Testing

@testable import Tinycast

/// Folders are the launcher's own alias → apps list: a query that is exactly the alias lists what the
/// folder holds, and the store keeps that list in order and on disk.
@MainActor
@Suite struct AppFolderTests {
    @Test func aQueryAnswersTheFolderWhoseAliasItIs() {
        let folders = [
            AppFolder(name: "Dev tools", alias: "dev", apps: ["com.apple.dt.Xcode"]),
            AppFolder(name: "Games", alias: "Games", apps: ["com.unity3d.UnityHub"]),
        ]
        #expect(AppFolder.folder(answering: "dev", in: folders)?.name == "Dev tools")
        #expect(AppFolder.folder(answering: " DEV ", in: folders)?.name == "Dev tools")
        #expect(AppFolder.folder(answering: "Games", in: folders)?.name == "Games")
        // The name is a label here, never a query.
        #expect(AppFolder.folder(answering: "Dev tools", in: folders) == nil)
        // Only the whole alias opens a folder: a prefix is an ordinary search.
        #expect(AppFolder.folder(answering: "de", in: folders) == nil)
        #expect(AppFolder.folder(answering: "", in: folders) == nil)
        #expect(AppFolder.folder(answering: "   ", in: folders) == nil)
    }

    @Test func foldersWithoutAnAliasAndRepeatedAliasesAreDropped() {
        let folders = [
            AppFolder(name: "Not reachable"),
            AppFolder(name: "Dev", alias: "dev", apps: ["a", "a", "b"], folders: ["/tmp", "/tmp"]),
            AppFolder(name: "Second dev", alias: "DEV", apps: ["c"]),
        ]
        let usable = AppFolder.usable(folders)
        #expect(usable.count == 1, "only a folder with an alias, first of its alias, survives")
        #expect(usable.first?.name == "Dev")
        #expect(usable.first?.apps == ["a", "b"], "an app appears once, in the order it was added")
        #expect(usable.first?.folders == ["/tmp"], "a file folder is listed once")
    }

    @Test func theStoreKeepsItsOrderAndComesBackFromDisk() {
        let scratch = try? ScratchDefaults("app-folders")
        let defaults = scratch?.defaults ?? .standard
        let store = FolderStore(defaults: defaults)

        let folder = store.add()
        #expect(store.folders.count == 1)
        #expect(!folder.name.isEmpty, "a new folder is named at once")
        #expect(folder.alias.isEmpty, "but it answers to nothing until it is given an alias")

        store.setName(folder.id, to: "Dev tools")
        store.setAlias(folder.id, to: "dev")
        store.add("com.apple.dt.Xcode", to: folder.id)
        store.add("com.apple.dt.Xcode", to: folder.id)
        store.add("com.google.Chrome", to: folder.id)
        store.addFolder("/tmp", to: folder.id)
        store.addFolder("/tmp", to: folder.id)
        #expect(
            store.folder(id: folder.id)?.apps == ["com.apple.dt.Xcode", "com.google.Chrome"],
            "adding twice does not repeat an app")
        #expect(store.folder(id: folder.id)?.folders == ["/tmp"])

        store.move("com.google.Chrome", in: folder.id, by: -1)
        #expect(store.folder(id: folder.id)?.apps.first == "com.google.Chrome")
        store.move("com.google.Chrome", in: folder.id, by: -1)
        #expect(store.folder(id: folder.id)?.apps.first == "com.google.Chrome", "the first place holds")

        let reloaded = FolderStore(defaults: defaults)
        #expect(reloaded.folders == store.folders, "what one store writes, the next reads")
        #expect(reloaded.folder(answering: "dev")?.id == folder.id, "the alias survives the round trip")

        store.remove("com.google.Chrome", from: folder.id)
        store.removeFolder("/tmp", from: folder.id)
        #expect(store.folder(id: folder.id)?.apps == ["com.apple.dt.Xcode"])
        #expect(store.folder(id: folder.id)?.folders.isEmpty == true)
        store.remove(folder.id)
        #expect(store.folders.isEmpty)

        if let scratch { scratch.defaults.removePersistentDomain(forName: scratch.name) }
    }

    /// The other process' edits: a folder made in Settings has to answer in the launcher.
    @Test func aStoreAdoptsWhatTheOtherProcessWrote() {
        let scratch = try? ScratchDefaults("app-folders-reload")
        let defaults = scratch?.defaults ?? .standard
        let launcher = FolderStore(defaults: defaults)
        let settings = FolderStore(defaults: defaults)

        let folder = settings.add()
        settings.setAlias(folder.id, to: "dev")
        #expect(launcher.folder(answering: "dev") == nil, "nothing until it is told to re-read")

        launcher.reload()
        #expect(launcher.folder(answering: "dev")?.id == folder.id)
        #expect(launcher.revision > 0, "a re-read is a change the index can key on")

        if let scratch { scratch.defaults.removePersistentDomain(forName: scratch.name) }
    }

    /// The row a folder answers with points back at the folder, whatever its id is.
    @Test func aFolderRowIdRoundTrips() {
        let folder = AppFolder(name: "Dev tools", alias: "dev")
        #expect(AppFolder.id(fromEntryID: AppFolder.entryID(folder.id)) == folder.id)
        #expect(AppFolder.id(fromEntryID: "command:open-in-browser") == nil)
        #expect(AppFolder.id(fromEntryID: "folder:not-a-uuid") == nil)
    }

    /// A folder's row names its shortcut, and the shortcut finds the folder again.
    @Test func aFolderRowNamesItsShortcut() {
        let folder = AppFolder(name: "Dev tools", alias: "dev")
        let action = HotKeyAction(entryID: AppFolder.entryID(folder.id))
        #expect(action == .folder(id: folder.id))
        #expect(action?.entryID == AppFolder.entryID(folder.id))
        #expect(action?.defaultsKey == "hotkey.folder." + folder.id.uuidString.lowercased())
    }

    /// A folder stored before aliases existed answered to its name: it keeps working, under that alias.
    @Test func aFolderStoredBeforeAliasesAnsweredToItsName() throws {
        let legacy = Data(
            #"[{"name":"dev","id":"9FFD490B-1F4B-419A-A731-986C880B20AF","apps":["com.superlogical.rex"]}]"#
                .utf8)
        let folders = try JSONDecoder().decode([AppFolder].self, from: legacy)
        #expect(folders.count == 1)
        #expect(folders.first?.alias == "dev", "the name it answered to becomes its alias")
        #expect(folders.first?.apps == ["com.superlogical.rex"])
        #expect(folders.first?.folders.isEmpty == true, "a folder stored before file folders has none")
        #expect(AppFolder.folder(answering: "dev", in: folders)?.name == "dev")
    }

    /// A file folder offers its apps and what its Finder aliases point at — nothing else.
    @Test func aFileFolderOffersItsAppsAndWhatItsAliasesPointAt() throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "folder-contents-\(UUID().uuidString)")
        let source = root.appending(path: "dev apps", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let direct = source.appending(path: "Direct.app", directoryHint: .isDirectory)
        let elsewhere = root.appending(path: "Elsewhere.app", directoryHint: .isDirectory)
        try writeApp(at: direct)
        try writeApp(at: elsewhere)
        try FileManager.default.createSymbolicLink(
            at: source.appending(path: "Linked.app"), withDestinationURL: elsewhere)
        try Data("notes".utf8).write(to: source.appending(path: "notes.txt"))
        try Data().write(to: source.appending(path: ".hidden.app"))

        let apps = FolderContents.apps(inFolder: source.path)
        #expect(
            apps.map(\.lastPathComponent) == ["Direct.app", "Elsewhere.app"],
            "apps only, in name order: the link resolves to the app it points at, hidden files and plain files are skipped")
        #expect(FolderContents.apps(inFolder: root.appending(path: "nope").path).isEmpty)
    }

    private func writeApp(at url: URL) throws {
        let name = url.deletingPathExtension().lastPathComponent
        let contents = url.appending(path: "Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let plist: [String: Any] = [
            "CFBundleIdentifier": "com.example.\(name.lowercased())",
            "CFBundleName": name,
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": "1.0",
            "CFBundleExecutable": "Fixture",
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: contents.appending(path: "Info.plist"))
    }
}
