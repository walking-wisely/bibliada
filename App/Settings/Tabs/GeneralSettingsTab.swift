import AppKit
import SwiftUI

struct GeneralSettingsTab: View {
    @Binding var settings: AppSettings
    var settingsStore = SettingsStore.shared

    /// Set right after the user changes `settings.language`, when a bundled
    /// translation exists in that language and the current translation isn't
    /// already it — cleared once the confirmation dialog is dismissed either
    /// way. See `handleLanguageChange`.
    @State private var suggestedTranslation: TranslationMeta?

    @State private var launchAtLogin = LaunchAtLogin()

    private var language: AppLanguage { settings.language }

    var body: some View {
        Form {
            Section {
                Picker(language.t(.languageLabel), selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .onChange(of: settings.language) { _, newLanguage in
                    handleLanguageChange(to: newLanguage)
                }
            } header: {
                Text(language.t(.interfaceLanguageSectionHeader))
            }

            Section {
                Toggle(language.t(.launchAtLogin), isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { launchAtLogin.setEnabled($0) }
                ))
                if launchAtLogin.needsApproval {
                    Text(language.t(.launchAtLoginApprovalHint))
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                if let error = launchAtLogin.lastError {
                    Text(language.t(.launchAtLoginFailedHint, error))
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Toggle(language.t(.showVerseOnDesktop), isOn: $settings.overlayEnabled)

                Toggle(language.t(.lockPosition), isOn: $settings.positionLocked)
                    .disabled(!settings.overlayEnabled)
                if !settings.overlayEnabled {
                    Text(language.t(.enableOverlayHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if settings.positionLocked {
                    Text(language.t(.lockedHint))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle(language.t(.showReferenceToggle), isOn: $settings.showReference)
                Text(language.t(.perWidgetReferenceHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                TranslationPickerView(selectedID: $settings.translationID, language: language)
            } header: {
                Text(language.t(.translationsSectionHeader))
            } footer: {
                Text(language.t(.translationsFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !settingsStore.isShared {
                Section {
                    Label(
                        language.t(.widgetsNotSharedWarning),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                Button(language.t(.quit), role: .destructive) {
                    NSApplication.shared.terminate(nil)
                }
                .controlSize(.small)
                .tint(.red)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
        }
        .onAppear { launchAtLogin.refresh() }
        .confirmationDialog(
            language.t(.switchTranslationTitle),
            isPresented: Binding(
                get: { suggestedTranslation != nil },
                set: { if !$0 { suggestedTranslation = nil } }
            ),
            presenting: suggestedTranslation
        ) { match in
            Button(language.t(.switchTranslationConfirm)) {
                settings.translationID = match.id
                suggestedTranslation = nil
            }
            Button(language.t(.switchTranslationKeep), role: .cancel) {
                suggestedTranslation = nil
            }
        } message: { match in
            Text(language.t(.switchTranslationMessage, language.displayName, match.displayName))
        }
    }

    /// Offers to switch the Bible translation to match a newly chosen
    /// interface language — but only when a bundled translation actually
    /// exists in that language and the current translation isn't already it,
    /// so the prompt never appears with nothing useful to suggest.
    private func handleLanguageChange(to newLanguage: AppLanguage) {
        guard let currentMeta = BundledTranslations.meta(id: settings.translationID),
              currentMeta.language != newLanguage.translationLanguageCode,
              let match = BundledTranslations.firstMeta(languageCode: newLanguage.translationLanguageCode)
        else { return }
        suggestedTranslation = match
    }
}
