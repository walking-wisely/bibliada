import SwiftUI

struct AppearanceSettingsTab: View {
    @Binding var settings: AppSettings

    // Picked once when the tab appears — in the translation currently
    // selected in General — rather than inline in `body`: every settings
    // tweak (dragging a slider, moving a color picker) re-evaluates `body`,
    // and `VerseProvider.bundledRandom()` called there would reroll the
    // preview's verse on every single change instead of just once. Rerolled
    // explicitly, below, only when the translation itself changes, so the
    // preview actually reflects what the card will show rather than being
    // stuck in whatever translation happened to be picked at launch.
    @State private var previewVerse: Verse

    init(settings: Binding<AppSettings>) {
        _settings = settings
        _previewVerse = State(initialValue: VerseProvider.bundledRandom(enabledTranslations: [settings.wrappedValue.translationID]))
    }

    /// Small enough that the controls below still get most of the window, big
    /// enough for the card's proportions and a line or two of verse to read
    /// honestly.
    private let previewHeight: CGFloat = 132

    /// The preview sits outside the scrolling `Form` rather than in a section at
    /// the top of it, so it stays put while the settings scroll underneath —
    /// dragging Corner radius at the bottom of the list still shows the corners
    /// changing.
    private var language: AppLanguage { settings.language }

    var body: some View {
        VStack(spacing: 0) {
            preview
            Divider()
            Form {
                Section(language.t(.presets)) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(GradientTheme.presets) { preset in
                                ThemeSwatchButton(
                                    preset: preset,
                                    isSelected: settings.theme == preset.theme
                                ) {
                                    settings.theme = preset.theme
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section {
                    ColorPicker(
                        language.t(.startColor),
                        selection: Binding(
                            get: { settings.theme.startColor.color },
                            set: { settings.theme.startColor = RGBAColor($0) }
                        ),
                        supportsOpacity: false
                    )
                    ColorPicker(
                        language.t(.endColor),
                        selection: Binding(
                            get: { settings.theme.endColor.color },
                            set: { settings.theme.endColor = RGBAColor($0) }
                        ),
                        supportsOpacity: false
                    )
                    SliderSettingRow(label: language.t(.direction), value: $settings.theme.angle, range: 0...360, step: 1, suffix: "°")
                } header: {
                    Text(language.t(.gradient))
                } footer: {
                    Text(language.t(.gradientFooter))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section(language.t(.textSectionHeader)) {
                    FontPicker(selection: $settings.font, language: language)
                    // Lives here rather than under Gradient: it's the colour of
                    // the text, and the thing it has to stay legible against is
                    // chosen two sections up either way.
                    ColorPicker(
                        language.t(.textColor),
                        selection: Binding(
                            get: { settings.theme.textColor.color },
                            set: { settings.theme.textColor = RGBAColor($0) }
                        ),
                        supportsOpacity: false
                    )
                }

                Section(language.t(.cardSectionHeader)) {
                    SliderSettingRow(label: language.t(.cornerRadius), value: $settings.cornerRadius, range: 0...40, step: 1)
                    SliderSettingRow(
                        label: language.t(.opacity),
                        // Opacity is stored 0.2...1.0 but shown/typed as a
                        // 20...100 percentage, so the conversion lives here
                        // rather than inside the row or field.
                        value: Binding<Double>(
                            get: { settings.opacity * 100 },
                            set: { settings.opacity = $0 / 100 }
                        ),
                        range: 20...100,
                        step: 1,
                        suffix: "%"
                    )
                    SliderSettingRow(label: language.t(.textSize), value: $settings.fontScale, range: 0.6...2.0, step: 0.1, decimals: 1, suffix: "×")
                }
            }
            .formStyle(.grouped)
        }
        .onChange(of: settings.translationID) { _, newID in
            previewVerse = VerseProvider.bundledRandom(enabledTranslations: [newID])
        }
    }

    /// The pinned header: a quiet title and the card itself.
    ///
    /// Drawn on `.bar` so the scrolling list reads as passing beneath it rather
    /// than being cut off by it.
    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(language.t(.stylePreview))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            VerseCardView(verse: previewVerse, settings: settings)
                .frame(height: previewHeight)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }
}
