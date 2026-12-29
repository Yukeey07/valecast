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

    private var digits: String { PINDigits.sanitize(vm.query) }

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
                name: title, digits: digits, showsPIN: coordinator.pinAvailable,
                failure: coordinator.failure, isAuthenticating: coordinator.isAuthenticating,
                onTouchID: { coordinator.authenticateFromPage() }
            )
            .onChange(of: vm.query) { _, typed in
                // Everything that is not a digit is dropped as it arrives, the way a code pad would.
                let clean = PINDigits.sanitize(typed)
                guard clean == typed else {
                    vm.query = clean
                    return
                }
                guard clean.count == FolderPINDots.length else { return }
                coordinator.submitPIN(clean)
                vm.query = ""
            }
        )
    }

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Locked Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }
}
