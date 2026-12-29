import SwiftUI

/// The page a locked folder opens instead of its apps: the folder's name, four dots that fill as the
/// code is typed, and Touch ID in the corner. Esc goes back.
struct FolderUnlockScreen: PaletteScreen {
    let coordinator: FolderUnlockCoordinator
    let core: AppCore
    let vm: PaletteState

    @State private var digits = ""

    private var metrics: InterfaceMetrics { core.settings.interfaceSize.metrics }

    /// Nothing to select: the page is a question, so it has no rows, owns the keyboard, and shows no
    /// footer — the Touch ID button is what holds the bottom-right corner.
    var rows: [AppEntry] { [] }
    var primaryActionTitle: String { String(localized: "Unlock") }
    var hidesSearchField: Bool { true }
    var actsWithoutRows: Bool { false }

    func hasPrimaryAction(at selection: Int) -> Bool { false }
    func hasActions(at selection: Int) -> Bool { false }
    func secondary(at selection: Int) -> Bool { false }
    func activate(at selection: Int) {}

    func body(selection: Int, scroll: ScrollIntent) -> AnyView {
        AnyView(content)
    }

    private var content: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Image(systemName: "lock.fill")
                .font(.system(size: 26))
                .foregroundStyle(.secondary)
            VStack(spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(metrics.typography.panelTitle)
                    .lineLimit(1)
                Text(status)
                    .font(metrics.typography.rowTitle)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            if coordinator.pinAvailable {
                FolderPINDots(digits: $digits) { pin in
                    coordinator.submitPIN(pin)
                    digits = ""
                }
            }
            if let failure = coordinator.failure {
                Text(failure)
                    .font(metrics.typography.rowTrailing)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The button sits in the corner of the whole page, not of the block above it.
        .overlay(alignment: .bottomTrailing) {
            touchIDButton
                .padding(.trailing, metrics.spacing.xl)
                .padding(.bottom, metrics.spacing.lg)
        }
    }

    /// The native round button: the app's control surface in a circle, a fingerprint in it.
    private var touchIDButton: some View {
        Button {
            coordinator.authenticateFromPage()
        } label: {
            Image(systemName: "touchid")
                .font(.system(size: 19))
                .foregroundStyle(.primary)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.Colors.controlSurface))
                .overlay(Circle().strokeBorder(Theme.Colors.cardStroke, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(coordinator.isAuthenticating)
        .help("Unlock with Touch ID")
        .accessibilityLabel("Unlock with Touch ID")
    }

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Locked Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }

    private var status: String {
        if coordinator.isAuthenticating { return String(localized: "Waiting for Touch ID…") }
        guard coordinator.pinAvailable else {
            return String(localized: "Press the Touch ID button to unlock, or set a PIN in App Folders")
        }
        return String(localized: "Enter your PIN to open this folder")
    }
}
