import Foundation
import Testing

/// Pins the rule findings of `PoolValidationReport`: which rules it lists, in rule order, without blocking anything.
struct PoolValidationReportTests {
    /// Rules from keys, a leading "-" marking an exclusion.
    static func rules(_ keys: String...) -> [PoolRule] {
        keys.map { key in
            key.hasPrefix("-")
                ? PoolRule(range: VerseRange(key: String(key.dropFirst()))!, isExclusion: true)
                : PoolRule(range: VerseRange(key: key)!)
        }
    }

    /// The report for `rules` against WEB.
    static func report(_ rules: [PoolRule]) -> PoolValidationReport {
        PoolValidationReport.validate(rules: rules, translationID: "WEB")
    }

    @Test func rulesNamingNothingInTheCanonAreListedEvenWhenOtherRulesSelectVerses() {
        let report = Self.report(Self.rules("PSA.23", "PSA.999", "XYZ", "PSA.23.99-120", "-XYZ.4", "GEN.1"))
        #expect(PoolDocumentTests.shape(report.rulesNamingNothing) == ["+PSA.999", "+XYZ", "+PSA.23.99-120", "-XYZ.4"])
        #expect(!report.resolvesToNothing)
    }

    @Test func aRuleRepeatingAnEarlierRuleOfTheSameKindIsListedAsADuplicate() {
        let report = Self.report(Self.rules("PSA.23", "GEN.1", "PSA.23", "-GEN.1", "-GEN.1", "-PSA.23", "PSA.23"))
        #expect(PoolDocumentTests.shape(report.duplicateRules) == ["+PSA.23", "-GEN.1", "+PSA.23"])
    }

    @Test func anInclusionAddingVersesAlreadySelectedAtItsPointIsListedAsOverlapping() {
        let report = Self.report(Self.rules("PSA.23", "PSA.23.5-6", "PSA.24", "PSA", "-ROM.8", "ROM.8.1"))
        #expect(PoolDocumentTests.shape(report.overlappingRules) == ["+PSA.23.5-6", "+PSA"])
    }

    @Test func aRepeatedInclusionIsListedAsADuplicateAndNotAlsoAsAnOverlap() {
        let report = Self.report(Self.rules("PSA.23", "PSA.23"))
        #expect(PoolDocumentTests.shape(report.duplicateRules) == ["+PSA.23"])
        #expect(report.overlappingRules.isEmpty)
    }

    @Test func addingBackAVerseAnExclusionRemovedIsNotAnOverlap() {
        let report = Self.report(Self.rules("PSA", "-PSA.137", "PSA.137.1"))
        #expect(report.overlappingRules.isEmpty)
    }

    @Test func aRuleStartingBeforeTheNearestEarlierRuleNamingVersesIsListedOutOfOrder() {
        let report = Self.report(Self.rules("PSA.23", "GEN.1", "-PSA.137", "EXO", "XYZ", "LEV", "LEV"))
        #expect(PoolDocumentTests.shape(report.rulesOutOfOrder) == ["+GEN.1", "+EXO"])
    }

    @Test func aPoolInCanonicalOrderWithoutRepeatsOrMistakesHasNoRuleFindings() {
        let report = Self.report(Self.rules("GEN", "PSA", "-PSA.137", "PSA.137.1", "ROM.8.28-39"))
        #expect(report.rulesNamingNothing.isEmpty)
        #expect(report.duplicateRules.isEmpty)
        #expect(report.overlappingRules.isEmpty)
        #expect(report.rulesOutOfOrder.isEmpty)
    }

    @Test func ruleFindingsLeaveTheCountAndTheGapsAsTheRulesSelect() {
        let rules = Self.rules("ACT.8.37", "XYZ", "ACT.8.37", "GEN.1.1", "ACT.8.36-37")
        let report = Self.report(rules)
        #expect(report.verseCount == VersePoolResolver.count(rules: rules))
        #expect(report.missingInTranslation.map(\.key) == ["ACT.8.37"])
    }
}
