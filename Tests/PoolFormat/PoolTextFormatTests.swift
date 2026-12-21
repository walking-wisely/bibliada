import Foundation
import Testing

/// Pins `PoolTextFormat`: what reading tolerates, that every bad fragment is reported with its line, and that
/// whatever `write` produces `read` parses back.
struct PoolTextFormatTests {
    /// Range keys of a read, in order.
    static func keys(_ result: PoolTextFormat.ReadResult) -> [String] {
        result.ranges.map(\.key)
    }

    @Test func aFileExportedByTheFirstReleaseReadsBackWithoutFailures() throws {
        let result = PoolTextFormat.read(try PoolSamples.text("plain-text-exported-by-1.0", "txt"))
        #expect(Self.keys(result) == ["PSA.23", "ROM.8.28-39", "JHN.3.16", "1CO.13"])
        #expect(result.failures.isEmpty)
    }

    @Test func aWindowsStyleListWithBulletsAndBlankLinesKeepsItsReferencesAndReportsTheBadOne() throws {
        let result = PoolTextFormat.read(try PoolSamples.text("plain-text-by-hand-crlf", "txt"))
        #expect(Self.keys(result) == ["PSA.23", "ROM.8.28-39", "JHN.3.16", "1CO.13"])
        #expect(result.failures.map(\.text) == ["Blurble 3:1"])
    }

    @Test func aBadFragmentIsReportedOnItsOwnOneBasedLine() {
        for separator in ["\n", "\r"] {
            let text = ["Ps 23", "", "Blurble 3:1", "Jn 3:16", "Rom 99:1"].joined(separator: separator)
            let result = PoolTextFormat.read(text)
            #expect(result.failures.map(\.line) == [3, 5], "separator \(separator.debugDescription)")
            #expect(result.failures.map(\.text) == ["Blurble 3:1", "Rom 99:1"])
        }
    }

    @Test func aBadFragmentKeepsItsOneBasedLineWhenTheTextUsesWindowsLineEndings() throws {
        let text = ["Ps 23", "", "Blurble 3:1", "Jn 3:16", "Rom 99:1"].joined(separator: "\r\n")
        #expect(PoolTextFormat.read(text).failures.map(\.line) == [3, 5])
        let sample = PoolTextFormat.read(try PoolSamples.text("plain-text-by-hand-crlf", "txt"))
        #expect(sample.failures.map(\.line) == [4])
    }

    @Test func eachFailureCarriesTheReasonTheParserGaveForThatFragment() {
        let result = PoolTextFormat.read("Blurble 3:1\nRom 99:1")
        #expect(result.failures.map(\.reason) == [
            ReferenceParser.parse("Blurble 3:1").failures[0].reason,
            ReferenceParser.parse("Rom 99:1").failures[0].reason,
        ])
    }

    @Test func blankLinesBulletsAndStrayWhitespaceAreTolerated() {
        let result = PoolTextFormat.read("\n  - Ps 23  \n\t* Rom 8:28-39\n\u{2022} Jn 3:16\n\n-\n*\n   \n")
        #expect(Self.keys(result) == ["PSA.23", "ROM.8.28-39", "JHN.3.16"])
        #expect(result.failures.isEmpty)
    }

    @Test func aLineMayHoldSeveralReferencesAndTheyKeepInputOrderAndDuplicates() {
        let result = PoolTextFormat.read("Jn 3:16; Ps 23\nPs 23\nGen 1; Exo 2")
        #expect(Self.keys(result) == ["JHN.3.16", "PSA.23", "PSA.23", "GEN.1", "EXO.2"])
    }

    @Test func aBadFragmentDoesNotCostTheGoodFragmentsAroundIt() {
        let result = PoolTextFormat.read("Ps 23; Blurble 3:1; Jn 3:16")
        #expect(Self.keys(result) == ["PSA.23", "JHN.3.16"])
        #expect(result.failures.map(\.text) == ["Blurble 3:1"])
        #expect(result.failures.map(\.line) == [1])
    }

    @Test func textWithNeitherReferencesNorFailuresIsEmpty() {
        #expect(PoolTextFormat.read("").isEmpty)
        #expect(PoolTextFormat.read("\n \n\t\n- \n").isEmpty)
        #expect(!PoolTextFormat.read("Ps 23").isEmpty)
        #expect(!PoolTextFormat.read("Blurble").isEmpty)
    }

    @Test func writingNoRangesGivesNoText() {
        #expect(PoolTextFormat.write([], translationID: "WEB").isEmpty)
    }

    @Test func writingGivesOneNonEmptyLinePerRangeInOrder() {
        let ranges = ["JHN.3.16", "PSA", "ROM.8.28-39", "PSA.23"].map { VerseRange(key: $0)! }
        for translation in BundledTranslations.all {
            let lines = PoolTextFormat.write(ranges, translationID: translation.id).split(separator: "\n", omittingEmptySubsequences: false)
            #expect(lines.count == ranges.count, "translation \(translation.id)")
            #expect(lines.allSatisfy { !$0.isEmpty })
        }
    }

    @Test func everyRangeShapeOfEveryBookReadsBackFromWhatWriteProducesInEveryTranslation() {
        for translation in BundledTranslations.all {
            var ranges: [VerseRange] = []
            for book in BibleCanon.books {
                let lastChapter = book.chapterCount
                let lastVerse = book.verseCount(chapter: lastChapter)
                ranges += [
                    VerseRange(book: book.bookID),
                    VerseRange(book: book.bookID, chapter: 1),
                    VerseRange(book: book.bookID, chapter: 1, verses: 1...1),
                    VerseRange(book: book.bookID, chapter: lastChapter, verses: 1...lastVerse),
                ]
            }
            let text = PoolTextFormat.write(ranges, translationID: translation.id)
            let result = PoolTextFormat.read(text)
            #expect(result.failures.isEmpty, "translation \(translation.id): \(result.failures.prefix(3))")
            #expect(result.ranges.count == ranges.count, "translation \(translation.id)")
            for (written, read) in zip(ranges, result.ranges) where written != read {
                Issue.record("translation \(translation.id): \(written.key) came back as \(read.key)")
            }
        }
    }

    @Test func fileBytesThatAreNotUTF8AreRefusedNamingTheLineOfTheFirstBadByteInsteadOfReadingAsEmpty() {
        let bytes = Data("Ps 23\nJn 3:16\n".utf8) + Data([0xC3, 0x28]) + Data("\nGen 1".utf8)
        #expect(throws: PoolDocumentError.unreadableText(line: 3)) { try PoolTextFormat.read(bytes) }
        #expect(throws: PoolDocumentError.unreadableText(line: 1)) { try PoolTextFormat.read(Data([0xFF, 0xFF, 0x00, 0x80])) }
    }

    @Test func fileBytesWithAUTF8ByteOrderMarkReadAsWithoutIt() throws {
        let bytes = Data([0xEF, 0xBB, 0xBF]) + Data("Ps 23\nJn 3:16".utf8)
        let result = try PoolTextFormat.read(bytes)
        #expect(Self.keys(result) == ["PSA.23", "JHN.3.16"])
        #expect(result.failures.isEmpty)
    }

    @Test func fileBytesOfUTF8OrOfUTF16WithAByteOrderMarkReadAsText() throws {
        let text = "Ps 23\nJn 3:16"
        #expect(Self.keys(try PoolTextFormat.read(Data(text.utf8))) == ["PSA.23", "JHN.3.16"])
        let utf16 = Data([0xFF, 0xFE]) + text.data(using: .utf16LittleEndian)!
        #expect(Self.keys(try PoolTextFormat.read(utf16)) == ["PSA.23", "JHN.3.16"])
    }

    @Test func fileBytesOneBytePastTheSizeLimitAreRefusedAsTooLarge() {
        var bytes = Data("Ps 23".utf8)
        bytes.append(Data(repeating: 0x20, count: PoolFileBytes.maxByteCount + 1 - bytes.count))
        #expect(throws: PoolDocumentError.tooLarge) { try PoolTextFormat.read(bytes) }
    }

    @Test func pastedTextOneBytePastTheSizeLimitIsRefusedAsTooLarge() {
        let text = "Ps 23" + String(repeating: " ", count: PoolFileBytes.maxByteCount + 1 - 5)
        #expect(throws: PoolDocumentError.tooLarge) { try PoolFileBytes.text(pasted: text) }
    }

    @Test func pastedTextIsMeasuredInUTF8Bytes() {
        let text = String(repeating: "є", count: PoolFileBytes.maxByteCount / 2 + 1)
        #expect(throws: PoolDocumentError.tooLarge) { try PoolFileBytes.text(pasted: text) }
    }

    @Test func pastedTextOfExactlyTheSizeLimitIsReadUnchanged() throws {
        let text = "Ps 23" + String(repeating: " ", count: PoolFileBytes.maxByteCount - 5)
        #expect(try PoolFileBytes.text(pasted: text) == text)
    }

    @Test func fileBytesOfExactlyTheSizeLimitAreRead() throws {
        var bytes = Data("Ps 23".utf8)
        bytes.append(Data(repeating: 0x20, count: PoolFileBytes.maxByteCount - bytes.count))
        #expect(Self.keys(try PoolTextFormat.read(bytes)) == ["PSA.23"])
    }

    @Test func exportWritesWholeBooksWholeChaptersAndVerseSpansInCanonicalOrder() {
        let rules = ["ROM.8.28-39", "PSA.23", "GEN", "ROM.8.30", "PSA.24.1-2", "PSA.24.3"].map { PoolRule(range: VerseRange(key: $0)!) }
        let export = PoolTextFormat.export(rules: rules, translationID: "WEB")
        #expect(Self.keys(PoolTextFormat.read(export.text)) == ["GEN", "PSA.23", "PSA.24.1-3", "ROM.8.28-39"])
        #expect(!export.appliedExclusions)
    }

    @Test func exportOfAPoolWithExclusionsSaysSoAndReadsBackToExactlyTheVersesItSelects() {
        let keys: [(String, Bool)] = [("PSA", false), ("PSA.137", true), ("PSA.137.1", false), ("ROM.8.28-39", false), ("ROM.8.30", true)]
        let rules = keys.map { PoolRule(range: VerseRange(key: $0.0)!, isExclusion: $0.1) }
        let expected = VersePoolResolver.resolve(rules: rules)
        for translation in BundledTranslations.all {
            let export = PoolTextFormat.export(rules: rules, translationID: translation.id)
            #expect(export.appliedExclusions, "translation \(translation.id)")
            let result = PoolTextFormat.read(export.text)
            #expect(result.failures.isEmpty, "translation \(translation.id)")
            #expect(VersePoolResolver.resolve(rules: result.ranges.map { PoolRule(range: $0) }) == expected, "translation \(translation.id)")
            #expect(Self.keys(result).contains("PSA.136"))
            #expect(Self.keys(result).contains("PSA.137.1"))
            #expect(Self.keys(result).contains("ROM.8.31-39"))
        }
    }
}
