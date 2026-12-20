import Foundation

/// Plain-text pool interchange: one reference per line, parsed by `ReferenceParser`. Reading
/// tolerates blank lines, bullets and stray whitespace, keeps references in input order with
/// duplicates, and reports every bad fragment with its 1-based line instead of dropping it,
/// whichever line endings the text uses. File bytes go through `PoolFileBytes`, so a file too large
/// or not readable as text is refused with that failure instead of being read as empty text.
/// `write` followed by `read` gives back the same ranges for any bundled translation.
/// The text has no exclusions, so `export` writes the verses a pool selects, exclusions applied,
/// as whole books, whole chapters and verse spans in canonical order, and says when it applied
/// exclusions; reading the text back selects exactly the verses the pool selects.
enum PoolTextFormat {
    /// A fragment that did not parse, with its 1-based line number.
    struct LineFailure: Hashable, Sendable {
        /// 1-based line number in the text read.
        let line: Int
        /// The trimmed fragment that failed.
        let text: String
        /// Why the fragment failed.
        let reason: ReferenceParseFailure.Reason
    }

    /// The ranges read and the fragments that failed.
    struct ReadResult: Hashable, Sendable {
        /// Ranges parsed, in input order, duplicates kept.
        var ranges: [VerseRange]
        /// Fragments that failed, in input order.
        var failures: [LineFailure]

        /// Whether the text held neither references nor failures, such as blank lines only.
        var isEmpty: Bool { ranges.isEmpty && failures.isEmpty }
    }

    /// A pool written as plain text.
    struct Export: Hashable, Sendable {
        /// One reference per line, in canonical order.
        let text: String
        /// Whether the pool had exclusions, which the text holds only as the verses they leave out.
        let appliedExclusions: Bool
    }

    /// Reads a file's bytes, refusing them through `PoolFileBytes` before any line is parsed.
    static func read(_ data: Data) throws(PoolDocumentError) -> ReadResult {
        read(try PoolFileBytes.text(from: data))
    }

    /// Parses each non-empty line, which may hold several references, recording failures by line.
    static func read(_ text: String) -> ReadResult {
        var ranges: [VerseRange] = []
        var failures: [LineFailure] = []
        for (offset, rawLine) in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = strippingBullet(rawLine.trimmingCharacters(in: .whitespaces))
            guard !line.isEmpty else { continue }
            let parsed = ReferenceParser.parse(line)
            ranges.append(contentsOf: parsed.references.map(\.range))
            for failure in parsed.failures {
                failures.append(LineFailure(line: offset + 1, text: failure.source, reason: failure.reason))
            }
        }
        return ReadResult(ranges: ranges, failures: failures)
    }

    /// One reference per line, with book names from `translationID`; `read` parses any of them back.
    static func write(_ ranges: [VerseRange], translationID: String) -> String {
        ranges
            .map { ReferenceParser.displayString(for: $0, translationID: translationID) }
            .joined(separator: "\n")
    }

    /// The verses `rules` select, as whole books, whole chapters and verse spans in translation `translationID`'s names.
    static func export(rules: [PoolRule], translationID: String) -> Export {
        Export(
            text: write(ranges(covering: VersePoolResolver.resolve(rules: rules)), translationID: translationID),
            appliedExclusions: rules.contains(where: \.isExclusion)
        )
    }

    /// The fewest whole books, whole chapters and verse spans covering `references`, which are distinct and in canonical order.
    private static func ranges(covering references: [VerseReference]) -> [VerseRange] {
        var ranges: [VerseRange] = []
        var start = references.startIndex
        while start < references.endIndex {
            let book = references[start].book
            let bookEnd = references[start...].firstIndex { $0.book != book } ?? references.endIndex
            if bookEnd - start == BibleCanon.book(id: book)?.verseCounts.reduce(0, +) {
                ranges.append(VerseRange(book: book))
                start = bookEnd
                continue
            }
            while start < bookEnd {
                let chapter = references[start].chapter
                let chapterEnd = references[start..<bookEnd].firstIndex { $0.chapter != chapter } ?? bookEnd
                if chapterEnd - start == BibleCanon.verseCount(book: book, chapter: chapter) {
                    ranges.append(VerseRange(book: book, chapter: chapter))
                    start = chapterEnd
                    continue
                }
                while start < chapterEnd {
                    var end = start + 1
                    while end < chapterEnd, references[end].verse == references[end - 1].verse + 1 { end += 1 }
                    ranges.append(VerseRange(book: book, chapter: chapter, verses: references[start].verse...references[end - 1].verse))
                    start = end
                }
            }
        }
        return ranges
    }

    /// Removes leading "-", "*" or "•" list markers and the space after them.
    private static func strippingBullet(_ line: String) -> String {
        var text = Substring(line)
        while let first = text.first, first == "-" || first == "*" || first == "\u{2022}" {
            text = text.dropFirst()
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}
