import Foundation
import Testing

/// Pins which stored value `KeptCopy` hands over and how much of it it says this version reads,
/// through the settings and pool stores over real suites.
@MainActor
struct KeptCopyTests {
    /// Defaults key of the stored settings; released versions read it.
    private static let settingsKey = "appSettings"
    /// Defaults key of the kept settings.
    private static let settingsBackupKey = "appSettingsUnreadable"
    /// Defaults key of the kept pools.
    private static let poolsBackupKey = "versePoolsUnreadable"

    /// A suite holding `value` under `key`.
    private static func suite(_ value: Any, at key: String) -> DefaultsSuite {
        let suite = DefaultsSuite()
        suite.defaults.set(value, forKey: key)
        return suite
    }

    @Test func settingsThatAreNotAJSONObjectAreKeptAsReadInNothing() {
        let suite = Self.suite(Data("[1,2]".utf8), at: Self.settingsKey)
        defer { suite.drop() }

        let store = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(store.keptUnreadableSettings?.extent == .nothing)
        #expect(store.settings == .default)
    }

    @Test func settingsWithAFieldThatDoesNotReadAreKeptAsReadInPart() throws {
        let suite = Self.suite(try StoredSettingsTests.sample("settings-with-a-field-of-the-wrong-type"), at: Self.settingsKey)
        defer { suite.drop() }

        #expect(SettingsStore(defaults: suite.defaults, isShared: true).keptUnreadableSettings?.extent == .part)
    }

    @Test func settingsWrittenByANewerVersionAreKeptAsReadWholeOnceAChangeKeepsThem() async throws {
        let suite = Self.suite(try StoredSettingsTests.sample("settings-written-by-a-newer-version"), at: Self.settingsKey)
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        #expect(store.keptUnreadableSettings == nil)

        store.settings.fontScale += 0.1
        await store.flush()

        #expect(store.keptUnreadableSettings?.extent == .all)
    }

    @Test func poolsThatAreNotAJSONListAreKeptAsReadInNothing() {
        let suite = Self.suite(Data(#"{"name":"x"}"#.utf8), at: VersePoolStoreTests.releasedKey)
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(store.keptUnreadablePools?.extent == .nothing)
        #expect(store.pools.isEmpty)
    }

    @Test func poolsWithOneThatDoesNotReadAreKeptAsReadInPart() throws {
        let suite = Self.suite(try StoredSettingsTests.sample("pool-list-with-unreadable-pools"), at: VersePoolStoreTests.releasedKey)
        defer { suite.drop() }

        #expect(VersePoolStore(defaults: suite.defaults).keptUnreadablePools?.extent == .part)
    }

    @Test func theBackupIsTheKeptCopyEvenWhileTheStoredValueAlsoDoesNotLoad() {
        let suite = Self.suite(Data("[1,2]".utf8), at: Self.settingsKey)
        defer { suite.drop() }
        let backup = Data("not json".utf8)
        suite.defaults.set(backup, forKey: Self.settingsBackupKey)

        #expect(SettingsStore(defaults: suite.defaults, isShared: true).keptUnreadableSettings?.bytes == backup)
    }

    @Test func discardingRemovesTheBackupAndTheStoreStopsReportingIt() async {
        let suite = Self.suite(Data("[]".utf8), at: VersePoolStoreTests.releasedKey)
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        store.add(VersePool(name: "New", rules: []))
        await VersePoolStore.flushAll()
        #expect(suite.defaults.object(forKey: Self.poolsBackupKey) == nil)
        await VersePoolStore.flushAll()
        suite.defaults.set(Data("x".utf8), forKey: Self.poolsBackupKey)
        await VersePoolStore.flushAll()
        await store.reload()
        #expect(store.keepsUnreadablePools)

        store.discardUnreadablePools()

        await VersePoolStore.flushAll()
        #expect(suite.defaults.object(forKey: Self.poolsBackupKey) == nil)
        #expect(!store.keepsUnreadablePools)
        #expect(store.pools.map(\.name) == ["New"])
    }
}
