import Foundation
import Testing

/// Pins that `ReferenceParser` reads Ukrainian book names and abbreviations wherever it reads
/// English, and the verse list that continues a book and chapter after a comma, in both languages.
struct ReferenceParserUkrainianTests {
    /// Every canon book with the Ukrainian abbreviation that must name it.
    static let abbreviations: [(String, String)] = [
        ("Бут", "GEN"),
        ("Вих", "EXO"),
        ("Лев", "LEV"),
        ("Чис", "NUM"),
        ("Повт", "DEU"),
        ("Нав", "JOS"),
        ("Суд", "JDG"),
        ("Рут", "RUT"),
        ("1Сам", "1SA"),
        ("2Сам", "2SA"),
        ("1Цар", "1KI"),
        ("2Цар", "2KI"),
        ("1Хр", "1CH"),
        ("2Хр", "2CH"),
        ("Ездр", "EZR"),
        ("Неем", "NEH"),
        ("Ест", "EST"),
        ("Йов", "JOB"),
        ("Пс", "PSA"),
        ("Прип", "PRO"),
        ("Екл", "ECC"),
        ("Пісн", "SNG"),
        ("Іс", "ISA"),
        ("Єр", "JER"),
        ("Плач", "LAM"),
        ("Єз", "EZK"),
        ("Дан", "DAN"),
        ("Ос", "HOS"),
        ("Йоіл", "JOL"),
        ("Ам", "AMO"),
        ("Авд", "OBA"),
        ("Йона", "JON"),
        ("Мих", "MIC"),
        ("Нах", "NAM"),
        ("Авак", "HAB"),
        ("Соф", "ZEP"),
        ("Агг", "HAG"),
        ("Зах", "ZEC"),
        ("Мал", "MAL"),
        ("Мт", "MAT"),
        ("Мр", "MRK"),
        ("Лк", "LUK"),
        ("Ів", "JHN"),
        ("Дії", "ACT"),
        ("Рим", "ROM"),
        ("1Кор", "1CO"),
        ("2Кор", "2CO"),
        ("Гал", "GAL"),
        ("Еф", "EPH"),
        ("Фил", "PHP"),
        ("Кол", "COL"),
        ("1Сол", "1TH"),
        ("2Сол", "2TH"),
        ("1Тим", "1TI"),
        ("2Тим", "2TI"),
        ("Тит", "TIT"),
        ("Флм", "PHM"),
        ("Євр", "HEB"),
        ("Як", "JAS"),
        ("1Пет", "1PE"),
        ("2Пет", "2PE"),
        ("1Ів", "1JN"),
        ("2Ів", "2JN"),
        ("3Ів", "3JN"),
        ("Юд", "JUD"),
        ("Об", "REV"),
    ]

    @Test func everyCanonBookHasAUkrainianAbbreviationHere() {
        #expect(Set(Self.abbreviations.map(\.1)) == Set(BibleCanon.books.map(\.bookID)))
    }

    @Test(arguments: abbreviations)
    func everyCanonBookParsesFromItsUkrainianAbbreviation(abbreviation: String, bookID: String) {
        #expect(ReferenceParserTests.keys("\(abbreviation) 1:1") == ["\(bookID).1.1"])
        #expect(ReferenceParserTests.keys(abbreviation) == [bookID])
    }

    @Test(arguments: [
        ("Рим 8:28", "ROM.8.28"), ("рим 8:28", "ROM.8.28"), ("РИМ 8:28", "ROM.8.28"), ("Рим. 8:28", "ROM.8.28"),
        ("рим.8:28", "ROM.8.28"), ("Мт. 5:3", "MAT.5.3"), ("Мт.5:3", "MAT.5.3"), ("Ів 3:16", "JHN.3.16"),
        ("1Кор 13:4-7", "1CO.13.4-7"), ("1 Кор. 13", "1CO.13"), ("1Ів 1:9", "1JN.1.9"), ("Буття 1:1", "GEN.1.1"),
        ("Повторення Закону 6:4", "DEU.6.4"), ("Ісуса Навина 1:9", "JOS.1.9"), ("Пісня Пісень 2", "SNG.2"),
        ("Приповісті 3", "PRO.3"), ("Римлян 8", "ROM.8"), ("Об'явлення 1:1", "REV.1.1"), ("Одкровення 1:1", "REV.1.1"),
        ("Дії 2:1", "ACT.2.1"), ("Євангелія від Матея 5:3", "MAT.5.3"), ("Пс 23", "PSA.23"),
    ])
    func aUkrainianNameIsReadIgnoringCaseAndATrailingDot(input: String, key: String) {
        #expect(ReferenceParserTests.keys(input) == [key])
    }

    @Test func theDashLineBreakAndVerseZeroRulesHoldForUkrainianNames() {
        #expect(ReferenceParserTests.keys("Рим 8:28–39") == ["ROM.8.28-39"])
        #expect(ReferenceParserTests.keys("Рим 8:28\r\nМт 5:3\rПс 23") == ["ROM.8.28", "MAT.5.3", "PSA.23"])
        #expect(ReferenceParserTests.failure("Рим 8:0") == .outOfRange)
        #expect(ReferenceParserTests.failure("Рим 8:39-28") == .malformed)
        #expect(ReferenceParserTests.failure("Блаблабла 1") == .unknownBook("Блаблабла"))
    }

    @Test func everyUkrainianAliasNamesTheBookItIsListedFor() {
        for (alias, bookID) in ReferenceParser.ukrainianAliases {
            #expect(ReferenceParser.bookID(matching: alias) == bookID, "\(alias)")
        }
    }

    @Test func englishNamesStillReadAlongsideUkrainianOnes() {
        #expect(ReferenceParserTests.keys("Rom 8:28; Рим 8:29; Jn 3:16; Ів 3:17") == ["ROM.8.28", "ROM.8.29", "JHN.3.16", "JHN.3.17"])
    }

    @Test func ukrainianCompletionsOfferTheBookTheNameStartsWith() {
        #expect(ReferenceParser.completions(for: "Рим").map(\.bookID) == ["ROM"])
    }

    @Test(arguments: [
        ("Rom 8:28, 31-39", ["ROM.8.28", "ROM.8.31-39"]),
        ("Рим 8:28, 31-39", ["ROM.8.28", "ROM.8.31-39"]),
        ("Rom 8:28, 31–39, 2", ["ROM.8.28", "ROM.8.31-39", "ROM.8.2"]),
        ("Рим 8:28-30, 35-39", ["ROM.8.28-30", "ROM.8.35-39"]),
        ("Ps 23:1, 5-9", ["PSA.23.1", "PSA.23.5-6"]),
        ("Ps 23, 4-5", ["PSA.23", "PSA.23.4-5"]),
    ])
    func aBareVerseSpanAfterACommaContinuesThePreviousBookAndChapter(input: String, keys: [String]) {
        #expect(ReferenceParserTests.keys(input) == keys)
    }

    @Test func aContinuedVerseSpanKeepsTheVerseRules() {
        #expect(ReferenceParser.parse("Rom 8:28, 0-3").failures.map(\.reason) == [.outOfRange])
        #expect(ReferenceParser.parse("Rom 8:28, 39-31").failures.map(\.reason) == [.malformed])
        #expect(ReferenceParser.parse("Rom 8:28, 31-").failures.map(\.reason) == [.malformed])
        #expect(ReferenceParser.parse("Rom 8:28, 90-95").failures.map(\.reason) == [.outOfRange])
    }

    @Test func aVerseSpanAfterACommaNeedsAChapterToContinue() {
        #expect(ReferenceParser.parse("Rom, 3-5").failures.map(\.reason) == [.malformed])
    }
}
