import Foundation

/// What a file folder offers a launcher folder: the apps inside it, and the apps its Finder aliases
/// and symlinks point at. One level deep — a folder of aliases lists the aliases' apps, not a tree.
enum FolderContents {
    static func apps(inFolder path: String) -> [URL] {
        let folder = URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true)
        let items =
            (try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return
            items
            .compactMap(resolve)
            .filter { $0.pathExtension == "app" }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// An alias's target, a symlink's target, or the item itself. A dangling alias resolves to a path
    /// that no longer exists, which the caller's existence check drops.
    static func resolve(_ item: URL) -> URL? {
        let aliased = (try? URL(resolvingAliasFileAt: item, options: [.withoutUI])) ?? item
        return aliased.resolvingSymlinksInPath()
    }
}
