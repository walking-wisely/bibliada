import Foundation
import Testing

struct RefreshTimingTests {
    /// A fixed last fetch the tests count from.
    static let fetchedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Timing `elapsed` seconds after the last fetch, at a ten-minute interval.
    static func timing(after elapsed: TimeInterval, interval: TimeInterval = 600) -> RefreshTiming {
        RefreshTiming(lastFetch: fetchedAt, now: fetchedAt.addingTimeInterval(elapsed), interval: interval)
    }

    /// A cached verse fetched at `fetchedAt` in `translation`.
    static func cached(_ translation: String = "WEB", chosen: String = "WEB") -> UsableVerse? {
        UsableVerse.from(
            CachedVerse(
                verse: Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd.", translation: translation),
                fetchedAt: fetchedAt
            ),
            translationID: chosen
        )
    }

    @Test func aRefreshIsDueOnceAnIntervalHasPassedSinceTheLastFetch() {
        #expect(!Self.timing(after: 599).isDue)
        #expect(Self.timing(after: 600).isDue)
    }

    @Test func aClockBehindTheLastFetchIsDetectedAndNothingIsDue() {
        #expect(!Self.timing(after: 0).isClockBehind)
        #expect(Self.timing(after: -1).isClockBehind)
        #expect(!Self.timing(after: -6000).isDue)
    }

    @Test func theNextRefreshComesWhenTheIntervalSinceTheLastFetchIsUp() {
        #expect(Self.timing(after: 0).untilNext == 600)
        #expect(Self.timing(after: 450).untilNext == 150)
        #expect(Self.timing(after: 600).untilNext == 0)
        #expect(Self.timing(after: 9000).untilNext == 0)
    }

    @Test func withTheClockBehindTheNextRefreshIsOneIntervalFromNow() {
        #expect(Self.timing(after: -1).untilNext == 600)
        #expect(Self.timing(after: -6000).untilNext == 600)
    }

    @Test func aReaderKeepsACachedVerseThatIsNotDueInTheChosenTranslation() {
        #expect(!Self.timing(after: 599).needsNewVerse(cached: Self.cached()))
        #expect(!Self.timing(after: -6000).needsNewVerse(cached: Self.cached()))
    }

    @Test func aReaderDrawsWhenNothingIsCachedItIsInAnotherTranslationOrItIsDue() {
        let notDue = Self.timing(after: 10)
        #expect(notDue.needsNewVerse(cached: nil))
        #expect(Self.cached("KJV") == nil)
        #expect(notDue.needsNewVerse(cached: Self.cached("KJV")))
        #expect(Self.timing(after: 600).needsNewVerse(cached: Self.cached()))
    }

    @Test func entriesStartNowAndFollowAtEachRefreshCountedFromTheLastFetch() {
        let timing = Self.timing(after: 450)
        #expect(timing.entryDates(count: 3) == [
            timing.now,
            Self.fetchedAt.addingTimeInterval(600),
            Self.fetchedAt.addingTimeInterval(1200),
        ])
    }

    @Test func whenARefreshIsDueEntriesAreSpacedFromNowWhereTheNewVerseIsDrawn() {
        let timing = Self.timing(after: 9000)
        #expect(timing.entryDates(count: 3) == [
            timing.now,
            timing.now.addingTimeInterval(600),
            timing.now.addingTimeInterval(1200),
        ])
    }

    @Test func withTheClockBehindTheSecondEntryIsOneIntervalFromNow() {
        let timing = Self.timing(after: -6000)
        #expect(timing.entryDates(count: 2) == [timing.now, timing.now.addingTimeInterval(600)])
    }

    @Test func thereIsAlwaysAtLeastTheEntryForNow() {
        let timing = Self.timing(after: 450)
        #expect(timing.entryDates(count: 0) == [timing.now])
        #expect(timing.entryDates(count: 1) == [timing.now])
    }
}
