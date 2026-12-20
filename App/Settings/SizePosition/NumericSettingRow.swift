import SwiftUI

/// A settings row with a label, an optional range hint and a value field with
/// stepper, for values that need finer steps than a slider allows, such as
/// size and position in points. Lines up with `SliderSettingRow`.
struct NumericSettingRow: View {
    /// The row's label.
    let label: String
    /// The value being edited; commits are rounded to `decimals` and clamped to `range`.
    @Binding var value: Double
    /// The accepted values, shown as a hint when `showsBounds` is on.
    let range: ClosedRange<Double>
    /// The stepper increment.
    var step: Double = 1
    /// Decimal places the value is rounded to and shown with.
    var decimals: Int = 0
    /// Unit text after the value and the range hint; empty for none.
    var suffix: String = ""
    /// Width of the value field, in points.
    var fieldWidth: CGFloat = 62
    /// Whether the range hint is shown.
    var showsBounds: Bool = true

    var body: some View {
        LabeledContent {
            HStack(alignment: .center, spacing: 8) {
                if showsBounds {
                    Text("\(NumericInput.format(range.lowerBound, decimals: decimals))–\(NumericInput.format(range.upperBound, decimals: decimals))\(suffix)")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
                InlineNumericField(
                    value: $value,
                    range: range,
                    decimals: decimals,
                    step: step,
                    suffix: suffix,
                    fieldWidth: fieldWidth
                )
            }
            .frame(height: settingRowHeight)
        } label: {
            Text(label)
        }
    }
}
