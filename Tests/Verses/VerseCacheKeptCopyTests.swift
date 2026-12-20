import Foundation
import Testing

/// Pins what `VerseCache` keeps and reports when the stored verse is unreadable or holds data this
/// version would drop, on a real suite.
struct VerseCacheKeptCopyTests {
    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    @Test(arguments: VerseCacheTests.releasedSamples.map(\.name))
    func aCacheOverNothingOrAReleasedVerseKeepsNoCopyBeforeOrAfterASave(name: String) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let cache = VerseCache(defaults: suite.defaults)
        #expect(!cache.keepsUnreadableVerse)
        suite.defaults.set(try VerseCacheTests.sample(name), forKey: VerseCacheTests.key)
        #expect(!cache.keepsUnreadableVerse)

        cache.save(VerseCacheTests.verse())
        cache.save(VerseCacheTests.verse(reference: "Romans 8:28"))

        #expect(!cache.keepsUnreadableVerse)
    }

    @Test(arguments: VerseCacheTests.unreadable)
    func anUnreadableStoredVerseIsReportedWithoutWriting(seed: StoredCacheSeed) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.value, forKey: VerseCacheTests.key)
        let before = Self.domain(suite)

        #expect(VerseCache(defaults: suite.defaults).keepsUnreadableVerse)
        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: VerseCacheTests.unreadable)
    func anUnreadableVerseStaysReportedAfterSavesReplaceIt(seed: StoredCacheSeed) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.value, forKey: VerseCacheTests.key)
        let app = VerseCache(defaults: suite.defaults)

        app.save(VerseCacheTests.verse())
        app.save(VerseCacheTests.verse(reference: "Romans 8:28"))

        #expect(app.keepsUnreadableVerse)
        #expect(VerseCache(defaults: suite.defaults).keepsUnreadableVerse)
    }
}
