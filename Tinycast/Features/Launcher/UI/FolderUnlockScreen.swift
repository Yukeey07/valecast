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
                name: title, displayed: shown, typed: $typedHere,
                showsPIN: coordinator.pinAvailable,
                failure: coordinator.failure, isAuthenticating: coordinator.isAuthenticating,
                onTouchID: { coordinator.authenticateFromPage() },
                onSubmit: submit
            )
            .onChange(of: vm.query) { _, line in
                // Then the palette's field, narrowed to digits: anything else is dropped as it arrives.
                let clean = PINDigits.sanitize(line)
                guard clean == line else {
                    vm.query = clean
                    return
                }
                guard clean.count == FolderPINDots.length else { return }
                submit(clean)
            }
        )
    }

    /// A four-digit code is the attempt, and the pad empties either way: a failure says why.
    private func submit(_ pin: String) {
        coordinator.submitPIN(pin)
        typedHere = ""
        vm.query = ""
    }

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Locked Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }
}
