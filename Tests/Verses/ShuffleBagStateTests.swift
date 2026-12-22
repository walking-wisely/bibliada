import Foundation
import Testing

/// Pins that a stored bag with a key that does not parse or that holds a key twice is unreadable
/// as a whole: it does not decode, a draw over it deals from a new bag, and its bytes are kept. A key
/// counts as not parsing unless it is one verse written exactly in the "GEN.1.1" form.
struct ShuffleBagStateTests {
    /// Bag JSON whose fingerprint matches `pool` and `resolved` and whose next key does not parse.
    static func bagWithUnparsableKey(pool: VersePool, resolved: [VerseReference]) -> Data {
        let fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: resolved)
        return Data(#"{"fingerprint":"\#(fingerprint)","remaining":["PSA.119.1","PSA 119 2"]}"#.utf8)
    }

    @Test func aBagWithAKeyThatDoesNotParseDoesNotDecode() {
        let data = Self.bagWithUnparsableKey(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3))

        #expect(throws: (any Error).self) { try JSONDecoder().decode(ShuffleBagState.self, from: data) }
    }

    @Test func aStoredBagWithAKeyThatDoesNotParseIsKeptAndDrawsDealFromANewBag() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(3)
        let stored = Self.bagWithUnparsableKey(pool: pool, resolved: resolved)
        suite.defaults.set(stored, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        var generator = SeededGenerator(seed: 3)

        let dealt = (0..<3).compactMap { _ in store.draw(pool: pool, resolved: resolved, using: &generator)?.key }

        #expect(Set(dealt) == Set(resolved.map(\.key)))
        #expect(dealt.count == 3)
        #expect(ShuffleBagStoreTests.suite(suite, holds: stored))
    }

    /// Bag JSON whose fingerprint matches `pool` and `resolved` and whose next key comes twice.
    static func bagWithAKeyTwice(pool: VersePool, resolved: [VerseReference]) -> Data {
        let fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: resolved)
        return Data(#"{"fingerprint":"\#(fingerprint)","remaining":["PSA.119.1","PSA.119.2","PSA.119.2"]}"#.utf8)
    }

    @Test func aBagHoldingAKeyTwiceDoesNotDecode() {
        let data = Self.bagWithAKeyTwice(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3))

        #expect(throws: (any Error).self) { try JSONDecoder().decode(ShuffleBagState.self, from: data) }
    }

    @Test func aStoredBagHoldingAKeyTwiceIsKeptAndDrawsDealEachReferenceOnce() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(3)
        let stored = Self.bagWithAKeyTwice(pool: pool, resolved: resolved)
        suite.defaults.set(stored, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        var generator = SeededGenerator(seed: 3)

        let dealt = (0..<3).compactMap { _ in store.draw(pool: pool, resolved: resolved, using: &generator)?.key }

        #expect(dealt.sorted() == resolved.map(\.key).sorted())
        #expect(ShuffleBagStoreTests.suite(suite, holds: stored))
    }

    @Test(arguments: ["PSA.119..2", "PSA.0.-1", "PSA.+119.2", "PSA.119.02", "PSA.119.2-2", "PSA.119"])
    func aBagWithAKeyOutsideTheStoredFormDoesNotDecode(key: String) {
        let fingerprint = ShuffleBag.fingerprint(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3))
        let data = Data(#"{"fingerprint":"\#(fingerprint)","remaining":["PSA.119.1","\#(key)"]}"#.utf8)

        #expect(throws: (any Error).self) { try JSONDecoder().decode(ShuffleBagState.self, from: data) }
    }
}
