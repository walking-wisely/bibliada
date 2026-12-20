import Foundation

/// Why a pool file was refused, specific enough to tell the person what to fix. `tooLarge` and
/// `unreadableText` apply to plain-text files too; the rest to `.bibliadapool` documents.
/// Carries no message text; `PoolIOLoc` words it.
enum PoolDocumentError: Error, Hashable, Sendable {
    case tooLarge
    case unreadableText
    case notAnObject
    case missingName
    case invalidCreatedWith
    case missingRules
    case noRules
    case invalidRange(String)
}

/// The `.bibliadapool` file: a JSON object `{name, createdWith, rules}` whose rules use
/// `PoolRule`'s own form. Files from every released version must keep importing.
///
/// Decoding ignores unknown keys, at the top and inside rules, and a missing or null `createdWith`. It
/// keeps the rules in file order, duplicates included, and refuses what it cannot read faithfully,
/// never dropping a rule or a field: a missing or empty name, a `createdWith` that is not a string,
/// a missing or empty rules list, or a range that is not a range key throws a specific
/// `PoolDocumentError`. A range key that is well formed but names nothing in the canon decodes,
/// because judging it belongs to `PoolValidationReport`. Bytes past `PoolFileBytes.maxByteCount`
/// throw `tooLarge` before any parsing, and bytes that are not text `PoolFileBytes` reads throw
/// `unreadableText`, wherever the bad bytes sit. Bytes that are empty, truncated or not a JSON
/// object throw `notAnObject`, and a rule of the wrong shape is refused too. A document carries no pool id, so importing one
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
        guard let name = try? container.decode(String.self, forKey: .name), !name.isEmpty else {
            throw PoolDocumentError.missingName
        }
        self.name = name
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
        } catch let DecodingError.dataCorrupted(context) {
            // Thrown by `VerseRange.init(from:)`; its description names the bad key.
            let key = context.debugDescription
                .replacingOccurrences(of: "Not a verse range: ", with: "")
            throw PoolDocumentError.invalidRange(key)
        }
        guard !rules.isEmpty else {
            throw PoolDocumentError.noRules
        }
    }

    /// Encodes `name`, `createdWith` if set, and `rules`.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(createdWith, forKey: .createdWith)
        try container.encode(rules, forKey: .rules)
    }

    /// Decodes file bytes, refusing them through `PoolFileBytes` first and any malformed JSON as `notAnObject`.
    static func decode(from data: Data) throws -> PoolDocument {
        let text = try PoolFileBytes.text(from: data)
        do {
            return try JSONDecoder().decode(PoolDocument.self, from: Data(text.utf8))
        } catch let error as PoolDocumentError {
            throw error
        } catch is DecodingError {
            throw PoolDocumentError.notAnObject
        }
    }

    /// Pretty-printed JSON for export, readable for hand editing.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}
