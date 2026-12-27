import Foundation
import Testing

struct WidgetTimelineTests {
    /// A fixed last fetch the tests count from.
    static let fetchedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)
    /// One hour, the shortest widget cadence.
    static let hour: TimeInterval = 3600

    /// A verse with a distinct reference in `translation`.
    static func verse(_ n: Int, _ translation: String = "WEB") -> Verse {
        Verse(reference: "Psalm \(n):1", text: "Verse \(n).", translation: translation)
    }

    /// `count` curated verses in whatever translation is asked for.
    static func curated(_ count: Int) -> (String) -> [Verse] {
        { translation in (1...max(count, 1)).prefix(count).map { verse($0, translation) } }
    }

    /// Counts the draws a build makes and returns `drawn` for each.
    final class Draws: @unchecked Sendable {
        /// The verse every draw returns.
        let drawn: Verse
        /// How many draws were made.
        var count = 0

        /// Draws that return `drawn`.
        init(_ drawn: Verse = verse(900)) {
            self.drawn = drawn
        }

        /// Records one draw and returns `drawn`.
        func draw() -> Verse {
            count += 1
            return drawn
        }
    }

    /// Builds a timeline `elapsed` seconds after `fetchedAt` over `cached` and `curated`.
    static func build(
        translationID: String = "WEB",
        interval: TimeInterval = hour,
        cached: UsableVerse?,
        elapsed: TimeInterval = 600,
        draws: Draws = Draws(),
        curated: @escaping (String) -> [Verse] = curated(40)
    ) async -> WidgetTimeline {
        var generator = VerseProviderSeededGenerator(state: 7)
        return await WidgetTimeline.build(
            translationID: translationID,
            interval: interval,
            cached: cached,
            now: fetchedAt.addingTimeInterval(elapsed),
            draw: { draws.draw() },
            curated: curated,
            using: &generator
        )
    }

    /// The cached verse, fetched at `fetchedAt`.
    static func cached(_ verse: Verse = verse(500)) -> UsableVerse {
        guard let usable = UsableVerse.from(CachedVerse(verse: verse, fetchedAt: fetchedAt), translationID: verse.translation) else {
            fatalError("a bundled translation's verse is usable for it")
        }
        return usable
    }

    @Test func theFirstEntryIsDatedNowAndKeepsACachedVerseThatIsNotDueWithoutDrawing() async {
        let draws = Draws()
        let timeline = await Self.build(cached: Self.cached(), elapsed: 600, draws: draws)
        #expect(timeline.entries[0].date == Self.fetchedAt.addingTimeInterval(600))
        #expect(timeline.entries[0].verse == Self.verse(500))
        #expect(draws.count == 0)
    }

    @Test func aMissingDueOrOtherTranslationCachedVerseIsReplacedByExactlyOneDraw() async {
        for (cached, elapsed) in [
            (nil, 600),
            (Self.cached(), Self.hour),
        ] as [(UsableVerse?, TimeInterval)] {
            let draws = Draws()
            let timeline = await Self.build(cached: cached, elapsed: elapsed, draws: draws)
            #expect(timeline.entries[0].verse == draws.drawn)
            #expect(draws.count == 1)
        }
    }

    @Test func aCachedVerseInAnotherTranslationIsNotUsableAndIsNeverShown() async {
        let other = CachedVerse(verse: Self.verse(500, "KJV"), fetchedAt: Self.fetchedAt)
        #expect(UsableVerse.from(other, translationID: "WEB") == nil)
    }

    @Test func aCachedVerseInTheDefaultTranslationIsKeptWhenTheSettingsTranslationIsNotBundled() async {
        let draws = Draws()
        let cached = Self.cached(Self.verse(500, BundledTranslations.defaultID))
        let timeline = await Self.build(translationID: "NOT-BUNDLED", cached: cached, draws: draws)
        #expect(timeline.entries[0].verse == cached.verse)
        #expect(draws.count == 0)
    }

    @Test func laterEntriesComeAtEachRefreshCountedFromTheLastFetch() async {
        let timeline = await Self.build(interval: 3 * Self.hour, cached: Self.cached(), elapsed: 600)
        #expect(timeline.entries.map(\.date) == [Self.fetchedAt.addingTimeInterval(600)]
            + (1...7).map { Self.fetchedAt.addingTimeInterval(3 * Self.hour * Double($0)) })
    }

    @Test func withTheClockBehindTheLastFetchEntriesStillStartNowAndAscend() async {
        let timeline = await Self.build(cached: Self.cached(), elapsed: -50 * Self.hour)
        let dates = timeline.entries.map(\.date)
        #expect(dates[0] == Self.fetchedAt.addingTimeInterval(-50 * Self.hour))
        #expect(dates == dates.sorted())
        #expect(Set(dates).count == dates.count)
    }

    @Test func aTimelineHoldsADaysWorthOfEntriesFromOneToTwentyFour() {
        #expect(WidgetTimeline.entryCount(interval: 60) == 24)
        #expect(WidgetTimeline.entryCount(interval: Self.hour) == 24)
        #expect(WidgetTimeline.entryCount(interval: 3 * Self.hour) == 8)
        #expect(WidgetTimeline.entryCount(interval: 12 * Self.hour) == 2)
        #expect(WidgetTimeline.entryCount(interval: 24 * Self.hour) == 1)
        #expect(WidgetTimeline.entryCount(interval: 48 * Self.hour) == 1)
    }

    @Test func aBuiltTimelineHasTheCountItsIntervalGives() async {
        for interval in [Self.hour, 6 * Self.hour, 24 * Self.hour] {
            let timeline = await Self.build(interval: interval, cached: Self.cached())
            #expect(timeline.entries.count == WidgetTimeline.entryCount(interval: interval))
        }
    }

    @Test func laterEntriesShowOtherCuratedVersesInTheFirstVersesTranslationEachOnceBeforeAnyRepeats() async {
        let first = Self.verse(3, "KJV")
        let timeline = await Self.build(translationID: "KJV", cached: Self.cached(first), curated: Self.curated(5))
        let later = timeline.entries.dropFirst().map(\.verse)
        let others = Set([1, 2, 4, 5].map { Self.verse($0, "KJV") })
        #expect(Set(later.prefix(4)) == others)
        #expect(Set(later) == others)
        for round in stride(from: 0, to: later.count, by: 4) {
            let slice = later[round..<min(round + 4, later.count)]
            #expect(Set(slice).count == slice.count)
        }
    }

    @Test func laterEntriesAreShuffled() async {
        let timeline = await Self.build(cached: Self.cached(Self.verse(900)), curated: Self.curated(23))
        let later = timeline.entries.dropFirst().map(\.verse)
        #expect(later != Self.curated(23)("WEB"))
        #expect(Set(later) == Set(Self.curated(23)("WEB")))
    }

    @Test func withNoOtherCuratedVerseEveryEntryShowsTheFirstVerse() async {
        let first = Self.verse(1)
        for curated in [Self.curated(0), Self.curated(1)] {
            let timeline = await Self.build(cached: Self.cached(first), curated: curated)
            #expect(timeline.entries.count == 24)
            #expect(timeline.entries.allSatisfy { $0.verse == first })
        }
    }

    @Test func theNextTimelineIsAskedForAtTheRefreshAfterTheLastEntry() async {
        for interval in [Self.hour, 12 * Self.hour] {
            let timeline = await Self.build(interval: interval, cached: Self.cached(), elapsed: 600)
            #expect(timeline.reloadDate == timeline.entries[timeline.entries.count - 1].date.addingTimeInterval(interval))
        }
    }

    @Test func aOneEntryTimelineIsNotAskedForAgainAtOnce() async {
        let timeline = await Self.build(interval: 24 * Self.hour, cached: Self.cached(), elapsed: 600)
        #expect(timeline.entries.count == 1)
        #expect(timeline.reloadDate == Self.fetchedAt.addingTimeInterval(24 * Self.hour))
    }

    @Test func theTimelineIntervalIsTheAppsRefreshSettingRoundedDownToACadence() {
        let expected: [(minutes: Int, hours: Double)] = [
            (1, 1), (179, 1), (180, 3), (359, 3), (360, 6), (719, 6), (720, 12), (1439, 12), (1440, 24),
        ]
        for (minutes, hours) in expected {
            var settings = AppSettings.default
            settings.refreshMinutes = minutes
            #expect(WidgetTimeline.interval(for: settings) == hours * Self.hour, "\(minutes) minutes")
        }
    }
}
