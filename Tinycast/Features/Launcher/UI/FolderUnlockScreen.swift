import SwiftUI

/// The page a locked folder opens instead of its apps: the dots, and Touch ID in the footer.
///
/// The digits are the coordinator's: an app-level key monitor fills them while the request is open,
/// because nothing in this page's view tree ever hears a key — the palette's hidden search field holds
/// the first responder here. Typing needs no click, and the fourth digit is the attempt. Esc goes back.
struct FolderUnlockScreen: PaletteScreen {
    let coordinator: FolderUnlockCoordinator
    let core: AppCore
    let vm: PaletteState

    /// Nothing to select: the page is a question, so it has no rows and shows no footer pill, which
    /// leaves the footer's right-hand corner to the Touch ID button.
    var rows: [AppEntry] { [] }
    var primaryActionTitle: String { String(localized: "Unlock") }
    var hidesSearchField: Bool { true }
    var actsWithoutRows: Bool { false }

    func hasPrimaryAction(at selection: Int) -> Bool { false }
    func hasActions(at selection: Int) -> Bool { false }
    func secondary(at selection: Int) -> Bool { false }
    func activate(at selection: Int) {}

    func body(selection: Int, scroll: ScrollIntent) -> AnyView {
        AnyView(
            FolderUnlockPage(
                name: title, displayed: coordinator.digits,
                showsPIN: coordinator.pinAvailable,
                failure: coordinator.failure, isAuthenticating: coordinator.isAuthenticating,
                onTouchID: { coordinator.authenticateFromPage() }
            )
        )
    }

    /// The footer's round Touch ID button, in the palette's own chrome.
    var footerAccessory: AnyView? {
        AnyView(TouchIDFooterButton(action: { coordinator.authenticateFromPage() }))
    }

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Locked Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }
}

/// The footer's round Touch ID button: a filled circle with the app's usual border, sized to sit in
/// the footer beside the palette's own controls.
private struct TouchIDFooterButton: View {
    let action: () -> Void

    @Environment(\.metrics) private var metrics
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "touchid")
                .font(.system(size: 13))
                .foregroundStyle(.primary)
                .frame(width: metrics.size.menuButton + 8, height: metrics.size.menuButton + 8)
                .background(
                    Circle().fill(hovered ? Theme.Colors.rowHover : Theme.Colors.controlSurface))
                .overlay(Circle().strokeBorder(Theme.Colors.cardStroke, lineWidth: 1))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .armedHover($hovered)
        .help("Unlock with Touch ID")
        .accessibilityLabel(Text("Unlock with Touch ID"))
    }
}
