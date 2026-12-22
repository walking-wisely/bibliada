import Foundation

/// The text rules behind `ReferenceOmnibar`: which books to suggest for what
/// is being typed, how a picked suggestion rewrites the field, what stays in
/// the field after a commit, and how a parse failure reads. A commit whose
/// references were not added keeps everything typed, so nothing is lost.
enum OmnibarText {
    /// Characters that split the field into separate reference fragments.
    private static let separators: Set<Character> = [";", "\n", "\r", ","]

    /// Books matching the last fragment's name part, the text before its first digit.
    static func completions(for text: String) -> [CanonBook] {
        guard let lastFragment = text.split(whereSeparator: { separators.contains($0) }).last else {
            return []
        }
        let namePart = String(lastFragment).trimmingCharacters(in: .whitespaces).prefix(while: { !$0.isNumber })
        let matches = ReferenceParser.completions(for: String(namePart))
        return namePart.trimmingCharacters(in: .whitespaces).isEmpty ? [] : matches
    }

    /// Replaces the last fragment's name part with `bookName`, keeping its numbers and earlier fragments.
    static func replacingLastBookName(in text: String, with bookName: String) -> String {
        if let lastSeparatorIndex = text.lastIndex(where: { separators.contains($0) }) {
            let prefix = text[...lastSeparatorIndex]
            let fragment = text[text.index(after: lastSeparatorIndex)...]
            let numberPart = fragment.drop(while: { !$0.isNumber })
            return "\(prefix) \(bookName)\(numberPart.isEmpty ? "" : " ")\(numberPart)"
        }
        let numberPart = text.drop(while: { !$0.isNumber })
        return "\(bookName)\(numberPart.isEmpty ? "" : " ")\(numberPart)"
    }

    /// The text left in the field after a commit: only the fragments that failed to parse.
    static func remainder(after result: ReferenceParseResult) -> String {
        result.failures.map(\.source).joined(separator: "; ")
    }

    /// The field after a commit: the failed fragments when the parsed ones were added, else `typed` unchanged.
    static func text(afterCommitting result: ReferenceParseResult, typed: String, accepted: Bool) -> String {
        accepted ? remainder(after: result) : typed
    }

    /// Localized message for a parse failure.
    static func message(for failure: ReferenceParseFailure, language: AppLanguage) -> String {
        switch failure.reason {
        case .unknownBook: return language.t(PoolLoc.omnibarParseFailureUnknownBook, failure.source)
        case .malformed: return language.t(PoolLoc.omnibarParseFailureMalformed, failure.source)
        case .outOfRange: return language.t(PoolLoc.omnibarParseFailureOutOfRange, failure.source)
        }
    }
}
