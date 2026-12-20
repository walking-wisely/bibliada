import SwiftUI

/// Renders a verse on a gradient card for both the desktop overlay (up to about 1400x900) and
/// the widget (down to about 150x150), so every size is derived from the available space.
struct VerseCardView: View {
    /// The verse to show.
    let verse: Verse
    /// Look of the card: theme, font, font scale, corner radius, opacity and whether the reference shows.
    let settings: AppSettings

    init(verse: Verse, settings: AppSettings) {
        self.verse = verse
        self.settings = settings
    }

    /// Lays out the verse and optional reference with fonts and padding scaled to the card size.
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let shortestSide = min(size.width, size.height)
            let padding = max(shortestSide * 0.09, 10)
            let bodyFontSize = clamp(shortestSide * 0.11, min: 11, max: 46) * settings.fontScale
            let referenceFontSize = clamp(shortestSide * 0.052, min: 9, max: 20) * settings.fontScale

            ZStack {
                settings.theme.gradient

                VStack(alignment: .center, spacing: padding * 0.4) {
                    Spacer(minLength: 0)

                    Text(verse.text)
                        .font(bodyFont(size: bodyFontSize))
                        .foregroundStyle(settings.theme.textColor.color)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)
                        .lineLimit(nil)
                        .shadow(color: .black.opacity(0.18), radius: 2, x: 0, y: 1)

                    if settings.showReference {
                        Text(verse.reference.uppercased())
                            .font(referenceFont(size: referenceFontSize))
                            .tracking(1.2)
                            .foregroundStyle(settings.theme.textColor.color.opacity(0.82))
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.5)
                            .lineLimit(2)
                            .shadow(color: .black.opacity(0.15), radius: 1.5, x: 0, y: 1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(padding)
                .frame(width: size.width, height: size.height)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: settings.cornerRadius, style: .continuous))
            .opacity(settings.opacity)
        }
    }

    /// The verse font for the chosen system design or font family.
    private func bodyFont(size: Double) -> Font {
        switch settings.font {
        case .system(let design):
            return .system(size: size, weight: .medium, design: design.swiftUIDesign)
        case .family(let name):
            // Falls back to the system font if the family was uninstalled.
            return .custom(name, size: size)
        }
    }

    /// The reference font: rounded for system designs, otherwise the chosen family.
    private func referenceFont(size: Double) -> Font {
        switch settings.font {
        case .system:
            return .system(size: size, weight: .semibold, design: .rounded)
        case .family(let name):
            return .custom(name, size: size).weight(.semibold)
        }
    }

    /// Limits `value` to `lower...upper`.
    private func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.min(Swift.max(value, lower), upper)
    }
}

#Preview("Widget Small — 150x150") {
    VerseCardView(
        verse: Verse(
            reference: "John 3:16",
            text: "For God so loved the world, that he gave his one and only Son, that whoever believes in him should not perish, but have eternal life.",
            translation: "WEB"
        ),
        settings: .default
    )
    .frame(width: 150, height: 150)
}

// Truncation worst case: the longest curated verse (Joshua 24:15 KJV, 277 characters) at the
// smallest widget size. If it does not fit, real verses get cut off.
#Preview("Widget Small — worst-case length") {
    VerseCardView(
        verse: Verse(
            reference: "Joshua 24:15",
            text: "And if it seem evil unto you to serve the LORD, choose you this day whom ye will serve; whether the gods which your fathers served that were on the other side of the flood, or the gods of the Amorites, in whose land ye dwell: but as for me and my house, we will serve the LORD.",
            translation: "KJV"
        ),
        settings: .default
    )
    .frame(width: 150, height: 150)
}

#Preview("Widget Medium — 340x160") {
    VerseCardView(
        verse: Verse(
            reference: "Philippians 4:13",
            text: "I can do all things through Christ, who strengthens me.",
            translation: "WEB"
        ),
        settings: .default
    )
    .frame(width: 340, height: 160)
}

#Preview("Overlay Square — 360x360") {
    VerseCardView(
        verse: Verse(
            reference: "Psalm 23:1",
            text: "Yahweh is my shepherd: I shall lack nothing.",
            translation: "WEB"
        ),
        settings: .default
    )
    .frame(width: 360, height: 360)
}

#Preview("Overlay Large — 1400x900") {
    VerseCardView(
        verse: Verse(
            reference: "Isaiah 41:10",
            text: "Don't you be afraid, for I am with you. Don't be dismayed, for I am your God. I will strengthen you. Yes, I will help you. Yes, I will uphold you with the right hand of my righteousness.",
            translation: "WEB"
        ),
        settings: AppSettings(
            theme: GradientTheme.presets[6].theme,
            refreshMinutes: 1440,
            font: .default,
            overlayEnabled: true,
            overlayFrame: CGRect(x: 0, y: 0, width: 1400, height: 900),
            fontScale: 1.0,
            showReference: true,
            translationID: BundledTranslations.defaultID,
            language: .systemDefault,
            cornerRadius: 32,
            opacity: 1.0,
            positionLocked: false,
            clickThrough: false
        )
    )
    .frame(width: 1400, height: 900)
}
