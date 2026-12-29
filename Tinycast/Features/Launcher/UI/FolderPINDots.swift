import SwiftUI

/// The code pad: a row of empty dots that fill as digits are typed. The view takes the keystrokes
/// itself, so the page around it shows nothing else and the pad owns the keyboard while it is up.
struct FolderPINDots: View {
    static let length = 4

    @Binding var digits: String
    /// Fills and reports the code the moment the last digit lands.
    let onSubmit: (String) -> Void
    /// Smaller dots, for the Settings pane's row.
    var compact = false

    @FocusState private var focused: Bool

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
        .contentShape(Rectangle())
        .focusable()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress(phases: .down) { press in
            guard let character = press.characters.first else { return .ignored }
            if character.isNumber {
                guard digits.count < Self.length else { return .handled }
                digits.append(character)
                if digits.count == Self.length { onSubmit(digits) }
                return .handled
            }
            if press.key == .delete || press.key == .deleteForward {
                if !digits.isEmpty { digits.removeLast() }
                return .handled
            }
            return .ignored
        }
        .accessibilityLabel("PIN")
        .accessibilityValue(String(repeating: "•", count: digits.count))
    }
}
