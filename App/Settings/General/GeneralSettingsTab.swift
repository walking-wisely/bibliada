import AppKit
import SwiftUI

/// The General settings tab: kept copies of settings that could not be read, interface language,
/// launch at login, overlay toggles, translation choice and Quit. Offers to switch the translation
/// when the interface language changes to one a bundled translation is in.
struct GeneralSettingsTab: View {
    /// The settings being edited; writes go straight through to the store.
    @Binding var settings: AppSettings
    /// The settings store, read only for whether the App Group defaults are shared.
    let settingsStore: SettingsStore
    /// The kept copies; this tab tells of the settings one.
    let keptCopies: KeptCopies

    /// A bundled translation in the newly chosen interface language to offer switching to;
    /// nil when no offer is shown.
    @State private var suggestedTranslation: TranslationMeta?

    /// The login item's state, re-read each time the tab appears and each time the app becomes active.
    @State private var launchAtLogin = LaunchAtLogin(service: SystemLoginItem(), activations: .default)

    /// The interface language the tab's text is shown in.
    private var language: AppLanguage { settings.language }

    var body: some View {
        Form {
            KeptCopySection(model: keptCopies, kinds: [.settings], language: language)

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
                    get: { launchAtLogin.isOn },
                    set: { launchAtLogin.setEnabled($0) }
                ))
                if launchAtLogin.needsApproval {
                    Text(language.t(.launchAtLoginApprovalHint))
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Button(language.t(.openLoginItems)) {
                        launchAtLogin.openLoginItems()
                    }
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

    /// Suggests a bundled translation in the new language if the current one is in another.
    private func handleLanguageChange(to newLanguage: AppLanguage) {
        guard let currentMeta = BundledTranslations.meta(id: settings.translationID),
              currentMeta.language != newLanguage.translationLanguageCode,
              let match = BundledTranslations.firstMeta(languageCode: newLanguage.translationLanguageCode)
        else { return }
        suggestedTranslation = match
    }
}
