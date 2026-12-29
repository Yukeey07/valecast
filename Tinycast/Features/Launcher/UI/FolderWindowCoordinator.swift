import AppKit
import SwiftUI

/// The folder's own window: what its alias opens in the launcher.
@MainActor
@Observable
final class FolderWindowCoordinator {
    /// The folder on show, and the rows it holds. The rows are read when the window opens, so a file
    /// folder's contents are as they are now rather than as they were when it was added.
    private(set) var folder: AppFolder?
    private(set) var items: [AppEntry] = []

    @ObservationIgnored private let core: AppCore
    @ObservationIgnored private lazy var window = AppWindowController(
        title: String(localized: "Folder"), contentSize: FolderWindowView.initialSize,
        minimumSize: FolderWindowView.minimumSize, resizable: true, autosaveName: "FolderWindow",
        activation: core.activationPolicy, closesOnEscape: true,
        onClose: { [weak self] in
            self?.folder = nil
            self?.items = []
        })

    init(core: AppCore) {
        self.core = core
    }

    /// One window, reused: opening another folder replaces what it shows.
    func show(_ folder: AppFolder) {
        self.folder = folder
        items = core.appIndex.items(in: folder, visibility: core.visibility)
        window.show { FolderWindowView(coordinator: self) }
    }

    /// Opens the row and closes the window, which is what the row's own click does in the launcher.
    func open(_ entry: AppEntry) {
        core.launcherCoordinator.launch(entry)
        window.close()
    }
}
