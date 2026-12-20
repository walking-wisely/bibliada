import SwiftUI

/// `SliderSettingRow` without the slider: label, value field, stepper arrows.
///
/// For settings whose useful adjustments are smaller than a slider can express.
/// Size and position are the case in point — a track a couple of hundred points
/// long spanning a whole screen's width moves several pixels per pixel of mouse
/// travel, so "nudge it three to the left" is impossible on it, while the field
/// and the arrows do it exactly. Dragging the overlay itself covers the coarse
/// end that a slider would otherwise be good for.
///
/// Shares the field, stepper and row height with `SliderSettingRow` so the two
/// kinds of row line up wherever they appear together.
struct NumericSettingRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var decimals: Int = 0
    var suffix: String = ""
    /// Wider than the Appearance rows' default: these numbers run to four
    /// digits, and negative positions to five.
    var fieldWidth: CGFloat = 62
    /// The accepted range, spelled out next to the field the way the slider rows
    /// spell theirs out at the ends of the track. Off for rows whose limits are
    /// arbitrary rather than meaningful.
    var showsBounds: Bool = true

    var body: some View {
        LabeledContent {
            HStack(alignment: .center, spacing: 8) {
                if showsBounds {
                    Text("\(Self.format(range.lowerBound, decimals: decimals))–\(Self.format(range.upperBound, decimals: decimals))\(suffix)")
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

    private static func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }
}
