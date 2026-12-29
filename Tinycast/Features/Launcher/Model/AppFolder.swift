import Foundation

/// A named set of apps: typing the folder's name in the launcher lists exactly these, in this order.
struct AppFolder: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var name: String
    /// Bundle IDs, in the order the folder shows them.
    var apps: [String]

    init(id: UUID = UUID(), name: String, apps: [String] = []) {
        self.id = id
        self.name = name
        self.apps = apps
    }
}

extension AppFolder {
    /// Folders as the launcher and the pane read them: named, trimmed, and free of repeats. A name
    /// another folder already holds is dropped, so "which folder does this query open" is never a
    /// coin toss; only the first folder keeps it.
    static func usable(_ folders: [AppFolder]) -> [AppFolder] {
        var taken = Set<String>()
        return folders.compactMap { folder in
            let name = folder.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, taken.insert(name.lowercased()).inserted else { return nil }
            var clean = folder
            clean.name = name
            clean.apps = folder.apps.unique()
            return clean
        }
    }

    /// The folder a typed query opens: the whole name, case- and whitespace-insensitively.
    static func folder(named query: String, in folders: [AppFolder]) -> AppFolder? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return nil }
        return usable(folders).first { $0.name.lowercased() == needle }
    }
}

extension Array where Element == String {
    /// Order-preserving dedupe.
    func unique() -> [String] {
        var seen = Set<String>()
        return filter { seen.insert($0).inserted }
    }
}
