import SwiftUI

/// The About settings tab: what the app is, links to the privacy policy,
/// support and source, and acknowledgements.
struct AboutSettingsTab: View {
    /// The language the tab's text is shown in.
    let language: AppLanguage

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bibliada")
                        .font(.title3.weight(.semibold))
                    Text(language.t(.aboutTagline))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section {
                Link(language.t(.aboutPrivacyPolicy), destination: URL(string: "https://walking-wisely.github.io/bibliada/privacy-policy.html")!)
                Link(language.t(.aboutSupport), destination: URL(string: "https://github.com/walking-wisely/bibliada/issues")!)
                Link(language.t(.aboutSourceCode), destination: URL(string: "https://github.com/walking-wisely/bibliada")!)
            }

            Section {
                Text(language.t(.aboutNotAffiliated))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(language.t(.aboutTranslationsCredit))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text(language.t(.aboutAcknowledgementsSectionHeader))
            }

            Section {
                Text(language.t(.aboutAcknowledgement))
                    .font(.callout.weight(.medium))
            }
        }
        .formStyle(.grouped)
    }
}
