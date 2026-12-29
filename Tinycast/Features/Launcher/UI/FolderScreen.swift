import SwiftUI

/// A folder's own page inside the palette: what its alias opens. Esc goes back, and the typed text
/// filters the page the way it filters every other list.
struct FolderScreen: PaletteScreen {
    /// Nil only if the mode was restored without its folder; the page is empty then.
    let folder: AppFolder?
    let core: AppCore
    let vm: PaletteState

    private var metrics: InterfaceMetrics { core.settings.interfaceSize.metrics }

    var rows: [AppEntry] {
        guard let folder else { return [] }
        let items = core.appIndex.items(in: folder, visibility: core.visibility)
        let query = vm.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { entry in
            entry.name.localizedCaseInsensitiveContains(query)
                || (entry.bundleID?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var primaryActionTitle: String { String(localized: "Open Application") }

    func activate(at selection: Int) {
        let rows = rows
        guard rows.indices.contains(selection) else { return }
        core.launcherCoordinator.launch(rows[selection])
    }

    /// ⌘↵: a folder's rows open one way, like the launcher's own.
    func secondary(at selection: Int) -> Bool { false }

    func body(selection: Int, scroll: ScrollIntent) -> AnyView {
        AnyView(content(selection: selection, scroll: scroll))
    }

    @ViewBuilder
    private func content(selection: Int, scroll: ScrollIntent) -> some View {
        let rows = rows
        if rows.isEmpty {
            EmptyResults(
                text: vm.query.isEmpty
                    ? String(localized: "Nothing in this folder yet")
                    : String(localized: "No matching apps"))
        } else {
            FolderPageList(
                title: title, results: rows,
                selectedID: rows.indices.contains(selection) ? rows[selection].id : nil, scroll: scroll,
                onSelect: { entry in
                    if let index = rows.firstIndex(of: entry) { vm.selection = index }
                },
                onActivate: { activate(at: vm.selection) })
        }
    }

    /// The page's heading: the folder's name, its alias when it has no name, and its app count.
    private var title: String {
        guard let folder else { return String(localized: "Folder") }
        let name = folder.name.isEmpty ? folder.alias : folder.name
        let count = rows.count == 1 ? String(localized: "1 app") : String(localized: "\(rows.count) apps")
        return "\(name) · \(count)"
    }
}

/// The page's list: the launcher's own row shape, under a heading, with the palette's scrolling.
private struct FolderPageList: View {
    @Environment(\.metrics) private var metrics
    let title: String
    let results: [AppEntry]
    let selectedID: String?
    let scroll: ScrollIntent
    let onSelect: (AppEntry) -> Void
    let onActivate: () -> Void

    /// Whether the selection sits on the first row, whose heading should stay visible.
    private var firstRowSelected: Bool { selectedID != nil && selectedID == results.first?.id }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    SectionHeader(title: title, isFirst: true)
                    ForEach(results) { entry in
                        FolderPageRow(entry: entry, selected: entry.id == selectedID)
                            .selectionFrame(entry.id == selectedID)
                            .contentShape(Rectangle())
                            .onTapGesture { onSelect(entry) }
                            .simultaneousGesture(
                                TapGesture(count: 2).onEnded {
                                    onSelect(entry)
                                    onActivate()
                                }
                            )
                    }
                }
                .padding(.horizontal, metrics.spacing.md)
                .padding(.top, metrics.spacing.xs)
                .padding(.bottom, metrics.spacing.md)
                .hideNativeScrollers()
                .scrollOriginAnchor()
            }
            .edgeDissolve()
            .thinScrollbar()
            .scrollFollowsSelection(
                scroll, row: selectedID, atOrigin: firstRowSelected, proxy: proxy)
        }
    }
}

private struct FolderPageRow: View {
    @Environment(\.metrics) private var metrics
    let entry: AppEntry
    let selected: Bool
    @State private var hovered = false

    /// Selection wins over hover when a row is both; otherwise hover shows its fainter layer.
    private var fill: Color {
        if selected { return Theme.Colors.selection }
        if hovered { return Theme.Colors.rowHover }
        return .clear
    }

    var body: some View {
        HStack(spacing: metrics.spacing.lg) {
            AppIconView(app: entry, pointSize: metrics.size.resultRowIcon)
                .frame(width: metrics.size.resultRowIcon, height: metrics.size.resultRowIcon)
            VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                Text(entry.name)
                    .font(metrics.typography.rowTitle)
                    .lineLimit(1)
                if let subtitle = entry.subtitle {
                    Text(subtitle)
                        .font(metrics.typography.rowTrailing)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: metrics.spacing.lg)
        }
        .padding(.horizontal, metrics.spacing.md)
        .padding(.vertical, metrics.spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: metrics.radius.row, style: .continuous)
                .fill(fill)
        )
        .armedHover($hovered)
    }
}
