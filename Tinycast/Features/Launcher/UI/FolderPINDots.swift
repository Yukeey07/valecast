import SwiftUI

/// What a typed line means to a code pad: its digits, and no more of them than the pad has dots.
@MainActor
enum PINDigits {
    static func sanitize(_ text: String, length: Int = FolderPINDots.length) -> String {
        String(text.filter(\.isNumber).prefix(length))
    }
}

/// The dots, and — when it is given one — the field they are typed into.
///
/// The keys come from a real text field, never from focus tricks: an `NSTextField` takes typing
/// whenever it is focused, and this one is focused the moment it appears, so nothing has to be clicked.
/// On the palette page the caller hands in the palette's own field as well (see `FolderUnlockScreen`),
/// which is why the display and the typed text are separate: whatever the screen ends up focused, the
/// dots show it.
struct FolderPINDots: View {
    static let length = 4

    /// What the dots show.
    let displayed: String
    /// The pad's own field, when it has one; nil where the caller supplies `displayed` itself.
    var typed: Binding<String>?
    /// Fills and reports the code the moment the last digit lands.
    var onSubmit: (String) -> Void = { _ in }
    /// Smaller dots, for the Settings pane's row.
    var compact = false

    @FocusState private var focused: Bool

    private var dot: CGFloat { compact ? 12 : 16 }

    var body: some View {
        HStack(spacing: compact ? Theme.Spacing.md : Theme.Spacing.xl) {
            ForEach(0..<Self.length, id: \.self) { index in
                let filled = index < displayed.count
                Circle()
                    .fill(filled ? Color.primary : Color.clear)
                    .overlay(
                        Circle().strokeBorder(
                            filled ? Color.clear : Color.primary.opacity(0.35), lineWidth: 1.5)
                    )
                    .frame(width: dot, height: dot)
            }
        }
        .background(field)
        .contentShape(Rectangle())
        .accessibilityLabel("PIN")
        .accessibilityValue(String(repeating: "•", count: displayed.count))
    }

    /// A one-pixel text field: invisible, but real, so typing has somewhere to go that is not a tap.
    @ViewBuilder
    private var field: some View {
        if let typed {
            TextField("", text: typed)
                .textFieldStyle(.plain)
                .focused($focused)
                .frame(width: 1, height: 1)
                .opacity(0.02)
                .onAppear { focused = true }
                .onChange(of: typed.wrappedValue) { _, line in
                    let clean = PINDigits.sanitize(line)
                    guard clean == line else {
                        typed.wrappedValue = clean
                        return
                    }
                    guard clean.count == Self.length else { return }
                    onSubmit(clean)
                }
        } else {
            Color.clear.frame(width: 1, height: 1)
        }
    }
}
