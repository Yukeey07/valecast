import SwiftUI

/// The unlock page itself, as plain values and closures: a lock, the folder's name, the dots that show
/// how much of the code is in, why the last attempt failed, and the round Touch ID button in the
/// bottom-right corner. Both the palette page and the Settings row draw this view, and a test can hold
/// it at a fixed size and look at where everything lands.
struct FolderUnlockPage: View {
    let name: String
    /// What is typed so far; at most `FolderPINDots.length` digits.
    let displayed: String
    /// The pad's own field, when it has one — nil where the caller feeds `displayed` itself.
    var typed: Binding<String>?
    /// False when no PIN has been set, which leaves the button as the only way in.
    let showsPIN: Bool
    let failure: String?
    let isAuthenticating: Bool
    let onTouchID: () -> Void
    var onSubmit: (String) -> Void = { _ in }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: Theme.Spacing.lg) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
                VStack(spacing: Theme.Spacing.xxs) {
                    Text(name)
                        .font(Theme.Typography.panelTitle)
                        .lineLimit(1)
                    Text(status)
                        .font(Theme.Typography.rowTitle)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Theme.Spacing.xl)
                if showsPIN {
                    FolderPINDots(displayed: displayed, typed: typed, onSubmit: onSubmit)
                }
                if let failure {
                    Text(failure)
                        .font(Theme.Typography.rowTitle)
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            touchIDButton
                .padding(.trailing, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.lg)
        }
    }

    private var status: String {
        guard !isAuthenticating else { return String(localized: "Waiting for Touch ID…") }
        guard showsPIN else {
            return String(localized: "Press the Touch ID button to unlock, or set a PIN in App Folders")
        }
        return String(localized: "Enter your PIN to open this folder")
    }

    /// The app's own round button: the control surface in a circle, a fingerprint inside it.
    private var touchIDButton: some View {
        Button(action: onTouchID) {
            Image(systemName: "touchid")
                .font(.system(size: 19))
                .foregroundStyle(.primary)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.Colors.controlSurface))
                .overlay(Circle().strokeBorder(Theme.Colors.cardStroke, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isAuthenticating)
        .help("Unlock with Touch ID")
        .accessibilityLabel("Unlock with Touch ID")
    }
}
