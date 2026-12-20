import Foundation

/// Picks the next verse from the active pool through a shuffle bag, so a small pool does not
/// repeat itself, and records it in the verse cache. Fully offline: all text is bundled.
actor VerseProvider {
    /// The instance that reads the shared pool store and settings and writes the shared cache and bag.
    static let shared = VerseProvider(
        activePool: { VersePoolStore.shared.activePool(settings: SettingsStore.shared.settings) },
        verseCache: VerseCache(),
        shuffleBag: ShuffleBagStore()
    )

    /// Returns the pool to draw from; runs on the main actor, where the pool store lives.
    private let activePool: @MainActor @Sendable () -> VersePool
    /// Where each picked verse is saved; its current verse is the one a fallback avoids repeating.
    private let verseCache: VerseCache
    /// The shared bag draws come from.
    private let shuffleBag: ShuffleBagStore
    /// Random source for the translation choice, draws and fallbacks; the system generator unless
    /// injected. Owned by the actor.
    private var generator: any RandomNumberGenerator

    init(
        activePool: @escaping @MainActor @Sendable () -> VersePool,
        verseCache: VerseCache,
        shuffleBag: ShuffleBagStore,
        generator: any RandomNumberGenerator = SystemRandomNumberGenerator()
    ) {
        self.activePool = activePool
        self.verseCache = verseCache
        self.shuffleBag = shuffleBag
        self.generator = generator
    }

    /// Picks and caches the next verse in one of `enabledTranslations`; always returns a verse.
    func nextVerse(enabledTranslations: [String]) async -> Verse {
        let avoiding = verseCache.load()?.verse.reference
        let pool = await activePool()
        let result = Self.pick(
            pool: pool,
            translations: enabledTranslations,
            avoidingReference: avoiding,
            shuffleBag: shuffleBag,
            using: &generator
        )
        verseCache.save(result)
        return result
    }

    /// A random curated verse for placeholders, without touching pools, settings or the cache.
    static func bundledRandom(enabledTranslations: [String] = ["WEB"]) -> Verse {
        TranslationCatalog.randomVerse(enabledTranslations: enabledTranslations, avoidingReference: nil)
    }

    /// Every curated verse in one translation.
    static func curatedVerses(translationID: String) -> [Verse] {
        TranslationCatalog.curatedVerses(translationID: translationID)
    }

    /// Draws from the pool's shuffle bag, retrying on translation gaps, else a random curated verse.
    private static func pick(
        pool: VersePool,
        translations: [String],
        avoidingReference: String?,
        shuffleBag: ShuffleBagStore,
        using generator: inout some RandomNumberGenerator
    ) -> Verse {
        let translations = translations.isEmpty ? ["WEB"] : translations
        let resolved = VersePoolResolver.resolve(rules: pool.rules)
        guard !resolved.isEmpty else {
            return TranslationCatalog.randomVerse(
                enabledTranslations: translations,
                avoidingReference: avoidingReference,
                using: &generator
            )
        }

        var attempts = 0
        while attempts < 6 {
            guard let translationID = translations.randomElement(using: &generator),
                  let reference = shuffleBag.draw(pool: pool, resolved: resolved, using: &generator) else { break }
            if let verse = TranslationCatalog.verse(reference: reference, translationID: translationID) {
                return verse
            }
            attempts += 1
        }
        return TranslationCatalog.randomVerse(
            enabledTranslations: translations,
            avoidingReference: avoidingReference,
            using: &generator
        )
    }
}
