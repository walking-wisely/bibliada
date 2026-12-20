import Foundation

enum PoolPreview {
    /// Draws a genuinely random verse from the pool's current resolution —
    /// what the design doc calls "a real card drawn from the current pool" —
    /// retrying a few times if the first pick or two lands on a reference this
    /// translation happens not to contain (see `VersePoolResolver`'s note on
    /// versification gaps).
    static func randomVerse(rules: [PoolRule], translationID: String) -> Verse? {
        var generator = SystemRandomNumberGenerator()
        return randomVerse(rules: rules, translationID: translationID, using: &generator)
    }

    static func randomVerse(
        rules: [PoolRule],
        translationID: String,
        using generator: inout some RandomNumberGenerator
    ) -> Verse? {
        let references = VersePoolResolver.resolve(rules: rules)
        guard !references.isEmpty else { return nil }
        var attempts = 0
        var verse: Verse?
        while verse == nil, attempts < 10, let reference = references.randomElement(using: &generator) {
            verse = TranslationCatalog.verse(reference: reference, translationID: translationID)
            attempts += 1
        }
        return verse
    }
}
