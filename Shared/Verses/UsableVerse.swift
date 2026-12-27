import Foundation

/// A cached verse that is in the translation a draw would use, the only cached verse the app and
/// the widget show. It can be made only by `from(_:translationID:)`, so a verse in another
/// translation cannot reach a screen.
struct UsableVerse: Sendable, Equatable {
    /// The verse to show.
    let verse: Verse
    /// When the verse was picked.
    let fetchedAt: Date

    private init(verse: Verse, fetchedAt: Date) {
        self.verse = verse
        self.fetchedAt = fetchedAt
    }

    /// `cached` when its translation is the one a draw for `translationID` uses (the default one when that is not bundled), else `nil`.
    static func from(_ cached: CachedVerse?, translationID: String) -> UsableVerse? {
        guard let cached, cached.verse.translation == VerseProvider.bundled([translationID])[0] else { return nil }
        return UsableVerse(verse: cached.verse, fetchedAt: cached.fetchedAt)
    }
}
