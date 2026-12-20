import SwiftUI

/// A full slider-backed setting row: label, the slider itself flanked by its
/// own min/max as small caption hints (so the range never has to be guessed
/// by dragging to the end), and an exact-value field with stepper.
///
/// Layout notes, since this row is fussier than it looks:
///
/// * The whole control group lives inside a single `LabeledContent`, not as
///   loose subviews of the row. Handing a grouped `Form` a multi-view `HStack`
///   lets it decide for itself which subviews are "label" and which are
///   "content", which is what used to strand the min hint way off at the left
///   of the row with a dead gap before the slider. One label, one content
///   view: the columns then line up with the `ColorPicker`/`Picker` rows.
/// * `hintWidth` is fixed and the value field group is `fixedSize`, so every
///   slider in a section starts and ends on the same x regardless of whether
///   its hints read "0" or "0.6×" — ragged track edges were the other half of
///   the mess.
/// * Everything is centered on one horizontal axis at the shared
///   `settingRowHeight`, so rows have identical heights instead of each one
///   being as tall as whatever control it happens to contain.
///
/// Operates entirely in "display units" — a caller whose underlying setting
/// isn't in the same units as what's shown (Opacity is stored 0.2...1.0 but
/// shown as 20...100%) passes a converting `Binding`, same as any other
/// SwiftUI control.
struct SliderSettingRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var decimals: Int = 0
    var suffix: String = ""

    /// Wide enough for the longest hint any current row shows ("360°", "100%",
    /// "2.0×") at caption size.
    private let hintWidth: CGFloat = 32

    /// Below this much room for the track itself, a slider stops reading as
    /// a slider — its travel shrinks to a sliver and the thumb all but
    /// swallows it. `ViewThatFits` uses this as the horizontal layout's
    /// floor: narrower than this and `compactRow` takes over instead of the
    /// track getting crushed further.
    private let minTrackWidth: CGFloat = 120

    var body: some View {
        // Tries `wideRow` first; once the window is too narrow for it to fit
        // at `minTrackWidth`, falls back to `compactRow`. Both stay mounted
        // candidates rather than a manually-measured switch, so the row
        // reflows live as the window is dragged, not just on next open.
        ViewThatFits(in: .horizontal) {
            wideRow
            compactRow
        }
    }

    private var wideRow: some View {
        LabeledContent {
            HStack(alignment: .center, spacing: 8) {
                hint(range.lowerBound, alignment: .trailing)
                slider
                    .frame(minWidth: minTrackWidth)
                hint(range.upperBound, alignment: .leading)
                InlineNumericField(value: $value, range: range, decimals: decimals, step: step, suffix: suffix)
            }
            .frame(height: settingRowHeight)
        } label: {
            Text(label)
        }
    }

    /// The narrow-window fallback: label and exact-value field share a line,
    /// same as every other settings row, and the slider — with room to
    /// actually act like one — drops to its own line underneath.
    private var compactRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent {
                InlineNumericField(value: $value, range: range, decimals: decimals, step: step, suffix: suffix)
            } label: {
                Text(label)
            }
            HStack(alignment: .center, spacing: 8) {
                hint(range.lowerBound, alignment: .trailing)
                slider
                hint(range.upperBound, alignment: .leading)
            }
        }
    }

    private var slider: some View {
        // A slider given a `step:` draws a row of tiny tick marks under its
        // track — that faint dotted line. The snapping is worth keeping, the
        // dots aren't, so the rounding happens in the binding and the slider
        // itself stays smooth.
        Slider(
            value: Binding(
                get: { value },
                set: { value = Self.snap($0, to: step, in: range) }
            ),
            in: range
        )
        .controlSize(.small)
    }

    private func hint(_ bound: Double, alignment: Alignment) -> some View {
        Text(Self.format(bound, decimals: decimals) + suffix)
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.tertiary)
            .frame(width: hintWidth, alignment: alignment)
    }

    private static func snap(_ value: Double, to step: Double, in range: ClosedRange<Double>) -> Double {
        guard step > 0 else { return value }
        let stepped = (value / step).rounded() * step
        return min(max(stepped, range.lowerBound), range.upperBound)
    }

    private static func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }
}
