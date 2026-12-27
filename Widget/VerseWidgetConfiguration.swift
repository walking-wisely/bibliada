import AppIntents
import WidgetKit

/// A gradient theme choice in a widget's configuration UI.
///
/// Entities are built at runtime from `GradientTheme.presets`, so the picker follows the preset
/// list. The `useAppSettings` sentinel, the default, means "use the app's current theme".
/// The id is the preset name and is stored in each placed widget's configuration.
struct ThemeEntity: AppEntity {
    /// The parameter type's name in the configuration UI.
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Colours"
    /// Lists the entities for the picker.
    static let defaultQuery = ThemeEntityQuery()

    /// A preset name, or `useAppSettingsID`; stored in the widget's configuration.
    let id: String

    /// Shows "Match the app" for the sentinel, otherwise the preset name.
    var displayRepresentation: DisplayRepresentation {
        guard id != Self.useAppSettingsID else { return DisplayRepresentation(title: "Match the app") }
        let name = GradientTheme.presets.first { $0.name == id }?.displayName(in: .systemDefault) ?? id
        return DisplayRepresentation(title: "\(name)")
    }

    /// Id of the sentinel that follows the app's theme; stored in widget configurations.
    static let useAppSettingsID = "__useAppSettings__"
    /// The sentinel entity, the default choice.
    static let useAppSettings = ThemeEntity(id: useAppSettingsID)

    /// Returns the chosen preset, or `appTheme` for the sentinel or a preset that no longer exists.
    func resolvedTheme(appTheme: GradientTheme) -> GradientTheme {
        guard id != Self.useAppSettingsID else {
            return appTheme
        }
        return GradientTheme.presets.first(where: { $0.name == id })?.theme
            ?? appTheme
    }
}

/// Lists the theme entities for the widget configuration picker.
struct ThemeEntityQuery: EntityQuery {
    /// Returns the entities whose ids are in `identifiers`.
    func entities(for identifiers: [ThemeEntity.ID]) async throws -> [ThemeEntity] {
        let all = Self.allEntities()
        return all.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [ThemeEntity] {
        Self.allEntities()
    }

    func defaultResult() async -> ThemeEntity? {
        ThemeEntity.useAppSettings
    }

    /// Returns the sentinel followed by one entity per preset.
    private static func allEntities() -> [ThemeEntity] {
        [ThemeEntity.useAppSettings] + GradientTheme.presets.map { ThemeEntity(id: $0.name) }
    }
}

/// A verse-change frequency choice in a widget's configuration UI.
///
/// Mirrors `UpdateFrequency` plus a `useAppSettings` sentinel, the default, meaning "use the
/// app's frequency". Raw values are stored in placed widgets' configurations; do not rename cases.
enum FrequencyOption: String, AppEnum {
    case useAppSettings
    case hourly
    case every3Hours
    case every6Hours
    case every12Hours
    case daily

    /// The parameter type's name in the configuration UI.
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "How often the verse changes"

    /// Each option's label in the configuration UI.
    static let caseDisplayRepresentations: [FrequencyOption: DisplayRepresentation] = [
        .useAppSettings: "Match the app",
        .hourly: "Every hour",
        .every3Hours: "Every 3 hours",
        .every6Hours: "Every 6 hours",
        .every12Hours: "Every 12 hours",
        .daily: "Once a day",
    ]

    /// The matching `UpdateFrequency`, or `nil` for the sentinel.
    var updateFrequency: UpdateFrequency? {
        switch self {
        case .useAppSettings: return nil
        case .hourly: return .hourly
        case .every3Hours: return .every3Hours
        case .every6Hours: return .every6Hours
        case .every12Hours: return .every12Hours
        case .daily: return .daily
        }
    }
}

/// Per-widget configuration edited in "Edit Widget": theme, verse-change frequency and
/// whether the reference is shown. Theme and frequency default to following the app.
struct VerseWidgetConfigurationIntent: WidgetConfigurationIntent {
    /// The intent's title in "Edit Widget".
    static let title: LocalizedStringResource = "Verse widget options"
    /// The explanation shown in "Edit Widget".
    static let description = IntentDescription(
        "Choose the colours, how often the verse changes, and whether the reference is shown — for this widget only."
    )

    /// The widget's theme, or the sentinel to follow the app.
    @Parameter(title: "Theme", default: ThemeEntity.useAppSettings)
    var theme: ThemeEntity

    /// The widget's verse-change frequency, or the sentinel to follow the app.
    @Parameter(title: "Change verse every", default: .useAppSettings)
    var frequency: FrequencyOption

    /// Whether this widget shows the verse reference; defaults to shown.
    @Parameter(title: "Show verse reference", default: true)
    var showReference: Bool

    /// The sentence summarising the options in "Edit Widget".
    static var parameterSummary: some ParameterSummary {
        Summary("Show a verse in \(\.$theme), changing \(\.$frequency)") {
            \.$showReference
        }
    }
}
