import Foundation
import Testing

/// Pins how `VersePoolStore` reads a stored list in which some pools cannot be read: those are left
/// out, the others load in order, and the stored list survives the next change in the backup.
@MainActor
struct VersePoolStoreSalvageTests {
    /// Sample of a released-shape list with readable pools between pools of every unreadable kind.
    private static let sample = "pool-list-with-unreadable-pools"

    /// The readable pools of `sample`, in stored order.
    private static let samplePools = [
        PoolSummary(id: UUID(uuidString: "6F1C2B3A-4D5E-4F60-8A7B-9C0D1E2F3A4B")!, name: "Comfort", rules: ["PSA", "-PSA.137"]),
        PoolSummary(id: UUID(uuidString: "0A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D")!, name: "Empty", rules: []),
        PoolSummary(id: UUID(uuidString: "7B2D3C4E-5F60-4B71-9D8E-0F1A2B3C4D5E")!, name: "Chapters", rules: ["ISA.40", "-JHN.3.16"]),
    ]

    /// A readable stored pool object with one rule.
    nonisolated static func goodPool(_ id: String, _ name: String, _ range: String) -> [String: Any] {
        ["id": id, "name": name, "rules": [["range": range]], "isBuiltIn": false]
    }

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    /// A suite holding `sample` under the released key, and the sample's bytes.
    private static func seededSuite() throws -> (DefaultsSuite, Data) {
        let suite = DefaultsSuite()
        let original = try StoredSettingsTests.sample(sample)
        suite.defaults.set(original, forKey: VersePoolStoreTests.releasedKey)
        return (suite, original)
    }

    @Test func poolsThatReadLoadInStoredOrderWhilePoolsThatDoNotAreLeftOut() throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(VersePoolStoreTests.summary(store.pools) == Self.samplePools)
        #expect(store.keepsUnreadablePools)
    }

    @Test func onePoolHoldingAByteThatIsNotUTF8IsLeftOutAndThePoolsAroundItLoad() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let list = [
            Self.goodPool("11111111-1111-4111-8111-111111111111", "First", "PSA.23"),
            Self.goodPool("33333333-3333-4333-8333-333333333333", "BAD", "GEN.1"),
            Self.goodPool("22222222-2222-4222-8222-222222222222", "Second", "ROM.8"),
        ]
        var bytes = try JSONSerialization.data(withJSONObject: list, options: .sortedKeys)
        let name = try #require(bytes.range(of: Data("BAD".utf8)))
        bytes.replaceSubrange(name, with: Data([0x42, 0xFF, 0x44]))
        suite.defaults.set(bytes, forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(VersePoolStoreTests.summary(store.pools) == [
            PoolSummary(id: UUID(uuidString: "11111111-1111-4111-8111-111111111111")!, name: "First", rules: ["PSA.23"]),
            PoolSummary(id: UUID(uuidString: "22222222-2222-4222-8222-222222222222")!, name: "Second", rules: ["ROM.8"]),
        ])
        #expect(store.keepsUnreadablePools)
    }

    @Test func aStoredListAfterAByteOrderMarkLoadsAsWithoutIt() throws {
        let (suite, original) = try Self.seededSuite()
        defer { suite.drop() }
        suite.defaults.set(Data([0xEF, 0xBB, 0xBF]) + original, forKey: VersePoolStoreTests.releasedKey)

        #expect(VersePoolStoreTests.summary(VersePoolStore(defaults: suite.defaults).pools) == Self.samplePools)
    }

    @Test(arguments: BadPool.allCases)
    func onePoolThatCannotBeReadIsLeftOutAndThePoolsAroundItLoad(_ bad: BadPool) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let list = [
            Self.goodPool("11111111-1111-4111-8111-111111111111", "First", "PSA.23"),
            bad.stored,
            Self.goodPool("22222222-2222-4222-8222-222222222222", "Second", "ROM.8"),
        ]
        suite.defaults.set(try JSONSerialization.data(withJSONObject: list), forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(VersePoolStoreTests.summary(store.pools) == [
            PoolSummary(id: UUID(uuidString: "11111111-1111-4111-8111-111111111111")!, name: "First", rules: ["PSA.23"]),
            PoolSummary(id: UUID(uuidString: "22222222-2222-4222-8222-222222222222")!, name: "Second", rules: ["ROM.8"]),
        ])
        #expect(store.keepsUnreadablePools)
    }

    @Test func aListInWhichNoPoolReadsLoadsNoneAndSaysItKeepsThem() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let list = BadPool.allCases.map(\.stored)
        suite.defaults.set(try JSONSerialization.data(withJSONObject: list), forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(store.pools.isEmpty)
        #expect(store.keepsUnreadablePools)
    }

    @Test func readingAListWithPoolsLeftOutWritesNothing() async throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }
        let before = Self.domain(suite)

        let store = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()

        await VersePoolStore.flushAll()
        #expect(Self.domain(suite) == before)
    }

    @Test func theNextChangeKeepsTheStoredListUnchangedAndStoresOnlyThePoolsThatLoaded() async throws {
        let (suite, original) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)
        let added = VersePoolStoreTests.pool("New", "PSA.23")
        store.add(added)

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
        await VersePoolStore.flushAll()
        let stored = try #require(suite.defaults.data(forKey: VersePoolStoreTests.releasedKey))
        let pools = try JSONDecoder().decode([VersePool].self, from: stored)
        #expect(VersePoolStoreTests.summary(pools) == Self.samplePools + VersePoolStoreTests.summary([added]))
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).keepsUnreadablePools)
    }

    @Test func furtherChangesKeepTheStoredListUnchanged() throws {
        let (suite, original) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)
        let first = VersePoolStoreTests.pool("First", "PSA.23")
        store.add(first)
        store.add(VersePoolStoreTests.pool("Second", "ROM.8"))
        store.delete(id: first.id)

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
    }

    @Test func reloadLeavesOutPoolsThatCannotBeReadAndLoadsTheRest() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let original = try StoredSettingsTests.sample(Self.sample)
        await VersePoolStore.flushAll()
        suite.defaults.set(original, forKey: VersePoolStoreTests.releasedKey)
        await VersePoolStore.flushAll()
        let before = Self.domain(suite)

        await VersePoolStore.flushAll()
        await store.reload()

        #expect(VersePoolStoreTests.summary(store.pools) == Self.samplePools)
        #expect(store.keepsUnreadablePools)
        await VersePoolStore.flushAll()
        #expect(Self.domain(suite) == before)
    }
}

/// A stored pool object this version cannot read, broken in one way.
enum BadPool: CaseIterable, Sendable {
    /// `id` is a number, not a UUID string.
    case idOfTheWrongType
    /// `name` is absent.
    case missingName
    /// A rule's `range` does not parse.
    case rangeKeyThatDoesNotParse
    /// `rules` holds strings, not rule objects.
    case rulesOfTheWrongType

    /// The pool object as stored.
    var stored: [String: Any] {
        let id = "33333333-3333-4333-8333-333333333333"
        switch self {
        case .idOfTheWrongType:
            return ["id": 7, "name": "Bad", "rules": [[String: Any]](), "isBuiltIn": false]
        case .missingName:
            return ["id": id, "rules": [[String: Any]](), "isBuiltIn": false]
        case .rangeKeyThatDoesNotParse:
            return VersePoolStoreSalvageTests.goodPool(id, "Bad", "PSA.1.9-5")
        case .rulesOfTheWrongType:
            return ["id": id, "name": "Bad", "rules": ["PSA"], "isBuiltIn": false]
        }
    }
}
