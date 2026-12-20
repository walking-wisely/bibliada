import SwiftUI
import AppKit

extension RGBAColor {
    /// Converts a SwiftUI `Color` to sRGB components via `NSColor`.
    /// Falls back to opaque black if the color space conversion fails.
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

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

extension GradientTheme {
    /// Resolves `angle` (degrees, 0 = top→bottom, clockwise) to unit-space start/end points.
    var gradient: LinearGradient {
        let radians = (angle - 90) * .pi / 180
        let dx = cos(radians)
        let dy = sin(radians)
        // Project a unit vector centered at (0.5, 0.5) onto the unit square.
        let start = UnitPoint(x: 0.5 - dx / 2, y: 0.5 - dy / 2)
        let end = UnitPoint(x: 0.5 + dx / 2, y: 0.5 + dy / 2)
        return LinearGradient(
            colors: [startColor.color, endColor.color],
            startPoint: start,
            endPoint: end
        )
    }
}
