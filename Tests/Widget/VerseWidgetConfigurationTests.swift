import Foundation
import Testing

struct VerseWidgetConfigurationTests {
    /// A theme no preset has.
    static let appTheme = GradientTheme(
        startColor: RGBAColor(red: 0.1, green: 0.2, blue: 0.3),
        endColor: RGBAColor(red: 0.4, green: 0.5, blue: 0.6),
        angle: 17,
        textColor: RGBAColor(red: 1, green: 1, blue: 1)
    )

    @Test func frequencyChoicesKeepTheRawValuesPlacedWidgetsStored() {
        #expect(FrequencyOption.allCases.map(\.rawValue) == [
            "useAppSettings", "hourly", "every3Hours", "every6Hours", "every12Hours", "daily",
        ])
    }

    @Test func theMatchTheAppThemeKeepsTheIDPlacedWidgetsStored() {
        #expect(ThemeEntity.useAppSettings.id == "__useAppSettings__")
    }

    @Test func everyPresetNamePlacedWidgetsMayHaveStoredStillNamesAPreset() {
        let released = ["Indigo Dusk", "Dawn Peach", "Forest", "Slate", "Sand", "Midnight", "Ocean", "Plum"]
        #expect(Set(released).isSubset(of: Set(GradientTheme.presets.map(\.name))))
    }

    @Test func eachFrequencyChoiceButMatchTheAppIsTheCadenceOfTheSameName() {
        #expect(FrequencyOption.useAppSettings.updateFrequency == nil)
        for option in FrequencyOption.allCases where option != .useAppSettings {
            #expect(option.updateFrequency?.rawValue == option.rawValue)
        }
        #expect(Set(FrequencyOption.allCases.compactMap(\.updateFrequency)) == Set(UpdateFrequency.allCases))
    }

    @Test func aChosenPresetGivesItsTheme() {
        for preset in GradientTheme.presets {
            #expect(ThemeEntity(id: preset.name).resolvedTheme(appTheme: Self.appTheme) == preset.theme)
        }
    }

    @Test func matchTheAppOrAPresetNoLongerShippedGivesTheAppTheme() {
        #expect(ThemeEntity.useAppSettings.resolvedTheme(appTheme: Self.appTheme) == Self.appTheme)
        #expect(ThemeEntity(id: "A preset since removed").resolvedTheme(appTheme: Self.appTheme) == Self.appTheme)
    }

    @Test func thePickerOffersMatchTheAppFirstThenEveryPreset() async throws {
        let query = ThemeEntityQuery()
        let ids = try await query.suggestedEntities().map(\.id)
        #expect(ids == [ThemeEntity.useAppSettingsID] + GradientTheme.presets.map(\.name))
        #expect(await query.defaultResult()?.id == ThemeEntity.useAppSettingsID)
    }

    @Test func storedThemeIDsResolveToTheirEntitiesAndUnknownOnesToNone() async throws {
        let query = ThemeEntityQuery()
        let name = GradientTheme.presets[1].name
        #expect(try await query.entities(for: [name, "gone"]).map(\.id) == [name])
    }

    @Test func aWidgetWithNoStoredChoiceFollowsTheAppAndShowsTheReference() {
        let intent = VerseWidgetConfigurationIntent()
        #expect(intent.theme.id == ThemeEntity.useAppSettingsID)
        #expect(intent.frequency == .useAppSettings)
        #expect(intent.showReference)
    }

    @Test func aWidgetCadenceWrittenAsWholeMinutesReadsBackAsThatCadence() {
        for frequency in UpdateFrequency.allCases {
            var settings = AppSettings.default
            settings.refreshMinutes = Int(frequency.interval / 60)
            #expect(settings.widgetFrequency == frequency)
        }
    }
}
