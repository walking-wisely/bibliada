import Foundation

/// The verses and dates of one widget timeline, worked out without WidgetKit; the timeline
/// provider only wraps them in entries.
///
/// There are `entryCount(interval:)` entries, about a day's worth and at least one. The first is
/// dated now and shows the cached verse when it is a `UsableVerse` (in the translation a draw would
/// use) and no refresh is due
/// by `RefreshTiming`; otherwise it shows a verse from `draw`, which is called only then and only
/// once. Each later entry comes at the next refresh after the one before, one interval apart and
/// counted from the last fetch. Later entries show the other curated verses in the first verse's
/// translation in a shuffled order, each once before any comes again, and the first verse when
/// there are none. WidgetKit is asked for the next timeline at the refresh after the last entry, so
/// the last entry stays up as long as the others and a one-entry timeline is not asked for again
/// at once.
struct WidgetTimeline: Sendable {
    /// One verse and the moment WidgetKit shows it.
    struct Entry: Equatable, Sendable {
        /// When the entry is shown.
        let date: Date
        /// The verse it shows.
        let verse: Verse
    }

    /// The most entries one timeline holds.
    static let maxEntries = 24

    /// At least one and at most `maxEntries`, dates ascending; the first is dated now.
    let entries: [Entry]
    /// When WidgetKit should ask for the next timeline; later than every entry's date.
    let reloadDate: Date

    /// The seconds between entries: the app's refresh setting rounded down to a cadence a widget can keep, one hour at least.
    static func interval(for settings: AppSettings) -> TimeInterval {
        settings.widgetFrequency.interval
    }

    /// How many entries a timeline at `interval` seconds holds: a day's worth, from 1 to `maxEntries`.
    static func entryCount(interval: TimeInterval) -> Int {
        max(1, min(maxEntries, Int(24 * 60 * 60 / interval)))
    }

    /// The verse a snapshot shows: the cached one when usable and not due, else a bundled one in the settings translation.
    static func snapshotVerse(settings: AppSettings, cached: UsableVerse?, now: Date) -> Verse {
        let timing = RefreshTiming(lastFetch: cached?.fetchedAt ?? .distantPast, now: now, interval: interval(for: settings))
        if let cached, !timing.needsNewVerse(cached: cached) { return cached.verse }
        return VerseProvider.bundledRandom(enabledTranslations: [settings.translationID])
    }

    /// Builds the timeline for `translationID` at `interval` seconds (at least 60) from the cached verse and the time now.
    static func build(
        translationID: String,
        interval: TimeInterval,
        cached: UsableVerse?,
        now: Date,
        draw: () async -> Verse,
        curated: (_ translationID: String) -> [Verse] = VerseProvider.curatedVerses(translationID:),
        using generator: inout some RandomNumberGenerator
    ) async -> WidgetTimeline {
        let timing = RefreshTiming(lastFetch: cached?.fetchedAt ?? .distantPast, now: now, interval: interval)
        let firstVerse: Verse
        if let cached, !timing.needsNewVerse(cached: cached) {
            firstVerse = cached.verse
        } else {
            firstVerse = await draw()
        }

        let others = curated(firstVerse.translation).filter { $0 != firstVerse }.shuffled(using: &generator)
        let count = entryCount(interval: interval)
        let dates = timing.entryDates(count: count + 1)
        let entries = dates.prefix(count).enumerated().map { offset, date in
            Entry(date: date, verse: offset == 0 || others.isEmpty ? firstVerse : others[(offset - 1) % others.count])
        }
        return WidgetTimeline(entries: entries, reloadDate: dates[count])
    }
}
