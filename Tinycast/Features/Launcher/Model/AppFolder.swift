import Foundation

/// A launcher folder: a name, the alias it answers to, and the apps it holds — the ones picked for it,
/// and the apps inside any file folders it points at.
struct AppFolder: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    /// What Settings calls the folder. A label only — it never answers a query.
    var name: String
    /// What the launcher answers to: this whole alias, typed. Empty means unreachable.
    var alias: String
    /// Chosen apps, by bundle ID, in the order the folder lists them.
    var apps: [String]
    /// File folders on disk whose apps and Finder aliases join the folder.
    var folders: [String]
    /// Locked folders ask for Touch ID or the PIN before their page opens or their contents are shown.
    var isLocked: Bool

    init(
        id: UUID = UUID(), name: String, alias: String = "", apps: [String] = [], folders: [String] = [],
        isLocked: Bool = false
    ) {
        self.id = id
        self.name = name
        self.alias = alias
        self.apps = apps
        self.folders = folders
        self.isLocked = isLocked
    }

    /// A folder stored before aliases existed answered to its name, so that becomes its alias; one
    /// stored before file folders simply has none. Written by hand for that migration alone.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        alias = try container.decodeIfPresent(String.self, forKey: .alias) ?? name
        apps = try container.decodeIfPresent([String].self, forKey: .apps) ?? []
        folders = try container.decodeIfPresent([String].self, forKey: .folders) ?? []
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
    }
}

extension AppFolder {
    /// The row id a folder's launcher entry carries: a folder is not a file, so it names itself.
    static func entryID(_ id: UUID) -> String { "folder:\(id.uuidString)" }

    static func id(fromEntryID entryID: String) -> UUID? {
        let prefix = "folder:"
        guard entryID.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(entryID.dropFirst(prefix.count)))
    }

    /// Folders as the launcher and the pane read them: the alias is what makes a folder reachable, so
    /// one without it is dropped, and an alias another folder already holds is left to the folder that
    /// had it first — "which folder does this query open" is never a coin toss.
    static func usable(_ folders: [AppFolder]) -> [AppFolder] {
        var taken = Set<String>()
        return folders.compactMap { folder in
            let alias = folder.alias.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !alias.isEmpty, taken.insert(alias.lowercased()).inserted else { return nil }
            var clean = folder
            clean.alias = alias
            clean.name = folder.name.trimmingCharacters(in: .whitespacesAndNewlines)
            clean.apps = folder.apps.unique()
            clean.folders = folder.folders.unique()
            return clean
        }
    }

    /// The folder a typed query opens: the whole alias, case- and whitespace-insensitively.
    static func folder(answering query: String, in folders: [AppFolder]) -> AppFolder? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return nil }
        return usable(folders).first { $0.alias.lowercased() == needle }
    }
}

extension Array where Element == String {
    /// Order-preserving dedupe.
    func unique() -> [String] {
        var seen = Set<String>()
        return filter { seen.insert($0).inserted }
    }
}
