import Foundation
import Testing

/// Pins the stored pool list against the blobs released versions wrote, kept under `Tests/Samples/Pools`.
@MainActor
struct VersePoolStoreStoredShapeTests {
    @Test func theReleasedPoolListReadsThroughAStore() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample("pool-list-v1"), forKey: VersePoolStoreTests.releasedKey)

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(VersePoolStoreTests.summary(store.pools) == [
            PoolSummary(
                id: UUID(uuidString: "6F1C2B3A-4D5E-4F60-8A7B-9C0D1E2F3A4B")!, name: "Comfort",
                rules: ["PSA", "-PSA.137", "PSA.137.1", "ROM.8.28-39", "JHN.3.16"]),
            PoolSummary(id: UUID(uuidString: "0A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D")!, name: "Empty", rules: []),
            PoolSummary(
                id: UUID(uuidString: "7B2D3C4E-5F60-4B71-9D8E-0F1A2B3C4D5E")!, name: "Chapters",
                rules: ["ISA.40", "-JHN.3.16"]),
        ])
        #expect(store.pools.allSatisfy { !$0.isBuiltIn })
    }

    @Test func aChangeAfterReadingTheReleasedListKeepsEveryPool() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try StoredSettingsTests.sample("pool-list-v1"), forKey: VersePoolStoreTests.releasedKey)
        let store = VersePoolStore(defaults: suite.defaults)
        let before = VersePoolStoreTests.summary(store.pools)

        let added = VersePoolStoreTests.pool("New", "PSA.23")
        store.add(added)

        await VersePoolStore.flushAll()
        #expect(VersePoolStoreTests.summary(VersePoolStore(defaults: suite.defaults).pools)
            == before + VersePoolStoreTests.summary([added]))
    }

    @Test func theStoreWritesTheJSONShapeReleasedVersionsRead() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = VersePool(
            name: "Shape",
            rules: [
                PoolRule(range: VerseRange(key: "ROM.8.28-39")!),
                PoolRule(range: VerseRange(key: "PSA.137")!, isExclusion: true),
            ])
        store.add(pool)

        await VersePoolStore.flushAll()
        let data = try #require(suite.defaults.data(forKey: VersePoolStoreTests.releasedKey))
        let list = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        let object = try #require(list.first)
        #expect(Set(object.keys) == ["id", "name", "rules", "isBuiltIn"])
        #expect(object["id"] as? String == pool.id.uuidString)
        #expect(object["name"] as? String == "Shape")
        #expect(object["isBuiltIn"] as? Bool == false)
        let rules = try #require(object["rules"] as? [[String: Any]])
        #expect(rules.count == 2)
        #expect(rules[0]["range"] as? String == "ROM.8.28-39")
        #expect(Set(rules[0].keys) == ["range"])
        #expect(rules[1]["range"] as? String == "PSA.137")
        #expect(rules[1]["exclude"] as? Bool == true)
        #expect(Set(rules[1].keys) == ["range", "exclude"])
    }

    @Test func aRuleWithoutExcludeIsAnInclusionAndEachDecodeGivesItAFreshId() throws {
        let json = Data(#"{"range":"PSA.23"}"#.utf8)
        let first = try JSONDecoder().decode(PoolRule.self, from: json)
        let second = try JSONDecoder().decode(PoolRule.self, from: json)
        #expect(!first.isExclusion)
        #expect(first.range.key == "PSA.23")
        #expect(first.id != second.id)
    }

    @Test(arguments: [
        ("PSA", VerseRange(book: "PSA")),
        ("PSA.23", VerseRange(book: "PSA", chapter: 23)),
        ("ROM.8.28", VerseRange(book: "ROM", chapter: 8, verses: 28...28)),
        ("ROM.8.28-39", VerseRange(book: "ROM", chapter: 8, verses: 28...39)),
        ("GEN.1", VerseRange(book: "GEN", chapter: 1)),
        ("GEN.1.1", VerseRange(book: "GEN", chapter: 1, verses: 1...1)),
        ("GEN.1.1-3", VerseRange(book: "GEN", chapter: 1, verses: 1...3)),
    ])
    func eachStoredRangeFormReadsAndWritesBackAsTheSameKey(_ key: String, _ range: VerseRange) throws {
        #expect(VerseRange(key: key) == range)
        #expect(range.key == key)
        let encoded = try JSONEncoder().encode([range])
        #expect(String(decoding: encoded, as: UTF8.self) == "[\"\(key)\"]")
        #expect(try JSONDecoder().decode([VerseRange].self, from: encoded) == [range])
    }

    @Test(arguments: ["", ".1", "PSA.0", "PSA.-1", "PSA.x", "PSA.1.0", "PSA.0.1", "PSA.1.x", "PSA.1.9-5", "PSA.1.2.3"])
    func aMalformedRangeKeyIsRejected(_ key: String) {
        #expect(VerseRange(key: key) == nil)
        #expect((try? JSONDecoder().decode([VerseRange].self, from: Data("[\"\(key)\"]".utf8))) == nil)
    }

    @Test func aRangeWithoutAChapterHasNoVerses() {
        let range = VerseRange(book: "PSA", chapter: nil, verses: 1...5)
        #expect(range.verses == nil)
        #expect(range.key == "PSA")
    }

    @Test func aSingleVerseReferenceBecomesAOneVerseRange() {
        let range = VerseRange(VerseReference(book: "JHN", chapter: 3, verse: 16))
        #expect(range == VerseRange(book: "JHN", chapter: 3, verses: 16...16))
        #expect(range.key == "JHN.3.16")
    }

    @Test func theCuratedPoolIsBuiltInWithItsFixedId() {
        let curated = VersePool.curated
        #expect(curated.isBuiltIn)
        #expect(curated.id == UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        #expect(!curated.rules.isEmpty)
        #expect(curated.rules.allSatisfy { !$0.isExclusion })
    }
}
