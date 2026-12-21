import Foundation

/// Stored shuffle-bag state: the fingerprint it was built for and the verse keys not yet drawn,
/// in reverse draw order. Its JSON is shared between app and widget and read by released versions.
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

/// Exhaust-before-reshuffle verse selection, free of storage. Draws that carry the returned state
/// forward deal every reference in `resolved` once, in an order that depends only on the generator,
/// before any reference is dealt again. `resolved` is what a draw may deal: the caller passes only
/// references it can show. A different pool id or a change to `resolved` changes the fingerprint,
/// which just starts a new bag. A reference outside `resolved` is never dealt: a state whose
/// fingerprint matches but that holds a key outside `resolved` is discarded whole and a new bag
/// starts. When the reference about to be dealt is one the caller avoids and another is left in the
/// round, the other is dealt and the avoided one stays in the round, so the round still deals every
/// reference once. `ShuffleBagStore` keeps the state between draws.
enum ShuffleBag {
    // Kept free of storage so `scripts/smoke/run.sh` can compile it without the App Group.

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

    /// Draws with the system generator; see `advance(_:pool:resolved:using:)`.
    static func advance(
        _ state: ShuffleBagState?,
        pool: VersePool,
        resolved: [VerseReference]
    ) -> (VerseReference, ShuffleBagState)? {
        var generator = SystemRandomNumberGenerator()
        return advance(state, pool: pool, resolved: resolved, using: &generator)
    }

    /// Returns the next reference and new state, reshuffling on a new fingerprint or empty bag and passing over an avoided reference; `nil` if `resolved` is empty.
    static func advance(
        _ state: ShuffleBagState?,
        pool: VersePool,
        resolved: [VerseReference],
        avoiding: (VerseReference) -> Bool = { _ in false },
        using generator: inout some RandomNumberGenerator
    ) -> (VerseReference, ShuffleBagState)? {
        guard !resolved.isEmpty else { return nil }
        let fp = fingerprint(pool: pool, resolved: resolved)
        let byKey = Dictionary(resolved.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })

        var working: ShuffleBagState
        if let state, state.fingerprint == fp, !state.remaining.isEmpty,
           state.remaining.allSatisfy({ byKey[$0] != nil }) {
            working = state
        } else {
            working = ShuffleBagState(fingerprint: fp, remaining: resolved.map(\.key).shuffled(using: &generator))
        }

        let count = working.remaining.count
        if count > 1, let last = byKey[working.remaining[count - 1]], avoiding(last) {
            working.remaining.swapAt(count - 1, count - 2)
        }
        guard let key = working.remaining.popLast(), let reference = byKey[key] else {
            return nil
        }
        return (reference, working)
    }
}
