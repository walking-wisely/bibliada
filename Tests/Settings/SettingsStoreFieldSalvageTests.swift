import Foundation
import Testing

/// Pins how `SettingsStore` reads stored settings in which one field cannot be read: that field
/// starts from its default, the others load, the store says so, and the stored bytes survive the
/// next change in the backup.
@MainActor
struct SettingsStoreFieldSalvageTests {
    /// Defaults key released versions read and write the settings JSON under.
    private static let releasedKey = "appSettings"

    /// Samples of settings in which one field cannot be read.
    nonisolated static let samples = [
        "settings-with-a-field-of-the-wrong-type",
        "settings-with-a-value-that-does-not-decode",
    ]

    /// What `name` loads as: the `with-active-pool` settings with its one bad field at its default.
    private static func expected(_ name: String) throws -> AppSettings {
        var settings = try StoredSettingsTests.currentSettings()
        switch name {
        case "settings-with-a-field-of-the-wrong-type": settings.fontScale = AppSettings.default.fontScale
        case "settings-with-a-value-that-does-not-decode": settings.language = .systemDefault
        default: Issue.record("unknown sample \(name)")
        }
        return settings
    }

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    /// A suite holding `data` under the released key.
    private static func suite(holding data: Data) -> DefaultsSuite {
        let suite = DefaultsSuite()
        suite.defaults.set(data, forKey: releasedKey)
        return suite
    }

    /// The `with-active-pool` sample with `key` removed.
    private static func withoutKey(_ key: String) throws -> Data {
        var object = try StoredSettingsTests.currentObject()
        object[key] = nil
        return try JSONSerialization.data(withJSONObject: object)
    }

    @Test(arguments: samples)
    func aStoreLoadsEveryFieldButTheOneThatCannotBeReadAndSaysItKeepsIt(name: String) throws {
        let suite = Self.suite(holding: try StoredSettingsTests.sample(name))
        defer { suite.drop() }

        let store = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(store.settings == (try Self.expected(name)))
        #expect(store.keepsUnreadableSettings)
    }

    @Test(arguments: samples)
    func reloadLoadsEveryFieldButTheOneThatCannotBeRead(name: String) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        suite.defaults.set(try StoredSettingsTests.sample(name), forKey: Self.releasedKey)

        await store.reload()

        #expect(store.settings == (try Self.expected(name)))
        #expect(store.keepsUnreadableSettings)
    }

    @Test(arguments: samples)
    func readingSettingsWithAFieldThatCannotBeReadWritesNothing(name: String) async throws {
        let suite = Self.suite(holding: try StoredSettingsTests.sample(name))
        defer { suite.drop() }
        let before = Self.domain(suite)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        await store.reload()

        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: samples)
    func theNextChangeKeepsTheStoredSettingsUnchangedAndStoresTheLoadedOnes(name: String) async throws {
        let original = try StoredSettingsTests.sample(name)
        let suite = Self.suite(holding: original)
        defer { suite.drop() }

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.showReference.toggle()
        await store.flush()
        store.settings.cornerRadius = 30
        await store.flush()

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
        let reader = SettingsStore(defaults: suite.defaults, isShared: true)
        #expect(reader.settings == store.settings)
        #expect(reader.keepsUnreadableSettings)
    }

    @Test(arguments: ["theme", "clickThrough"])
    func settingsMissingARequiredKeyAreKeptBeforeTheNextChange(key: String) async throws {
        let original = try Self.withoutKey(key)
        let suite = Self.suite(holding: original)
        defer { suite.drop() }

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let keptAtRead = store.keepsUnreadableSettings
        store.settings.showReference.toggle()
        await store.flush()

        #expect(keptAtRead)
        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
    }

    @Test func settingsWithALegacyFrequencyThatCannotBeReadAreKeptBeforeTheNextChange() async throws {
        var object = try StoredSettingsTests.currentObject()
        object["refreshMinutes"] = nil
        object["frequency"] = "weekly"
        let original = try JSONSerialization.data(withJSONObject: object)
        let suite = Self.suite(holding: original)
        defer { suite.drop() }

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let keptAtRead = store.keepsUnreadableSettings
        store.settings.showReference.toggle()
        await store.flush()

        #expect(keptAtRead)
        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
    }
}
