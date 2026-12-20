import Foundation
import Testing

/// Pins what `ShuffleBag.advance` promises when its returned state is carried from draw to draw.
struct ShuffleBagTests {
    /// Draws `count` times from `pool` and `resolved`, carrying the state forward.
    static func deal(
        _ count: Int,
        from state: ShuffleBagState? = nil,
        pool: VersePool,
        resolved: [VerseReference],
        using generator: inout SeededGenerator
    ) -> (keys: [String], state: ShuffleBagState?) {
        var state = state
        var keys: [String] = []
        for _ in 0..<count {
            guard let (reference, next) = ShuffleBag.advance(state, pool: pool, resolved: resolved, using: &generator) else {
                break
            }
            keys.append(reference.key)
            state = next
        }
        return (keys, state)
    }

    @Test(arguments: [1, 2, 7, 40])
    func everyReferenceIsDealtOnceBeforeAnyRepeats(count: Int) {
        let resolved = ShuffleBagFixtures.psalm(count)
        var generator = SeededGenerator(seed: UInt64(count))

        let dealt = Self.deal(count, pool: ShuffleBagFixtures.pool(), resolved: resolved, using: &generator).keys

        #expect(dealt.count == count)
        #expect(Set(dealt) == Set(resolved.map(\.key)))
    }

    @Test func anExhaustedBagDealsEveryReferenceOnceAgain() {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(9)
        var generator = SeededGenerator(seed: 3)

        let first = Self.deal(9, pool: pool, resolved: resolved, using: &generator)
        let second = Self.deal(9, from: first.state, pool: pool, resolved: resolved, using: &generator).keys

        #expect(Set(second) == Set(resolved.map(\.key)))
        #expect(second.count == 9)
    }

    @Test func theSameGeneratorSeedDealsTheSameOrder() {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(30)
        var first = SeededGenerator(seed: 11)
        var second = SeededGenerator(seed: 11)

        let one = Self.deal(45, pool: pool, resolved: resolved, using: &first).keys
        let two = Self.deal(45, pool: pool, resolved: resolved, using: &second).keys

        #expect(one == two)
    }

    @Test func differentGeneratorSeedsDealDifferentOrders() {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(30)
        var first = SeededGenerator(seed: 1)
        var second = SeededGenerator(seed: 2)

        let one = Self.deal(30, pool: pool, resolved: resolved, using: &first).keys
        let two = Self.deal(30, pool: pool, resolved: resolved, using: &second).keys

        #expect(one != two)
    }

    @Test func aChangedSelectionStartsANewBagWithOnlyItsReferences() {
        let pool = ShuffleBagFixtures.pool()
        var generator = SeededGenerator(seed: 5)
        let before = Self.deal(2, pool: pool, resolved: ShuffleBagFixtures.psalm(10), using: &generator)
        let edited = ShuffleBagFixtures.references("JHN.3.16", "PSA.119.1", "ROM.8.28")

        let after = Self.deal(3, from: before.state, pool: pool, resolved: edited, using: &generator).keys

        #expect(Set(after) == Set(edited.map(\.key)))
    }

    @Test func anotherPoolWithTheSameReferencesStartsANewBag() throws {
        let resolved = ShuffleBagFixtures.psalm(6)
        var generator = SeededGenerator(seed: 8)
        let before = Self.deal(5, pool: ShuffleBagFixtures.pool(), resolved: resolved, using: &generator)

        let after = try #require(ShuffleBag.advance(before.state, pool: ShuffleBagFixtures.pool(), resolved: resolved, using: &generator))

        #expect(after.1.remaining.count == 5)
        #expect(Set(after.1.remaining + [after.0.key]) == Set(resolved.map(\.key)))
    }

    @Test func anUnchangedSelectionContinuesTheBag() {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(12)
        var generator = SeededGenerator(seed: 21)
        let before = Self.deal(4, pool: pool, resolved: resolved, using: &generator)

        let after = Self.deal(8, from: before.state, pool: pool, resolved: resolved, using: &generator).keys

        #expect(Set(before.keys + after) == Set(resolved.map(\.key)))
    }

    @Test func anEmptySelectionDealsNothing() {
        var generator = SeededGenerator(seed: 1)
        let stored = ShuffleBagState(fingerprint: "1", remaining: ["PSA.23.1"])

        #expect(ShuffleBag.advance(nil, pool: ShuffleBagFixtures.pool(), resolved: [], using: &generator) == nil)
        #expect(ShuffleBag.advance(stored, pool: ShuffleBagFixtures.pool(), resolved: [], using: &generator) == nil)
    }

    @Test func aBagHoldingAReferenceOutsideTheSelectionNeverDealsIt() {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(5)
        let fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: resolved)
        let stored = ShuffleBagState(fingerprint: fingerprint, remaining: ["PSA.119.1", "JHN.3.16", "PSA.119.2"])
        var generator = SeededGenerator(seed: 4)

        let dealt = Self.deal(5, from: stored, pool: pool, resolved: resolved, using: &generator).keys

        #expect(Set(dealt) == Set(resolved.map(\.key)))
        #expect(dealt.count == 5)
    }

    @Test func aBagHoldingAKeyThatDoesNotParseStartsANewBag() {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(4)
        let fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: resolved)
        let stored = ShuffleBagState(fingerprint: fingerprint, remaining: ["PSA.119.1", "PSA 119 2"])
        var generator = SeededGenerator(seed: 7)

        let dealt = Self.deal(4, from: stored, pool: pool, resolved: resolved, using: &generator).keys

        #expect(Set(dealt) == Set(resolved.map(\.key)))
        #expect(dealt.count == 4)
    }

    @Test(arguments: 0..<10 as Range<UInt64>)
    func anAvoidedReferenceIsNotDealtFirstFromANewBagAndStillComesInTheRound(seed: UInt64) {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(4)
        for avoided in resolved {
            var generator = SeededGenerator(seed: seed)
            var state: ShuffleBagState?
            var dealt: [String] = []
            for index in 0..<4 {
                let avoid: (VerseReference) -> Bool = { index == 0 && $0 == avoided }
                guard let (reference, next) = ShuffleBag.advance(state, pool: pool, resolved: resolved, avoiding: avoid, using: &generator) else { break }
                dealt.append(reference.key)
                state = next
            }

            #expect(dealt.first != avoided.key)
            #expect(Set(dealt) == Set(resolved.map(\.key)))
            #expect(dealt.count == 4)
        }
    }

    @Test func aRoundsLastReferenceIsDealtEvenWhenAvoided() throws {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.references("PSA.23.1")
        var generator = SeededGenerator(seed: 1)

        let dealt = try #require(ShuffleBag.advance(nil, pool: pool, resolved: resolved, avoiding: { _ in true }, using: &generator))

        #expect(dealt.0.key == "PSA.23.1")
    }
}
