import Foundation
import Testing

/// Pins what `VerseCache` keeps and reports when the stored verse is unreadable or holds data this
/// version would drop, on a real suite.
struct VerseCacheKeptCopyTests {
    /// Sample standing for a verse a newer version cached, with keys this version does not know.
    private static let newerSample = "verse-cache-written-by-a-newer-version"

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

    @Test func aVerseANewerVersionStoredStillLoadsWithoutWriting() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try VerseCacheTests.sample(Self.newerSample), forKey: VerseCacheTests.key)
        let before = Self.domain(suite)

        let cached = try #require(VerseCache(defaults: suite.defaults).load())

        #expect(cached.verse.reference == "John 3:16")
        #expect(cached.verse.translation == "WEB")
        #expect(cached.fetchedAt.timeIntervalSinceReferenceDate == 806_198_400)
        #expect(Self.domain(suite) == before)
    }

    @Test func aVerseANewerVersionStoredSurvivesTheNextSavesUnchanged() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try VerseCacheTests.sample(Self.newerSample)
        suite.defaults.set(original, forKey: VerseCacheTests.key)
        let cache = VerseCache(defaults: suite.defaults)

        cache.save(VerseCacheTests.verse())
        cache.save(VerseCacheTests.verse(reference: "Romans 8:28"))

        #expect(VerseCacheTests.suite(suite, holds: original))
        #expect(try #require(cache.load()).verse.reference == "Romans 8:28")
    }

    @Test func aVerseANewerVersionStoredIsReportedKeptOnceASaveKeepsIt() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try VerseCacheTests.sample(Self.newerSample), forKey: VerseCacheTests.key)
        let cache = VerseCache(defaults: suite.defaults)

        cache.save(VerseCacheTests.verse())

        #expect(cache.keepsUnreadableVerse)
    }
}
