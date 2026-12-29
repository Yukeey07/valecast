import AppKit
import SwiftUI

/// Launcher folders: a name, the alias the launcher answers to, and the apps the folder lists.
struct AppFoldersSettingsView: View {
    @Environment(FolderStore.self) private var store

    var body: some View {
        Form {
            let folders = store.folders
            if folders.isEmpty {
                Section {
                    Text("No folders yet. A folder is an alias that lists the apps you put in it.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            ForEach(folders) { folder in
                Section {
                    FolderTextRow(
                        title: String(localized: "Name"),
                        subtitle: String(localized: "What this folder is called here"),
                        placeholder: String(localized: "Name"), value: folder.name,
                        set: { store.setName(folder.id, to: $0) })
                    FolderTextRow(
                        title: String(localized: "Alias"),
                        subtitle: String(
                            localized: "Type this in the launcher to list the folder's apps"),
                        placeholder: String(localized: "Alias"), value: folder.alias, monospaced: true,
                        set: { store.setAlias(folder.id, to: $0) })
                    if folder.alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        SettingsRow(title: "No alias yet") {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        } trailing: {
                            Text("Type one to reach this folder in the launcher")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ForEach(folder.apps, id: \.self) { bundleID in
                        FolderAppRow(folder: folder, bundleID: bundleID)
                    }
                    ForEach(folder.folders, id: \.self) { path in
                        FolderSourceRow(folder: folder, path: path)
                    }
                    FolderAddRow(folder: folder)
                } header: {
                    Text(folder.name.isEmpty ? String(localized: "Untitled Folder") : folder.name)
                } footer: {
                    FolderFooter(folder: folder)
                }
            }
            Section {
                Button {
                    store.add()
                } label: {
                    Label("New Folder", systemImage: "plus")
                }
            }
        }
        .formStyle(.grouped)
        .releasesFocusOnOutsideClick()
    }
}

/// One line of a folder's footer: what to type, and what the folder is holding.
private struct FolderFooter: View {
    let folder: AppFolder

    var body: some View {
        let alias = folder.alias.trimmingCharacters(in: .whitespacesAndNewlines)
        let folders = folder.folders.count
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            if !alias.isEmpty {
                Text("Type “\(alias)” in the launcher to list these apps.")
            }
            if folders > 0 {
                Text(
                    folders == 1
                        ? "The apps and Finder aliases in that folder are listed too."
                        : "The apps and Finder aliases in those folders are listed too.")
            }
            if folder.apps.isEmpty, folders == 0 {
                Text("Nothing in this folder yet.")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

/// A text row whose value is committed as typed, the way an alias always has been.
private struct FolderTextRow: View {
    let title: String
    let subtitle: String
    let placeholder: String
    let value: String
    var monospaced = false
    let set: (String) -> Void

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            EmptyView()
        } trailing: {
            TextField(placeholder, text: binding)
                .textFieldStyle(.roundedBorder)
                .font(monospaced ? .body.monospaced() : .body)
                .frame(width: 180)
                .accessibilityLabel(Text(title))
        }
    }

    private var binding: Binding<String> {
        Binding(get: { value }, set: set)
    }
}

private struct FolderAppRow: View {
    let folder: AppFolder
    let bundleID: String

    @Environment(FolderStore.self) private var store
    @Environment(AppIndex.self) private var appIndex

    var body: some View {
        let app = AppPresentation.resolve(bundleID: bundleID, in: appIndex)
        SettingsRow(title: app.name) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: SettingsListMetrics.iconSize, height: SettingsListMetrics.iconSize)
        } trailing: {
            Button {
                store.move(bundleID, in: folder.id, by: -1)
            } label: {
                Image(systemName: "chevron.up")
            }
            .buttonStyle(.borderless)
            .disabled(folder.apps.first == bundleID)
            .accessibilityLabel("Move \(app.name) up")
            Button {
                store.move(bundleID, in: folder.id, by: 1)
            } label: {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(.borderless)
            .disabled(folder.apps.last == bundleID)
            .accessibilityLabel("Move \(app.name) down")
            Button {
                store.remove(bundleID, from: folder.id)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove \(app.name)")
        }
    }
}

/// A file folder whose apps join the folder: read when the folder is opened, so it stays current.
private struct FolderSourceRow: View {
    let folder: AppFolder
    let path: String

    @Environment(FolderStore.self) private var store

    var body: some View {
        SettingsRow(title: abbreviated) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                .resizable()
                .frame(width: SettingsListMetrics.iconSize, height: SettingsListMetrics.iconSize)
        } trailing: {
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Show in Finder")
            .accessibilityLabel("Show \(abbreviated) in Finder")
            Button {
                store.removeFolder(path, from: folder.id)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove \(abbreviated)")
        }
    }

    private var abbreviated: String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}

private struct FolderAddRow: View {
    let folder: AppFolder
    @Environment(FolderStore.self) private var store
    @State private var pickingApp = false

    var body: some View {
        SettingsRow(title: "Add") {
            EmptyView()
        } trailing: {
            Button("App…") {
                pickingApp = true
            }
            .popover(isPresented: $pickingApp, arrowEdge: .bottom) {
                AppPickerPopover(excluded: Set(folder.apps)) { bundleID in
                    store.add(bundleID, to: folder.id)
                    pickingApp = false
                }
            }
            Button("File Folder…") {
                addFileFolder()
            }
            .help("List the apps and Finder aliases inside a folder on disk")
        }
    }

    /// A file folder is stored as a path, so the folder lists whatever is in it right now.
    private func addFileFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Add")
        panel.message = String(localized: "Choose a folder whose apps should appear in this folder")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            store.addFolder(url.path, to: folder.id)
        }
    }
}
