import Foundation
import Testing

/// Pins that the words of every pool-file refusal, and of every plain-text line that does not read,
/// name where the problem is, in every interface language: the line, the field or the rule's number.
struct PoolImportRefusalMessageTests {
    /// Each refusal that has a place, with the words its message must hold in any language.
    static let placed: [(PoolDocumentError, [String])] = [
        (.unreadableText(line: 7), ["7"]),
        (.invalidJSON(line: 12), ["12"]),
        (.missingName, ["name"]),
        (.wrongType(field: "name"), ["name"]),
        (.invalidCreatedWith, ["createdWith"]),
        (.missingRules, ["rules"]),
        (.rulesNotAList, ["rules"]),
        (.noRules, ["rules"]),
        (.ruleNotAnObject(rule: 4), ["4", "rules"]),
        (.ruleMissingField(rule: 5, field: "range"), ["5", "rules", "range"]),
        (.ruleFieldOfWrongType(rule: 6, field: "exclude"), ["6", "rules", "exclude"]),
        (.invalidRange("PSA..1", rule: 9), ["9", "rules", "PSA..1"]),
    ]

    @Test(arguments: AppLanguage.allCases)
    func everyRefusalWithAPlaceNamesItsLineFieldOrRule(language: AppLanguage) {
        for (error, words) in Self.placed {
            let message = error.message(in: language)
            for word in words {
                #expect(message.contains(word), "\(error) in \(language): \(message)")
            }
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func aRefusalOfTheTopLevelOrTheSizeSaysWhatWasExpected(language: AppLanguage) {
        #expect(PoolDocumentError.notAnObject.message(in: language).contains("name"))
        #expect(PoolDocumentError.notAnObject.message(in: language).contains("rules"))
        #expect(PoolDocumentError.tooLarge.message(in: language).contains("\(PoolFileBytes.maxByteCount / (1024 * 1024))"))
    }

    @Test(arguments: AppLanguage.allCases)
    func everyRefusalHasItsOwnWords(language: AppLanguage) {
        let messages = Self.placed.map { $0.0.message(in: language) } + [PoolDocumentError.notAnObject, .tooLarge].map { $0.message(in: language) }
        #expect(Set(messages).count == messages.count)
    }

    @Test(arguments: AppLanguage.allCases)
    func aLineThatDoesNotReadIsNamedByItsNumberAndFragment(language: AppLanguage) throws {
        let result = PoolTextFormat.read("Ps 23\n\nXyz 3:1\nPs 999")
        #expect(result.failures.map(\.line) == [3, 4])
        for failure in result.failures {
            let message = failure.message(in: language)
            #expect(message.contains("\(failure.line)"), "\(message)")
            #expect(message.contains(failure.text), "\(message)")
        }
        let reasons = Set(result.failures.map { $0.message(in: language).replacingOccurrences(of: "\($0.line)", with: "").replacingOccurrences(of: $0.text, with: "") })
        #expect(reasons.count == result.failures.count)
    }
}
