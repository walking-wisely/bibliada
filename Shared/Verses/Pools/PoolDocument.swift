import Foundation

/// Why a pool file or pasted text was refused, specific enough to tell the person where and what to
/// fix: each case carries the line, field or rule it stopped at, where there is one. `tooLarge`
/// applies to pasted text and plain-text files too, `unreadableText` to plain-text files too; the
/// rest to `.bibliadapool` documents. Line and rule numbers count from 1. Carries no message text;
/// `PoolIOLoc` words it.
enum PoolDocumentError: Error, Hashable, Sendable {
    /// The file is larger than `PoolFileBytes.maxByteCount`.
    case tooLarge
    /// The bytes on `line` are not UTF-8, or not UTF-16 after a byte-order mark.
    case unreadableText(line: Int)
    /// The text is not JSON; reading stopped on `line`, the last line when the text ends too soon.
    case invalidJSON(line: Int)
    /// The JSON's top level is not an object.
    case notAnObject
    /// `name` is missing, null or empty.
    case missingName
    /// The top-level `field` holds a value of the wrong type; its JSON key.
    case wrongType(field: String)
    /// `createdWith` is present but not text.
    case invalidCreatedWith
    /// There is no `rules` key.
    case missingRules
    /// `rules` is not a list.
    case rulesNotAList
    /// `rules` is an empty list.
    case noRules
    /// Rule number `rule` is not an object.
    case ruleNotAnObject(rule: Int)
    /// Rule number `rule` has no `field`, or holds `null` there.
    case ruleMissingField(rule: Int, field: String)
    /// Rule number `rule` holds a value of the wrong type under `field`.
    case ruleFieldOfWrongType(rule: Int, field: String)
    /// Rule number `rule` has a `range` that is not a range key; the key as written.
    case invalidRange(String, rule: Int)
}

/// The `.bibliadapool` file: a JSON object `{name, createdWith, rules}` whose rules use
/// `PoolRule`'s own form. Files from every released version must keep importing.
///
/// Decoding ignores unknown keys, at the top and inside rules, and a missing or null `createdWith`. It
/// keeps the rules in file order, duplicates included, and refuses what it cannot read faithfully,
/// never dropping a rule or a field, with a `PoolDocumentError` that names where it stopped: a
/// missing, null or empty name throws `missingName`, a name that is not a string throws `wrongType`
/// naming `name`, a `createdWith` that is not a string throws `invalidCreatedWith`, and a `rules`
/// that is missing, not a list (null included) or empty throws `missingRules`, `rulesNotAList` or
/// `noRules`; for a rule that is not an object, lacks `range`, holds a field of the wrong type or a
/// range that is not a range key, the refusal names the rule's number and field. A range key that
/// is well formed but names nothing in the canon decodes, because judging it belongs to
/// `PoolValidationReport`. Bytes past `PoolFileBytes.maxByteCount` throw `tooLarge` before any
/// parsing, and bytes that are not text `PoolFileBytes` reads throw `unreadableText` with the line
/// of the first bad byte, wherever it sits. A UTF-8 byte-order mark is read past. Bytes that are
/// empty, truncated or otherwise not JSON throw `invalidJSON` with the line reading stopped on, and
/// JSON that is not an object throws `notAnObject`. A document carries no pool id, so importing one
/// cannot overwrite a pool. Encoding then decoding gives back the same name, `createdWith` and
/// rules in order.
struct PoolDocument: Hashable, Sendable {
    /// Pool name under the JSON key `name`; decoding refuses a missing or empty one.
    var name: String
    /// App and version that wrote the file, such as "Bibliada 1.2"; free text, never parsed.
    /// Optional JSON key `createdWith`, omitted when `nil`; decoding refuses a value that is not a string.
    var createdWith: String?
    /// The pool's rules in order under the JSON key `rules`; decoding refuses a missing or empty list.
    var rules: [PoolRule]

    init(name: String, rules: [PoolRule], createdWith: String? = PoolDocument.currentCreatedWith) {
        self.name = name
        self.rules = rules
        self.createdWith = createdWith
    }

    /// The `createdWith` value this build writes, e.g. "Bibliada 1.2".
    static var currentCreatedWith: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return "Bibliada \(version)"
    }

    /// A document holding `pool`'s name and rules.
    init(pool: VersePool) {
        self.init(name: pool.name, rules: pool.rules)
    }

    /// A new user pool with a fresh id, so an import can never overwrite an existing pool.
    func makePool() -> VersePool {
        VersePool(name: name, rules: rules)
    }
}

/// The `.bibliadapool` JSON coding, mapping failures to `PoolDocumentError`.
extension PoolDocument: Codable {
    private enum CodingKeys: String, CodingKey {
        case name, createdWith, rules
    }

    /// Decodes a document, throwing the specific `PoolDocumentError` for each refusal.
    init(from decoder: any Decoder) throws {
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            throw PoolDocumentError.notAnObject
        }
        let decodedName: String?
        do {
            decodedName = try container.decodeIfPresent(String.self, forKey: .name)
        } catch {
            throw PoolDocumentError.wrongType(field: CodingKeys.name.rawValue)
        }
        guard let decodedName, !decodedName.isEmpty else {
            throw PoolDocumentError.missingName
        }
        name = decodedName
        do {
            createdWith = try container.decodeIfPresent(String.self, forKey: .createdWith)
        } catch {
            throw PoolDocumentError.invalidCreatedWith
        }

        guard container.contains(.rules) else {
            throw PoolDocumentError.missingRules
        }
        do {
            rules = try container.decode([PoolRule].self, forKey: .rules)
        } catch let error as DecodingError {
            throw Self.refusal(for: error)
        }
        guard !rules.isEmpty else {
            throw PoolDocumentError.noRules
        }
    }

    /// The refusal for a failure decoding the `rules` list, naming the rule and field it stopped at.
    private static func refusal(for error: DecodingError) -> PoolDocumentError {
        let path: [any CodingKey]
        let missingKey: String?
        switch error {
        case .keyNotFound(let key, let context):
            path = context.codingPath
            missingKey = key.stringValue
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
            path = context.codingPath
            missingKey = nil
        @unknown default:
            return .rulesNotAList
        }
        guard let index = path.lazy.compactMap(\.intValue).first else { return .rulesNotAList }
        let rule = index + 1
        let field = path.last.flatMap { $0.intValue == nil && $0.stringValue != CodingKeys.rules.stringValue ? $0.stringValue : nil }
        if let missingKey { return .ruleMissingField(rule: rule, field: missingKey) }
        guard let field else { return .ruleNotAnObject(rule: rule) }
        switch error {
        case .dataCorrupted(let context):
            // Thrown by `VerseRange.init(from:)`; its description names the bad key.
            let key = context.debugDescription.replacingOccurrences(of: "Not a verse range: ", with: "")
            return .invalidRange(key, rule: rule)
        case .valueNotFound:
            return .ruleMissingField(rule: rule, field: field)
        default:
            return .ruleFieldOfWrongType(rule: rule, field: field)
        }
    }

    /// Encodes `name`, `createdWith` if set, and `rules`.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(createdWith, forKey: .createdWith)
        try container.encode(rules, forKey: .rules)
    }

    /// Decodes file bytes, refusing them through `PoolFileBytes` first and JSON that does not parse as `invalidJSON`.
    static func decode(from data: Data) throws -> PoolDocument {
        try JSONIngest.importedFile(
            .poolDocument, data, as: PoolDocument.self,
            admittedBy: PoolFileBytes.text(from:), malformed: { PoolDocumentError.invalidJSON(line: $0) }
        )
    }

    /// Pretty-printed JSON for export, readable for hand editing.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}
