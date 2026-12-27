import Foundation
import Testing

/// Pins what `VersePoolStore` does with stored pools it can read but would write back without some
/// of their keys, using the sample that stands for a list a newer version wrote.
@MainActor
struct VersePoolStoreNewerDataTests {
    /// Sample standing for pools a newer version wrote, with keys on a pool and a rule this version does not know.
    private static let newerSample = "pool-list-written-by-a-newer-version"

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    @Test func poolsANewerVersionStoredReadWithTheirKnownFields() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(Self.newerSample), forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(VersePoolStoreTests.summary(store.pools) == [
            PoolSummary(
                id: UUID(uuidString: "6F1C2B3A-4D5E-4F60-8A7B-9C0D1E2F3A4B")!, name: "Comfort",
                rules: ["PSA", "-PSA.137", "JHN.3.16"]),
            PoolSummary(id: UUID(uuidString: "0A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D")!, name: "Empty", rules: []),
        ])
    }

    @Test func readingPoolsANewerVersionStoredWritesNothing() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(Self.newerSample), forKey: VersePoolStoreTests.releasedKey)
        let before = Self.domain(suite)

        let store = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()

        await VersePoolStore.flushAll()
        #expect(Self.domain(suite) == before)
    }

    @Test func poolsANewerVersionStoredSurviveTheNextChangesUnchanged() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try StoredSettingsTests.sample(Self.newerSample)
        suite.defaults.set(original, forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)
        let added = VersePoolStoreTests.pool("New", "PSA.23")
        store.add(added)
        store.add(VersePoolStoreTests.pool("Second", "ROM.8"))

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
        await VersePoolStore.flushAll()
        #expect(VersePoolStoreTests.summary(VersePoolStore(defaults: suite.defaults).pools)
            == VersePoolStoreTests.summary(store.pools))
    }

    @Test func poolsANewerVersionStoredAreReportedKeptOnceTheNextChangeKeepsThem() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample(Self.newerSample), forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)
        store.add(VersePoolStoreTests.pool("New", "PSA.23"))

        #expect(store.keepsUnreadablePools)
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).keepsUnreadablePools)
    }
}
