import Foundation

/// Answers "which verse now?" for the app and the widget, fully offline from bundled text.
///
/// `nextVerse` always returns a verse and saves it as the verse cache's current verse. It draws
/// from the active pool through the shuffle bag, so every pool verse comes once before any comes
/// again, and providers over the same storage share one bag. Enabled translations that are not
/// bundled are ignored; with none left it uses the default translation. A drawn reference the
/// translation lacks is skipped. When the pool selects nothing, or no drawn reference is in the
/// translation, it returns a random curated verse in an enabled translation, other than the
/// cached one when it can. Stored bag or cache data it cannot read never stops a draw and is
/// never lost.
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
        TranslationCatalog.randomVerse(enabledTranslations: bundled(enabledTranslations), avoidingReference: nil)
    }

    /// Every curated verse in one translation.
    static func curatedVerses(translationID: String) -> [Verse] {
        TranslationCatalog.curatedVerses(translationID: translationID)
    }

    /// The translations whose text is bundled, or the default translation when none is.
    private static func bundled(_ translations: [String]) -> [String] {
        let bundled = translations.filter { TranslationCatalog.document(id: $0) != nil }
        return bundled.isEmpty ? [BundledTranslations.defaultID] : bundled
    }

    /// Draws from the pool's shuffle bag, retrying on translation gaps, else a random curated verse.
    private static func pick(
        pool: VersePool,
        translations: [String],
        avoidingReference: String?,
        shuffleBag: ShuffleBagStore,
        using generator: inout some RandomNumberGenerator
    ) -> Verse {
        let translations = bundled(translations)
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
