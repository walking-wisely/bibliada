import SwiftUI

/// The Appearance settings tab: gradient presets and colors, font, text color
/// and card shape, under a pinned live preview of the verse card that stays
/// in view while the controls scroll.
struct AppearanceSettingsTab: View {
    /// The settings being edited; writes go straight through to the store.
    @Binding var settings: AppSettings

    /// A random bundled verse from the selected translation, shown in the preview.
    /// Held in state so it rerolls only on a translation change, not on every edit.
    @State private var previewVerse: Verse

    /// Picks a preview verse from the selected translation.
    init(settings: Binding<AppSettings>) {
        _settings = settings
        _previewVerse = State(initialValue: VerseProvider.bundledRandom(enabledTranslations: [settings.wrappedValue.translationID]))
    }

    /// Height of the preview card, in points.
    private let previewHeight: CGFloat = 132

    /// The interface language the tab's text is shown in.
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
                                    isSelected: settings.theme == preset.theme,
                                    language: language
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
                        // Stored as 0.2...1.0, shown as a percentage.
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

    /// The pinned header with a title and the live verse card.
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
