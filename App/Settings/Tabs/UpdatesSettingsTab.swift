import SwiftUI

struct UpdatesSettingsTab: View {
    @Binding var settings: AppSettings

    private var language: AppLanguage { settings.language }

    var body: some View {
        Form {
            Section {
                // Type an exact value; the arrows are there for nudging, not as
                // the only way in. One control per row, since an HStack of two
                // inside a Form hoists the first child into the label slot.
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

    private var hours: Int { settings.refreshMinutes / 60 }
    private var minutes: Int { settings.refreshMinutes % 60 }

    /// Both setters clamp the combined total into `refreshMinutesRange`, so the
    /// interval can never land on 0 (which would busy-loop the refresh timer)
    /// or exceed 24 hours.
    private func setHours(_ newHours: Int) {
        settings.refreshMinutes = clampTotal(newHours * 60 + minutes)
    }

    private func setMinutes(_ newMinutes: Int) {
        settings.refreshMinutes = clampTotal(hours * 60 + newMinutes)
    }

    private func clampTotal(_ total: Int) -> Int {
        min(max(total, AppSettings.refreshMinutesRange.lowerBound),
            AppSettings.refreshMinutesRange.upperBound)
    }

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
