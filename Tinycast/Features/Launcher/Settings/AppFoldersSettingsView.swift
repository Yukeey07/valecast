import AppKit
import SwiftUI

/// Launcher folders, set up the way the Applications pane sets up an app: one line per folder carrying
/// its alias, its shortcut and the checkbox that hides it, with the folder's contents folded away.
struct AppFoldersSettingsView: View {
    @Environment(FolderStore.self) private var store
    @State private var expanded: Set<UUID> = []

    var body: some View {
        Form {
            let folders = store.folders
            Section {
                if folders.isEmpty {
                    Text("No folders yet. A folder is an alias that lists the apps you put in it.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                ForEach(folders) { folder in
                    DisclosureGroup(isExpanded: expansion(folder.id)) {
                        FolderContentsRows(folder: folder)
                    } label: {
                        LauncherFolderRow(folder: folder)
                    }
                }
                Button {
                    store.add()
                } label: {
                    Label("New Folder", systemImage: "plus")
                }
            } header: {
                SettingsSectionHeader(SettingsAnchor.appFoldersFolders)
            } footer: {
                Text("Type a folder's alias in the launcher to open its page.")
            }
            Section {
                FolderPINRows()
            } header: {
                Text("Unlock PIN")
            } footer: {
                Text(
                    "A locked folder opens with Touch ID or the Mac's password; a PIN is the way in when neither is to hand."
                )
            }
        }
        .formStyle(.grouped)
        .releasesFocusOnOutsideClick()
    }

    /// Folders open folded, so the pane reads as one line each until a folder is asked about.
    private func expansion(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(id) },
            set: { open in
                if open {
                    expanded.insert(id)
                } else {
                    expanded.remove(id)
                }
            })
    }
}

/// One folder's line: the launcher's own row — icon, name, alias, shortcut, "show in search" — with
/// the trash that removes it. Every control on it is the one the Applications pane uses.
private struct LauncherFolderRow: View {
    let folder: AppFolder

    @Environment(FolderStore.self) private var store
    @Environment(AppIndex.self) private var appIndex
    @Environment(VisibilityStore.self) private var visibility
    @Environment(FolderLockStore.self) private var locks
    @Environment(FolderUnlockCoordinator.self) private var unlock

    /// The folder as the launcher's row: what the icon, the visibility store and the shortcut key on.
    private var entry: AppEntry { appIndex.folderEntry(folder, visibility: visibility) }

    private var title: String { folder.name.isEmpty ? folder.alias : folder.name }

    private var subtitle: String {
        folder.alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? String(localized: "Add an alias to open it from the launcher")
            : entry.subtitle ?? ""
    }

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            AppIconView(app: entry)
                .frame(width: SettingsListMetrics.iconSize, height: SettingsListMetrics.iconSize)
        } trailing: {
            FolderAliasField(folder: folder)
                .settingsEnabled(visibility.isItemVisible(entry))
            if let action = entry.hotKeyAction {
                ShortcutRecorder(action: action)
            }
            LauncherVisibilityToggle(entry: entry)
            Button {
                if folder.isLocked {
                    // Taking the lock off for good proves identity first; putting it on never asks.
                    unlock.authenticate(with: folder) { unlocked in
                        guard unlocked else { return }
                        store.setLocked(folder.id, locked: false)
                    }
                } else {
                    store.setLocked(folder.id, locked: true)
                    locks.revokeEditing(folder.id)
                }
            } label: {
                Image(systemName: folder.isLocked ? "lock.fill" : "lock.open")
            }
            .buttonStyle(.borderless)
            .help(folder.isLocked ? "Locked — opens with Touch ID or the PIN" : "Not locked")
            .accessibilityLabel(folder.isLocked ? "Remove the lock on \(title)" : "Lock \(title)")
            Button(role: .destructive) {
                store.remove(folder.id)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete \(title)")
        }
    }
}

/// `AliasField` for a launcher folder: the same box and the same commit rules, its own store.
private struct FolderAliasField: View {
    let folder: AppFolder

    @Environment(FolderStore.self) private var store

    var body: some View {
        FolderTextFieldBox(
            placeholder: "Add Alias", value: folder.alias,
            accessibilityName: "Alias for \(folder.name)"
        ) { alias in
            store.setAlias(folder.id, to: alias)
        }
    }
}

/// The alias's own input line, shared by both of a folder's one-line fields: the card-filled box, the
/// placeholder that stands in while it is empty, the ✕ that clears it, and a commit when focus leaves.
private struct FolderTextFieldBox: View {
    let placeholder: String
    let value: String
    let accessibilityName: String
    let commits: (String) -> Void

    @State private var draft = ""
    @State private var focused = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.menu, style: .continuous)
        HStack(spacing: Theme.Spacing.xs) {
            ZStack(alignment: .leading) {
                if draft.isEmpty {
                    Text(placeholder)
                        .font(Theme.Typography.keyCap)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                AliasTextField(text: $draft, focused: $focused, onCancel: revert)
                    .focusEffectDisabled()
                    // The pane's `releasesFocusOnOutsideClick` resigns; this catches it landing.
                    .onChange(of: focused) { _, now in
                        if !now { commit() }
                    }
            }
            if !draft.isEmpty {
                Button(action: clear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear \(accessibilityName)")
            }
        }
        .onAppear { draft = value }
        // A backup import, another process or an edit elsewhere moves the folder out from under us.
        .onChange(of: value) { _, new in
            if !focused { draft = new }
        }
        .padding(.horizontal, Theme.Spacing.sm + 1)
        .frame(width: Theme.Size.shortcutRecorder, height: 24)
        .background(shape.fill(Theme.Colors.cardFill))
        .overlay(shape.strokeBorder(Theme.Colors.cardStroke, lineWidth: 1))
        .clipShape(shape)
        .accessibilityLabel(Text(accessibilityName))
    }

    /// The one commit path — ↵ or focus landing elsewhere.
    private func commit() {
        commits(draft)
        draft = value
    }

    private func revert() {
        draft = value
        focused = false
    }

    private func clear() {
        draft = ""
        commit()
    }
}

/// What a folder holds, under its line: the apps picked for it, the file folders it reads, and the
/// controls that add either.
private struct FolderContentsRows: View {
    let folder: AppFolder

    @Environment(FolderStore.self) private var store
    @Environment(FolderLockStore.self) private var locks
    @Environment(FolderUnlockCoordinator.self) private var unlock

    /// Read back from the store: the row above was handed a snapshot of it.
    private var current: AppFolder { store.folder(id: folder.id) ?? folder }

    var body: some View {
        let folder = current
        if folder.isLocked, !locks.mayEdit(folder) {
            FolderUnlockRow(folder: folder) { locks.grantEditing(folder.id) }
        } else {
            FolderNameRow(folder: folder)
            ForEach(folder.apps, id: \.self) { bundleID in
                FolderAppRow(folder: folder, bundleID: bundleID)
            }
            ForEach(folder.folders, id: \.self) { path in
                FolderSourceRow(folder: folder, path: path)
            }
            FolderAddRows(folder: folder)
        }
    }
}

/// The locked folder's own row, unfolded: the same dots as the page, and Touch ID beside them. The
/// keypad is the row's, so nothing leaves Valecast and nothing asks in a system dialog.
private struct FolderUnlockRow: View {
    let folder: AppFolder
    let onUnlocked: () -> Void

    @Environment(FolderLockStore.self) private var locks
    @Environment(FolderUnlockCoordinator.self) private var unlock
    @State private var digits = ""
    @State private var failure: String?

    var body: some View {
        SettingsRow(
            title: "Locked",
            subtitle: failure ?? String(localized: "Enter your PIN or use Touch ID to edit this folder")
        ) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
        } trailing: {
            if locks.hasPIN {
                FolderPINDots(
                    displayed: digits, typed: $digits, onSubmit: submit, compact: true)
            }
            Button {
                unlock.authenticate(with: folder) { unlocked in
                    guard unlocked else {
                        failure = unlock.failure
                        return
                    }
                    onUnlocked()
                }
            } label: {
                Image(systemName: "touchid")
            }
            .buttonStyle(.borderless)
            .help("Unlock with Touch ID")
            .accessibilityLabel(Text("Unlock with Touch ID"))
        }
    }

    private func submit(_ pin: String) {
        guard locks.verify(pin) else {
            failure = String(localized: "That PIN doesn't match.")
            digits = ""
            return
        }
        onUnlocked()
    }
}

/// Setting, changing and removing the PIN a locked folder can be opened with. Changing or removing it
/// asks for the PIN that is already set — it is the one credential this pane can check by itself.
private struct FolderPINRows: View {
    @Environment(FolderLockStore.self) private var locks
    @State private var currentPIN = ""
    @State private var newPIN = ""
    @State private var message: String?

    private var isUsable: Bool { newPIN.count == FolderPINDots.length && newPIN.allSatisfy(\.isNumber) }

    var body: some View {
        if locks.hasPIN {
            SettingsEditorField("Current PIN") {
                SecureField("Current PIN", text: $currentPIN)
                    .settingsEditorTextField()
            }
            SettingsEditorField("New PIN") {
                SecureField("New PIN", text: $newPIN)
                    .settingsEditorTextField()
            }
            buttons {
                Button("Remove PIN") {
                    guard verifyCurrent() else { return }
                    locks.removePIN()
                    clear()
                    message = String(localized: "PIN removed. Locked folders now ask for the Mac's password.")
                }
                Button("Change PIN") {
                    guard verifyCurrent(), requireUsablePIN() else { return }
                    locks.setPIN(newPIN)
                    clear()
                    message = String(localized: "PIN changed.")
                }
            }
        } else {
            SettingsEditorField("New PIN") {
                SecureField("New PIN", text: $newPIN)
                    .settingsEditorTextField()
            }
            buttons {
                Button("Set PIN") {
                    guard requireUsablePIN() else { return }
                    locks.setPIN(newPIN)
                    clear()
                    message = String(localized: "PIN set.")
                }
            }
        }
        if let message {
            Text(message)
                .foregroundStyle(.secondary)
        }
    }

    private func buttons<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: Theme.Spacing.md) {
            Spacer(minLength: 0)
            content()
        }
    }

    private func verifyCurrent() -> Bool {
        guard locks.verify(currentPIN) else {
            message = String(localized: "That isn't the current PIN.")
            return false
        }
        return true
    }

    private func requireUsablePIN() -> Bool {
        guard isUsable else {
            message = String(localized: "Use exactly \(FolderPINDots.length) digits.")
            return false
        }
        return true
    }

    private func clear() {
        currentPIN = ""
        newPIN = ""
    }
}

/// The folder's label here — a name, never a query; what the launcher answers to is the alias. It uses
/// the alias's own input line, so both one-line fields of a folder are the same control.
private struct FolderNameRow: View {
    let folder: AppFolder

    @Environment(FolderStore.self) private var store

    var body: some View {
        SettingsRow(title: "Name", subtitle: "What this folder is called here") {
            EmptyView()
        } trailing: {
            FolderTextFieldBox(
                placeholder: "Name", value: folder.name,
                accessibilityName: "Name for \(folder.alias)"
            ) { name in
                store.setName(folder.id, to: name)
            }
        }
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

/// The two ways a folder grows, side by side and right-aligned in one row.
private struct FolderAddRows: View {
    let folder: AppFolder
    @Environment(FolderStore.self) private var store
    @State private var pickingApp = false

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            Spacer(minLength: 0)
            Button {
                pickingApp = true
            } label: {
                Label("Add App", systemImage: "plus")
            }
            .popover(isPresented: $pickingApp, arrowEdge: .bottom) {
                AppPickerPopover(excluded: Set(folder.apps)) { bundleID in
                    store.add(bundleID, to: folder.id)
                    pickingApp = false
                }
            }
            Button {
                addFileFolder()
            } label: {
                Label("Add Folder", systemImage: "plus")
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
