import Foundation
import Testing

/// Pins `VersePoolResolver` and `PoolValidationReport`: rules become canon verses in order, and the report
/// shows what the target translation lacks.
struct VersePoolResolverTests {
    /// A rule from a range key.
    static func rule(_ key: String, exclude: Bool = false) -> PoolRule {
        PoolRule(range: VerseRange(key: key)!, isExclusion: exclude)
    }

    /// Reference keys of a resolution, in order.
    static func keys(_ references: [VerseReference]) -> [String] {
        references.map(\.key)
    }

    /// Verses a canon chapter holds.
    static func count(_ book: String, _ chapter: Int) -> Int {
        BibleCanon.verseCount(book: book, chapter: chapter)
    }

    @Test func aWholeBookExpandsToEveryVerseOfEveryChapterOfTheCanon() throws {
        let psalms = try #require(BibleCanon.book(id: "PSA"))
        #expect(VersePoolResolver.expand(VerseRange(book: "PSA")).count == psalms.verseCounts.reduce(0, +))
        #expect(VersePoolResolver.expand(VerseRange(book: "PSA")).first?.key == "PSA.1.1")
    }

    @Test func aChapterExpandsToItsVersesAndASpanToThoseVerses() {
        #expect(VersePoolResolver.expand(VerseRange(book: "PSA", chapter: 23)).count == Self.count("PSA", 23))
        #expect(Self.keys(VersePoolResolver.expand(VerseRange(book: "ROM", chapter: 8, verses: 28...30)))
            == ["ROM.8.28", "ROM.8.29", "ROM.8.30"])
        #expect(Self.keys(VersePoolResolver.expand(VerseRange(VerseReference(book: "JHN", chapter: 3, verse: 16))))
            == ["JHN.3.16"])
    }

    @Test func aSpanPastTheChapterEndIsClippedToTheCanon() {
        let last = Self.count("PSA", 23)
        let references = VersePoolResolver.expand(VerseRange(book: "PSA", chapter: 23, verses: (last - 1)...(last + 50)))
        #expect(Self.keys(references) == ["PSA.23.\(last - 1)", "PSA.23.\(last)"])
    }

    @Test func aSpanStartingBelowVerseOneIsClippedToVerseOne() {
        #expect(Self.keys(VersePoolResolver.expand(VerseRange(book: "PSA", chapter: 23, verses: (-2)...2)))
            == ["PSA.23.1", "PSA.23.2"])
    }

    @Test func rangesNamingNothingInTheCanonExpandToNothing() {
        let chapters = BibleCanon.chapterCount(book: "PSA")
        let past = Self.count("PSA", 23) + 1
        let outside = [
            VerseRange(book: "XYZ"),
            VerseRange(book: "XYZ", chapter: 1),
            VerseRange(book: "PSA", chapter: chapters + 1),
            VerseRange(book: "PSA", chapter: 0),
            VerseRange(book: "PSA", chapter: 23, verses: past...(past + 5)),
        ]
        for range in outside {
            #expect(VersePoolResolver.expand(range).isEmpty, "range \(range.key)")
        }
    }

    @Test func laterRulesWinSoAnExcludedChapterCanHaveOneVerseAddedBack() {
        let rules = [Self.rule("PSA"), Self.rule("PSA.137", exclude: true), Self.rule("PSA.137.1")]
        let resolved = Set(Self.keys(VersePoolResolver.resolve(rules: rules)))
        #expect(resolved.contains("PSA.137.1"))
        #expect(!resolved.contains("PSA.137.2"))
        #expect(resolved.contains("PSA.136.1"))
        #expect(resolved.contains("PSA.138.1"))
        #expect(resolved.count == VersePoolResolver.expand(VerseRange(book: "PSA")).count - Self.count("PSA", 137) + 1)
    }

    @Test func theOrderOfRulesDecidesTheOutcome() {
        let addThenRemove = VersePoolResolver.resolve(rules: [Self.rule("PSA.23"), Self.rule("PSA.23", exclude: true)])
        let removeThenAdd = VersePoolResolver.resolve(rules: [Self.rule("PSA.23", exclude: true), Self.rule("PSA.23")])
        #expect(addThenRemove.isEmpty)
        #expect(removeThenAdd.count == Self.count("PSA", 23))
    }

    @Test func excludingWhatWasNeverIncludedChangesNothing() {
        let resolved = VersePoolResolver.resolve(rules: [Self.rule("PSA.23"), Self.rule("GEN", exclude: true), Self.rule("XYZ.4", exclude: true)])
        #expect(resolved.count == Self.count("PSA", 23))
    }

    @Test func resolvedVersesAreInCanonicalOrderWithoutDuplicatesWhateverTheRuleOrder() {
        let rules = [Self.rule("REV.22.20-21"), Self.rule("PSA.23.2"), Self.rule("GEN.1.1-2"), Self.rule("PSA.23.1-3"), Self.rule("REV.22.21"), Self.rule("MAT.1.1")]
        #expect(Self.keys(VersePoolResolver.resolve(rules: rules)) == [
            "GEN.1.1", "GEN.1.2", "PSA.23.1", "PSA.23.2", "PSA.23.3", "MAT.1.1", "REV.22.20", "REV.22.21",
        ])
    }

    @Test func theWholeCanonResolvesToEveryCanonVerseOnceInCanonicalOrder() {
        let rules = BibleCanon.books.reversed().map { PoolRule(range: VerseRange(book: $0.bookID)) }

        let resolved = VersePoolResolver.resolve(rules: rules)

        #expect(Self.keys(resolved) == Self.keys(BibleCanon.books.flatMap { VersePoolResolver.expand(VerseRange(book: $0.bookID)) }))
        #expect(resolved.count == BibleCanon.totalVerseCount)
    }

    @Test func aRuleTouchesOnlyTheVersesItNamesInTheBooksAroundIt() {
        let last = Self.count("GEN", 50)
        let rules = [Self.rule("GEN.50"), Self.rule("EXO.1.1-2"), Self.rule("GEN.50.\(last)", exclude: true), Self.rule("EXO.1.1", exclude: true)]

        let resolved = Self.keys(VersePoolResolver.resolve(rules: rules))

        #expect(resolved == (1..<last).map { "GEN.50.\($0)" } + ["EXO.1.2"])
    }

    @Test func noRulesAndRulesNamingNothingResolveToNothing() {
        #expect(VersePoolResolver.resolve(rules: []).isEmpty)
        #expect(VersePoolResolver.resolve(rules: [Self.rule("XYZ"), Self.rule("PSA.999")]).isEmpty)
    }

    @Test func countIsTheNumberOfResolvedVerses() {
        let rules = [Self.rule("PSA.23"), Self.rule("PSA.23.1", exclude: true), Self.rule("ROM.8.28-39")]
        #expect(VersePoolResolver.count(rules: rules) == Self.count("PSA", 23) - 1 + 12)
        #expect(VersePoolResolver.count(rules: []) == 0)
    }

    @Test func canonicalOrderIsBookThenChapterThenVerseWithUnknownBooksLast() {
        let shuffled = ["XYZ.1.1", "REV.1.1", "GEN.2.1", "GEN.1.10", "GEN.1.2", "MAT.1.1", "PSA.9.1"].map { VerseReference(key: $0)! }
        let sorted = shuffled.sorted(by: VersePoolResolver.canonicalOrder)
        #expect(Self.keys(sorted) == ["GEN.1.2", "GEN.1.10", "GEN.2.1", "PSA.9.1", "MAT.1.1", "REV.1.1", "XYZ.1.1"])
        let verse = VerseReference(key: "GEN.1.1")!
        #expect(!VersePoolResolver.canonicalOrder(verse, verse))
    }

    @Test func versesATranslationLacksAreReportedAndVersesItHasAreNot() {
        let gaps = ["LUK.17.36", "ACT.8.37", "ACT.15.34", "ACT.24.7"]
        let rules = [Self.rule("JHN.3.16")] + gaps.reversed().map { Self.rule($0) }
        let missing = VersePoolResolver.missingReferences(in: "WEB", rules: rules)
        #expect(Self.keys(missing) == gaps)
    }

    @Test func versesExcludedFromThePoolAreNotReportedMissing() {
        let rules = [Self.rule("ACT.8.37"), Self.rule("ACT.8.37", exclude: true)]
        #expect(VersePoolResolver.missingReferences(in: "WEB", rules: rules).isEmpty)
    }

    @Test func aReportCountsCanonVersesAndListsTheGapsOfTheTranslationInCanonicalOrder() {
        let rules = [Self.rule("ACT.24.7"), Self.rule("ACT.8.37"), Self.rule("JHN.3.16")]
        let report = PoolValidationReport.validate(rules: rules, translationID: "WEB")
        #expect(report.translationID == "WEB")
        #expect(report.verseCount == 3)
        #expect(Self.keys(report.missingInTranslation) == ["ACT.8.37", "ACT.24.7"])
        #expect(!report.resolvesToNothing)
    }

    @Test func aPoolWhoseEveryVerseIsAGapIsStillNotEmptyForTheCanon() {
        let report = PoolValidationReport.validate(rules: [Self.rule("ACT.8.37")], translationID: "WEB")
        #expect(report.verseCount == 1)
        #expect(report.missingInTranslation.count == 1)
        #expect(!report.resolvesToNothing)
    }

    @Test func aReportOfAPoolWithoutGapsListsNoMissingVerses() {
        let report = PoolValidationReport.validate(rules: [Self.rule("PSA.23")], translationID: "KJV")
        #expect(report.verseCount == Self.count("PSA", 23))
        #expect(report.missingInTranslation.isEmpty)
    }

    @Test func aPoolThatSelectsNothingResolvesToNothingWhateverTheReason() {
        let nothing: [[PoolRule]] = [
            [],
            [Self.rule("XYZ")],
            [Self.rule("PSA.999.1")],
            [Self.rule("PSA.137.1", exclude: true)],
            [Self.rule("PSA.23"), Self.rule("PSA", exclude: true)],
        ]
        for rules in nothing {
            let report = PoolValidationReport.validate(rules: rules, translationID: "WEB")
            #expect(report.resolvesToNothing)
            #expect(report.verseCount == 0)
            #expect(report.missingInTranslation.isEmpty)
        }
    }
}
