import Foundation

/// A parsed reference with the text it came from, so a token can be labelled as typed.
struct ParsedReference: Hashable, Sendable {
    /// The trimmed fragment as typed.
    let source: String
    /// The range it names, checked against the canon, with a verse span past the chapter end clipped.
    let range: VerseRange
}

/// A fragment that did not parse and why, shown to the person instead of being dropped.
struct ReferenceParseFailure: Hashable, Sendable {
    /// Why a fragment failed to parse.
    enum Reason: Hashable, Sendable {
        case unknownBook(String)
        case malformed
        case outOfRange
    }

    /// The trimmed fragment that failed.
    let source: String
    /// Why it failed.
    let reason: Reason
}

/// Everything one input produced: parsed references and failed fragments, in input order.
struct ReferenceParseResult: Hashable, Sendable {
    /// Parsed references in input order.
    var references: [ParsedReference]
    /// Fragments that failed, in input order.
    var failures: [ReferenceParseFailure]

    /// Whether the input held no fragments, such as only separators or whitespace.
    var isEmpty: Bool { references.isEmpty && failures.isEmpty }
}

/// Parses typed scripture references into canonical `VerseRange`s for the omnibar, pasted text
/// and plain-text import alike.
///
/// Accepts forms such as `Ps 23`, `Psalm 23:1-6`, `1Cor13:4-7`, `PSA.23.1`, each bundled
/// translation's book names and the Ukrainian abbreviations of `ukrainianAliases` (`Пс 23`,
/// `Рим. 8:28`, `1Кор 13`), so Ukrainian works anywhere English does. Fragments are split on `;`,
/// commas and line breaks of any kind (LF, CR, CRLF); after a comma a bare verse or verse span
/// continues the previous book and chapter (`Rom 8:28, 31`, `Рим 8:28, 31-39`).
///
/// A book matches by canon id, a bundled translation's name or an alias (English or Ukrainian), exactly or by a prefix
/// only one book has, ignoring case, diacritics, spaces and punctuation; anything else fails as
/// `unknownBook`. Chapter and verse are ASCII digits, and a span's two ends are joined by any dash
/// (`-`, `–`, `—`, the other Unicode dashes, `−`), with spaces allowed around `:` and the dash. A
/// chapter the book lacks, or a verse 0 or past the chapter's end, fails as `outOfRange`; a span
/// starting inside the chapter and running past its end is clipped to it. A reversed span, a span
/// across chapters, a dangling dash and anything else that is not one of these forms fail as
/// `malformed`. Every range it returns is in the canon and reads back from its `VerseRange.key`, and
/// `displayString` of any canon range parses back to that range in every bundled translation.
enum ReferenceParser {
    /// Parses every fragment of `input`, carrying book and chapter across commas.
    static func parse(_ input: String) -> ReferenceParseResult {
        var result = ReferenceParseResult(references: [], failures: [])
        var lastBook: String?
        var lastChapter: Int?

        for fragment in fragments(of: input) {
            let trimmed = fragment.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            switch parseFragment(trimmed, carryingBook: lastBook, chapter: lastChapter) {
            case .success(let range):
                result.references.append(ParsedReference(source: trimmed, range: range))
                lastBook = range.book
                lastChapter = range.chapter ?? lastChapter
            case .failure(let reason):
                result.failures.append(ReferenceParseFailure(source: trimmed, reason: reason))
            }
        }
        return result
    }

    /// The single range `input` names, or `nil` unless it parses to exactly one.
    static func parseOne(_ input: String) -> VerseRange? {
        let result = parse(input)
        guard result.failures.isEmpty, result.references.count == 1 else { return nil }
        return result.references[0].range
    }

    /// The book id an exact or unambiguous-prefix name matches, ignoring case, diacritics and punctuation.
    static func bookID(matching name: String) -> String? {
        let needle = normalize(name)
        guard !needle.isEmpty else { return nil }
        let index = lookup
        if let exact = index.exact[needle] { return exact }
        let prefixMatches = Set(index.exact.filter { $0.key.hasPrefix(needle) }.map(\.value))
        return prefixMatches.count == 1 ? prefixMatches.first : nil
    }

    /// Books with a name starting with `prefix`, in canonical order, for autocomplete.
    static func completions(for prefix: String, limit: Int = 8) -> [CanonBook] {
        let needle = normalize(prefix)
        guard !needle.isEmpty else { return [] }
        let matched = Set(lookup.exact.filter { $0.key.hasPrefix(needle) }.map(\.value))
        return BibleCanon.books.filter { matched.contains($0.bookID) }.prefix(limit).map { $0 }
    }

    /// Formats a range for display, e.g. `Romans 8:28–39`, using the translation's book name.
    static func displayString(for range: VerseRange, translationID: String) -> String {
        let bookName = BibleCanon.book(id: range.book)?.name(translationID: translationID) ?? range.book
        guard let chapter = range.chapter else { return bookName }
        guard let verses = range.verses else { return "\(bookName) \(chapter)" }
        if verses.lowerBound == verses.upperBound { return "\(bookName) \(chapter):\(verses.lowerBound)" }
        return "\(bookName) \(chapter):\(verses.lowerBound)–\(verses.upperBound)"
    }

    /// Splits input on `;`, commas and line breaks of any kind.
    private static func fragments(of input: String) -> [String] {
        // "\r\n" is one Character, so comparing with "\n" or "\r" alone misses it.
        input.split(whereSeparator: { $0 == ";" || $0 == "," || $0.isNewline }).map(String.init)
    }

    /// Outcome of parsing one comma-separated fragment.
    private enum FragmentResult {
        case success(VerseRange)
        case failure(ReferenceParseFailure.Reason)
    }

    /// Parses one fragment, using the carried book and chapter for comma continuations.
    private static func parseFragment(
        _ fragment: String,
        carryingBook: String?,
        chapter carryingChapter: Int?
    ) -> FragmentResult {
        // Canonical key form ("PSA.23.1"), as used in export files.
        if fragment.contains("."), let range = VerseRange(key: fragment.uppercased()), range.key == fragment.uppercased(),
           BibleCanon.book(id: range.book) != nil {
            return validate(range)
        }

        var (namePart, numberPart) = splitBookName(fragment)
        // A fragment with no letters is a continuation; otherwise "3" would prefix-match 3 John.
        if !namePart.isEmpty, !fragment.contains(where: \.isLetter), carryingBook != nil {
            numberPart = fragment
            namePart = ""
        }

        let bookID: String
        if namePart.isEmpty {
            guard let carried = carryingBook else { return .failure(.unknownBook(fragment)) }
            bookID = carried
        } else if let matched = self.bookID(matching: namePart) {
            bookID = matched
        } else {
            return .failure(.unknownBook(namePart))
        }

        let numbers = numberPart.trimmingCharacters(in: .whitespaces)
        if numbers.isEmpty {
            return validate(VerseRange(book: bookID))
        }

        let sides = numbers.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        if sides.count == 1 {
            if namePart.isEmpty, let chapter = carryingChapter, let verses = parseVerseSpan(sides[0]) {
                return validate(VerseRange(book: bookID, chapter: chapter, verses: verses))
            }
            guard let value = number(sides[0]) else { return .failure(.malformed) }
            if namePart.isEmpty, let chapter = carryingChapter {
                return validate(VerseRange(book: bookID, chapter: chapter, verses: value...value))
            }
            return validate(VerseRange(book: bookID, chapter: value))
        }

        guard let chapter = number(sides[0]) else { return .failure(.malformed) }
        guard let verses = parseVerseSpan(String(sides[1])) else { return .failure(.malformed) }
        return validate(VerseRange(book: bookID, chapter: chapter, verses: verses))
    }

    /// Parses `28` or `28-39` (any dash), rejecting a reversed span and a dangling dash.
    private static func parseVerseSpan<S: StringProtocol>(_ text: S) -> ClosedRange<Int>? {
        let normalized = String(text.map { isDash($0) ? "-" : $0 })
        let parts = normalized.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard let lower = number(parts[0]) else { return nil }
        guard parts.count > 1 else { return lower...lower }
        guard let upper = number(parts[1]), upper >= lower else { return nil }
        return lower...upper
    }

    /// Whether `character` is a dash: Unicode dash punctuation or the minus sign.
    private static func isDash(_ character: Character) -> Bool {
        character.unicodeScalars.count == 1 && character.unicodeScalars.allSatisfy {
            $0.properties.generalCategory == .dashPunctuation || $0 == "\u{2212}"
        }
    }

    /// The number written in ASCII digits between optional spaces, or `nil`.
    private static func number(_ text: Substring) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespaces)
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(digits)
    }

    /// Splits `"1 Cor 13:4"` into `("1 Cor", "13:4")`, keeping a leading ordinal in the name.
    private static func splitBookName(_ fragment: String) -> (String, String) {
        let characters = Array(fragment)
        var index = 0
        if let first = characters.first, first.isNumber { index = 1 }
        while index < characters.count, !characters[index].isNumber { index += 1 }
        let name = String(characters[0..<index]).trimmingCharacters(in: .whitespaces)
        let rest = String(characters[index...])
        return (name, rest)
    }

    /// Checks the range against the canon, clamping a verse span that runs past the chapter end.
    private static func validate(_ range: VerseRange) -> FragmentResult {
        guard let book = BibleCanon.book(id: range.book) else { return .failure(.unknownBook(range.book)) }
        guard let chapter = range.chapter else { return .success(range) }
        let available = book.verseCount(chapter: chapter)
        guard available > 0 else { return .failure(.outOfRange) }
        guard let verses = range.verses else { return .success(range) }
        guard verses.lowerBound >= 1, verses.lowerBound <= available else { return .failure(.outOfRange) }
        return .success(VerseRange(book: range.book, chapter: chapter, verses: verses.lowerBound...min(verses.upperBound, available)))
    }

    /// Folds case and diacritics and keeps only letters and digits.
    private static func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber }
    }

    /// Normalized book-name strings mapped to book ids.
    private struct Lookup {
        /// Book id per normalized id, translation name and alias; on a clash the later entry wins,
        /// aliases last.
        var exact: [String: String] = [:]
    }

    /// Normalized ids, translation book names and aliases mapped to book ids.
    private static let lookup: Lookup = {
        var result = Lookup()
        for book in BibleCanon.books {
            result.exact[normalize(book.bookID)] = book.bookID
            for name in book.names.values {
                result.exact[normalize(name)] = book.bookID
            }
        }
        for (alias, bookID) in aliases.merging(ukrainianAliases, uniquingKeysWith: { first, _ in first }) {
            result.exact[normalize(alias)] = bookID
        }
        return result
    }()

    /// Abbreviations prefix matching cannot reach, such as "Jn" and "Jas".
    private static let aliases: [String: String] = [
        "dt": "DEU", "nm": "NUM", "jos": "JOS", "jdg": "JDG",
        "1sm": "1SA", "2sm": "2SA", "1kgs": "1KI", "2kgs": "2KI", "1ki": "1KI", "2ki": "2KI",
        "1chr": "1CH", "2chr": "2CH", "neh": "NEH",
        "pss": "PSA", "prv": "PRO", "qoh": "ECC", "sos": "SNG", "cant": "SNG", "song": "SNG",
        "songofsongs": "SNG", "songofsolomon": "SNG",
        "ezk": "EZK", "hos": "HOS", "obad": "OBA", "jnh": "JON", "mic": "MIC",
        "nah": "NAM", "zeph": "ZEP", "zech": "ZEC",
        "mt": "MAT", "mk": "MRK", "lk": "LUK", "jn": "JHN",
        "1jn": "1JN", "2jn": "2JN", "3jn": "3JN",
        "phlm": "PHM", "philem": "PHM", "jas": "JAS",
        // "Phil" prefixes both Philippians and Philemon; usage means Philippians.
        "phil": "PHP", "php": "PHP",
        "1pt": "1PE", "2pt": "2PE", "rv": "REV", "apoc": "REV",
    ]
}
