import Foundation
import Testing

/// Pins the promise in the `StoredJSON` type doc with small `Codable` shapes.
struct StoredJSONTests {
    @Test func aValueThatEncodesBackWithEveryKeySurvives() {
        #expect(Self.survives(#"{"name":"a","size":2,"inner":{"flag":true},"items":[{"key":"x"}]}"#, as: Shape.self))
    }

    @Test func keyOrderAndWhitespaceDoNotCountAsLoss() {
        let stored = """
        {
          "items" : [ { "key" : "x" } ],
          "inner" : { "flag" : false },
          "size" : 2,
          "name" : "a"
        }
        """
        #expect(Self.survives(stored, as: Shape.self))
    }

    @Test(arguments: ["2.50", "25e-1", "0.25E1"])
    func howANumberIsWrittenDoesNotCountAsLoss(size: String) {
        #expect(Self.survives(#"{"name":"a","size":\#(size),"inner":{"flag":true},"items":[]}"#, as: Shape.self))
    }

    @Test func aWholeNumberWrittenAsAFractionDoesNotCountAsLoss() {
        #expect(Self.survives(#"{"name":"a","size":3.0,"inner":{"flag":true},"items":[]}"#, as: Shape.self))
    }

    @Test func anAbsentOptionalKeyDoesNotCountAsLoss() {
        #expect(Self.survives(#"{"name":"a","size":2,"inner":{"flag":true},"items":[]}"#, as: Shape.self))
    }

    @Test func aKeyTheEncodingFillsInDoesNotCountAsLoss() {
        #expect(Self.survives(#"{}"#, as: Filled.self))
    }

    @Test func aStoredNullCountsAsAbsent() {
        #expect(Self.survives(#"{"name":"a","size":2,"note":null,"inner":{"flag":true},"items":[]}"#, as: Shape.self))
        #expect(Self.survives(#"{"limit":null}"#, as: Filled.self))
    }

    @Test func anUnknownTopLevelKeyIsLoss() {
        #expect(!Self.survives(#"{"name":"a","size":2,"inner":{"flag":true},"items":[],"added":1}"#, as: Shape.self))
    }

    @Test func anUnknownKeyInANestedObjectIsLoss() {
        #expect(!Self.survives(#"{"name":"a","size":2,"inner":{"flag":true,"added":{"deep":[1]}},"items":[]}"#, as: Shape.self))
    }

    @Test func anUnknownKeyInsideAnArrayElementIsLoss() {
        #expect(!Self.survives(#"{"name":"a","size":2,"inner":{"flag":true},"items":[{"key":"x"},{"key":"y","added":"z"}]}"#, as: Shape.self))
    }

    @Test func anArrayElementTheTypeDropsIsLoss() {
        #expect(!Self.survives(#"{"tags":["a","a"]}"#, as: Tags.self))
    }

    @Test func aValueTheDecodingChangesIsLoss() {
        #expect(!Self.survives(#"{"limit":50}"#, as: Filled.self))
        #expect(Self.survives(#"{"limit":5}"#, as: Filled.self))
    }

    @Test(arguments: [
        Stored(name: "not JSON", value: Data(#"{"name":"#.utf8)),
        Stored(name: "a required key missing", value: Data(#"{"name":"a"}"#.utf8)),
        Stored(name: "a string, not data", value: #"{"name":"a","size":2,"inner":{"flag":true},"items":[]}"#),
    ])
    func aValueThatDoesNotDecodeNeverSurvives(stored: Stored) {
        #expect(!StoredJSON.survivesRewrite(stored.value, as: Shape.self))
    }

    @Test func aMigratedTopLevelKeyIsLeftOut() {
        let stored = #"{"limit":3,"legacy":[1]}"#
        #expect(Self.survives(stored, as: Filled.self, migratedKeys: ["legacy"]))
        #expect(!Self.survives(stored, as: Filled.self))
    }

    @Test func aMigratedKeyNameDeeperDownIsStillLoss() {
        let stored = #"{"name":"a","size":2,"inner":{"flag":true,"legacy":1},"items":[]}"#
        #expect(!Self.survives(stored, as: Shape.self, migratedKeys: ["legacy"]))
    }

    /// Whether the UTF-8 bytes of `json` survive a rewrite as `type`.
    private static func survives<T: Codable>(_ json: String, as type: T.Type, migratedKeys: Set<String> = []) -> Bool {
        StoredJSON.survivesRewrite(Data(json.utf8), as: type, migratedKeys: migratedKeys)
    }
}

/// A stored value named for test output.
struct Stored: CustomTestStringConvertible, Sendable {
    /// Short description shown as the test argument.
    let name: String
    /// The stored property-list value.
    nonisolated(unsafe) let value: Any

    /// The name shown in test output.
    var testDescription: String { name }
}

/// A shape with a required string and number, an optional key, a nested object and an array of objects.
private struct Shape: Codable {
    /// Required.
    var name: String
    /// Required number.
    var size: Double
    /// Optional; omitted when `nil`.
    var note: String?
    /// Nested object.
    var inner: Inner
    /// Array of objects.
    var items: [Item]

    /// The nested object.
    struct Inner: Codable {
        /// Required.
        var flag: Bool
    }

    /// One array element.
    struct Item: Codable {
        /// Required.
        var key: String
    }
}

/// A shape whose decoding fills in an absent `limit` with 10 and caps it at 5.
private struct Filled: Codable {
    /// At most 5 after decoding; always encoded.
    var limit: Int

    private enum CodingKeys: String, CodingKey {
        case limit
    }

    /// Fills in and caps `limit`.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        limit = min(try container.decodeIfPresent(Int.self, forKey: .limit) ?? 10, 5)
    }
}

/// A shape whose decoding drops repeated array elements.
private struct Tags: Codable {
    /// Encoded as an array without repeats.
    var tags: Set<String>
}
