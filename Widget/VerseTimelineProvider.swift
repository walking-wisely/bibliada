import AppIntents
import WidgetKit

/// One moment in the widget's timeline: a verse and the app settings with this widget's
/// configuration applied.
struct VerseEntry: TimelineEntry {
    /// When WidgetKit shows this entry.
    let date: Date
    /// The verse to show.
    let verse: Verse
    /// App settings with this widget's theme, frequency and reference choice applied.
    let settings: AppSettings
}

/// Supplies the widget's timeline entries.
///
/// macOS rations widget reloads (roughly 40-70 a day across all widgets), so the requested
/// frequency is only approximate. Each timeline therefore carries up to 24 entries with
/// different verses, about a day's worth at the resolved interval, for WidgetKit to step
/// through between reloads.
///
/// Its timing follows the last fetch date, by `RefreshTiming`, as the app's schedule does. The
/// first entry, dated now, shows the cached verse unless that is missing, in another translation
/// or due, and only then draws a new one. Each later entry comes at the next refresh after it, one
/// interval apart and counted from the last fetch, so a reload asked for right after the app's
/// fetch shows the app's verse and draws nothing.
struct VerseTimelineProvider: AppIntentTimelineProvider {
    typealias Entry = VerseEntry
    typealias Intent = VerseWidgetConfigurationIntent

    /// Returns the settings store, which lives on the main actor.
    let settingsStore: @Sendable () async -> SettingsStore
    /// Returns the last cached verse, or `nil` if none.
    let cachedVerse: @Sendable () -> CachedVerse?
    /// Advances the shuffle and returns the next verse in one of the given translations.
    let nextVerse: @Sendable (_ enabledTranslations: [String]) async -> Verse
    /// Source of the current time.
    let now: @Sendable () -> Date

    init(
        settingsStore: @escaping @Sendable () async -> SettingsStore,
        cachedVerse: @escaping @Sendable () -> CachedVerse?,
        nextVerse: @escaping @Sendable (_ enabledTranslations: [String]) async -> Verse,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.settingsStore = settingsStore
        self.cachedVerse = cachedVerse
        self.nextVerse = nextVerse
        self.now = now
    }

    /// Returns a bundled verse with default settings, without touching the shared container.
    func placeholder(in context: Context) -> VerseEntry {
        VerseEntry(date: now(), verse: VerseProvider.bundledRandom(), settings: .default)
    }

    /// Returns the last cached verse, or a bundled one, without advancing the shuffle.
    func snapshot(for configuration: VerseWidgetConfigurationIntent, in context: Context) async -> VerseEntry {
        let settings = await effectiveSettings(for: configuration, reloadFirst: false)
        let verse = cachedVerse()?.verse
            ?? VerseProvider.bundledRandom(enabledTranslations: [settings.translationID])
        return VerseEntry(date: now(), verse: verse, settings: settings)
    }

    /// Builds a day of entries from the last fetch: the cached verse, or a new one when needed, then other curated verses in its translation.
    func timeline(for configuration: VerseWidgetConfigurationIntent, in context: Context) async -> Timeline<VerseEntry> {
        let settings = await effectiveSettings(for: configuration, reloadFirst: true)
        let interval = max(settings.widgetFrequency.interval, 60) // guard against a degenerate 0/negative interval

        let dayInSeconds: TimeInterval = 24 * 60 * 60
        let entryCount = max(1, min(24, Int(dayInSeconds / interval)))

        let cached = cachedVerse()
        let timing = RefreshTiming(lastFetch: cached?.fetchedAt ?? .distantPast, now: now(), interval: interval)
        let firstVerse: Verse
        if let cached, !timing.needsNewVerse(cached: cached, translationID: settings.translationID) {
            firstVerse = cached.verse
        } else {
            firstVerse = await nextVerse([settings.translationID])
        }

        var pool = VerseProvider.curatedVerses(translationID: firstVerse.translation).filter { $0 != firstVerse }
        pool.shuffle()

        let dates = timing.entryDates(count: entryCount)
        let entries = dates.enumerated().map { offset, date in
            let verse = offset == 0 || pool.isEmpty ? firstVerse : pool[(offset - 1) % pool.count]
            return VerseEntry(date: date, verse: verse, settings: settings)
        }

        return Timeline(entries: entries, policy: .after(dates[dates.count - 1]))
    }

    /// Returns the app settings with this widget's theme, frequency and reference choices applied.
    @MainActor
    private func effectiveSettings(for configuration: VerseWidgetConfigurationIntent, reloadFirst: Bool) async -> AppSettings {
        let store = await settingsStore()
        if reloadFirst {
            store.reload()
        }
        var settings = store.settings
        settings.theme = configuration.theme.resolvedTheme(appTheme: settings.theme)
        settings.showReference = configuration.showReference
        if let frequency = configuration.frequency.updateFrequency {
            settings.refreshMinutes = Int(frequency.interval / 60)
        }
        return settings
    }
}
