import Foundation
import Testing

/// Pins what `SettingsStore` does with stored settings it can read but would write back without
/// some of their keys, such as the sample a newer version wrote, and with the released samples.
@MainActor
struct SettingsStoreNewerDataTests {
    /// Defaults key released versions read and write the settings JSON under.
    private static let releasedKey = "appSettings"
    /// Sample standing for settings a newer version wrote, with keys this version does not know.
    private static let newerSample = "settings-written-by-a-newer-version"
    /// Settings samples released versions wrote.
    nonisolated static let releasedSamples = [
        "legacy-frequency-before-font-and-lock",
        "before-translations",
        "enabled-translation-ids",
        "before-verse-pools",
        "with-active-pool",
    ]

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    @Test func settingsANewerVersionStoredReadAsTheirKnownValues() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(Self.newerSample), forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(store.settings == StoredSettings.decode(try StoredSettingsTests.sample("with-active-pool")))
    }

    @Test func readingSettingsANewerVersionStoredWritesNothing() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(Self.newerSample), forKey: Self.releasedKey)
        let before = Self.domain(suite)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        await store.reload()

        #expect(Self.domain(suite) == before)
    }

    @Test func settingsANewerVersionStoredSurviveTheNextChangesUnchanged() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try StoredSettingsTests.sample(Self.newerSample)
        suite.defaults.set(original, forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.showReference.toggle()
        await store.flush()
        store.settings.refreshMinutes = 42
        await store.flush()

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
        #expect(SettingsStore(defaults: suite.defaults, isShared: true).settings == store.settings)
    }

    @Test func settingsANewerVersionStoredAreReportedKeptOnceTheNextChangeKeepsThem() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(Self.newerSample), forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.showReference.toggle()
        await store.flush()

        #expect(store.keepsUnreadableSettings)
        #expect(SettingsStore(defaults: suite.defaults, isShared: true).keepsUnreadableSettings)
    }

    @Test(arguments: releasedSamples)
    func aChangeOverReleasedSettingsKeepsNoCopy(name: String) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(name), forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.showReference.toggle()
        await store.flush()

        #expect(!store.keepsUnreadableSettings)
        #expect(!SettingsStore(defaults: suite.defaults, isShared: true).keepsUnreadableSettings)
    }
}
