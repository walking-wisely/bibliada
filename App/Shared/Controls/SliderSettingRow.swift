import SwiftUI

/// A settings row with a label, a slider flanked by its min and max, and an
/// exact-value field with stepper. Works in display units; callers storing
/// other units pass a converting binding. The controls sit in one
/// `LabeledContent` with fixed-width hints so tracks line up across rows, and
/// the slider drops to its own line when the window is too narrow.
struct SliderSettingRow: View {
    /// The row's label.
    let label: String
    /// The value in display units; the slider snaps it to `step` within `range`, and field
    /// commits are rounded to `decimals` and clamped to `range`.
    @Binding var value: Double
    /// The slider's span, shown as min and max hints beside it.
    let range: ClosedRange<Double>
    /// The slider's snap interval and the stepper increment.
    let step: Double
    /// Decimal places the value is rounded to and shown with.
    var decimals: Int = 0
    /// Unit text after the value and the hints; empty for none.
    var suffix: String = ""

    /// Width of each min and max hint, in points, so tracks line up across rows.
    private let hintWidth: CGFloat = 32

    /// Narrowest slider track on the wide row, in points; below it the slider moves to its own line.
    private let minTrackWidth: CGFloat = 120

    var body: some View {
        ViewThatFits(in: .horizontal) {
            wideRow
            compactRow
        }
    }

    /// Label, hints, slider and field on one line.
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

    /// Label and field on one line with the slider on its own line below.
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

    /// A small slider that snaps to `step`.
    private var slider: some View {
        // Snapping in the binding avoids the tick marks `Slider(step:)` draws.
        Slider(
            value: Binding(
                get: { value },
                set: { value = NumericInput.snap($0, to: step, in: range) }
            ),
            in: range
        )
        .controlSize(.small)
    }

    /// A caption showing one end of the range.
    private func hint(_ bound: Double, alignment: Alignment) -> some View {
        Text(NumericInput.format(bound, decimals: decimals) + suffix)
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.tertiary)
            .frame(width: hintWidth, alignment: alignment)
    }
}
