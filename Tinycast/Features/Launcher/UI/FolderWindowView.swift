import SwiftUI

/// A folder's apps as a grid: the window an alias opens.
struct FolderWindowView: View {
    static let initialSize = CGSize(width: 620, height: 440)
    static let minimumSize = CGSize(width: 380, height: 260)
    /// Fixed, so the arrow keys can walk the grid without measuring it.
    private static let columnCount = 4

    let coordinator: FolderWindowCoordinator

    @State private var selection = 0
    @FocusState private var gridFocused: Bool

    private var items: [AppEntry] { coordinator.items }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            grid
            Divider()
            footer
        }
        .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height)
        .focusable()
        .focused($gridFocused)
        .onAppear { gridFocused = true }
        .onMoveCommand(perform: move)
        .background(openShortcut)
    }

    private var header: some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: "folder.fill")
                .font(.system(size: 22))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.lg)
    }

    private var grid: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: Theme.Spacing.lg),
                        count: Self.columnCount), spacing: Theme.Spacing.lg
                ) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, entry in
                        tile(entry, index: index)
                    }
                }
                .padding(Theme.Spacing.xl)
            }
            .onChange(of: selection) { _, index in
                guard items.indices.contains(index) else { return }
                withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(items[index].id) }
            }
        }
    }

    private func tile(_ entry: AppEntry, index: Int) -> some View {
        let selected = index == selection
        return Button {
            coordinator.open(entry)
        } label: {
            VStack(spacing: Theme.Spacing.sm) {
                AppIconView(app: entry, pointSize: 56)
                    .frame(width: 56, height: 56)
                Text(entry.name)
                    .font(.caption)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.vertical, Theme.Spacing.md)
            .padding(.horizontal, Theme.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                    .fill(selected ? Theme.Colors.selection : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(entry.id)
        .onHover { hovering in
            if hovering { selection = index }
        }
    }

    private var footer: some View {
        HStack {
            Text(items.isEmpty ? String(localized: "Nothing in this folder yet") : hint)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.md)
    }

    /// Return opens the highlighted app, as the default action of any macOS window.
    private var openShortcut: some View {
        Button("Open") {
            guard items.indices.contains(selection) else { return }
            coordinator.open(items[selection])
        }
        .keyboardShortcut(.defaultAction)
        .buttonStyle(.plain)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func move(_ direction: MoveCommandDirection) {
        guard !items.isEmpty else { return }
        let columns = Self.columnCount
        switch direction {
        case .left: selection = max(0, selection - 1)
        case .right: selection = min(items.count - 1, selection + 1)
        case .up: selection = max(0, selection - columns)
        case .down: selection = min(items.count - 1, selection + columns)
        default: break
        }
    }

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }

    private var subtitle: String {
        guard let folder = coordinator.folder else { return "" }
        let count =
            items.count == 1
            ? String(localized: "1 app") : String(localized: "\(items.count) apps")
        let alias = folder.alias.trimmingCharacters(in: .whitespacesAndNewlines)
        return alias.isEmpty ? count : String(localized: "\(count) · type “\(alias)” to reopen")
    }

    private var hint: String { String(localized: "↵ Open · Esc Close") }
}
