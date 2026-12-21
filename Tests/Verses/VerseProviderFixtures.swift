import Foundation

/// SplitMix64, so a provider's draws repeat exactly for the same seed. Not for anything but tests.
struct VerseProviderSeededGenerator: RandomNumberGenerator {
    /// The running state; any value is a valid seed.
    var state: UInt64

    /// The next 64 random bits.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Returns 1 for its first `leading` values and then SplitMix64. A random index drawn from 1 is
/// always the first one, so the first random choices take the first element and later ones vary.
/// Not for anything but tests.
struct FirstElementGenerator: RandomNumberGenerator {
    /// How many more values are 1 before the SplitMix64 sequence starts.
    var leading: Int
    /// The SplitMix64 sequence that follows.
    var rest: VerseProviderSeededGenerator

    /// The next 64 random bits.
    mutating func next() -> UInt64 {
        guard leading > 0 else { return rest.next() }
        leading -= 1
        return 1
    }
}

/// Pools, providers and stored-value helpers for the verse provider tests. Every provider runs
/// on a real `VerseCache` and `ShuffleBagStore` over the given suite.
enum VerseProviderFixtures {
    /// Pool keys every bundled translation has; John 3:16 is left out so it cannot pass as a pool verse.
    static let commonKeys = ["GEN.1.1", "PSA.23.1", "ISA.40.31", "ROM.8.28", "PHP.4.13", "PRO.3.5"]
    /// Keys WEB has and Kulish lacks.
    static let missingFromKulish = ["GEN.3.24", "GEN.6.22"]
    /// More keys WEB has and Kulish lacks than a draw could ever retry past.
    static let manyMissingFromKulish = missingFromKulish + ["JOB.41.27", "JOB.41.28", "JOB.41.29", "JOB.41.30", "DAN.4.35", "DAN.4.36", "DAN.4.37"]
    /// Bytes no stored value decodes from.
    static let garbage = Data([0xFF, 0xFE, 0x00, 0x42, 0x9C])

    /// A pool selecting exactly `keys`, one rule each.
    static func pool(_ keys: [String]) -> VersePool {
        VersePool(name: "Test", rules: keys.map { PoolRule(range: VerseRange(VerseReference(key: $0)!)) })
    }

    /// A provider over its own `UserDefaults` value of `suite`, as another process would open it,
    /// drawing from `pool` with a generator seeded by `seed`.
    static func provider(_ suite: DefaultsSuite, pool: VersePool, seed: UInt64) -> VerseProvider {
        provider(suite, pool: pool, generator: VerseProviderSeededGenerator(state: seed))
    }

    /// A provider over its own `UserDefaults` value of `suite`, drawing from `pool` with `generator`.
    static func provider(_ suite: DefaultsSuite, pool: VersePool, generator: sending any RandomNumberGenerator) -> VerseProvider {
        let defaults = UserDefaults(suiteName: suite.name)!
        return VerseProvider(
            activePool: { pool },
            verseCache: VerseCache(defaults: defaults),
            shuffleBag: ShuffleBagStore(defaults: defaults),
            generator: generator
        )
    }

    /// The verses of `keys` in one translation.
    static func verses(_ keys: [String], in translationID: String) -> Set<Verse> {
        Set(keys.map { TranslationCatalog.verse(reference: VerseReference(key: $0)!, translationID: translationID)! })
    }

    /// `count` draws in a row.
    static func draws(_ count: Int, from provider: VerseProvider, translations: [String] = ["WEB"]) async -> [Verse] {
        var drawn: [Verse] = []
        for _ in 0..<count {
            drawn.append(await provider.nextVerse(enabledTranslations: translations))
        }
        return drawn
    }

    /// The keys `write` stored in an empty `suite`.
    static func keysWritten(in suite: DefaultsSuite, by write: () -> Void) -> Set<String> {
        let before = Set((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).keys)
        write()
        return Set((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).keys).subtracting(before)
    }

    /// Whether some value in `suite` is exactly `bytes`.
    static func suiteHolds(_ bytes: Data, in suite: DefaultsSuite) -> Bool {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values.contains { ($0 as? Data) == bytes }
    }

    /// Stores `garbage` under the key the shuffle bag uses; the suite must not hold a bag yet.
    static func storeUnreadableBag(in suite: DefaultsSuite) {
        let keys = keysWritten(in: suite) {
            ShuffleBagStore(defaults: suite.defaults).save(ShuffleBagState(fingerprint: "0", remaining: []))
        }
        for key in keys { suite.defaults.set(garbage, forKey: key) }
    }

    /// Stores `garbage` under the key the verse cache uses; the suite must not hold a cached verse yet.
    static func storeUnreadableCache(in suite: DefaultsSuite) {
        let keys = keysWritten(in: suite) {
            VerseCache(defaults: suite.defaults).save(Verse(reference: "x", text: "x", translation: "WEB"))
        }
        for key in keys { suite.defaults.set(garbage, forKey: key) }
    }
}
