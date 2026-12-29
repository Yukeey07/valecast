import SwiftUI

/// App folders: a named set of apps the launcher lists when its name is typed.
struct AppFoldersSettingsView: View {
    @Environment(FolderStore.self) private var store

    var body: some View {
        Form {
            let folders = store.folders
            if folders.isEmpty {
                Section {
                    Text("No folders yet. A folder is a name that lists the apps you put in it.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            ForEach(folders) { folder in
                Section {
                    FolderNameRow(folder: folder)
                    ForEach(folder.apps, id: \.self) { bundleID in
                        FolderAppRow(folder: folder, bundleID: bundleID)
                    }
                    FolderAddAppRow(folder: folder)
                } header: {
                    Text(folder.name.isEmpty ? String(localized: "Untitled Folder") : folder.name)
                } footer: {
                    if folder.apps.isEmpty {
                        Text("Type “\(folder.name)” in the launcher to list these apps.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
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

/// The folder's own name — what the launcher answers to.
private struct FolderNameRow: View {
    let folder: AppFolder
    @Environment(FolderStore.self) private var store

    var body: some View {
        SettingsRow(
            title: "Name", subtitle: "Typing this name in the launcher lists the folder's apps"
        ) {
            EmptyView()
        } trailing: {
            TextField("Name", text: binding)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)
                .accessibilityLabel("Folder name")
            Button(role: .destructive) {
                store.remove(folder.id)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete \(folder.name)")
        }
    }

    /// Committed as typed, like an alias: the store trims, and a name another folder holds is left to
    /// the first folder that has it.
    private var binding: Binding<String> {
        Binding(get: { folder.name }, set: { store.rename(folder.id, to: $0) })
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

private struct FolderAddAppRow: View {
    let folder: AppFolder
    @Environment(FolderStore.self) private var store
    @State private var picking = false

    var body: some View {
        SettingsRow(title: "Add an app") {
            EmptyView()
        } trailing: {
            Button("Add App…") {
                picking = true
            }
            .popover(isPresented: $picking, arrowEdge: .bottom) {
                AppPickerPopover(excluded: Set(folder.apps)) { bundleID in
                    store.add(bundleID, to: folder.id)
                    picking = false
                }
            }
        }
    }
}
