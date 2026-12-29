import SwiftUI

/// What a typed line means to a code pad: its digits, and no more of them than the pad has dots.
@MainActor
enum PINDigits {
    static func sanitize(_ text: String, length: Int = FolderPINDots.length) -> String {
        String(text.filter(\.isNumber).prefix(length))
    }
}

/// The dots, and the entry behind them.
///
/// The keys come from a real text field rather than from focus tricks: an `NSTextField` takes typing
/// whenever it is focused, and this field is focused the moment it appears — nothing has to be clicked.
/// On the palette page the field is the palette's own (the screen asks the palette to keep it focused
/// and feeds on `vm.query`); in the Settings pane this view's own hidden field does the job.
struct FolderPINDots: View {
    static let length = 4

    @Binding var digits: String
    /// Fills and reports the code the moment the last digit lands.
    var onSubmit: (String) -> Void = { _ in }
    /// Smaller dots, for the Settings pane's row.
    var compact = false
    /// True where the caller feeds `digits` itself (the palette page) and nothing is typed here.
    var readOnly = false

    @FocusState private var focused: Bool

    private var dot: CGFloat { compact ? 12 : 16 }

    var body: some View {
        HStack(spacing: compact ? Theme.Spacing.md : Theme.Spacing.xl) {
            ForEach(0..<Self.length, id: \.self) { index in
                let filled = index < digits.count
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
        .accessibilityValue(String(repeating: "•", count: digits.count))
    }

    /// A one-pixel text field: invisible, but real, so typing has somewhere to go that is not a tap.
    @ViewBuilder
    private var field: some View {
        if readOnly {
            Color.clear.frame(width: 1, height: 1)
        } else {
            TextField("", text: $digits)
                .textFieldStyle(.plain)
                .focused($focused)
                .frame(width: 1, height: 1)
                .opacity(0.02)
                .onAppear { focused = true }
                .onChange(of: digits) { _, typed in
                    let clean = PINDigits.sanitize(typed)
                    if clean != typed {
                        digits = clean
                        return
                    }
                    if clean.count == Self.length { onSubmit(clean) }
                }
        }
    }
}
