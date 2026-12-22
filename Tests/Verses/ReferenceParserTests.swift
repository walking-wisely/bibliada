import Foundation
import Testing

/// Pins `ReferenceParser`'s promise: the forms it reads, the reason each bad fragment fails with,
/// and that what it returns is in the canon, can be stored, and parses back from its display string.
struct ReferenceParserTests {
    /// The keys of the references `input` parses to, in input order.
    static func keys(_ input: String) -> [String] {
        ReferenceParser.parse(input).references.map(\.range.key)
    }

    /// The single failure reason `input` gives, or `nil` when it gives none or more than one.
    static func failure(_ input: String) -> ReferenceParseFailure.Reason? {
        let result = ReferenceParser.parse(input)
        guard result.references.isEmpty, result.failures.count == 1 else { return nil }
        return result.failures[0].reason
    }

    /// Every chapter of every canon book, as (book, chapter).
    static var canonChapters: [(CanonBook, Int)] {
        BibleCanon.books.flatMap { book in (1...book.chapterCount).map { (book, $0) } }
    }

    @Test func everyCanonVerseChapterAndBookParsesBackFromItsKey() {
        var disagreeing: [String] = []
        for (book, chapter) in Self.canonChapters {
            var ranges = [VerseRange(book: book.bookID, chapter: chapter)]
            for verse in 1...book.verseCount(chapter: chapter) {
                ranges.append(VerseRange(book: book.bookID, chapter: chapter, verses: verse...verse))
            }
            if chapter == 1 { ranges.append(VerseRange(book: book.bookID)) }
            for range in ranges where ReferenceParser.parseOne(range.key) != range {
                disagreeing.append(range.key)
            }
        }

        #expect(!BibleCanon.books.isEmpty)
        #expect(disagreeing.isEmpty)
    }

    @Test(arguments: BundledTranslations.all.map(\.id))
    func theDisplayStringOfEveryCanonRangeParsesBackInEveryTranslation(translationID: String) {
        var disagreeing: [String] = []
        for (book, chapter) in Self.canonChapters {
            let count = book.verseCount(chapter: chapter)
            var ranges = [VerseRange(book: book.bookID, chapter: chapter), VerseRange(book: book.bookID, chapter: chapter, verses: 1...count)]
            for verse in 1...count {
                ranges.append(VerseRange(book: book.bookID, chapter: chapter, verses: verse...verse))
            }
            if chapter == 1 { ranges.append(VerseRange(book: book.bookID)) }
            for range in ranges {
                let display = ReferenceParser.displayString(for: range, translationID: translationID)
                if ReferenceParser.parseOne(display) != range { disagreeing.append(display) }
            }
        }

        #expect(disagreeing.isEmpty)
    }

    @Test func everyBookNameOfEveryTranslationAndEveryIDMatchesItsBook() {
        var disagreeing: [String] = []
        for book in BibleCanon.books {
            let names = Array(book.names.values) + [book.bookID]
            let variants = names + names.map { $0.uppercased() } + names.map { $0.lowercased() }
            for name in variants where ReferenceParser.bookID(matching: name) != book.bookID {
                disagreeing.append(name)
            }
        }

        #expect(disagreeing.isEmpty)
    }

    @Test func everyBundledTranslationNamesEveryBook() {
        for book in BibleCanon.books {
            #expect(Set(book.names.keys).isSuperset(of: BundledTranslations.all.map(\.id)), "\(book.bookID)")
        }
    }

    @Test(arguments: [
        ("Ps 23", "PSA.23"), ("Psalm 23:1-6", "PSA.23.1-6"), ("Psalms 23", "PSA.23"), ("Psa 1", "PSA.1"),
        ("Pss 1", "PSA.1"), ("1Cor13:4-7", "1CO.13.4-7"), ("1 Cor 13", "1CO.13"), ("1 Sam 3", "1SA.3"),
        ("1Sm 3", "1SA.3"), ("2 Kgs 2", "2KI.2"), ("Jn 3:16", "JHN.3.16"), ("1Jn 1:9", "1JN.1.9"),
        ("3 Jn 1", "3JN.1"), ("Mt 5:3", "MAT.5.3"), ("Mk 1", "MRK.1"), ("Lk 2", "LUK.2"), ("Jas 1:2-4", "JAS.1.2-4"),
        ("Phil 4:13", "PHP.4.13"), ("Php 1", "PHP.1"), ("Phlm 1", "PHM.1"), ("Song 2", "SNG.2"),
        ("Song of Songs 2", "SNG.2"), ("Song of Solomon 1:1", "SNG.1.1"), ("Dt 6:4", "DEU.6.4"), ("Rv 1", "REV.1"),
        ("Prov 3", "PRO.3"), ("Proverbs", "PRO"), ("Gen. 1:1", "GEN.1.1"), ("Пс 23", "PSA.23"),
        ("Псалми 23:1", "PSA.23.1"), ("Буття 1:1", "GEN.1.1"), ("Об'явлення 1:1", "REV.1.1"), ("Об’явлення 1:1", "REV.1.1"),
        ("Євангелія від Івана 3:16", "JHN.3.16"), ("1 Послання до Коринтян 13", "1CO.13"), ("PSA.23.1", "PSA.23.1"),
        ("psa.23.1-3", "PSA.23.1-3"), ("ROM.8", "ROM.8"),
    ])
    func aBookIsMatchedByIDNameAbbreviationOrUniquePrefix(input: String, key: String) {
        #expect(Self.keys(input) == [key])
    }

    @Test(arguments: [("PSALMS 23", "PSA.23"), ("psalms 23", "PSA.23"), ("Génesis 1", "GEN.1"), ("ПСАЛМИ 23", "PSA.23"), ("Psa-lms 23", "PSA.23")])
    func caseDiacriticsAndPunctuationInABookNameAreIgnored(input: String, key: String) {
        #expect(Self.keys(input) == [key])
    }

    @Test(arguments: ["Jo 3", "J 3", "Ju 1"])
    func aPrefixThatSeveralBooksShareIsAnUnknownBook(input: String) {
        guard case .unknownBook = Self.failure(input) else {
            Issue.record("\(input) -> \(ReferenceParser.parse(input))")
            return
        }
    }

    @Test func aNameNoBookHasIsAnUnknownBookNamingWhatWasTyped() {
        #expect(Self.failure("Blurble 3:1") == .unknownBook("Blurble"))
    }

    @Test(arguments: [
        "  Ps   23  :  1 ", "\tPs 23:1\t", "Ps\u{00A0}23:1", "ps23:1", "Ps 23 : 1", "PS23:1",
    ])
    func spacesAroundTheBookChapterAndVerseAreIgnored(input: String) {
        #expect(Self.keys(input) == ["PSA.23.1"])
    }

    @Test(arguments: ["-", "–", "—", "‒", "―", "‐", "‑", "−", "﹣", "－", " - ", " – "])
    func aVerseSpanMayUseAnyDash(dash: String) {
        #expect(Self.keys("Ps 23:1\(dash)3") == ["PSA.23.1-3"])
    }

    @Test func fragmentsSplitOnSemicolonsCommasAndEveryKindOfLineBreak() {
        let input = "Ps 23; Rom 8:28-39\nJn 3:16\rMt 5:3\r\nGen 1:1, Exo 2\u{2028}Lk 2"
        #expect(Self.keys(input) == ["PSA.23", "ROM.8.28-39", "JHN.3.16", "MAT.5.3", "GEN.1.1", "EXO.2", "LUK.2"])
    }

    @Test func aBareNumberAfterACommaContinuesThePreviousBookAndChapter() {
        #expect(Self.keys("Rom 8:28, 31") == ["ROM.8.28", "ROM.8.31"])
        #expect(Self.keys("Ps 23:1,3; Jn 3:16, 17") == ["PSA.23.1", "PSA.23.3", "JHN.3.16", "JHN.3.17"])
    }

    @Test(arguments: ["Ps 151", "Ps 0", "Ps 23:7", "Ps 23:0", "Ps 23:0-3", "Obad 2", "PSA.999.1", "PSA.23.7", "PSA.151"])
    func aChapterOrVerseTheBookLacksIsOutOfRange(input: String) {
        #expect(Self.failure(input) == .outOfRange)
    }

    @Test func aSpanWhoseEndsAreEqualIsThatOneVerse() {
        #expect(Self.keys("Ps 23:2-2") == ["PSA.23.2"])
    }

    @Test func inputWithAReferenceOrAFailureIsNotEmpty() {
        #expect(!ReferenceParser.parse("Ps 23").isEmpty)
        #expect(!ReferenceParser.parse("Blurble 1").isEmpty)
    }

    @Test func aSpanRunningPastTheChapterEndIsClippedToIt() {
        #expect(Self.keys("Rom 8:28-99") == ["ROM.8.28-39"])
        #expect(Self.keys("Ps 23:6-99") == ["PSA.23.6"])
        #expect(Self.keys("PSA.23.5-9") == ["PSA.23.5-6"])
    }

    @Test(arguments: [
        "Ps 23:3-1", "Gen 1:1-2:3", "Gen 1-2", "Ps 23:1:2", "Ps 23:1-", "Ps 23:-3", "Ps 23:1a", "Ps 2 3",
        "Ps 23 1", "Gen 1.1", "Ps 99999999999999999999", "Ps 23:1-99999999999999999999", "Gen 1:+1", "Ps 23:١", "Ps 23:1--3",
        "PSA.23.1-", "GEN.1.-1", "GEN.+1.1", "Ps 23:",
    ])
    func aFragmentInNoAcceptedFormIsMalformed(input: String) {
        #expect(Self.failure(input) == .malformed)
    }

    @Test func everyRangeItReturnsIsInTheCanonAndReadsBackFromItsKey() {
        let books = ["Ps", "Gen", "Rom", "Obad", "Jude", "PSA.", "Пс"]
        let numbers = ["0", "1", "6", "7", "23", "150", "151", "0:0", "1:0", "23:0", "23:0-3", "23:1-0", "23:6", "23:7", "1:1-99", "23:+1", "23:1-", "23:-1"]
        var bad: [String] = []
        for book in books {
            for number in numbers {
                for range in ReferenceParser.parse(book + number).references.map(\.range) + ReferenceParser.parse("\(book) \(number)").references.map(\.range) {
                    let inCanon = BibleCanon.book(id: range.book) != nil && !VersePoolResolver.expand(range).isEmpty
                    if !inCanon || VerseRange(key: range.key) != range { bad.append(range.key) }
                }
            }
        }

        #expect(bad.isEmpty)
    }

    @Test func aParsedReferenceKeepsTheTrimmedFragmentItCameFrom() {
        let result = ReferenceParser.parse(" Ps 23 ;\n Rom 8 , 9 ")
        #expect(result.references.map(\.source) == ["Ps 23", "Rom 8", "9"])
    }

    @Test func referencesAndFailuresKeepInputOrder() {
        let result = ReferenceParser.parse("Blurble 1; Rom 8; Ps 999; Gen 1; Nope 2")
        #expect(result.references.map(\.range.key) == ["ROM.8", "GEN.1"])
        #expect(result.failures.map(\.source) == ["Blurble 1", "Ps 999", "Nope 2"])
    }

    @Test(arguments: ["", " ", ";;;", ",", " ;\n, \r\n\t"])
    func inputOfOnlySeparatorsAndWhitespaceIsEmpty(input: String) {
        #expect(ReferenceParser.parse(input).isEmpty)
    }

    @Test func parseOneGivesARangeOnlyWhenTheInputNamesExactlyOne() {
        #expect(ReferenceParser.parseOne("Jn 3:16") == VerseRange(book: "JHN", chapter: 3, verses: 16...16))
        #expect(ReferenceParser.parseOne("Jn 3:16; Jn 3:17") == nil)
        #expect(ReferenceParser.parseOne("Jn 3:16; Blurble 1") == nil)
        #expect(ReferenceParser.parseOne("Blurble 1") == nil)
        #expect(ReferenceParser.parseOne("") == nil)
    }

    @Test func completionsAreTheBooksANameStartsWithInCanonicalOrder() {
        #expect(ReferenceParser.completions(for: "Jo").map(\.bookID) == ["JOS", "JOB", "JOL", "JON", "JHN"])
        #expect(ReferenceParser.completions(for: "jo").map(\.bookID) == ["JOS", "JOB", "JOL", "JON", "JHN"])
        #expect(ReferenceParser.completions(for: "1", limit: 3).map(\.bookID) == ["1SA", "1KI", "1CH"])
        #expect(ReferenceParser.completions(for: "Пс").map(\.bookID) == ["PSA"])
        #expect(ReferenceParser.completions(for: "").isEmpty)
        #expect(ReferenceParser.completions(for: " .").isEmpty)
        #expect(ReferenceParser.completions(for: "Zzz").isEmpty)
    }

    @Test func aDisplayStringNamesTheBookInTheTranslationAndJoinsASpanWithAnEnDash() {
        #expect(ReferenceParser.displayString(for: VerseRange(book: "ROM"), translationID: "WEB") == "Romans")
        #expect(ReferenceParser.displayString(for: VerseRange(book: "ROM", chapter: 8), translationID: "WEB") == "Romans 8")
        #expect(ReferenceParser.displayString(for: VerseRange(book: "ROM", chapter: 8, verses: 28...28), translationID: "WEB") == "Romans 8:28")
        #expect(ReferenceParser.displayString(for: VerseRange(book: "ROM", chapter: 8, verses: 28...39), translationID: "WEB") == "Romans 8:28–39")
        #expect(ReferenceParser.displayString(for: VerseRange(book: "PSA", chapter: 23), translationID: "KULISH") == "Псалми 23")
        #expect(ReferenceParser.displayString(for: VerseRange(book: "PSA", chapter: 23), translationID: "NOPE") == "Psalms 23")
        #expect(ReferenceParser.displayString(for: VerseRange(book: "XYZ", chapter: 1), translationID: "WEB") == "XYZ 1")
    }
}
