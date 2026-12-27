import WidgetKit

/// One moment in the widget's timeline: a verse and the app's settings.
struct VerseEntry: TimelineEntry {
    /// When WidgetKit shows this entry.
    let date: Date
    /// The verse to show.
    let verse: Verse
    /// The app's settings, which every widget follows.
    let settings: AppSettings
}

/// Supplies the widget's timeline entries.
///
/// macOS rations widget reloads (roughly 40-70 a day across all widgets), so the requested
/// frequency is only approximate. Each timeline therefore carries up to 24 entries with
/// different verses, about a day's worth at the app's interval, for WidgetKit to step
/// through between reloads.
///
/// Which verses come when, and when to ask again, is `WidgetTimeline`'s: its timing follows the
/// last fetch date, by `RefreshTiming`, as the app's schedule does, so a reload asked for right
/// after the app's fetch shows the app's verse and draws nothing. Every entry carries the same
/// settings: the app's, as a widget has none of its own.
struct VerseTimelineProvider: TimelineProvider {
    typealias Entry = VerseEntry

    /// Returns the reader over the widget's stores, which lives on the main actor.
    let stores: @Sendable () async -> WidgetStoreReader
    /// Returns the last cached verse when it is in the translation a draw for the given id would use, or `nil`.
    let cachedVerse: @Sendable (_ translationID: String) async -> UsableVerse?
    /// Advances the shuffle and returns the next verse in one of the given translations.
    let nextVerse: @Sendable (_ enabledTranslations: [String]) async -> Verse
    /// Source of the current time.
    let now: @Sendable () -> Date

    init(
        stores: @escaping @Sendable () async -> WidgetStoreReader,
        cachedVerse: @escaping @Sendable (_ translationID: String) async -> UsableVerse?,
        nextVerse: @escaping @Sendable (_ enabledTranslations: [String]) async -> Verse,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.stores = stores
        self.cachedVerse = cachedVerse
        self.nextVerse = nextVerse
        self.now = now
    }

    /// Returns a bundled verse with default settings, without touching the shared container.
    func placeholder(in context: Context) -> VerseEntry {
        VerseEntry(date: now(), verse: VerseProvider.bundledRandom(), settings: .default)
    }

    /// Hands `snapshotEntry()` to WidgetKit.
    func getSnapshot(in context: Context, completion: @escaping @Sendable (VerseEntry) -> Void) {
        Task { completion(await snapshotEntry()) }
    }

    /// Hands `timelineEntries()` to WidgetKit.
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<VerseEntry>) -> Void) {
        Task { completion(await timelineEntries()) }
    }

    /// Returns the cached verse when usable and not due, or a bundled one, without advancing the shuffle.
    func snapshotEntry() async -> VerseEntry {
        let settings = await appSettings(request: .snapshot)
        let verse = WidgetTimeline.snapshotVerse(
            settings: settings, cached: await cachedVerse(settings.translationID), now: now()
        )
        return VerseEntry(date: now(), verse: verse, settings: settings)
    }

    /// Builds a day of entries from the last fetch: the cached verse, or a new one when needed, then other curated verses in its translation.
    func timelineEntries() async -> Timeline<VerseEntry> {
        let settings = await appSettings(request: .timeline)

        var generator = SystemRandomNumberGenerator()
        let built = await WidgetTimeline.build(
            translationID: settings.translationID,
            interval: WidgetTimeline.interval(for: settings),
            cached: await cachedVerse(settings.translationID),
            now: now(),
            draw: { await nextVerse([settings.translationID]) },
            using: &generator
        )
        let entries = built.entries.map { VerseEntry(date: $0.date, verse: $0.verse, settings: settings) }
        return Timeline(entries: entries, policy: .after(built.reloadDate))
    }

    /// Returns the app's settings as the store reader gives them for `request`.
    @MainActor
    private func appSettings(request: WidgetRequest) async -> AppSettings {
        await stores().settings(for: request)
    }
}
