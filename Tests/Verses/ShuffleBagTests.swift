import Foundation
import Testing

/// Pins what `ShuffleBag.advance` promises when its returned round is carried from draw to draw,
/// and how a bag released versions stored continues.
struct ShuffleBagTests {
    /// Draws `count` times from `pool` and `resolved`, carrying the state forward.
    static func deal(
        _ count: Int,
        from state: ShuffleBagRound? = nil,
        pool: VersePool,
        resolved: [VerseReference],
        using generator: inout SeededGenerator
    ) -> (keys: [String], state: ShuffleBagRound?) {
        var state = state
        var keys: [String] = []
        for _ in 0..<count {
            guard let (reference, next) = ShuffleBag.advance(state, deck: ShuffleBagFixtures.deck(pool, resolved), using: &generator) else {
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

        let after = Self.deal(6, from: before.state, pool: ShuffleBagFixtures.pool(), resolved: resolved, using: &generator).keys

        #expect(Set(after) == Set(resolved.map(\.key)))
        #expect(after.count == 6)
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
        let pool = ShuffleBagFixtures.pool()
        let stored = ShuffleBagRound(fingerprint: ShuffleBag.fingerprint(pool: pool, resolved: []), order: [0])

        #expect(ShuffleBag.advance(nil, deck: ShuffleBagFixtures.deck(pool, []), using: &generator) == nil)
        #expect(ShuffleBag.advance(stored, deck: ShuffleBagFixtures.deck(pool, []), using: &generator) == nil)
    }

    @Test(arguments: [3, 7])
    func aRoundOfAnotherLengthThanTheDeckIsDiscardedWhole(length: Int) {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(5)
        let fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: resolved)
        let stored = ShuffleBagRound(fingerprint: fingerprint, order: Array(0..<length))
        var generator = SeededGenerator(seed: 4)

        let dealt = Self.deal(5, from: stored, pool: pool, resolved: resolved, using: &generator).keys

        #expect(Set(dealt) == Set(resolved.map(\.key)))
        #expect(dealt.count == 5)
    }

    @Test func aReleasedBagContinuesInTheOrderItHoldsThenANewRoundDealsEveryReference() throws {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(5)
        let fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: resolved)
        let released = ShuffleBagState(fingerprint: fingerprint, remaining: ["PSA.119.4", "PSA.119.1", "PSA.119.5"])
        let round = try #require(ShuffleBag.round(continuing: released, in: ShuffleBagFixtures.deck(pool, resolved)))
        var generator = SeededGenerator(seed: 2)

        let dealt = Self.deal(8, from: round, pool: pool, resolved: resolved, using: &generator).keys

        #expect(Array(dealt.prefix(3)) == ["PSA.119.5", "PSA.119.1", "PSA.119.4"])
        #expect(Set(dealt.suffix(5)) == Set(resolved.map(\.key)))
    }

    @Test(arguments: [
        ["PSA.119.1", "JHN.3.16"],
        ["PSA.119.1", "PSA 119 2"],
        ["PSA.119.1", "PSA.119.1"],
        [],
    ])
    func aReleasedBagHoldingAKeyOutsideTheDeckOrTwiceOrNothingDoesNotContinue(remaining: [String]) {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(4)
        let released = ShuffleBagState(fingerprint: ShuffleBag.fingerprint(pool: pool, resolved: resolved), remaining: remaining)

        #expect(ShuffleBag.round(continuing: released, in: ShuffleBagFixtures.deck(pool, resolved)) == nil)
    }

    @Test func aReleasedBagForAnotherDeckDoesNotContinue() {
        let resolved = ShuffleBagFixtures.psalm(4)
        let released = ShuffleBagState(fingerprint: ShuffleBag.fingerprint(pool: ShuffleBagFixtures.pool(), resolved: resolved), remaining: ["PSA.119.1"])

        #expect(ShuffleBag.round(continuing: released, in: ShuffleBagFixtures.deck(ShuffleBagFixtures.pool(), resolved)) == nil)
    }

    @Test(arguments: 0..<10 as Range<UInt64>)
    func anAvoidedReferenceIsNotDealtFirstFromANewBagAndStillComesInTheRound(seed: UInt64) {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(4)
        for avoided in resolved {
            var generator = SeededGenerator(seed: seed)
            var state: ShuffleBagRound?
            var dealt: [String] = []
            for index in 0..<4 {
                let avoid: (VerseReference) -> Bool = { index == 0 && $0 == avoided }
                guard let (reference, next) = ShuffleBag.advance(state, deck: ShuffleBagFixtures.deck(pool, resolved), avoiding: avoid, using: &generator) else { break }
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

        let dealt = try #require(ShuffleBag.advance(nil, deck: ShuffleBagFixtures.deck(pool, resolved), avoiding: { _ in true }, using: &generator))

        #expect(dealt.0.key == "PSA.23.1")
    }

    @Test(arguments: 0..<10 as Range<UInt64>)
    func anAvoidedReferenceInTheMiddleOfARoundComesLaterInThatRound(seed: UInt64) throws {
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(6)
        var generator = SeededGenerator(seed: seed)
        let start = Self.deal(2, pool: pool, resolved: resolved, using: &generator)
        let state = try #require(start.state)
        let upcoming = try #require(Self.deal(1, from: state, pool: pool, resolved: resolved, using: &generator).keys.first)
        let deck = ShuffleBagFixtures.deck(pool, resolved)

        let (avoidedDraw, next) = try #require(ShuffleBag.advance(state, deck: deck, avoiding: { $0.key == upcoming }, using: &generator))
        let rest = Self.deal(3, from: next, pool: pool, resolved: resolved, using: &generator).keys

        #expect(avoidedDraw.key != upcoming)
        #expect(Set(start.keys + [avoidedDraw.key] + rest) == Set(resolved.map(\.key)))
    }
}
