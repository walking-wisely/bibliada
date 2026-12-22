import Foundation
import Testing

/// Pins the `.bibliadapool` codec: files written by released builds decode, a hand edit is tolerated, and every
/// refusal is a specific `PoolDocumentError`.
struct PoolDocumentTests {
    /// A document's rules as comparable pairs; `PoolRule.id` is fresh on every decode.
    static func shape(_ rules: [PoolRule]) -> [String] {
        rules.map { ($0.isExclusion ? "-" : "+") + $0.range.key }
    }

    /// Decodes JSON text.
    static func decode(_ json: String) throws -> PoolDocument {
        try PoolDocument.decode(from: Data(json.utf8))
    }

    /// `json` followed by spaces up to `count` bytes.
    static func padded(_ json: String, to count: Int) -> Data {
        var data = Data(json.utf8)
        data.append(Data(repeating: 0x20, count: count - data.count))
        return data
    }

    /// The error `decode` throws for `data`, or `nil` if it decodes.
    static func refusal(_ data: Data) -> PoolDocumentError? {
        do {
            _ = try PoolDocument.decode(from: data)
            return nil
        } catch let error as PoolDocumentError {
            return error
        } catch {
            return nil
        }
    }

    @Test func aFileExportedByTheFirstReleaseDecodes() throws {
        let document = try PoolDocument.decode(from: PoolSamples.data("exported-by-1.0"))
        #expect(document.name == "Morning readings")
        #expect(document.createdWith == "Bibliada 1.0")
        #expect(Self.shape(document.rules) == ["+PSA.23", "+ROM.8.28-39", "-PSA.137", "+JHN.3.16", "+GEN"])
    }

    @Test func aNonLatinPoolNameSurvivesDecoding() throws {
        let document = try PoolDocument.decode(from: PoolSamples.data("exported-ukrainian-name"))
        #expect(document.name == "Вірші на ранок")
        #expect(Self.shape(document.rules) == ["+PRO.3"])
    }

    @Test func aFileWrittenByHandFromTheDesignExampleDecodesWithExplicitExcludeFlags() throws {
        let document = try PoolDocument.decode(from: PoolSamples.data("written-by-hand-from-the-design-example"))
        #expect(document.name == "Morning readings")
        #expect(document.createdWith == "Bibliada 1.2")
        #expect(Self.shape(document.rules) == ["+PSA.23", "+ROM.8.28-39", "-PSA.137"])
    }

    @Test func aHandEditedFileWithoutCreatedWithAndWithAnUnknownKeyDecodes() throws {
        let document = try PoolDocument.decode(from: PoolSamples.data("hand-edited-without-createdwith"))
        #expect(document.name == "Hand-edited")
        #expect(document.createdWith == nil)
        #expect(Self.shape(document.rules) == ["+GEN.1.1"])
    }

    @Test func unknownKeysAreIgnoredAtTheTopAndInsideRules() throws {
        let document = try Self.decode(#"{"name":"X","future":{"a":1},"rules":[{"range":"GEN.1.1","note":"n","exclude":true,"weight":3}]}"#)
        #expect(Self.shape(document.rules) == ["-GEN.1.1"])
    }

    @Test func rulesKeepFileOrderAndDuplicates() throws {
        let document = try Self.decode(#"{"name":"X","rules":[{"range":"PSA.23"},{"range":"GEN.1"},{"range":"PSA.23"},{"range":"GEN.1","exclude":true}]}"#)
        #expect(Self.shape(document.rules) == ["+PSA.23", "+GEN.1", "+PSA.23", "-GEN.1"])
    }

    @Test func aFileWithoutAnOrAnEmptyNameIsRefusedAsMissingName() {
        #expect(Self.refusal(Data(#"{"rules":[{"range":"GEN.1.1"}]}"#.utf8)) == .missingName)
        #expect(Self.refusal(Data(#"{"name":"","rules":[{"range":"GEN.1.1"}]}"#.utf8)) == .missingName)
    }

    @Test func aNullNameIsRefusedAsMissingName() {
        #expect(Self.refusal(Data(#"{"name":null,"rules":[{"range":"GEN.1.1"}]}"#.utf8)) == .missingName)
    }

    @Test func aNameThatIsNotAStringIsRefusedAsAWrongTypeNamingTheField() {
        for name in ["42", "true", #"["X"]"#, #"{"text":"X"}"#] {
            let json = #"{"name":\#(name),"rules":[{"range":"GEN.1.1"}]}"#
            #expect(Self.refusal(Data(json.utf8)) == .wrongType(field: "name"), "name \(name)")
        }
    }

    @Test func aFileWithoutARulesListIsRefusedAsMissingRules() {
        #expect(Self.refusal(Data(#"{"name":"X"}"#.utf8)) == .missingRules)
    }

    @Test func aFileWithAnEmptyRulesListIsRefusedAsNoRules() {
        #expect(Self.refusal(Data(#"{"name":"X","rules":[]}"#.utf8)) == .noRules)
    }

    @Test func aMalformedRangeIsRefusedNamingTheOffendingKeyAndItsRuleNumber() {
        for key in ["PSA..1", "PSA.0", "PSA.23.0", "PSA.23.9-3", "PSA.x", "PSA.1.2.3", ".23", ""] {
            let json = #"{"name":"X","rules":[{"range":"GEN.1"},{"range":"\#(key)"}]}"#
            #expect(Self.refusal(Data(json.utf8)) == .invalidRange(key, rule: 2), "key \(key)")
        }
    }

    @Test func aTopLevelValueThatIsNotAnObjectIsRefusedAsNotAnObject() {
        for json in ["[1,2,3]", #""text""#, "42", "null", #"[{"name":"X","rules":[{"range":"GEN.1"}]}]"#] {
            #expect(Self.refusal(Data(json.utf8)) == .notAnObject, "json \(json)")
        }
    }

    @Test func anEmptyFileIsRefusedAsInvalidJSONOnItsFirstLine() {
        #expect(Self.refusal(Data()) == .invalidJSON(line: 1))
    }

    @Test func jsonThatDoesNotParseIsRefusedNamingTheLineWhereReadingStopped() {
        #expect(Self.refusal(Data("{\n\"name\": \"X\",\n\"rules\": [ , ]\n}".utf8)) == .invalidJSON(line: 3))
        #expect(Self.refusal(Data("{\r\n\"name\": \"X\",\r\n\"rules\": [ , ]\r\n}".utf8)) == .invalidJSON(line: 3))
        #expect(Self.refusal(Data("{\n\"name\": \"X\",\n\"rules\": [\n".utf8)) == .invalidJSON(line: 4))
    }

    @Test func aFileWithAUTF8ByteOrderMarkDecodesAsWithoutIt() throws {
        let document = try PoolDocument.decode(from: Data([0xEF, 0xBB, 0xBF]) + PoolSamples.data("exported-by-1.0"))
        #expect(document.name == "Morning readings")
        #expect(Self.shape(document.rules) == ["+PSA.23", "+ROM.8.28-39", "-PSA.137", "+JHN.3.16", "+GEN"])
    }

    @Test func bytesThatAreNotTextAreRefusedNamingTheLineOfTheFirstBadByte() {
        let bad = Data([0xC3, 0x28])
        #expect(Self.refusal(Data("{\n\"name\": \"X\",\n\"note\": \"".utf8) + bad + Data("\"\n}".utf8)) == .unreadableText(line: 3))
        #expect(Self.refusal(Data("{\r\n\r\n\"name\": \"".utf8) + bad + Data("\"}".utf8)) == .unreadableText(line: 3))
        #expect(Self.refusal(Data([0xFF, 0xFE]) + "{\n\n".data(using: .utf16LittleEndian)! + Data([0x00, 0xDC])) == .unreadableText(line: 3))
        #expect(Self.refusal(Data([0xFE, 0xFF]) + "{\n".data(using: .utf16BigEndian)! + Data([0xDC, 0x00])) == .unreadableText(line: 2))
    }

    @Test func bytesThatAreNotUTF8TextAreRefusedAsUnreadableTextWhereverTheySit() {
        #expect(Self.refusal(Data([0x80, 0x81, 0xFE, 0xFF, 0xC3, 0x28])) == .unreadableText(line: 1))
        let invalid = Data([0xC3, 0x28])
        let inTheName = Data(#"{"name":""#.utf8) + invalid + Data(#"","rules":[{"range":"GEN.1"}]}"#.utf8)
        let inARange = Data(#"{"name":"X","rules":[{"range":"GEN.1"#.utf8) + invalid + Data(#""}]}"#.utf8)
        let inAnUnknownKey = Data(#"{"name":"X","note":""#.utf8) + invalid + Data(#"","rules":[{"range":"GEN.1"}]}"#.utf8)
        #expect(Self.refusal(inTheName) == .unreadableText(line: 1))
        #expect(Self.refusal(inARange) == .unreadableText(line: 1))
        #expect(Self.refusal(inAnUnknownKey) == .unreadableText(line: 1))
    }

    @Test func aFileOfUTF16TextWithAByteOrderMarkDecodes() throws {
        let json = #"{"name":"Вірші","rules":[{"range":"GEN.1"}]}"#
        for (mark, encoding) in [([UInt8]([0xFF, 0xFE]), String.Encoding.utf16LittleEndian), ([0xFE, 0xFF], .utf16BigEndian)] {
            let data = Data(mark) + json.data(using: encoding)!
            let document = try PoolDocument.decode(from: data)
            #expect(document.name == "Вірші")
            #expect(Self.shape(document.rules) == ["+GEN.1"])
        }
    }

    @Test func aFileOneBytePastTheSizeLimitIsRefusedAsTooLargeBeforeParsing() {
        #expect(Self.refusal(Self.padded(#"{"name":"X","rules":[{"range":"GEN.1"}]}"#, to: PoolFileBytes.maxByteCount + 1)) == .tooLarge)
        #expect(Self.refusal(Data(repeating: 0xFF, count: PoolFileBytes.maxByteCount + 1)) == .tooLarge)
    }

    @Test func aFileOfExactlyTheSizeLimitIsParsed() throws {
        let document = try PoolDocument.decode(from: Self.padded(#"{"name":"X","rules":[{"range":"GEN.1"}]}"#, to: PoolFileBytes.maxByteCount))
        #expect(Self.shape(document.rules) == ["+GEN.1"])
    }

    @Test func aCreatedWithThatIsNotAStringIsRefusedInsteadOfDropped() {
        for value in ["5", "true", "{}", "[\"Bibliada 1.0\"]"] {
            let json = #"{"name":"X","createdWith":\#(value),"rules":[{"range":"GEN.1"}]}"#
            #expect(Self.refusal(Data(json.utf8)) == .invalidCreatedWith, "createdWith \(value)")
        }
    }

    @Test func aNullCreatedWithReadsAsMissing() throws {
        #expect(try Self.decode(#"{"name":"X","createdWith":null,"rules":[{"range":"GEN.1"}]}"#).createdWith == nil)
    }

    @Test func everyTruncationOfAValidFileIsRefusedAsInvalidJSONOnItsLastLine() throws {
        let whole = try PoolSamples.data("exported-by-1.0")
        for length in 0..<whole.count {
            let lines = whole.prefix(length).filter { $0 == 0x0A }.count + 1
            #expect(Self.refusal(whole.prefix(length)) == .invalidJSON(line: lines), "length \(length)")
        }
    }

    @Test func aRuleThatIsNotAWellFormedRuleIsRefusedNamingItsNumberAndField() {
        let malformedRules: [(String, PoolDocumentError)] = [
            (#"{"name":"X","rules":"PSA.23"}"#, .rulesNotAList),
            (#"{"name":"X","rules":{"range":"PSA.23"}}"#, .rulesNotAList),
            (#"{"name":"X","rules":null}"#, .rulesNotAList),
            (#"{"name":"X","rules":5}"#, .rulesNotAList),
            (#"{"name":"X","rules":true}"#, .rulesNotAList),
            (#"{"name":"X","rules":[1]}"#, .ruleNotAnObject(rule: 1)),
            (#"{"name":"X","rules":[{"range":"GEN.1"},null]}"#, .ruleNotAnObject(rule: 2)),
            (#"{"name":"X","rules":[{}]}"#, .ruleMissingField(rule: 1, field: "range")),
            (#"{"name":"X","rules":[{"range":"GEN.1"},{"exclude":true}]}"#, .ruleMissingField(rule: 2, field: "range")),
            (#"{"name":"X","rules":[{"range":null}]}"#, .ruleMissingField(rule: 1, field: "range")),
            (#"{"name":"X","rules":[{"range":7}]}"#, .ruleFieldOfWrongType(rule: 1, field: "range")),
            (#"{"name":"X","rules":[{"range":"GEN.1"},{"range":"GEN.2"},{"range":"GEN.1","exclude":"yes"}]}"#, .ruleFieldOfWrongType(rule: 3, field: "exclude")),
        ]
        for (json, expected) in malformedRules {
            #expect(Self.refusal(Data(json.utf8)) == expected, "json \(json)")
        }
    }

    @Test func aRangeNamingNothingInTheCanonStillDecodesSoValidationCanReportIt() throws {
        let document = try Self.decode(#"{"name":"X","rules":[{"range":"PSA.999.1"},{"range":"XYZ"}]}"#)
        #expect(Self.shape(document.rules) == ["+PSA.999.1", "+XYZ"])
    }

    @Test func aLongRulesListLosesNothingOnTheWayThroughTheCodec() throws {
        let rules = (0..<5000).map { PoolRule(range: VerseRange(key: "PSA.\($0 % 150 + 1).\($0 % 7 + 1)")!, isExclusion: $0 % 3 == 0) }
        let document = PoolDocument(name: "Big", rules: rules)
        let decoded = try PoolDocument.decode(from: document.encoded())
        #expect(Self.shape(decoded.rules) == Self.shape(rules))
    }

    @Test func exportingThenImportingKeepsNameCreatedWithAndEveryRuleInOrder() throws {
        let rules = ["GEN", "PSA.23", "ROM.8.28-39", "JHN.3.16", "PSA.137", "GEN", "ACT.8.37"].enumerated()
            .map { PoolRule(range: VerseRange(key: $1)!, isExclusion: $0 % 2 == 1) }
        for name in ["Morning readings", "Вірші на ранок", "Pool \"quoted\" with / slash and 🙏", " padded "] {
            let original = PoolDocument(name: name, rules: rules, createdWith: "Bibliada 1.0")
            let decoded = try PoolDocument.decode(from: original.encoded())
            #expect(decoded.name == name)
            #expect(decoded.createdWith == "Bibliada 1.0")
            #expect(Self.shape(decoded.rules) == Self.shape(rules))
        }
    }

    @Test func aDocumentWithoutCreatedWithExportsWithoutThatKeyAndImportsBack() throws {
        let original = PoolDocument(name: "X", rules: [PoolRule(range: VerseRange(key: "GEN.1")!)], createdWith: nil)
        let data = try original.encoded()
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["name", "rules"])
        #expect(try PoolDocument.decode(from: data).createdWith == nil)
    }

    @Test func theExportedFileIsTheDocumentedObjectOfNameCreatedWithAndRangeStrings() throws {
        let rules = [
            PoolRule(range: VerseRange(key: "PSA.23")!),
            PoolRule(range: VerseRange(key: "PSA.137")!, isExclusion: true),
        ]
        let data = try PoolDocument(name: "Morning readings", rules: rules, createdWith: "Bibliada 1.0").encoded()
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["name", "createdWith", "rules"])
        #expect(object["name"] as? String == "Morning readings")
        #expect(object["createdWith"] as? String == "Bibliada 1.0")
        let written = try #require(object["rules"] as? [[String: Any]])
        #expect(written.count == 2)
        #expect(Set(written[0].keys) == ["range"])
        #expect(written[0]["range"] as? String == "PSA.23")
        #expect(Set(written[1].keys) == ["range", "exclude"])
        #expect(written[1]["range"] as? String == "PSA.137")
        #expect(written[1]["exclude"] as? Bool == true)
    }

    @Test func theExportedFileIsSpreadOverSeveralLinesForHandEditing() throws {
        let data = try PoolDocument(name: "X", rules: [PoolRule(range: VerseRange(key: "GEN.1")!)]).encoded()
        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text.split(separator: "\n").count > 3)
    }

    @Test func aDocumentMadeFromAPoolCarriesItsNameAndRulesAndIsStampedWithTheApp() {
        let pool = VersePool(name: "Mine", rules: [PoolRule(range: VerseRange(key: "GEN.1")!), PoolRule(range: VerseRange(key: "GEN.1.2")!, isExclusion: true)])
        let document = PoolDocument(pool: pool)
        #expect(document.name == "Mine")
        #expect(Self.shape(document.rules) == ["+GEN.1", "-GEN.1.2"])
        #expect(document.createdWith?.hasPrefix("Bibliada ") == true)
    }

    @Test func eachImportedPoolGetsAFreshIdAndIsNeverBuiltIn() {
        let document = PoolDocument(name: "X", rules: [PoolRule(range: VerseRange(key: "GEN.1")!)])
        let first = document.makePool()
        let second = document.makePool()
        #expect(first.id != second.id)
        #expect(first.id != VersePool.curatedID)
        #expect(!first.isBuiltIn)
        #expect(first.name == "X")
        #expect(Self.shape(first.rules) == ["+GEN.1"])
    }

    @Test func aFileThatCarriesAnIdCannotOverwriteAnExistingPool() throws {
        let existing = VersePool(name: "Existing", rules: [PoolRule(range: VerseRange(key: "GEN.1")!)])
        let json = #"{"id":"\#(existing.id.uuidString)","isBuiltIn":true,"name":"X","rules":[{"range":"GEN.2"}]}"#
        let pool = try Self.decode(json).makePool()
        #expect(pool.id != existing.id)
        #expect(!pool.isBuiltIn)
    }
}
