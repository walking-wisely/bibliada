import Foundation

/// Turns a set of selected verse numbers into compact verse ranges.
enum VerseSelection {
    /// Merges selected verses into contiguous ranges, e.g. 4, 5, 6, 9 into 4-6 and 9.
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
