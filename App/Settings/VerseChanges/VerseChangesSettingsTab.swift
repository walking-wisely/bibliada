import SwiftUI

/// The Verse changes settings tab: the refresh interval as hours and
/// minutes, plus preset intervals. Keeps the total within
/// `AppSettings.refreshMinutesRange`.
struct VerseChangesSettingsTab: View {
    /// The app settings; only `refreshMinutes` is written here, within `AppSettings.refreshMinutesRange`.
    @Binding var settings: AppSettings

    /// The language the tab's text is shown in, from `settings`.
    private var language: AppLanguage { settings.language }

    var body: some View {
        Form {
            Section {
                // One control per row: a Form hoists the first child of an HStack into the label slot.
                IntField(
                    label: language.t(.hours),
                    range: 0...24,
                    step: 1,
                    value: Binding<Int>(get: { hours }, set: { setHours($0) })
                )
                IntField(
                    label: language.t(.minutes),
                    range: 0...59,
                    step: 5,
                    value: Binding<Int>(get: { minutes }, set: { setMinutes($0) })
                )

            } header: {
                Text(language.t(.changeVerseEvery))
            } footer: {
                Text(language.t(.changeVerseEveryFooter, settings.widgetFrequency.displayName(language).lowercased()))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(language.t(.quickPresets)) {
                HStack(spacing: 10) {
                    ForEach([15, 30, 60, 180, 720, 1440], id: \.self) { preset in
                        Button(label(forMinutes: preset)) {
                            settings.refreshMinutes = preset
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    /// The whole hours of the refresh interval.
    private var hours: Int { settings.refreshMinutes / 60 }
    /// The minutes left over after whole hours.
    private var minutes: Int { settings.refreshMinutes % 60 }

    /// Sets the hours part, keeping the total in range.
    private func setHours(_ newHours: Int) {
        settings.refreshMinutes = clampTotal(newHours * 60 + minutes)
    }

    /// Sets the minutes part, keeping the total in range.
    private func setMinutes(_ newMinutes: Int) {
        settings.refreshMinutes = clampTotal(hours * 60 + newMinutes)
    }

    /// Limits a total to `refreshMinutesRange`; zero would busy-loop the refresh timer.
    private func clampTotal(_ total: Int) -> Int {
        min(max(total, AppSettings.refreshMinutesRange.lowerBound),
            AppSettings.refreshMinutesRange.upperBound)
    }

    /// A short localized label such as "1 h 30 min" for a preset.
    private func label(forMinutes total: Int) -> String {
        let minutesShort = language.t(.minutesShort)
        let hoursShort = language.t(.hoursShort)
        switch total {
        case ..<60: return "\(total) \(minutesShort)"
        case 1440: return "24 \(hoursShort)"
        default:
            let h = total / 60
            let m = total % 60
            return m == 0 ? "\(h) \(hoursShort)" : "\(h) \(hoursShort) \(m) \(minutesShort)"
        }
    }
}
