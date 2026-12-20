import Foundation

/// Parsing, rounding, clamping and formatting of the numbers typed into the
/// settings rows' value fields.
enum NumericInput {
    static func parse(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces))
    }

    /// Parsed as `Double` first: a typed "17.6" should round to 18 rather than
    /// being rejected outright just because `Int("17.6")` is nil.
    static func parseInt(_ text: String) -> Int? {
        guard let parsed = parse(text) else { return nil }
        return Int(parsed.rounded())
    }

    static func round(_ value: Double, decimals: Int) -> Double {
        let factor = pow(10.0, Double(decimals))
        return (value * factor).rounded() / factor
    }

    static func clamp<Value: Comparable>(_ value: Value, to range: ClosedRange<Value>) -> Value {
        min(max(value, range.lowerBound), range.upperBound)
    }

    static func committed(_ value: Double, decimals: Int, in range: ClosedRange<Double>) -> Double {
        clamp(round(value, decimals: decimals), to: range)
    }

    static func snap(_ value: Double, to step: Double, in range: ClosedRange<Double>) -> Double {
        guard step > 0 else { return value }
        let stepped = (value / step).rounded() * step
        return clamp(stepped, to: range)
    }

    static func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }
}
