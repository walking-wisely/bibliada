import Foundation
import Testing

/// A SplitMix64 generator: the same seed always gives the same sequence, so a draw is reproducible.
struct SeededGenerator: RandomNumberGenerator {
    /// The running state; any value is valid.
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// Returns the next value of the sequence.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Pools, references and stored values the shuffle-bag tests share.
enum ShuffleBagFixtures {
    /// Defaults key the bag is stored under; released versions read it.
    static let key = "versePoolShuffleBag.v1"

    /// Id of the pool the released sample was written for.
    static let samplePoolID = UUID(uuidString: "6F1C2B3A-4D5E-4F60-8A7B-9C0D1E2F3A4B")!

    /// The four references the released sample's pool resolved to, in resolver order.
    static let sampleResolved = references("PSA.23.1", "PSA.23.2", "PSA.23.3", "PSA.23.4")

    /// A pool with the given id; its rules are irrelevant because draws take the resolved list.
    static func pool(id: UUID = UUID()) -> VersePool {
        VersePool(id: id, name: "Test pool", rules: [])
    }

    /// Parses each "GEN.1.1" key.
    static func references(_ keys: String...) -> [VerseReference] {
        keys.map { VerseReference(key: $0)! }
    }

    /// `count` references in Psalm 119, in order.
    static func psalm(_ count: Int) -> [VerseReference] {
        (1...count).map { VerseReference(book: "PSA", chapter: 119, verse: $0) }
    }

    /// Reads a sample blob by its file name without extension.
    static func sample(_ name: String) throws -> Data {
        let url = try #require(Bundle(for: ShuffleBagSampleMarker.self).url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }

    /// Stored values a store cannot read: bytes that are not JSON, JSON of another shape, a bag
    /// with a key that does not parse, a bag holding a key twice, and a non-data value.
    static let unreadable: [UnreadableBag] = [
        UnreadableBag(name: "not JSON", value: Data("{\"fingerprint\":".utf8)),
        UnreadableBag(name: "another shape", value: Data("{\"bag\":[\"PSA.23.1\"],\"version\":2}".utf8)),
        UnreadableBag(name: "a key that does not parse", value: Data("{\"fingerprint\":\"1\",\"remaining\":[\"PSA.23.1\",\"PSA 23 2\"]}".utf8)),
        UnreadableBag(name: "a key twice", value: Data("{\"fingerprint\":\"41d84ccea8410920\",\"remaining\":[\"PSA.23.3\",\"PSA.23.1\",\"PSA.23.3\"]}".utf8)),
        UnreadableBag(name: "a string", value: "PSA.23.1"),
    ]
}

/// One stored value a `ShuffleBagStore` cannot read, named for test output.
struct UnreadableBag: CustomTestStringConvertible, Sendable {
    /// What kind of value it is.
    let name: String
    /// The value stored under the bag key; always a property-list value.
    let value: any Sendable

    /// Shows the name in test output.
    var testDescription: String { name }
}

/// Locates the test bundle that holds the samples.
private final class ShuffleBagSampleMarker {}
