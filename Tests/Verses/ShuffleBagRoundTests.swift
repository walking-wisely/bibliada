import Foundation
import Testing

/// Pins the stored shape of `ShuffleBagRound`: what decodes, what round-trips, and what is unreadable as a whole.
struct ShuffleBagRoundTests {
    @Test func theSampleOfTheSecondShapeDecodes() throws {
        let round = try JSONDecoder().decode(ShuffleBagRound.self, from: try ShuffleBagFixtures.sample("shuffle-bag-v2"))

        #expect(round == ShuffleBagFixtures.sampleRound)
    }

    @Test(arguments: [0, 1, 7, ShuffleBagRound.narrowLimit, ShuffleBagRound.narrowLimit + 1])
    func aRoundOfAnyLengthDecodesToWhatWasEncoded(count: Int) throws {
        var generator = SeededGenerator(seed: UInt64(count))
        let round = ShuffleBagRound(fingerprint: "abc", order: Array(0..<count).shuffled(using: &generator), position: count / 2)

        let decoded = try JSONDecoder().decode(ShuffleBagRound.self, from: try JSONEncoder().encode(round))

        #expect(decoded == round)
    }

    @Test func entriesAreSixteenBitsUpToTheLimitAndThirtyTwoBitsBeyondIt() throws {
        let narrow = try JSONEncoder().encode(ShuffleBagRound(fingerprint: "1", order: Array(0..<ShuffleBagRound.narrowLimit)))
        let wide = try JSONEncoder().encode(ShuffleBagRound(fingerprint: "1", order: Array(0..<(ShuffleBagRound.narrowLimit + 1))))

        #expect(try Self.orderByteCount(narrow) == ShuffleBagRound.narrowLimit * 2)
        #expect(try Self.orderByteCount(wide) == (ShuffleBagRound.narrowLimit + 1) * 4)
    }

    @Test(arguments: ShuffleBagFixtures.unreadableRounds.filter { $0.value is Data })
    func aRoundBreakingALimitDoesNotDecode(bag: UnreadableBag) throws {
        let data = try #require(bag.value as? Data)

        #expect(throws: (any Error).self) { try JSONDecoder().decode(ShuffleBagRound.self, from: data) }
    }

    @Test func aWideOrderOfNoMoreEntriesThanTheLimitDoesNotDecode() {
        let bytes = (0..<(ShuffleBagRound.narrowLimit / 2 + 1)).flatMap { entry in
            (0..<4).map { UInt8(truncatingIfNeeded: entry >> ($0 * 8)) }
        }

        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(ShuffleBagRound.self, from: ShuffleBagFixtures.round(orderBytes: bytes, position: 0))
        }
    }

    /// The number of bytes the base64 `order` of encoded round JSON holds.
    private static func orderByteCount(_ json: Data) throws -> Int {
        let object = try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
        let order = try #require(object["order"] as? String)
        return try #require(Data(base64Encoded: order)).count
    }
}
