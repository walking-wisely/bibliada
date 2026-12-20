import Foundation

/// The text rules behind `ReferenceOmnibar`: which books to suggest for what
/// is being typed, how a picked suggestion rewrites the field, what stays in
/// the field after a commit, and how a parse failure reads.
enum OmnibarText {
    private static let separators: Set<Character> = [";", "\n", "\r", ","]

    /// The last fragment's book-name part — everything up to its first
    /// digit — which is what `ReferenceParser.completions(for:)` expects.
    /// This mirrors `ReferenceParser`'s own (private) book/number split just
    /// enough to know what the user is mid-typing; it doesn't need to be
    /// exact, only good enough to drive a helpful suggestion list.
    static func completions(for text: String) -> [CanonBook] {
        guard let lastFragment = text.split(whereSeparator: { separators.contains($0) }).last else {
            return []
        }
        let namePart = String(lastFragment).trimmingCharacters(in: .whitespaces).prefix(while: { !$0.isNumber })
        let matches = ReferenceParser.completions(for: String(namePart))
        // Nothing typed yet, or the fragment already resolved to a single
        // exact book (further typing is chapter/verse numbers): no point
        // showing a suggestion list.
        return namePart.trimmingCharacters(in: .whitespaces).isEmpty ? [] : matches
    }

    /// Replaces the last fragment's name part with `bookName`, leaving any
    /// chapter/verse numbers already typed — and any earlier, already-separated
    /// fragments — untouched.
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

    /// Fragments that parsed are consumed; anything that failed to parse
    /// stays in the field so fixing one typo doesn't mean retyping the whole
    /// line.
    static func remainder(after result: ReferenceParseResult) -> String {
        result.failures.map(\.source).joined(separator: "; ")
    }

    static func message(for failure: ReferenceParseFailure, language: AppLanguage) -> String {
        switch failure.reason {
        case .unknownBook: return language.t(PoolLoc.omnibarParseFailureUnknownBook, failure.source)
        case .malformed: return language.t(PoolLoc.omnibarParseFailureMalformed, failure.source)
        case .outOfRange: return language.t(PoolLoc.omnibarParseFailureOutOfRange, failure.source)
        }
    }
}
