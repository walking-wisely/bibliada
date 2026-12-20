import SwiftUI

/// A compact numeric text field with a stepper, used by the settings rows.
/// Typed text is held locally and committed only on Return or loss of focus,
/// since committing per keystroke would clamp each partial number. Commits
/// are rounded to `decimals` and clamped to `range`; the stepper steps from
/// the shown value, typed text included, and writes at once.
struct InlineNumericField: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let decimals: Int
    let step: Double
    var suffix: String = ""
    var fieldWidth: CGFloat = 46
    var suffixWidth: CGFloat = 10

    @State private var text: String = ""
    // The last text the field displayed itself; differing `text` means an uncommitted edit.
    @State private var displayedText: String = ""
    @FocusState private var isFocused: Bool

    /// Whether the user has typed text that is not yet committed.
    private var hasPendingEdit: Bool { text != displayedText }

    /// The value on screen, including uncommitted typed text.
    private var shownValue: Double {
        guard hasPendingEdit, let parsed = NumericInput.parse(text) else { return value }
        return parsed
    }

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            // Custom-drawn boxes misplace a text field's baseline; the bordered style centres it.
            TextField("", text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.callout)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(width: fieldWidth)
                .focused($isFocused)
                .onSubmit(commit)
                .onChange(of: isFocused) { _, focused in
                    if !focused { commit() }
                }
                .onAppear { display(value) }
                .onChange(of: value) { _, newValue in
                    // Follow outside changes without overwriting typing in progress.
                    if !hasPendingEdit { display(newValue) }
                }
            Text(suffix)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: suffixWidth, alignment: .leading)
                .opacity(suffix.isEmpty ? 0 : 1)
            stepper
        }
        .fixedSize()
    }

    /// Arrows that step from the shown value rather than the stored one, so typed text is not lost.
    private var stepper: some View {
        Stepper(
            "",
            onIncrement: shownValue < range.upperBound ? { nudge(by: step) } : nil,
            onDecrement: shownValue > range.lowerBound ? { nudge(by: -step) } : nil
        )
        .labelsHidden()
        .controlSize(.small)
    }

    /// Steps the shown value by `delta` and writes it.
    private func nudge(by delta: Double) {
        write(shownValue + delta)
    }

    /// Writes pending typed text, or restores the live value if there is none or it does not parse.
    private func commit() {
        // Re-display rather than write, so a focus change cannot resurrect an older number.
        guard hasPendingEdit else {
            display(value)
            return
        }
        guard let parsed = NumericInput.parse(text) else {
            display(value) // unparseable: restore the live value
            return
        }
        write(parsed)
    }

    /// Rounds, clamps, publishes and re-displays; the only way the field changes the value.
    private func write(_ newValue: Double) {
        let clamped = NumericInput.committed(newValue, decimals: decimals, in: range)
        value = clamped
        display(clamped)
    }

    /// Shows `newValue` and marks it as not pending.
    private func display(_ newValue: Double) {
        text = NumericInput.format(newValue, decimals: decimals)
        displayedText = text
    }
}
