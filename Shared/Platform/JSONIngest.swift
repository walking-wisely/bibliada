import Foundation

/// The one place the app and the widget read JSON or a bundled file. Every read names its use, and
/// the use fixes its kind, which fixes the rule it is read by (`docs/compatibility.md`, "Malformed
/// JSON"):
///
/// - `DerivedState` is decoded whole by the type's own `Decodable`: anything unreadable leaves
///   nothing loaded.
/// - `PersonAuthored` is decoded by the type's own salvage, field by field or item by item, which
///   reports what it left out or replaced; a top level the type cannot open loads nothing.
/// - `ImportedFile` passes the caller's gate, which checks size and encoding and throws the caller's
///   typed failure, then decodes whole; a decoding failure that is not already the caller's failure
///   becomes `malformed` with the 1-based line reading stopped on, the last line when the text
///   ends too soon. Nothing is returned in part.
/// - `BundledResource` decodes whole, or is `nil` when missing or unreadable; tests decode each one.
///
/// A UTF-8 byte-order mark before the JSON is read past for every kind, and the value loads as it
/// would without it. Reading never writes. The stored kinds take the value as stored and return a `Read`: what loaded,
/// whether part of what was stored was left out or replaced, and whether writing the loaded value
/// back would lose any stored key or value, by `StoredJSON`'s comparison, so a store knows when to
/// keep a copy first. Keys a type does not know are never an error.
enum JSONIngest {
    /// Uses whose JSON the app derives and can rebuild; read whole or not at all.
    enum DerivedState: CaseIterable, Sendable {
        case verseCache, shuffleBag
    }

    /// Uses whose JSON holds what the person made or set; salvaged by field or item.
    enum PersonAuthored: CaseIterable, Sendable {
        case settings, versePools
    }

    /// Uses whose JSON comes from a file the person imports; strict, refused with a typed failure.
    enum ImportedFile: CaseIterable, Sendable {
        case poolDocument
    }

    /// Uses whose JSON ships signed in the bundle; no runtime handling beyond reading `nil`.
    enum BundledResource: CaseIterable, Sendable {
        case canon, curatedReferences, translation

        /// The bundle folder looked in before the bundle root, or `nil` for the root only.
        var subdirectory: String? {
            self == .translation ? "Translations" : nil
        }
    }

    /// What reading one stored value gave.
    struct Read<Value> {
        /// What loaded; `nil` when nothing is stored or nothing could be loaded.
        let value: Value?
        /// Whether something stored did not load as stored: the whole value, or a field that took
        /// its fallback, or an item left out. Data a newer version added does not count.
        let leftOut: Bool
        /// Works out `rewriteLoses`; runs only when asked.
        private let checkRewrite: () -> Bool

        /// Whether writing `value` back would lose part of what is stored, including anything
        /// counted in `leftOut`; false when nothing is stored.
        var rewriteLoses: Bool { checkRewrite() }

        /// A read of `value` with its flags.
        fileprivate init(value: Value?, leftOut: Bool, rewriteLoses: @escaping () -> Bool) {
            self.value = value
            self.leftOut = leftOut
            checkRewrite = rewriteLoses
        }

        /// The read of a stored value that is absent, or of one that is present and loads nothing.
        fileprivate init(nothingFrom stored: Any?) {
            self.init(value: nil, leftOut: stored != nil, rewriteLoses: { stored != nil })
        }
    }

    /// Reads a stored derived value whole, as stored in defaults.
    static func derivedState<T: Codable>(_ use: DerivedState, _ stored: Any?, as type: T.Type) -> Read<T> {
        guard let data = stored as? Data, let value = decodeWhole(type, data) else { return Read(nothingFrom: stored) }
        return Read(value: value, leftOut: false) { !StoredJSON.survivesRewrite(data, as: type) }
    }

    /// Reads a stored value the person made or set through the type's own salvage.
    static func personAuthored<T: SalvagingCodable>(_ use: PersonAuthored, _ stored: Any?, as type: T.Type) -> Read<T> {
        guard let data = stored as? Data, let value = decodeWhole(type, data) else { return Read(nothingFrom: stored) }
        let leftOut = value.leftSomethingOut
        return Read(value: value, leftOut: leftOut) {
            leftOut || !StoredJSON.survivesRewrite(data, as: type, migratedKeys: T.migratedKeys)
        }
    }

    /// Decodes an imported file whole after `admit` has turned its bytes into text, or throws.
    static func importedFile<T: Decodable, Failure: Error>(
        _ use: ImportedFile,
        _ data: Data,
        as type: T.Type,
        admittedBy admit: (Data) throws(Failure) -> String,
        malformed: (_ line: Int) -> Failure
    ) throws(Failure) -> T {
        let text = try admit(data)
        let utf8 = Data(text.utf8)
        do {
            return try JSONDecoder().decode(type, from: utf8)
        } catch let failure as Failure {
            throw failure
        } catch {
            throw malformed(lineWhereReadingStopped(in: utf8, error))
        }
    }

    /// The 1-based line of `data` holding the byte `error` names, else the last line; CR, LF and CRLF each end a line.
    private static func lineWhereReadingStopped(in data: Data, _ error: any Error) -> Int {
        var offset = data.count
        if case DecodingError.dataCorrupted(let context) = error,
           let index = (context.underlyingError as NSError?)?.userInfo["NSJSONSerializationErrorIndex"] as? Int {
            offset = min(max(index, 0), data.count)
        }
        var line = 1
        var previous: UInt8 = 0
        for byte in data.prefix(offset) {
            if byte == 0x0D || (byte == 0x0A && previous != 0x0D) { line += 1 }
            previous = byte
        }
        return line
    }

    /// Decodes `<name>.json` from `bundle`, looking in the use's subdirectory first, or `nil`.
    static func bundledResource<T: Decodable>(_ use: BundledResource, named name: String, in bundle: Bundle, as type: T.Type) -> T? {
        let url = use.subdirectory.flatMap { bundle.url(forResource: name, withExtension: "json", subdirectory: $0) }
            ?? bundle.url(forResource: name, withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return bundledResource(use, data, as: type)
    }

    /// Decodes the bytes of a bundled resource whole, or `nil`.
    static func bundledResource<T: Decodable>(_ use: BundledResource, _ data: Data, as type: T.Type) -> T? {
        decodeWhole(type, data)
    }

    /// `data` decoded as `type`, or `nil` when it does not decode.
    private static func decodeWhole<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            return nil
        }
    }
}

/// A stored shape the person made or set whose decoding salvages instead of failing: a field that
/// cannot be read takes its fallback, an item that cannot be read is left out, and the value says
/// so. Decoding throws only when the top level cannot be opened.
protocol SalvagingCodable: Codable {
    /// Whether decoding left out or replaced part of what was stored.
    var leftSomethingOut: Bool { get }
    /// Top-level keys decoding reads but encoding no longer writes; a rewrite that drops them loses nothing.
    static var migratedKeys: Set<String> { get }
}

extension SalvagingCodable {
    /// No migrated keys.
    static var migratedKeys: Set<String> { [] }
}

/// Tells whether a stored JSON value survives being decoded as its `Codable` type and encoded
/// again, so a store can keep a copy before writing over data it would lose.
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
