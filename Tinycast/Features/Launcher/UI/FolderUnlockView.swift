import SwiftUI

/// The unlock window's content: the folder's name, the PIN field when there is a PIN, Touch ID beside
/// it, and whatever the last attempt had to say.
struct FolderUnlockView: View {
    static let size = CGSize(width: 380, height: 240)

    let coordinator: FolderUnlockCoordinator
    @State private var pin = ""

    private var title: String {
        guard let folder = coordinator.folder else { return String(localized: "Locked Folder") }
        return folder.name.isEmpty ? folder.alias : folder.name
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Image(systemName: "lock.fill")
                .font(.system(size: 30))
                .foregroundStyle(.secondary)
                .padding(.top, Theme.Spacing.md)
            VStack(spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.panelTitle)
                    .lineLimit(1)
                Text(
                    coordinator.isAuthenticating
                        ? String(localized: "Waiting for Touch ID…")
                        : String(localized: "Unlock to open this folder")
                )
                .font(Theme.Typography.rowTitle)
                .foregroundStyle(Theme.Colors.textSecondary)
            }
            if coordinator.pinAvailable {
                SecureField("PIN", text: $pin)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .frame(width: 150, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                            .fill(Theme.Colors.controlSurface))
                    .onSubmit { coordinator.submitPIN(pin) }
                    .accessibilityLabel("PIN")
            }
            if let failure = coordinator.failure {
                Text(failure)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Spacing.xl)
            }
            Spacer(minLength: 0)
            HStack(spacing: Theme.Spacing.md) {
                Button("Cancel") { coordinator.cancel() }
                    .keyboardShortcut(.cancelAction)
                Spacer(minLength: 0)
                Button("Unlock with Touch ID") { coordinator.authenticateWithBiometrics() }
                    .disabled(coordinator.isAuthenticating)
                Button("Unlock") { coordinator.submitPIN(pin) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!coordinator.pinAvailable || pin.isEmpty || coordinator.isAuthenticating)
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.lg)
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
