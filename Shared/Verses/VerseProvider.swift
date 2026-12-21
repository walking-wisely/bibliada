import Foundation

/// Answers "which verse now?" for the app and the widget, fully offline from bundled text.
///
/// `nextVerse` always returns a verse and saves it as the verse cache's current verse. It draws
/// from the active pool through the shuffle bag, and providers over the same storage share one bag.
/// Enabled translations that are not bundled are ignored; with none left it uses the default
/// translation. The bag holds only the pool references some enabled translation has, so a
/// reference no enabled translation has never spends a draw, and every pool verse they have comes
/// once before any comes again. Each drawn verse comes in a random enabled translation that has it.
/// Enabling translations that change this set starts a new bag. A draw never deals the reference
/// of the cached verse, in whatever translation that verse is, while another pool reference is left
/// in the round, including the first draw of a new round; the avoided reference stays in the round
/// and comes later. A one-verse pool still returns its verse. When no enabled translation has any
/// pool reference, it returns a random curated verse in an enabled translation whose reference is
/// not the cached verse's, in whatever translation that verse is, when it can. Stored bag or cache
/// data it cannot read never stops a draw and is never lost.
actor VerseProvider {
    /// The instance that reads the shared pool store and settings and writes the shared cache and bag.
    static let shared = VerseProvider(
        activePool: { VersePoolStore.shared.activePool(settings: SettingsStore.shared.settings) },
        verseCache: VerseCache(),
        shuffleBag: ShuffleBagStore()
    )

    /// Returns the pool to draw from; runs on the main actor, where the pool store lives.
    private let activePool: @MainActor @Sendable () -> VersePool
    /// Where each picked verse is saved; its current verse is the one the next draw avoids repeating.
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
        let cached = verseCache.load()?.verse
        let pool = await activePool()
        let result = Self.pick(
            pool: pool,
            translations: enabledTranslations,
            avoiding: cached,
            shuffleBag: shuffleBag,
            using: &generator
        )
        verseCache.save(result)
        return result
    }

    /// A random curated verse for placeholders, without touching pools, settings or the cache.
    static func bundledRandom(enabledTranslations: [String] = ["WEB"]) -> Verse {
        TranslationCatalog.randomVerse(enabledTranslations: bundled(enabledTranslations), avoiding: nil)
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

    /// Draws from the pool references some translation has, in one that has it, else a random curated verse.
    private static func pick(
        pool: VersePool,
        translations: [String],
        avoiding cached: Verse?,
        shuffleBag: ShuffleBagStore,
        using generator: inout some RandomNumberGenerator
    ) -> Verse {
        let translations = bundled(translations)
        let keySets = translations.map { TranslationCatalog.referenceKeys(translationID: $0) }
        let available = VersePoolResolver.resolve(rules: pool.rules).filter { reference in
            let key = reference.key
            return keySets.contains { $0.contains(key) }
        }
        let isCached = { (reference: VerseReference) -> Bool in
            guard let cached,
                  TranslationCatalog.referenceKeys(translationID: cached.translation).contains(reference.key) else {
                return false
            }
            return TranslationCatalog.verse(reference: reference, translationID: cached.translation)?.reference == cached.reference
        }
        // Loads and saves around `advance` instead of calling `draw`, which cannot pass `avoiding`.
        if let (reference, next) = ShuffleBag.advance(
            shuffleBag.load(),
            pool: pool,
            resolved: available,
            avoiding: isCached,
            using: &generator
        ) {
            shuffleBag.save(next)
            let key = reference.key
            if let translationID = zip(translations, keySets)
                .filter({ $0.1.contains(key) })
                .map(\.0)
                .randomElement(using: &generator),
               let verse = TranslationCatalog.verse(reference: reference, translationID: translationID) {
                return verse
            }
        }
        return TranslationCatalog.randomVerse(
            enabledTranslations: translations,
            avoiding: cached.flatMap(TranslationCatalog.curatedReference(of:)),
            using: &generator
        )
    }
}
