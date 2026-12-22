import Foundation
import Testing

/// Pins the editor's smaller parts: what the omnibar keeps after a commit, how browsed verses
/// merge into spans, the order checked search hits are added in, and what the preview may draw.
@MainActor
struct PoolEditorPartsTests {
    @Test func anAcceptedCommitLeavesOnlyTheFailedFragmentsInTheField() {
        let result = ReferenceParser.parse("Ps 23; Nowhere 4; John 3:16; Rom 99")

        let text = OmnibarText.text(afterCommitting: result, typed: "Ps 23; Nowhere 4; John 3:16; Rom 99", accepted: true)

        #expect(text == "Nowhere 4; Rom 99")
        #expect(OmnibarText.text(afterCommitting: ReferenceParser.parse("Ps 23"), typed: "Ps 23", accepted: true).isEmpty)
    }

    @Test func aRefusedCommitKeepsEverythingTyped() {
        let typed = " Ps 23; Nowhere 4 "

        #expect(OmnibarText.text(afterCommitting: ReferenceParser.parse(typed), typed: typed, accepted: false) == typed)
    }

    @Test func aPickedBookReplacesOnlyTheLastFragmentsNameAndKeepsItsNumbers() {
        #expect(OmnibarText.replacingLastBookName(in: "Ps 23; Ro 8:28", with: "Romans") == "Ps 23; Romans 8:28")
        #expect(OmnibarText.replacingLastBookName(in: "Jo", with: "John") == "John")
        #expect(OmnibarText.replacingLastBookName(in: "Jo3:16", with: "John") == "John 3:16")
    }

    @Test func completionsFollowTheLastFragmentsNameAndNoneForBlankOrNumbers() {
        #expect(OmnibarText.completions(for: "Ps 23; Roma").map(\.bookID) == ["ROM"])
        #expect(OmnibarText.completions(for: "").isEmpty)
        #expect(OmnibarText.completions(for: "Ps 23; ").isEmpty)
        #expect(OmnibarText.completions(for: "23").isEmpty)
    }

    @Test func selectedVersesMergeIntoContiguousSpansInVerseOrder() {
        let ranges = VerseSelection.mergedRanges(book: "PSA", chapter: 23, verses: [9, 4, 6, 5, 1, 11, 10])

        #expect(ranges.map(\.key) == ["PSA.23.1", "PSA.23.4-6", "PSA.23.9-11"])
        #expect(VerseSelection.mergedRanges(book: "PSA", chapter: 23, verses: []).isEmpty)
    }

    @Test func checkedSearchHitsAreAddedInHitOrder() async {
        let keys = ["PSA.23.1", "GEN.1.1", "ROM.8.28", "JHN.3.16", "PRO.3.5", "ISA.40.31"]
        let model = PoolSearchModel { _, _ in
            keys.map { VerseSearch.Hit(reference: VerseReference(key: $0)!, text: "") }
        }
        model.scheduleSearch("shepherd", translationID: "WEB")
        for _ in 0..<200 where model.isSearching {
            try? await Task.sleep(for: .milliseconds(20))
        }
        #expect(!model.isSearching)
        for key in keys.reversed() where key != "GEN.1.1" {
            model.setChecked(VerseReference(key: key)!, true)
        }
        model.setChecked(VerseReference(key: "JHN.3.16")!, false)
        model.setChecked(VerseReference(key: "JHN.3.16")!, true)

        #expect(model.checkedRanges.map(\.key) == ["PSA.23.1", "ROM.8.28", "JHN.3.16", "PRO.3.5", "ISA.40.31"])
        #expect(model.allHitRanges.map(\.key) == keys)
    }

    @Test func aNewModelIsNotSearchingAndAnUncheckedHitIsNotAdded() {
        let model = PoolSearchModel { _, _ in [] }
        let reference = VerseReference(key: "PSA.23.1")!

        #expect(!model.isSearching)
        model.setChecked(reference, true)
        model.setChecked(reference, false)
        #expect(!model.isChecked(reference))
    }

    @Test func theResultsOfAnEarlierQueryNeverLandAfterALaterOnes() async {
        let slow = VerseSearch.Hit(reference: VerseReference(key: "GEN.1.1")!, text: "")
        let fast = VerseSearch.Hit(reference: VerseReference(key: "PSA.23.1")!, text: "")
        let model = PoolSearchModel { query, _ in
            guard query == "slow" else { return [fast] }
            try? await Task.sleep(for: .milliseconds(600))
            return [slow]
        }

        model.scheduleSearch("slow", translationID: "WEB")
        model.scheduleSearch("fast", translationID: "WEB")
        for _ in 0..<60 {
            try? await Task.sleep(for: .milliseconds(25))
        }

        #expect(model.hits == [fast])
    }

    @Test func aNewQueryClearsTheChecksAndABlankOneClearsTheHits() async {
        let model = PoolSearchModel { _, _ in [VerseSearch.Hit(reference: VerseReference(key: "PSA.23.1")!, text: "")] }
        model.scheduleSearch("lord", translationID: "WEB")
        for _ in 0..<200 where model.isSearching {
            try? await Task.sleep(for: .milliseconds(20))
        }
        model.setChecked(VerseReference(key: "PSA.23.1")!, true)

        model.scheduleSearch("   ", translationID: "WEB")

        #expect(model.checkedRanges.isEmpty)
        #expect(model.hits.isEmpty)
        #expect(!model.isSearching)
    }

    @Test(arguments: 0..<20 as Range<UInt64>)
    func thePreviewDrawsOnlyAPoolVerseInTheEditorsTranslation(seed: UInt64) {
        let rules = [PoolEditorFixtures.rule("PSA.23"), PoolEditorFixtures.rule("PSA.23.4", excluded: true)]
        var generator = VerseProviderSeededGenerator(state: seed)

        let verse = PoolPreview.randomVerse(rules: rules, translationID: "KULISH", using: &generator)

        let allowed = Set((1...6).filter { $0 != 4 }.compactMap {
            TranslationCatalog.verse(reference: VerseReference(book: "PSA", chapter: 23, verse: $0), translationID: "KULISH")
        })
        #expect(verse.map(allowed.contains) == true)
    }

    @Test func thePreviewDrawsNothingFromAPoolWithNoVersesOrNoneInTheTranslation() {
        var generator = VerseProviderSeededGenerator(state: 1)
        let missing = VerseProviderFixtures.missingFromKulish.map { PoolEditorFixtures.rule($0) }

        #expect(PoolPreview.randomVerse(rules: [], translationID: "WEB", using: &generator) == nil)
        #expect(PoolPreview.randomVerse(rules: [PoolEditorFixtures.rule("ZZZ")], translationID: "WEB", using: &generator) == nil)
        #expect(PoolPreview.randomVerse(rules: missing, translationID: "KULISH", using: &generator) == nil)
    }
}
