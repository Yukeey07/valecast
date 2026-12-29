import Foundation

/// The user's launcher folders, in the order Settings shows them and a query answers them.
@MainActor
@Observable
final class FolderStore {
    private static let defaultsKey = "appFolders"
    private let defaults: UserDefaults

    private(set) var folders: [AppFolder]
    /// `AppIndex` includes this in its result key, so a folder edit answers the next query.
    private(set) var revision = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        folders = Self.stored(in: defaults)
    }

    /// Adopts what the other process stored, without writing it back: the launcher and the Settings
    /// window are separate processes, and a folder made in one has to answer in the other.
    func reload() {
        let stored = Self.stored(in: defaults)
        guard stored != folders else { return }
        folders = stored
        revision &+= 1
    }

    private static func stored(in defaults: UserDefaults) -> [AppFolder] {
        guard let data = defaults.data(forKey: defaultsKey) else { return [] }
        return (try? JSONDecoder().decode([AppFolder].self, from: data)) ?? []
    }

    /// The folder a typed query opens, if one answers to it.
    func folder(answering query: String) -> AppFolder? {
        AppFolder.folder(answering: query, in: folders)
    }

    func folder(id: UUID) -> AppFolder? {
        folders.first { $0.id == id }
    }

    /// A new folder is named at once, but answers to nothing until it is given an alias.
    @discardableResult
    func add() -> AppFolder {
        var name = String(localized: "New Folder")
        var index = 2
        let taken = Set(folders.map { $0.name.lowercased() })
        while taken.contains(name.lowercased()) {
            name = String(localized: "New Folder \(index)")
            index += 1
        }
        let folder = AppFolder(name: name)
        folders.append(folder)
        commit()
        return folder
    }

    func setName(_ id: UUID, to name: String) {
        update(id) { $0.name = name }
    }

    func setAlias(_ id: UUID, to alias: String) {
        update(id) { $0.alias = alias }
    }

    /// Locking is the safe direction, so it needs no confirmation; the unlock happens in the launcher.
    func setLocked(_ id: UUID, locked: Bool) {
        update(id) { $0.isLocked = locked }
    }

    func remove(_ id: UUID) {
        guard folders.contains(where: { $0.id == id }) else { return }
        folders.removeAll { $0.id == id }
        commit()
    }

    func add(_ bundleID: String, to id: UUID) {
        update(id) { folder in
            guard !folder.apps.contains(bundleID) else { return }
            folder.apps.append(bundleID)
        }
    }

    func remove(_ bundleID: String, from id: UUID) {
        update(id) { $0.apps.removeAll { $0 == bundleID } }
    }

    /// A file folder joins the list; its contents are read when the folder is opened, so it stays
    /// current as apps come and go inside it.
    func addFolder(_ path: String, to id: UUID) {
        update(id) { folder in
            guard !folder.folders.contains(path) else { return }
            folder.folders.append(path)
        }
    }

    func removeFolder(_ path: String, from id: UUID) {
        update(id) { $0.folders.removeAll { $0 == path } }
    }

    /// Moves one app by one place, which is all the pane's arrows ask for.
    func move(_ bundleID: String, in id: UUID, by offset: Int) {
        update(id) { folder in
            guard let from = folder.apps.firstIndex(of: bundleID) else { return }
            let to = min(max(0, from + offset), folder.apps.count - 1)
            guard to != from else { return }
            folder.apps.remove(at: from)
            folder.apps.insert(bundleID, at: to)
        }
    }

    /// The whole set, as an import hands it over; the same rules apply as when typing.
    func replace(_ new: [AppFolder]) {
        folders = AppFolder.usable(new)
        commit()
    }

    private func update(_ id: UUID, _ change: (inout AppFolder) -> Void) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        var folder = folders[index]
        change(&folder)
        guard folder != folders[index] else { return }
        folders[index] = folder
        commit()
    }

    private func commit() {
        revision &+= 1
        guard let data = try? JSONEncoder().encode(folders) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
