import CoreFoundation
import Foundation
import Testing

/// One step into a JSON value: an object key or an array index.
enum JSONPathStep: Hashable, Sendable, CustomStringConvertible {
    case key(String)
    case index(Int)

    /// The step as written in a test name.
    var description: String {
        switch self {
        case .key(let key): ".\(key)"
        case .index(let index): "[\(index)]"
        }
    }
}

/// What is wrong with one malformed input, and where.
enum JSONFault: Hashable, Sendable, CustomStringConvertible {
    case none
    case deleted([JSONPathStep])
    case retyped([JSONPathStep])
    case unknownKeyAdded([JSONPathStep])
    case empty
    case null
    case wrongTopLevel(String)
    case truncated(Int)
    case invalidUTF8
    case byteOrderMark
    case notData
    case oversized

    /// The top-level key or index the fault sits under, or `nil` when it concerns the whole value.
    var unit: JSONPathStep? {
        switch self {
        case .deleted(let path), .retyped(let path), .unknownKeyAdded(let path): path.first
        default: nil
        }
    }

    /// The fault as written in a test name.
    var description: String {
        switch self {
        case .none: "unchanged"
        case .deleted(let path): "deleted \(path.map(\.description).joined())"
        case .retyped(let path): "retyped \(path.map(\.description).joined())"
        case .unknownKeyAdded(let path): "unknown key in \(path.isEmpty ? "top level" : path.map(\.description).joined())"
        case .empty: "empty"
        case .null: "null"
        case .wrongTopLevel(let top): "top level \(top)"
        case .truncated(let count): "cut to \(count) bytes"
        case .invalidUTF8: "invalid UTF-8"
        case .byteOrderMark: "byte-order mark"
        case .notData: "not data"
        case .oversized: "oversized"
        }
    }
}

/// A stored or imported value: bytes, or a string where defaults should hold bytes.
enum MalformedValue: Hashable, Sendable {
    case data(Data)
    case string(String)

    /// The value as a defaults object.
    var object: Any {
        switch self {
        case .data(let data): data
        case .string(let string): string
        }
    }

    /// The bytes, or `nil` for a string.
    var data: Data? {
        if case .data(let data) = self { return data }
        return nil
    }
}

/// One sample with one thing wrong, named for test output.
struct MalformedInput: Hashable, Sendable, CustomTestStringConvertible {
    /// The sample file it was built from, without extension.
    let sample: String
    /// What was done to the sample.
    let fault: JSONFault
    /// The resulting value.
    let value: MalformedValue

    /// Sample and fault, as shown in test output.
    var testDescription: String { "\(sample): \(fault)" }
}

/// Builds malformed inputs mechanically from a sample: every key deleted in turn, every value
/// retyped in turn, an unknown key added to every object, and whole-value faults.
enum MalformedJSON {
    /// The key a newer version might add; no stored type knows it.
    static let unknownKey = "addedByANewerVersion"

    /// Every fault this generator builds from `bytes`, the unchanged sample first.
    static func inputs(sample: String, bytes: Data, wholeOnly: Bool = false) -> [MalformedInput] {
        var inputs = [MalformedInput(sample: sample, fault: .none, value: .data(bytes))]
        func add(_ fault: JSONFault, _ data: Data) {
            inputs.append(MalformedInput(sample: sample, fault: fault, value: .data(data)))
        }
        guard let root = try? JSONSerialization.jsonObject(with: bytes, options: .fragmentsAllowed) else { return inputs }
        if !wholeOnly {
            for path in paths(in: root) {
                if case .key = path.last, let deleted = serialized(replacing: path, in: root, with: nil) {
                    add(.deleted(path), deleted)
                }
                if let value = value(at: path, in: root), let retyped = serialized(replacing: path, in: root, with: retype(value)) {
                    add(.retyped(path), retyped)
                }
            }
            let objectPaths: [[JSONPathStep]] = [[]] + paths(in: root)
            for path in objectPaths where value(at: path, in: root) is [String: Any] {
                if let added = serialized(replacing: path + [.key(unknownKey)], in: root, with: ["x": [1]]) {
                    add(.unknownKeyAdded(path), added)
                }
            }
            add(.byteOrderMark, Data([0xEF, 0xBB, 0xBF]) + bytes)
            let trimmed = Data(bytes.reversed().drop(while: { [0x20, 0x0A, 0x0D, 0x09].contains($0) }).reversed())
            add(.truncated(trimmed.count - 1), trimmed.dropLast())
        }
        add(.empty, Data())
        add(.null, Data("null".utf8))
        add(.wrongTopLevel("string"), Data(#""text""#.utf8))
        add(root is [Any] ? .wrongTopLevel("object") : .wrongTopLevel("array"), Data((root is [Any] ? "{}" : "[]").utf8))
        add(.truncated(bytes.count / 2), bytes.prefix(bytes.count / 2))
        if let quote = bytes.firstIndex(of: UInt8(ascii: "\"")) {
            var broken = bytes
            broken.insert(0xFF, at: quote + 1)
            add(.invalidUTF8, broken)
        }
        return inputs
    }

    /// Every path to a value inside `root`, parents before children.
    private static func paths(in root: Any) -> [[JSONPathStep]] {
        var found: [[JSONPathStep]] = []
        func walk(_ value: Any, _ path: [JSONPathStep]) {
            if let object = value as? [String: Any] {
                for key in object.keys.sorted() {
                    found.append(path + [.key(key)])
                    walk(object[key]!, path + [.key(key)])
                }
            } else if let array = value as? [Any] {
                for (index, element) in array.enumerated() {
                    found.append(path + [.index(index)])
                    walk(element, path + [.index(index)])
                }
            }
        }
        walk(root, [])
        return found
    }

    /// The value at `path`, or `nil` when there is none.
    private static func value(at path: [JSONPathStep], in root: Any) -> Any? {
        path.reduce(Optional(root)) { value, step in
            switch step {
            case .key(let key): (value as? [String: Any])?[key]
            case .index(let index): (value as? [Any]).flatMap { index < $0.count ? $0[index] : nil }
            }
        }
    }

    /// `root` with the value at `path` replaced, or removed when `replacement` is `nil`.
    private static func replacing(_ path: [JSONPathStep], in root: Any, with replacement: Any?) -> Any? {
        guard let step = path.first else { return replacement }
        let rest = Array(path.dropFirst())
        switch step {
        case .key(let key):
            guard var object = root as? [String: Any] else { return root }
            object[key] = rest.isEmpty ? replacement : object[key].flatMap { replacing(rest, in: $0, with: replacement) }
            return object
        case .index(let index):
            guard var array = root as? [Any], index < array.count else { return root }
            array[index] = replacing(rest, in: array[index], with: replacement) ?? NSNull()
            return array
        }
    }

    /// `root` with one change, serialized, or `nil` if it cannot be.
    private static func serialized(replacing path: [JSONPathStep], in root: Any, with replacement: Any?) -> Data? {
        guard let changed = replacing(path, in: root, with: replacement) else { return nil }
        return try? JSONSerialization.data(withJSONObject: changed, options: [.fragmentsAllowed, .sortedKeys])
    }

    /// A value of another JSON type than `value`.
    private static func retype(_ value: Any) -> Any {
        switch value {
        case let number as NSNumber where CFGetTypeID(number) == CFBooleanGetTypeID(): "true"
        case is NSNumber: "x"
        case is String: 1
        case is [Any]: [String: Any]()
        case is [String: Any]: [Any]()
        default: "x"
        }
    }
}

/// Any JSON value, compared by content: numbers by value, objects key by key, arrays in order.
/// The suite's own oracle, kept apart from the code it checks.
indirect enum JSONValue: Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    /// Parses `data`, or `nil` if it is not JSON.
    init?(_ data: Data) {
        guard let parsed = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) else { return nil }
        self.init(parsed: parsed)
    }

    /// Encodes `value` and parses the result.
    init?<T: Encodable>(encoding value: T) {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        self.init(data)
    }

    /// Converts a `JSONSerialization` result.
    private init(parsed: Any) {
        switch parsed {
        case let number as NSNumber where CFGetTypeID(number) == CFBooleanGetTypeID(): self = .bool(number.boolValue)
        case let number as NSNumber: self = .number(number.doubleValue)
        case let string as String: self = .string(string)
        case let array as [Any]: self = .array(array.map(JSONValue.init(parsed:)))
        case let object as [String: Any]: self = .object(object.mapValues(JSONValue.init(parsed:)))
        default: self = .null
        }
    }

    /// Whether this value keeps every key and value of `stored`; a stored `null` counts as absent.
    func holds(_ stored: JSONValue) -> Bool {
        switch (self, stored) {
        case (_, .null): true
        case (.object(let mine), .object(let theirs)): theirs.allSatisfy { (mine[$0.key] ?? .null).holds($0.value) }
        case (.array(let mine), .array(let theirs)): mine.count == theirs.count && zip(mine, theirs).allSatisfy { $0.holds($1) }
        default: self == stored
        }
    }

    /// Whether this value keeps every key and value of `stored` that `shape` knows, `shape` being
    /// what the same code made of a released sample: a key `shape` lacks is one the type does not
    /// know and may be dropped, and every element of an array is judged by all of `shape`'s elements
    /// together. A stored `null` counts as absent, and so does a stored value `omitted` gives for
    /// its key, which the encoding leaves out.
    func keeps(_ stored: JSONValue, knownBy shape: JSONValue, omitted: [String: JSONValue] = [:]) -> Bool {
        switch (self, stored, shape) {
        case (_, .null, _):
            true
        case (.object(let mine), .object(let theirs), .object(let known)):
            theirs.allSatisfy { key, value in
                guard let knownValue = known[key] else { return true }
                if mine[key] == nil, omitted[key] == value { return true }
                return (mine[key] ?? .null).keeps(value, knownBy: knownValue, omitted: omitted)
            }
        case (.array(let mine), .array(let theirs), .array(let known)):
            mine.count == theirs.count && zip(mine, theirs).allSatisfy {
                $0.keeps($1, knownBy: known.reduce(.null) { $0.merged($1) }, omitted: omitted)
            }
        default:
            self == stored
        }
    }

    /// The keys of both objects together, or the one that is not `null`.
    private func merged(_ other: JSONValue) -> JSONValue {
        switch (self, other) {
        case (.object(let mine), .object(let theirs)): .object(mine.merging(theirs) { $0.merged($1) })
        case (.null, _): other
        default: self
        }
    }

    /// The same value without the top-level `keys` when it is an object.
    func removing(_ keys: Set<String>) -> JSONValue {
        guard case .object(let members) = self else { return self }
        return .object(members.filter { !keys.contains($0.key) })
    }
}
