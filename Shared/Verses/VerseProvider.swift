import Foundation

/// Answers "which verse now?" for the app and the widget, fully offline from bundled text.
///
/// `nextVerse` always returns a verse and saves it as the verse cache's current verse. It draws
/// from the active pool through the shuffle bag, and providers over the same storage share one bag.
/// Enabled translations that are not bundled are ignored; with none left it uses the default
/// translation. The bag holds only the pool references some enabled translation has, so a
/// reference no enabled translation has never spends a draw, and every pool verse they have comes
/// once before any comes again. Each drawn verse comes in a random enabled translation that has it.
/// Enabling translations that change this set starts a new bag. A provider resolves the pool again
/// only when the pool's id, its rules or the translations differ from the last draw's, and a draw
/// always deals from what the current ones resolve to. A draw never deals the reference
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
    /// What the last draw dealt from, reused while its pool id, rule content and translations stay
    /// the same; `nil` before the first draw. Owned by the actor.
    private var lastSource: DrawSource?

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
        let source = source(pool: pool, translations: Self.bundled(enabledTranslations))
        let result = Self.pick(from: source, avoiding: cached, shuffleBag: shuffleBag, using: &generator)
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

    /// The last source when it was built for this pool's id and rule content and these translations, else a new one, kept for the next draw.
    private func source(pool: VersePool, translations: [String]) -> DrawSource {
        let identity = DrawSource.Identity(pool: pool, translations: translations)
        if let lastSource, lastSource.identity == identity { return lastSource }
        let source = DrawSource(identity: identity, pool: pool)
        lastSource = source
        return source
    }

    /// Draws from the source's deck in a translation that has the reference, else a random curated verse.
    private static func pick(
        from source: DrawSource,
        avoiding cached: Verse?,
        shuffleBag: ShuffleBagStore,
        using generator: inout some RandomNumberGenerator
    ) -> Verse {
        let translations = source.identity.translations
        let isCached = { (reference: VerseReference) -> Bool in
            guard let cached,
                  TranslationCatalog.referenceKeys(translationID: cached.translation).contains(reference.key) else {
                return false
            }
            return TranslationCatalog.verse(reference: reference, translationID: cached.translation)?.reference == cached.reference
        }
        if let reference = shuffleBag.draw(deck: source.deck, avoiding: isCached, using: &generator) {
            let key = reference.key
            if let translationID = zip(translations, source.keySets)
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

/// The pool references some of a list of translations has, as the deck a draw deals from, with each
/// translation's reference keys. Built for one pool id, rule content and translation list, named by
/// `identity`; a provider reuses it only while all three are the same, so editing the pool's rules,
/// switching pools, changing the curated list the curated pool is built from, or changing the
/// translations always builds a new one. Translation text is bundled, so the keys cannot go stale.
private struct DrawSource {
    /// What the source was built from; two sources with equal identities hold the same references.
    struct Identity: Equatable {
        /// The pool's id, which the deck's fingerprint folds in.
        let poolID: UUID
        /// Each rule's range and whether it excludes, in rule order; the rules' SwiftUI ids are left out.
        let rules: [RuleContent]
        /// Bundled translation ids, in the order a draw chooses among them; never empty.
        let translations: [String]

        init(pool: VersePool, translations: [String]) {
            poolID = pool.id
            rules = pool.rules.map { RuleContent(range: $0.range, isExclusion: $0.isExclusion) }
            self.translations = translations
        }
    }

    /// One pool rule without its id.
    struct RuleContent: Equatable {
        /// The range the rule adds or removes.
        let range: VerseRange
        /// Whether the rule removes `range`.
        let isExclusion: Bool
    }

    /// The pool id, rule content and translations this source was built for.
    let identity: Identity
    /// The pool references some of `identity.translations` has, in canonical order; empty when none has any.
    let deck: ShuffleBag.Deck
    /// The reference keys of each of `identity.translations`, in the same order.
    let keySets: [Set<String>]

    init(identity: Identity, pool: VersePool) {
        self.identity = identity
        let keySets = identity.translations.map { TranslationCatalog.referenceKeys(translationID: $0) }
        let available = VersePoolResolver.resolve(rules: pool.rules).filter { reference in
            let key = reference.key
            return keySets.contains { $0.contains(key) }
        }
        self.keySets = keySets
        deck = ShuffleBag.Deck(pool: pool, references: available)
    }
}
