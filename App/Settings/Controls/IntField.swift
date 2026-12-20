import SwiftUI

/// An editable integer field with stepper arrows alongside it.
///
/// Same commit-on-Return-or-blur contract as `InlineNumericField` (see the note
/// there on why per-keystroke writes are unusable), with the arrows writing
/// through immediately since a click is already a deliberate, complete edit.
struct IntField: View {
    let label: String
    let range: ClosedRange<Int>
    let step: Int
    @Binding var value: Int

    @State private var text: String = ""
    /// See `InlineNumericField.displayedText` — same job, same reason.
    @State private var displayedText: String = ""
    @FocusState private var isFocused: Bool

    private var hasPendingEdit: Bool { text != displayedText }

    private var shownValue: Int {
        guard hasPendingEdit, let parsed = Double(text.trimmingCharacters(in: .whitespaces)) else { return value }
        return Int(parsed.rounded())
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
                        // Reflect arrow clicks and any clamping the owner applied,
                        // but never overwrite an in-progress edit.
                        if !hasPendingEdit { display(newValue) }
                    }

                // Arrows step from what's displayed, including typed-but-not-yet
                // committed text, for the reasons spelled out on
                // `InlineNumericField.stepper`.
                Stepper(
                    "",
                    onIncrement: shownValue < range.upperBound ? { write(shownValue + step) } : nil,
                    onDecrement: shownValue > range.lowerBound ? { write(shownValue - step) } : nil
                )
                .labelsHidden()
            }
        }
    }

    private func commit() {
        guard hasPendingEdit else {
            display(value)
            return
        }
        // Parsed as Double first: a typed "17.6" should round to 18 rather
        // than being rejected outright just because `Int("17.6")` is nil.
        guard let parsed = Double(text.trimmingCharacters(in: .whitespaces)) else {
            display(value)
            return
        }
        write(Int(parsed.rounded()))
    }

    private func write(_ newValue: Int) {
        value = min(max(newValue, range.lowerBound), range.upperBound)
        // `value`'s owner may clamp further (e.g. forcing a non-zero total), so
        // re-read rather than echoing what we just wrote.
        display(value)
    }

    private func display(_ newValue: Int) {
        text = String(newValue)
        displayedText = text
    }
}
