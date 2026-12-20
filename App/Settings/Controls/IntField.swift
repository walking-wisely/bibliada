import SwiftUI

/// A labeled integer field with stepper arrows. Commits typed text on Return
/// or loss of focus, like `InlineNumericField`; the arrows write at once.
struct IntField: View {
    let label: String
    let range: ClosedRange<Int>
    let step: Int
    @Binding var value: Int

    @State private var text: String = ""
    @State private var displayedText: String = ""
    @FocusState private var isFocused: Bool

    /// Whether the user has typed text that is not yet committed.
    private var hasPendingEdit: Bool { text != displayedText }

    /// The value on screen, including uncommitted typed text.
    private var shownValue: Int {
        guard hasPendingEdit, let parsed = NumericInput.parseInt(text) else { return value }
        return parsed
    }

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 8) {
                TextField("", text: $text)
                    .frame(width: 70)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($isFocused)
                    .onSubmit(commit)
                    .onChange(of: isFocused) { _, focused in
                        if !focused { commit() }
                    }
                    .onAppear { display(value) }
                    .onChange(of: value) { _, newValue in
                        if !hasPendingEdit { display(newValue) }
                    }

                Stepper(
                    "",
                    onIncrement: shownValue < range.upperBound ? { write(shownValue + step) } : nil,
                    onDecrement: shownValue > range.lowerBound ? { write(shownValue - step) } : nil
                )
                .labelsHidden()
            }
        }
    }

    /// Writes pending typed text, or restores the live value if there is none or it does not parse.
    private func commit() {
        guard hasPendingEdit else {
            display(value)
            return
        }
        guard let parsed = NumericInput.parseInt(text) else {
            display(value)
            return
        }
        write(parsed)
    }

    /// Clamps and publishes `newValue`, then shows the stored result.
    private func write(_ newValue: Int) {
        value = NumericInput.clamp(newValue, to: range)
        // The owner may clamp further, so re-read rather than echo.
        display(value)
    }

    /// Shows `newValue` and marks it as not pending.
    private func display(_ newValue: Int) {
        text = String(newValue)
        displayedText = text
    }
}
