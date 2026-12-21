import Foundation
import Testing

/// Pins `PoolDocumentError.message(in:pasted:)`: each refusal has its own words in each language, and
/// a wrong type names its field.
struct PoolDocumentErrorMessageTests {
    /// One value of every refusal.
    static let refusals: [PoolDocumentError] = [
        .tooLarge, .unreadableText(line: 1), .invalidJSON(line: 1), .notAnObject, .missingName,
        .wrongType(field: "name"), .invalidCreatedWith, .missingRules, .rulesNotAList, .noRules,
        .ruleNotAnObject(rule: 1), .ruleMissingField(rule: 1, field: "range"),
        .ruleFieldOfWrongType(rule: 1, field: "range"), .invalidRange("PSA.0", rule: 1),
    ]

    @Test(arguments: AppLanguage.allCases)
    func aWrongTypeIsWordedNamingItsField(language: AppLanguage) {
        #expect(PoolDocumentError.wrongType(field: "name").message(in: language).contains("name"))
        #expect(PoolDocumentError.wrongType(field: "rules").message(in: language).contains("rules"))
    }

    @Test(arguments: AppLanguage.allCases)
    func aWrongTypeIsNotWordedAsAMissingField(language: AppLanguage) {
        #expect(PoolDocumentError.wrongType(field: "name").message(in: language)
            != PoolDocumentError.missingName.message(in: language))
    }

    @Test(arguments: AppLanguage.allCases)
    func everyRefusalHasItsOwnWords(language: AppLanguage) {
        #expect(Set(Self.refusals.map { $0.message(in: language) }).count == Self.refusals.count)
    }

    @Test func everyRefusalIsWordedInUkrainianApartFromEnglish() {
        for refusal in Self.refusals {
            #expect(refusal.message(in: .uk) != refusal.message(in: .en), "\(refusal)")
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func pastedTextTooLargeIsWordedAsTextAndAFileAsAFile(language: AppLanguage) {
        #expect(PoolDocumentError.tooLarge.message(in: language, pasted: true)
            == language.t(PoolIOLoc.errorPastedTooLarge, 32))
        #expect(PoolDocumentError.tooLarge.message(in: language) == language.t(PoolIOLoc.errorTooLarge, 32))
    }

    @Test(arguments: AppLanguage.allCases)
    func tooLargeStatesTheLimitInMegabytes(language: AppLanguage) {
        for pasted in [false, true] {
            #expect(PoolDocumentError.tooLarge.message(in: language, pasted: pasted).contains("32"))
        }
    }
}
