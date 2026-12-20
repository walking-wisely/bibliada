import SwiftUI

/// The exact-value half of `SliderSettingRow`: a compact text field with a
/// stepper, showing the same value the slider controls.
///
/// Typing is committed only on Return or when focus leaves, never per
/// keystroke. A `TextField(value:format:)` writes through on every keystroke,
/// which made these fields unusable: each intermediate digit was published and
/// clamped, so typing "340" into a field with a 150 minimum went 3 → 150 → 15 →
/// 150…, reading as "my last digit vanished and the old value came back". The
/// in-progress text therefore lives in local state until commit.
///
/// Fractional input is rounded rather than discarded — typing "97.6" into a
/// whole-number field lands on 98. The stepper writes through immediately (a
/// click is already a deliberate, complete edit) and doubles as a second, more
/// discoverable way to find the row's bounds: it simply stops responding at
/// them. `IntField` follows the same contract.
struct InlineNumericField: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let decimals: Int
    let step: Double
    var suffix: String = ""
    var fieldWidth: CGFloat = 46
    var suffixWidth: CGFloat = 10

    @State private var text: String = ""
    /// The last text this field wrote for itself. Comparing against it tells
    /// "the user has typed something we haven't taken yet" apart from "the value
    /// changed elsewhere and we re-displayed it" — without that distinction,
    /// losing focus on an untouched field writes its stale contents back over
    /// whatever changed in the meantime.
    @State private var displayedText: String = ""
    @FocusState private var isFocused: Bool

    private var hasPendingEdit: Bool { text != displayedText }

    /// What the user can currently see, which is what the arrows must step from
    /// — typed-but-not-yet-committed text included.
    private var shownValue: Double {
        guard hasPendingEdit, let parsed = Double(text.trimmingCharacters(in: .whitespaces)) else { return value }
        return parsed
    }

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            // The system's bordered field, exactly as the Updates tab uses it,
            // rather than anything hand-drawn.
            //
            // Three attempts at a custom box all landed the digits low and
            // off-centre, for the same root reason each time: a text field's
            // height and baseline are its own business, and every trick for
            // overriding them — a background with padding, an explicit height, a
            // stack that centres it — fought that instead of using it. The
            // bordered style already centres its text properly and insets it from
            // the right edge, so the fix is to stop reinventing it.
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
                    // Follow changes made elsewhere — the overlay being dragged,
                    // the grid picker, the arrows — but never clobber typing in
                    // progress. A focused field the user hasn't touched still
                    // follows along.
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

    /// Hand-rolled rather than `Stepper(value:in:step:)`, which reads and writes
    /// the binding directly and so steps from the stored value while ignoring
    /// anything typed but not yet committed. That produced the wrong number
    /// twice over: click an arrow after typing "500" and it stepped 340 → 341,
    /// then losing focus committed the stale "500" on top — the new value
    /// appearing first and the old one landing after it.
    ///
    /// Stepping from what's on screen fixes both halves: the arrow takes the
    /// typed number as its starting point and writes the result straight to the
    /// field, which leaves nothing pending to be committed later.
    private var stepper: some View {
        Stepper(
            "",
            onIncrement: shownValue < range.upperBound ? { nudge(by: step) } : nil,
            onDecrement: shownValue > range.lowerBound ? { nudge(by: -step) } : nil
        )
        .labelsHidden()
        .controlSize(.small)
    }

    private func nudge(by delta: Double) {
        write(shownValue + delta)
    }

    private func commit() {
        // Nothing typed: re-display rather than write, so a focus change can't
        // resurrect an older number.
        guard hasPendingEdit else {
            display(value)
            return
        }
        guard let parsed = Double(text.trimmingCharacters(in: .whitespaces)) else {
            display(value) // unparseable: restore the live value
            return
        }
        write(parsed)
    }

    /// Rounds to the field's precision, clamps to its range, publishes, and
    /// re-displays — the single path by which this field changes anything.
    private func write(_ newValue: Double) {
        let rounded = Self.round(newValue, decimals: decimals)
        let clamped = min(max(rounded, range.lowerBound), range.upperBound)
        value = clamped
        display(clamped)
    }

    private func display(_ newValue: Double) {
        text = Self.format(newValue, decimals: decimals)
        displayedText = text
    }

    private static func round(_ value: Double, decimals: Int) -> Double {
        let factor = pow(10.0, Double(decimals))
        return (value * factor).rounded() / factor
    }

    private static func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }
}
