import SwiftUI

/// A settings row with a label, an optional range hint and a value field with
/// stepper, for values that need finer steps than a slider allows, such as
/// size and position in points. Lines up with `SliderSettingRow`.
struct NumericSettingRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var decimals: Int = 0
    var suffix: String = ""
    var fieldWidth: CGFloat = 62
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
