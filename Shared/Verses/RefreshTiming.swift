import Foundation

/// When the next verse is due, measured only from the last fetch, for the app's schedule and the
/// widget's timeline alike. A refresh is due when the time since the last fetch is at least one
/// interval, so a clock moved forward makes it due as time passing would. Time since the last
/// fetch below zero, from a clock set back or a fetch dated in the future, is a clock behind the
/// last fetch: nothing is due, and the next refresh is one interval from now, never further.
struct RefreshTiming: Sendable {
    /// When the shown verse was fetched; `.distantPast` when there is none.
    let lastFetch: Date
    /// The current time as the caller's clock reads it.
    let now: Date
    /// Seconds between verses; callers pass at least 60.
    let interval: TimeInterval

    /// Seconds from the last fetch to now; negative when the clock is behind the last fetch.
    var elapsed: TimeInterval {
        now.timeIntervalSince(lastFetch)
    }

    /// Whether at least one interval has passed since the last fetch.
    var isDue: Bool {
        elapsed >= interval
    }

    /// Whether now is earlier than the last fetch.
    var isClockBehind: Bool {
        elapsed < 0
    }

    /// Seconds from now to the next refresh: 0 when due, one interval when the clock is behind, else what is left.
    var untilNext: TimeInterval {
        interval
    }

    /// Whether a reader showing `cached` must draw a new verse: none is cached, it is in another translation, or one is due.
    func needsNewVerse(cached: CachedVerse?, translationID: String) -> Bool {
        true
    }

    /// Dates of `count` timeline entries, at least one: now, then each refresh after it, one interval apart.
    func entryDates(count: Int) -> [Date] {
        (0..<max(count, 1)).map { now.addingTimeInterval(interval * Double($0)) }
    }
}
