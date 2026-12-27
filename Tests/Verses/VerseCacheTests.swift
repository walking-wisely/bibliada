import Foundation
import Testing

/// Pins the promise in the `VerseCache` type doc on a real suite, and the cached verses released
/// versions stored, kept under `Tests/Samples/VerseCache`.
struct VerseCacheTests {
    /// Defaults key released versions store the cached verse under.
    static let key = "cachedVerse"

    /// Released sample blobs by file name, with the verse and save time each holds.
    static let releasedSamples: [(name: String, verse: Verse, fetchedAt: TimeInterval)] = [
        (
            "verse-cache-web",
            Verse(
                reference: "John 3:16",
                text: "For God so loved the world, that he gave his one and only Son, that whoever believes in him should not perish, but have eternal life.",
                translation: "WEB"
            ),
            806_198_400
        ),
        (
            "verse-cache-kulish",
            Verse(
                reference: "Івана 3:16",
                text: "Бо так полюбив Бог сьвіт, що Сина свого єдинородного дав, щоб усякий, хто віруватиме в Него, не загинув, а мав життє вічнє.",
                translation: "KULISH"
            ),
            807_545_163.25
        ),
    ]

    /// Stored values the cache cannot read: bytes that are not JSON, JSON missing a field, and a non-data value.
    static let unreadable: [StoredCacheSeed] = [
        StoredCacheSeed(name: "not JSON", value: Data([0xFF, 0x00, 0x7B])),
        StoredCacheSeed(name: "no fetchedAt", value: Data(#"{"verse":{"reference":"John 3:16","text":"t","translation":"WEB"}}"#.utf8)),
        StoredCacheSeed(name: "a string", value: "John 3:16"),
    ]

    /// A stored value the cache can read.
    static let readable = StoredCacheSeed(
        name: "readable",
        value: Data(#"{"verse":{"reference":"John 3:16","text":"t","translation":"WEB"},"fetchedAt":806198400}"#.utf8)
    )

    /// A verse to save, with one field overridable.
    static func verse(reference: String = "Psalm 23:1", translation: String = "WEB") -> Verse {
        Verse(reference: reference, text: "The Lord is my shepherd; I shall lack nothing.", translation: translation)
    }

    /// Reads a sample blob by its file name without extension.
    static func sample(_ name: String) throws -> Data {
        let url = try #require(Bundle(for: VerseCacheSampleMarker.self).url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }

    /// Whether the suite's own domain still holds `value` under some key.
    static func suite(_ suite: DefaultsSuite, holds value: Any) -> Bool {
        let domain = suite.defaults.persistentDomain(forName: suite.name) ?? [:]
        return domain.values.contains { ($0 as AnyObject).isEqual(value) }
    }

    @Test(arguments: releasedSamples.map(\.name))
    func aCachedVerseAReleasedVersionStoredStillLoads(name: String) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try Self.sample(name), forKey: Self.key)
        let expected = try #require(Self.releasedSamples.first { $0.name == name })

        let cached = try #require(await VerseCache(defaults: suite.defaults).load())

        #expect(cached.verse == expected.verse)
        #expect(cached.fetchedAt == Date(timeIntervalSinceReferenceDate: expected.fetchedAt))
    }

    @Test func aSavedVerseLoadsBackWithItsTranslationAndTheTimeItWasSaved() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let savedAt = Date(timeIntervalSinceReferenceDate: 800_000_000.5)
        let verse = Self.verse(reference: "Псалом 23:1", translation: "UBIO")

        await VerseCache(defaults: suite.defaults, now: { savedAt }).save(verse)
        let cached = try #require(await VerseCache(defaults: suite.defaults).load())

        #expect(cached.verse == verse)
        #expect(cached.fetchedAt == savedAt)
    }

    @Test func aSaveReplacesTheVerseSavedBefore() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let cache = VerseCache(defaults: suite.defaults)

        await cache.save(Self.verse(reference: "Psalm 23:1"))
        await cache.save(Self.verse(reference: "Romans 8:28"))

        #expect(try #require(await cache.load()).verse.reference == "Romans 8:28")
    }

    @Test func aVerseSavedLongAgoInAnotherTranslationStillLoads() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let verse = Self.verse(translation: "KJV")

        await VerseCache(defaults: suite.defaults, now: { .distantPast }).save(verse)

        #expect(try #require(await VerseCache(defaults: suite.defaults).load()).verse == verse)
    }

    @Test func nothingStoredLoadsAsNil() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        #expect(await VerseCache(defaults: suite.defaults).load() == nil)
    }

    @Test func aSavedVerseIsStoredUnderTheReleasedKeyInTheReleasedShape() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let savedAt = Date(timeIntervalSinceReferenceDate: 806_198_400.75)
        let verse = Self.verse()

        await VerseCache(defaults: suite.defaults, now: { savedAt }).save(verse)

        let data = try #require(suite.defaults.data(forKey: Self.key))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let stored = try #require(object["verse"] as? [String: Any])
        #expect(stored["reference"] as? String == verse.reference)
        #expect(stored["text"] as? String == verse.text)
        #expect(stored["translation"] as? String == verse.translation)
        #expect(object["fetchedAt"] as? Double == savedAt.timeIntervalSinceReferenceDate)
    }

    @Test(arguments: unreadable)
    func unreadableStoredDataLoadsAsNil(seed: StoredCacheSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.value, forKey: Self.key)

        #expect(await VerseCache(defaults: suite.defaults).load() == nil)
    }

    @Test(arguments: unreadable)
    func unreadableStoredDataSurvivesTheNextSave(seed: StoredCacheSeed) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.value, forKey: Self.key)
        let cache = VerseCache(defaults: suite.defaults)

        await cache.save(Self.verse())

        #expect(Self.suite(suite, holds: seed.value))
        #expect(try #require(await cache.load()).verse == Self.verse())
    }

    @Test(arguments: unreadable + [readable])
    func loadingNeverChangesWhatIsStored(seed: StoredCacheSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.value, forKey: Self.key)
        let before = suite.defaults.persistentDomain(forName: suite.name) as NSDictionary?

        _ = await VerseCache(defaults: suite.defaults).load()

        #expect(suite.defaults.persistentDomain(forName: suite.name) as NSDictionary? == before)
    }
}

/// A value stored under the cache key before a test runs, named for test output.
struct StoredCacheSeed: CustomTestStringConvertible, Sendable {
    /// Short description shown as the test argument.
    let name: String
    /// The property-list value stored under the key; `Data` or `String`.
    nonisolated(unsafe) let value: Any

    /// The name shown in test output.
    var testDescription: String { name }
}

/// Locates the test bundle that holds the samples.
private final class VerseCacheSampleMarker {}
