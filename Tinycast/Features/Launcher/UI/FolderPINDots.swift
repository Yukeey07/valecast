import SwiftUI

/// The code pad: a row of empty dots that fill as digits are typed. It takes the keystrokes itself —
/// through `PINKeyCapture` — so the page around it shows nothing else and the code can be typed the
/// moment the pad appears, without clicking anything first.
struct FolderPINDots: View {
    static let length = 4

    @Binding var digits: String
    /// Fills and reports the code the moment the last digit lands.
    let onSubmit: (String) -> Void
    /// Smaller dots, for the Settings pane's row.
    var compact = false

    private var dot: CGFloat { compact ? 12 : 16 }

    var body: some View {
        HStack(spacing: compact ? Theme.Spacing.md : Theme.Spacing.xl) {
            ForEach(0..<Self.length, id: \.self) { index in
                Circle()
                    .fill(index < digits.count ? Color.primary : Color.clear)
                    .overlay(
                        Circle().strokeBorder(
                            Theme.Colors.cardStroke, lineWidth: index < digits.count ? 0 : 1.5)
                    )
                    .frame(width: dot, height: dot)
            }
        }
        .background(keyboard)
        .contentShape(Rectangle())
        .accessibilityLabel("PIN")
        .accessibilityValue(String(repeating: "•", count: digits.count))
    }

    /// Invisible and out of the layout's way: all it does is hold the keyboard.
    private var keyboard: some View {
        PINKeyCapture(onDigit: append, onDelete: remove)
            .frame(width: 1, height: 1)
            .opacity(0.02)
    }

    private func append(_ digit: Character) {
        guard digits.count < Self.length else { return }
        digits.append(digit)
        if digits.count == Self.length { onSubmit(digits) }
    }

    private func remove() {
        guard !digits.isEmpty else { return }
        digits.removeLast()
    }
}
