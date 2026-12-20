import Foundation

/// An sRGB color with components in 0...1, Codable so themes can be stored in settings.
struct RGBAColor: Codable, Hashable, Sendable {
    /// Red component, 0...1.
    var red: Double
    /// Green component, 0...1.
    var green: Double
    /// Blue component, 0...1.
    var blue: Double
    /// Alpha component, 0...1; 1 is opaque.
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

/// A two-stop linear gradient with its text color, stored in settings and drawn by
/// `VerseCardView`. `angle` is in degrees, 0 meaning top to bottom, turning clockwise. Preset
/// names are stored in widget configurations, so renaming one resets those widgets to the app theme.
struct GradientTheme: Codable, Hashable, Sendable {
    /// The gradient's first stop.
    var startColor: RGBAColor
    /// The gradient's last stop.
    var endColor: RGBAColor
    /// Gradient direction in degrees; 0 is top to bottom, turning clockwise.
    var angle: Double
    /// Color of the verse and reference text.
    var textColor: RGBAColor

    /// The built-in themes in picker order; the first is the default. Names are stored in widget configurations.
    static let presets: [ThemePreset] = [
        ThemePreset(
            name: "Indigo Dusk",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.18, green: 0.15, blue: 0.42),
                endColor: RGBAColor(red: 0.42, green: 0.24, blue: 0.62),
                angle: 135,
                textColor: RGBAColor(red: 1, green: 1, blue: 1)
            )
        ),
        ThemePreset(
            name: "Dawn Peach",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.98, green: 0.78, blue: 0.62),
                endColor: RGBAColor(red: 0.93, green: 0.51, blue: 0.55),
                angle: 135,
                textColor: RGBAColor(red: 0.25, green: 0.1, blue: 0.12)
            )
        ),
        ThemePreset(
            name: "Forest",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.08, green: 0.28, blue: 0.2),
                endColor: RGBAColor(red: 0.2, green: 0.45, blue: 0.28),
                angle: 160,
                textColor: RGBAColor(red: 1, green: 1, blue: 1)
            )
        ),
        ThemePreset(
            name: "Slate",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.22, green: 0.26, blue: 0.31),
                endColor: RGBAColor(red: 0.42, green: 0.47, blue: 0.53),
                angle: 145,
                textColor: RGBAColor(red: 1, green: 1, blue: 1)
            )
        ),
        ThemePreset(
            name: "Sand",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.94, green: 0.87, blue: 0.71),
                endColor: RGBAColor(red: 0.82, green: 0.68, blue: 0.48),
                angle: 135,
                textColor: RGBAColor(red: 0.28, green: 0.2, blue: 0.09)
            )
        ),
        ThemePreset(
            name: "Midnight",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.02, green: 0.04, blue: 0.12),
                endColor: RGBAColor(red: 0.13, green: 0.16, blue: 0.32),
                angle: 120,
                textColor: RGBAColor(red: 0.9, green: 0.92, blue: 1)
            )
        ),
        ThemePreset(
            name: "Ocean",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.02, green: 0.32, blue: 0.44),
                endColor: RGBAColor(red: 0.09, green: 0.58, blue: 0.62),
                angle: 145,
                textColor: RGBAColor(red: 1, green: 1, blue: 1)
            )
        ),
        ThemePreset(
            name: "Plum",
            theme: GradientTheme(
                startColor: RGBAColor(red: 0.28, green: 0.09, blue: 0.24),
                endColor: RGBAColor(red: 0.52, green: 0.19, blue: 0.38),
                angle: 135,
                textColor: RGBAColor(red: 1, green: 1, blue: 1)
            )
        ),
    ]

    static let `default`: GradientTheme = presets[0].theme
}

/// A named built-in theme offered in the pickers.
struct ThemePreset: Identifiable, Hashable, Sendable {
    /// Identity for pickers; the preset name.
    var id: String { name }
    /// The preset's display name, also its id in widget configurations; renaming it resets those widgets to the app theme.
    let name: String
    /// The preset's colors.
    let theme: GradientTheme
}
