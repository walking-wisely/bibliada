import Foundation
import Testing

/// The settings store, the verse cache and `SharedDefaults` over the recording key-value fakes:
/// values released versions stored still read, reading writes nothing, and each store touches only its own keys.
@MainActor
struct StoresOverPrimitivesTests {
    /// Defaults key released versions store settings under.
    private static let settingsKey = "appSettings"

    /// The calls that are not reads.
    private static func writes(_ calls: [EffectCall]) -> [EffectCall] {
        calls.filter { if case .read = $0 { false } else { true } }
    }

    @Test(arguments: ["before-translations", "before-verse-pools", "enabled-translation-ids", "legacy-frequency-before-font-and-lock", "with-active-pool"])
    func settingsReleasedVersionsStoredStillLoadAndReadingWritesNothing(name: String) async throws {
        let shared = InMemorySharedKeyValueStore([Self.settingsKey: try StoredSettingsTests.sample(name)])

        let store = await SettingsStore(store: .shared(shared), isShared: true)
        await store.reload()

        #expect(store.settings != .default)
        #expect(Self.writes(shared.backing.calls).isEmpty)
        let readBoth: [EffectCall] = [.read(Self.settingsKey), .read("appSettingsUnreadable")]
        #expect(shared.backing.calls == readBoth + readBoth)
    }

    @Test func aSettingsChangeIsWrittenAsOneDataValueUnderTheReleasedKeyInTheSharedStore() async throws {
        let shared = InMemorySharedKeyValueStore([Self.settingsKey: try StoredSettingsTests.sample("with-active-pool")])
        let store = await SettingsStore(store: .shared(shared), isShared: true)

        store.settings.showReference.toggle()
        await store.flush()

        #expect(Self.writes(shared.backing.calls) == [.write(Self.settingsKey)])
        let stored = try #require(shared.backing.peek(Self.settingsKey) as? Data)
        #expect(StoredSettings.read(stored).value?.settings == store.settings)
    }

    @Test func aStoreOverTheAppPrivateFallbackReadsAndWritesThere() async throws {
        let appPrivate = InMemoryAppPrivateKeyValueStore([Self.settingsKey: try StoredSettingsTests.sample("with-active-pool")])
        let store = await SettingsStore(store: .appPrivate(appPrivate), isShared: false)
        let loaded = store.settings

        store.settings.showReference.toggle()
        await store.flush()

        #expect(!store.isShared)
        #expect(store.settings.showReference != loaded.showReference)
        #expect(appPrivate.backing.calls.contains(.write(Self.settingsKey)))
    }

    @Test func unreadableSettingsAreKeptInTheBackupKeyBeforeTheFirstChangeReplacesThem() async {
        let shared = InMemorySharedKeyValueStore([Self.settingsKey: Data("{".utf8)])
        let store = await SettingsStore(store: .shared(shared), isShared: true)
        #expect(store.keepsUnreadableSettings)

        store.settings.showReference.toggle()
        await store.flush()

        #expect((shared.backing.peek("appSettingsUnreadable") as? Data) == Data("{".utf8))
    }

    @Test(arguments: VerseCacheTests.releasedSamples.map(\.name))
    func aVerseReleasedVersionsCachedStillLoadsAndLoadingWritesNothing(name: String) async throws {
        let shared = InMemorySharedKeyValueStore([VerseCacheTests.key: try VerseCacheTests.sample(name)])

        let cached = await VerseCache(store: .shared(shared)).load()

        let expected = try #require(VerseCacheTests.releasedSamples.first { $0.name == name })
        #expect(cached?.verse == expected.verse)
        #expect(cached?.fetchedAt.timeIntervalSinceReferenceDate == expected.fetchedAt)
        #expect(shared.backing.calls == [.read(VerseCacheTests.key)])
    }

    @Test func aSavedVerseGoesUnderTheReleasedKeyOnly() async {
        let shared = InMemorySharedKeyValueStore()

        await VerseCache(store: .shared(shared)).save(VerseCacheTests.verse())

        #expect(shared.backing.calls == [.read(VerseCacheTests.key), .write(VerseCacheTests.key)])
    }

    @Test func aCacheOverTheAppPrivateFallbackSavesAndLoadsThere() async {
        let appPrivate = InMemoryAppPrivateKeyValueStore()
        let cache = VerseCache(store: .appPrivate(appPrivate))

        await cache.save(VerseCacheTests.verse(reference: "Romans 8:28"))

        #expect(await cache.load()?.verse.reference == "Romans 8:28")
        #expect(appPrivate.backing.peek(VerseCacheTests.key) is Data)
    }

    @Test func aUsableSuiteResolvesToTheSharedFakeAndAFailingOneToTheAppPrivateFake() async {
        let appPrivate = InMemoryAppPrivateKeyValueStore()
        let usable = InMemorySharedKeyValueStore()
        let dropping = InMemorySharedKeyValueStore(usable: false)

        let shared = await SharedDefaults(
            probeKey: "probe", makeStore: { _ in usable }, appPrivate: appPrivate
        ).resolveDetached()
        let fallback = await SharedDefaults(
            probeKey: "probe", makeStore: { _ in dropping }, appPrivate: appPrivate
        ).resolveDetached()

        guard case .shared(let sharedStore) = shared.store, case .appPrivate(let fallbackStore) = fallback.store else {
            Issue.record("wrong domains")
            return
        }
        #expect(shared.isShared && !fallback.isShared)
        #expect(sharedStore as AnyObject === usable)
        #expect(fallbackStore as AnyObject === appPrivate)
    }
}
