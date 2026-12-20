import Foundation

/// Draws sample verses from a pool's rules for the editor's preview card.
enum PoolPreview {
    /// Draws a random verse from the resolved pool using the system generator.
    static func randomVerse(rules: [PoolRule], translationID: String) -> Verse? {
        var generator = SystemRandomNumberGenerator()
        return randomVerse(rules: rules, translationID: translationID, using: &generator)
    }

    /// Draws a random verse, retrying when the translation lacks the picked reference.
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
