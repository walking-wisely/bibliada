import SwiftUI

/// A gradient swatch with the preset's name that applies a theme preset,
/// outlined when it is the current theme.
struct ThemeSwatchButton: View {
    /// The preset whose gradient and name the swatch shows.
    let preset: ThemePreset
    /// Whether the preset's theme is the current one; outlines the swatch.
    let isSelected: Bool
    /// The language the preset's name is shown in.
    let language: AppLanguage
    /// Applies the preset.
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(preset.theme.gradient)
                    .frame(width: 48, height: 48)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2)
                    )
                Text(preset.displayName(in: language))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .frame(width: 60)
    }
}
