import Foundation

/// Tells a store whether a stored JSON value survives being decoded as its `Codable` type and
/// encoded again, so it can keep a copy before writing over data it would lose.
///
/// A value survives when it is `Data`, decodes with `JSONDecoder`, and the `JSONEncoder` output of
/// the decoded value holds every key and value the stored JSON held: objects are compared key by key
/// at any depth, arrays element by element and in order, numbers by value. Key order, whitespace
/// and how a number is written do not count. A key the encoding adds, such as a default for an
/// absent optional key, does not count, and a stored `null` counts as absent. A key or array
/// element the type does not keep, or a value the decoding changes, means the value does not
/// survive; so does a value that is not `Data`, not JSON, or does not decode. `migratedKeys` names
/// top-level keys the type reads but deliberately no longer writes; they are left out.
enum StoredJSON {
    /// Whether `stored` decodes as `type` and encodes back without losing a key or value.
    static func survivesRewrite<T: Codable>(_ stored: Any, as type: T.Type, migratedKeys: Set<String> = []) -> Bool {
        guard let data = stored as? Data,
              let value = try? JSONDecoder().decode(type, from: data),
              let rewritten = try? JSONEncoder().encode(value),
              let before = try? JSONDecoder().decode(JSONTree.self, from: data),
              let after = try? JSONDecoder().decode(JSONTree.self, from: rewritten) else {
            return false
        }
        return after.holds(before.removingTopLevelKeys(migratedKeys))
    }
}

/// Any JSON value as a tree, with every number read as a `Double`.
private enum JSONTree: Decodable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONTree])
    case object([String: JSONTree])

    /// Decodes whichever JSON value is there.
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let array = try? container.decode([JSONTree].self) {
            self = .array(array)
        } else {
            self = .object(try container.decode([String: JSONTree].self))
        }
    }

    /// Whether this tree holds every key and value of `stored`; see `StoredJSON`.
    func holds(_ stored: JSONTree) -> Bool {
        switch (self, stored) {
        case (_, .null):
            return true
        case (.object(let mine), .object(let theirs)):
            return theirs.allSatisfy { key, value in (mine[key] ?? .null).holds(value) }
        case (.array(let mine), .array(let theirs)):
            return mine.count == theirs.count && zip(mine, theirs).allSatisfy { $0.holds($1) }
        default:
            return self == stored
        }
    }

    /// The same tree without `keys` when it is an object.
    func removingTopLevelKeys(_ keys: Set<String>) -> JSONTree {
        guard case .object(let members) = self else { return self }
        return .object(members.filter { !keys.contains($0.key) })
    }
}
