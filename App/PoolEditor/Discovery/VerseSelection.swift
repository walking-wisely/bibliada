import Foundation

enum VerseSelection {
    /// Selected verse numbers collapse into contiguous spans — a multi-select
    /// of 4, 5, 6, 9 becomes two ranges (4-6, 9) instead of four single-verse
    /// ones, so the rule table (and an exported pool) stays as compact as the
    /// underlying selection actually is.
    static func mergedRanges(book: String, chapter: Int, verses: Set<Int>) -> [VerseRange] {
        let sorted = verses.sorted()
        var ranges: [VerseRange] = []
        var start: Int?
        var previous: Int?
        for verse in sorted {
            if let prev = previous, verse == prev + 1 {
                previous = verse
                continue
            }
            if let start, let previous {
                ranges.append(VerseRange(book: book, chapter: chapter, verses: start...previous))
            }
            start = verse
            previous = verse
        }
        if let start, let previous {
            ranges.append(VerseRange(book: book, chapter: chapter, verses: start...previous))
        }
        return ranges
    }
}
