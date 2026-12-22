import Foundation

/// Parsing, rounding, clamping and formatting of the numbers typed into the
/// settings rows' value fields.
enum NumericInput {
    /// The finite number in `text`, ignoring surrounding spaces; `nan` and `inf` are not numbers here.
    static func parse(_ text: String) -> Double? {
        guard let parsed = Double(text.trimmingCharacters(in: .whitespaces)), parsed.isFinite else { return nil }
        return parsed
    }

    /// The whole number in `text`, rounding a fractional entry rather than rejecting it; nil when it does not fit an `Int`.
    static func parseInt(_ text: String) -> Int? {
        guard let parsed = parse(text)?.rounded() else { return nil }
        return Int(exactly: parsed)
    }

    /// `value` rounded to `decimals` places.
    static func round(_ value: Double, decimals: Int) -> Double {
        let factor = pow(10.0, Double(decimals))
        return (value * factor).rounded() / factor
    }

    /// `value` limited to `range`.
    static func clamp<Value: Comparable>(_ value: Value, to range: ClosedRange<Value>) -> Value {
        min(max(value, range.lowerBound), range.upperBound)
    }

    /// `value` rounded to `decimals` places and limited to `range`.
    static func committed(_ value: Double, decimals: Int, in range: ClosedRange<Double>) -> Double {
        clamp(round(value, decimals: decimals), to: range)
    }

    /// `value` rounded to the nearest multiple of `step` within `range`.
    static func snap(_ value: Double, to step: Double, in range: ClosedRange<Double>) -> Double {
        guard step > 0 else { return value }
        let stepped = (value / step).rounded() * step
        return clamp(stepped, to: range)
    }

    /// `value` as text with exactly `decimals` places.
    static func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }
}
