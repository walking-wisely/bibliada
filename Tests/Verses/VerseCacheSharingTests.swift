import Foundation
import Testing

/// The verse cache as the app and the widget use it: through `SharedDefaults` over one real suite,
/// and behind a draw. Two stores over one suite stand in for the two processes; real cross-process
/// timing and the signed App Group stay on the manual list.
struct VerseCacheSharingTests {
    /// Probe key of the test domains.
    private static let probeKey = "testVerseCacheProbe"

    /// A shared domain that opens `defaults` for its suite name.
    private static func domain(_ name: String, opening defaults: UserDefaults) -> SharedDefaults {
        // UserDefaults is thread-safe but not marked Sendable.
        nonisolated(unsafe) let defaults = defaults
        return SharedDefaults(suiteName: name, probeKey: probeKey, makeDefaults: { $0 == name ? defaults : nil })
    }

    @Test func aVerseOneStoreSavesIsTheVerseTheOtherLoads() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = VerseCache(sharedDefaults: Self.domain(suite.name, opening: suite.defaults))
        let widget = VerseCache(sharedDefaults: Self.domain(suite.name, opening: suite.defaults))

        await app.save(VerseCacheTests.verse(reference: "Psalm 23:1"))
        #expect(try #require(await widget.load()).verse.reference == "Psalm 23:1")

        await widget.save(VerseCacheTests.verse(reference: "Romans 8:28"))
        #expect(try #require(await app.load()).verse.reference == "Romans 8:28")
    }

    @Test(arguments: VerseCacheTests.unreadable + [VerseCacheTests.readable])
    func loadingThroughTheSharedDefaultsChangesNothingStored(seed: StoredCacheSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let recording = KeyRecordingDefaults(suiteName: suite.name)!
        recording.set(seed.value, forKey: VerseCacheTests.key)
        let before = suite.defaults.persistentDomain(forName: suite.name) as NSDictionary?
        recording.writtenKeys = []

        _ = await VerseCache(sharedDefaults: Self.domain(suite.name, opening: recording)).load()

        #expect(suite.defaults.persistentDomain(forName: suite.name) as NSDictionary? == before)
        #expect(!recording.writtenKeys.contains(VerseCacheTests.key))
    }

    @Test(arguments: VerseCacheTests.unreadable)
    func aDrawOverAnUnreadableCacheCachesAFreshVerseAndKeepsTheUnreadableValue(seed: StoredCacheSeed) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.value, forKey: VerseCacheTests.key)
        let provider = VerseProvider(
            activePool: { VersePool(name: "Empty", rules: []) },
            verseCache: VerseCache(defaults: UserDefaults(suiteName: suite.name)!),
            shuffleBag: ShuffleBagStore(defaults: UserDefaults(suiteName: suite.name)!)
        )

        let drawn = await provider.nextVerse(enabledTranslations: ["WEB"])

        #expect(try #require(await VerseCache(defaults: suite.defaults).load()).verse == drawn)
        #expect(VerseCacheTests.suite(suite, holds: seed.value))
    }
}

/// A real suite that records the key of every write and removal, in call order.
private final class KeyRecordingDefaults: UserDefaults {
    /// Keys passed to `set` or `removeObject` since the test last cleared it.
    nonisolated(unsafe) var writtenKeys: [String] = []

    /// Records the key, then writes.
    override func set(_ value: Any?, forKey defaultName: String) {
        writtenKeys.append(defaultName)
        super.set(value, forKey: defaultName)
    }

    /// Records the key, then removes.
    override func removeObject(forKey defaultName: String) {
        writtenKeys.append(defaultName)
        super.removeObject(forKey: defaultName)
    }
}
