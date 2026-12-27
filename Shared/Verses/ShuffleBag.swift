import Foundation

/// The shuffle bag as released versions store it under `versePoolShuffleBag.v1`: the fingerprint it
/// was built for and the verse keys not yet drawn, in reverse draw order. This version only reads
/// it, to continue such a bag through `ShuffleBag.round(continuing:in:)`; it stores `ShuffleBagRound`.
/// Decoding throws when any `remaining` key is not in "GEN.1.1" form or appears twice, so such a
/// stored bag counts as unreadable as a whole and none of it is used.
struct ShuffleBagState: Codable, Sendable, Equatable {
    /// Hex FNV-1a hash of the pool id and resolved keys; a mismatch makes the next draw reshuffle.
    /// Stored under the JSON name `fingerprint`.
    let fingerprint: String
    /// Verse keys in "GEN.1.1" form not yet drawn, popped from the end; empty means the next draw
    /// reshuffles. Stored under the JSON name `remaining`.
    var remaining: [String]

    init(fingerprint: String, remaining: [String]) {
        self.fingerprint = fingerprint
        self.remaining = remaining
    }

    /// Decodes the stored JSON, throwing if any `remaining` key does not parse or repeats.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        fingerprint = try container.decode(String.self, forKey: .fingerprint)
        remaining = try container.decode([String].self, forKey: .remaining)
        guard remaining.allSatisfy({ VerseReference(key: $0) != nil }) else {
            throw DecodingError.dataCorruptedError(forKey: .remaining, in: container, debugDescription: "A key does not parse")
        }
        guard Set(remaining).count == remaining.count else {
            throw DecodingError.dataCorruptedError(forKey: .remaining, in: container, debugDescription: "A key repeats")
        }
    }

    private enum CodingKeys: String, CodingKey {
        case fingerprint, remaining
    }
}

/// One round of the shuffle bag as this version stores it under `versePoolShuffleBag.v2`: the order
/// a deck's references are dealt in and how many have been dealt. Its JSON is shared between app and
/// widget. Decoding throws when `order` is not base64, its length fits no entry width, its entries are
/// not each of `0..<count` once, or `position` is outside `0...count`, so such a stored round counts as
/// unreadable as a whole and none of it is used. Stored data rules are in `docs/compatibility.md`.
struct ShuffleBagRound: Codable, Sendable, Equatable {
    /// Largest count whose entries are stored in 16 bits; a longer order uses 32 bits.
    static let narrowLimit = 1 << 16

    /// The deck fingerprint the round was built for; a mismatch makes the next draw start a new
    /// round. Stored under the JSON name `fingerprint`.
    let fingerprint: String
    /// Positions in the deck's references, in deal order; each of `0..<order.count` exactly once.
    /// Stored under the JSON name `order` as base64 of little-endian unsigned integers, 16 bits each
    /// when there are at most `narrowLimit` entries, else 32 bits.
    private(set) var order: [Int]
    /// How many entries of `order` have been dealt, `0...order.count`; equal to the count means the
    /// next draw starts a new round. Stored under the JSON name `position`.
    private(set) var position: Int

    /// A round dealing `order` from `position`; the caller keeps the limits the properties state.
    init(fingerprint: String, order: [Int], position: Int = 0) {
        self.fingerprint = fingerprint
        self.order = order
        self.position = position
    }

    /// How many entries are left to deal.
    var remainingCount: Int { order.count - position }

    /// Decodes the stored JSON, throwing unless `order` and `position` keep their limits.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        fingerprint = try container.decode(String.self, forKey: .fingerprint)
        position = try container.decode(Int.self, forKey: .position)
        let packed = try container.decode(String.self, forKey: .order)
        guard let order = Self.unpack(packed) else {
            throw DecodingError.dataCorruptedError(forKey: .order, in: container, debugDescription: "Not a packed order")
        }
        self.order = order
        guard (0...order.count).contains(position) else {
            throw DecodingError.dataCorruptedError(forKey: .position, in: container, debugDescription: "Position out of range")
        }
    }

    /// Encodes `order` packed as base64.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(fingerprint, forKey: .fingerprint)
        try container.encode(Self.pack(order), forKey: .order)
        try container.encode(position, forKey: .position)
    }

    /// Swaps the next entry with the one after it; the caller checks both exist.
    mutating func deferNext() {
        order.swapAt(position, position + 1)
    }

    /// Deals the next entry; the caller checks one is left.
    mutating func dealNext() -> Int {
        defer { position += 1 }
        return order[position]
    }

    /// `order` as base64 of little-endian 16- or 32-bit entries.
    private static func pack(_ order: [Int]) -> String {
        let width = order.count <= narrowLimit ? 2 : 4
        var bytes = [UInt8]()
        bytes.reserveCapacity(order.count * width)
        for entry in order {
            for shift in stride(from: 0, to: width * 8, by: 8) { bytes.append(UInt8(truncatingIfNeeded: entry >> shift)) }
        }
        return Data(bytes).base64EncodedString()
    }

    /// The entries packed in `string`, or `nil` unless they are each of `0..<count` once.
    private static func unpack(_ string: String) -> [Int]? {
        guard let data = Data(base64Encoded: string) else { return nil }
        let width = data.count <= narrowLimit * 2 ? 2 : 4
        guard data.count % width == 0 else { return nil }
        let count = data.count / width
        guard width == 2 || count > narrowLimit else { return nil }
        var order = [Int](repeating: 0, count: count)
        var seen = [Bool](repeating: false, count: count)
        let complete = data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Bool in
            for index in 0..<count {
                var entry = 0
                for byte in 0..<width { entry |= Int(raw[index * width + byte]) << (byte * 8) }
                guard entry < count, !seen[entry] else { return false }
                seen[entry] = true
                order[index] = entry
            }
            return true
        }
        return complete ? order : nil
    }

    private enum CodingKeys: String, CodingKey {
        case fingerprint, order, position
    }
}

/// Exhaust-before-reshuffle verse selection, free of storage. Draws that carry the returned round
/// forward deal every reference of a deck once, in an order that depends only on the generator,
/// before any reference is dealt again. A deck's references are what a draw may deal: the caller
/// builds it from only references it can show. A different pool id or a change to those references
/// changes the fingerprint, which just starts a new round. A round whose fingerprint matches but
/// whose length is not the deck's is discarded whole and a new round starts, so a reference outside
/// the deck is never dealt. When the reference about to be dealt is one the caller avoids and another
/// is left in the round, the other is dealt and the avoided one stays in the round, so the round
/// still deals every reference once. A bag released versions stored continues in the order it holds.
/// `ShuffleBagStore` keeps the round between draws.
enum ShuffleBag {
    // Kept free of storage so `scripts/smoke/run.sh` can compile it without the App Group.

    /// The references one pool may deal, with their fingerprint; build it once and reuse it while the
    /// pool and the references stay the same.
    struct Deck: Sendable {
        /// What a draw may deal, in the caller's order; a round's entries are positions in it.
        let references: [VerseReference]
        /// `ShuffleBag.fingerprint` of the pool and `references`.
        let fingerprint: String

        init(pool: VersePool, references: [VerseReference]) {
            self.references = references
            fingerprint = ShuffleBag.fingerprint(pool: pool, resolved: references)
        }
    }

    /// FNV-1a over the pool id and resolved keys, so switching or editing a pool resets the bag.
    static func fingerprint(pool: VersePool, resolved: [VerseReference]) -> String {
        // Not `Hasher`: its seed differs per process and the app and widget compare this value.
        var hash: UInt64 = 1469598103934665603 // FNV-1a offset basis
        func fold(_ string: String) {
            for byte in string.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 1099511628211 // FNV-1a prime
            }
            hash ^= 0xFF // separator between elements, so "AB","C" != "A","BC"
        }
        fold(pool.id.uuidString)
        for reference in resolved { fold(reference.key) }
        return String(hash, radix: 16)
    }

    /// The round that continues `released` in `deck` in the order it holds, or `nil` when it was built
    /// for another deck, holds a key outside it or has nothing left.
    static func round(continuing released: ShuffleBagState, in deck: Deck) -> ShuffleBagRound? {
        guard released.fingerprint == deck.fingerprint, !released.remaining.isEmpty else { return nil }
        let positions = Dictionary(deck.references.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { first, _ in first })
        var left = [Bool](repeating: false, count: deck.references.count)
        var upcoming: [Int] = []
        for key in released.remaining.reversed() {
            guard let position = positions[key], !left[position] else { return nil }
            left[position] = true
            upcoming.append(position)
        }
        let dealt = left.indices.filter { !left[$0] }
        return ShuffleBagRound(fingerprint: deck.fingerprint, order: dealt + upcoming, position: dealt.count)
    }

    /// Draws with the system generator; see `advance(_:deck:avoiding:using:)`.
    static func advance(_ round: ShuffleBagRound?, deck: Deck) -> (VerseReference, ShuffleBagRound)? {
        var generator = SystemRandomNumberGenerator()
        return advance(round, deck: deck, using: &generator)
    }

    /// Returns the next reference and new round, starting a new round on a new fingerprint or an exhausted round and passing over an avoided reference; `nil` if the deck is empty.
    static func advance(
        _ round: ShuffleBagRound?,
        deck: Deck,
        avoiding: (VerseReference) -> Bool = { _ in false },
        using generator: inout some RandomNumberGenerator
    ) -> (VerseReference, ShuffleBagRound)? {
        let count = deck.references.count
        guard count > 0 else { return nil }
        var working: ShuffleBagRound
        if let round, round.fingerprint == deck.fingerprint, round.order.count == count, round.remainingCount > 0 {
            working = round
        } else {
            working = ShuffleBagRound(fingerprint: deck.fingerprint, order: Array(0..<count).shuffled(using: &generator))
        }
        if working.remainingCount > 1, avoiding(deck.references[working.order[working.position]]) {
            working.deferNext()
        }
        return (deck.references[working.dealNext()], working)
    }
}
