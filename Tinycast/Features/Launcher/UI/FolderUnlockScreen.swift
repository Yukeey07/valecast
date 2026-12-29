import SwiftUI

/// The page a locked folder opens instead of its apps: the dots, and Touch ID in the corner.
///
/// The digits are the palette's own typed query — the one input path every screen in this app has, and
/// the only one the palette keeps focused for us — narrowed to four digits. Typing needs no click, and
/// the fourth digit is the attempt. Esc goes back.
struct FolderUnlockScreen: PaletteScreen {
    let coordinator: FolderUnlockCoordinator
    let core: AppCore
    let vm: PaletteState

    /// Two fields can take the code — the palette's own, hidden and focused, and the pad's own field —
    /// and only one of them is ever first responder. Reading both means the dots follow whichever the
    /// screen actually ended up with.
    @State private var typedHere = ""

    private var typedIntoPalette: String { PINDigits.sanitize(vm.query) }
    private var shown: String { typedIntoPalette.isEmpty ? typedHere : typedIntoPalette }

    /// Nothing to select: the page is a question, so it has no rows and shows no footer, which leaves
    /// the bottom-right corner to the Touch ID button.
    var rows: [AppEntry] { [] }
    var primaryActionTitle: String { String(localized: "Unlock") }
    var hidesSearchField: Bool { true }
    /// Hidden, but focused: the field is where the digits are typed, the dots are what shows them.
    var keepsSearchFocus: Bool { true }
    var actsWithoutRows: Bool { false }

    func hasPrimaryAction(at selection: Int) -> Bool { false }
    func hasActions(at selection: Int) -> Bool { false }
    func secondary(at selection: Int) -> Bool { false }
    func activate(at selection: Int) {}

    func body(selection: Int, scroll: ScrollIntent) -> AnyView {
        AnyView(
            FolderUnlockPage(
                name: title, displayed: shown, typed: nil,
                showsPIN: coordinator.pinAvailable,
                failure: coordinator.failure, isAuthenticating: coordinator.isAuthenticating,
                onTouchID: { coordinator.authenticateFromPage() }
            )
            // The digits come from the keypad itself, not from focus: the palette's hidden search field
            // holds the responder, so a key monitor is the only thing that hears a key here.
            .background(
                PINKeyMonitor(
                    onDigit: { digit in
                        guard typedHere.count < FolderPINDots.length else { return }
                        typedHere.append(digit)
                        if typedHere.count == FolderPINDots.length { submit(typedHere) }
                    },
                    onDelete: { if !typedHere.isEmpty { typedHere.removeLast() } }
                )
                .frame(width: 1, height: 1)
                .opacity(0.02))
        )
    }

    /// The footer's round Touch ID button, in the palette's own chrome.
    var footerAccessory: AnyView? {
        AnyView(TouchIDFooterButton(action: { coordinator.authenticateFromPage() }))
    }

    /// A four-digit code is the attempt, and the pad empties either way: a failure says why.
    private func submit(_ pin: String) {
        coordinator.submitPIN(pin)
        typedHere = ""
    }

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Locked Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }
}

/// The footer's round Touch ID button: the palette's own chrome — the size and hover of its menu
/// circle — with a fingerprint in it.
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
