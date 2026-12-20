import SwiftUI
import AppKit

/// Converts between `RGBAColor` and SwiftUI `Color` in sRGB.
extension RGBAColor {
    /// Takes `color`'s sRGB components, or opaque black if it cannot be converted.
    init(_ color: Color) {
        let nsColor = NSColor(color)
        if let converted = nsColor.usingColorSpace(.sRGB) {
            self.init(
                red: Double(converted.redComponent),
                green: Double(converted.greenComponent),
                blue: Double(converted.blueComponent),
                alpha: Double(converted.alphaComponent)
            )
        } else {
            self.init(red: 0, green: 0, blue: 0, alpha: 1)
        }
    }

    /// The SwiftUI color for these components.
    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

/// Renders a `GradientTheme` as a SwiftUI gradient.
extension GradientTheme {
    /// A linear gradient whose start and end points follow `angle`.
    var gradient: LinearGradient {
        let radians = (angle - 90) * .pi / 180
        let dx = cos(radians)
        let dy = sin(radians)
        let start = UnitPoint(x: 0.5 - dx / 2, y: 0.5 - dy / 2)
        let end = UnitPoint(x: 0.5 + dx / 2, y: 0.5 + dy / 2)
        return LinearGradient(
            colors: [startColor.color, endColor.color],
            startPoint: start,
            endPoint: end
        )
    }
}
