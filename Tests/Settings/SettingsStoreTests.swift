import Foundation
import Testing

@MainActor
struct SettingsStoreTests {
    /// Defaults key released versions read and write the settings JSON under.
    private static let releasedKey = "appSettings"

    @Test func aStoreOverAnEmptySuiteStartsWithDefaultSettings() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        #expect(store.settings == AppSettings.default)
        #expect(!store.keepsUnreadableSettings)
    }

    @Test func aChangeIsReadByAnotherStoreOverTheSameSuite() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let writer = SettingsStore(defaults: suite.defaults, isShared: true)
        writer.settings.showReference.toggle()
        await writer.flush()
        let reader = SettingsStore(defaults: suite.defaults, isShared: true)
        #expect(reader.settings == writer.settings)
        #expect(reader.settings != AppSettings.default)
    }

    @Test func reloadPicksUpAChangeAnotherStoreMade() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let reader = SettingsStore(defaults: suite.defaults, isShared: true)
        let writer = SettingsStore(defaults: suite.defaults, isShared: true)
        writer.settings.refreshMinutes = 42
        await writer.flush()
        await reader.reload()
        #expect(reader.settings.refreshMinutes == 42)
    }

    @Test(arguments: [Blob.corrupt, Blob.newerShape])
    func unreadableStoredSettingsSurviveTheNextChange(_ blob: Blob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try blob.data()
        suite.defaults.set(original, forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.showReference.toggle()
        await store.flush()

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
        let reader = SettingsStore(defaults: suite.defaults, isShared: true)
        #expect(reader.settings == store.settings)
    }

    @Test(arguments: [Blob.corrupt, Blob.newerShape])
    func unreadableStoredSettingsSurviveAReload(_ blob: Blob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try blob.data()
        suite.defaults.set(original, forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        await store.reload()
        store.settings.showReference.toggle()
        await store.flush()

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
    }

    @Test(arguments: [Blob.readableInAnotherLayout, Blob.corrupt, Blob.newerShape])
    func readingNeverWritesToStorage(_ blob: Blob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try blob.data(), forKey: Self.releasedKey)
        let before = Self.domain(suite)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        await store.reload()

        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: [Blob.corrupt])
    func aStoreOverUnreadableSettingsRunsOnDefaultsAndSaysSo(_ blob: Blob) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try blob.data(), forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(store.settings == AppSettings.default)
        #expect(store.keepsUnreadableSettings)
    }

    @Test func aStoreOverReadableSettingsDoesNotReportUnreadableOnes() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try Blob.readableInAnotherLayout.data(), forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(!store.keepsUnreadableSettings)
    }

    @Test(arguments: [Blob.corrupt, Blob.newerShape])
    func unreadableSettingsStayReportedWhileTheirCopyIsKept(_ blob: Blob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try blob.data(), forKey: Self.releasedKey)

        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.showReference.toggle()
        await store.flush()
        let other = SettingsStore(defaults: suite.defaults, isShared: true)
        await store.reload()

        #expect(store.keepsUnreadableSettings)
        #expect(other.keepsUnreadableSettings)
    }

    @Test(arguments: [Blob.corrupt, Blob.newerShape])
    func unreadableSettingsStoredSinceTheLastReadAreReportedOnceTheNextChangeKeepsThem(_ blob: Blob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        suite.defaults.set(try blob.data(), forKey: Self.releasedKey)

        store.settings.showReference.toggle()
        await store.flush()

        #expect(store.keepsUnreadableSettings)
    }

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }
}

/// A stored settings value a test seeds under the released key.
enum Blob: CaseIterable, Sendable {
    /// Bytes that are not JSON.
    case corrupt
    /// Default settings JSON whose `theme` is an object of a shape this version cannot read, so
    /// the theme falls back, and with a key this version does not know.
    case newerShape
    /// Readable default settings, pretty-printed so the bytes differ from what the store writes.
    case readableInAnotherLayout

    /// The bytes to store; checks that each case really is unreadable, has a field that falls back, or is readable.
    func data() throws -> Data {
        let data: Data
        switch self {
        case .corrupt:
            data = Data("{\"theme\": not json".utf8)
        case .newerShape:
            var object = try Self.defaultObject()
            object["theme"] = ["family": "aurora", "accent": 3]
            object["addedInANewerVersion"] = true
            data = try JSONSerialization.data(withJSONObject: object)
        case .readableInAnotherLayout:
            data = try JSONSerialization.data(
                withJSONObject: try Self.defaultObject(), options: [.prettyPrinted, .sortedKeys])
        }
        let fellBack = StoredSettings.decodeReportingFallbacks(data)?.fellBack
        switch self {
        case .corrupt:
            try #require(fellBack == nil)
        case .newerShape:
            try #require(fellBack == true)
        case .readableInAnotherLayout:
            try #require(fellBack == false)
            try #require(data != StoredSettings.encode(.default))
        }
        return data
    }

    /// Default settings as a JSON object.
    private static func defaultObject() throws -> [String: Any] {
        let encoded = try #require(StoredSettings.encode(.default))
        return try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    }
}
