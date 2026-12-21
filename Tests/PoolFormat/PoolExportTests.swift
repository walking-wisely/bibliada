import Foundation
import Testing

/// Pins `PoolExport`: the bytes reach the writer, a failed write is reported, and plain text says when it applied exclusions.
struct PoolExportTests {
    /// The writer's failure in the tests.
    struct DiskFull: Error, LocalizedError {
        /// The description the export passes on.
        var errorDescription: String? { "The disk is full." }
    }

    /// A pool with one exclusion.
    static let pool = VersePool(name: "Mine", rules: [
        PoolRule(range: VerseRange(key: "PSA.23")!),
        PoolRule(range: VerseRange(key: "PSA.23.4")!, isExclusion: true),
    ])

    @Test func aWriteThatFailsIsReportedWithTheSystemsReasonInsteadOfSwallowed() {
        for format in [PoolExportFormat.bibliadaPoolDocument, .plainText] {
            #expect(throws: PoolExportError.writeFailed(reason: "The disk is full."), "format \(format)") {
                try PoolExport.export(Self.pool, as: format, translationID: "WEB") { _ in throw DiskFull() }
            }
        }
    }

    @Test func aDocumentExportWritesTheDocumentAndKeepsTheRules() throws {
        var written: [Data] = []
        let result = try PoolExport.export(Self.pool, as: .bibliadaPoolDocument, translationID: "WEB") { written.append($0) }
        #expect(!result.appliedExclusions)
        #expect(written.count == 1)
        let document = try PoolDocument.decode(from: written[0])
        #expect(document.name == "Mine")
        #expect(PoolDocumentTests.shape(document.rules) == ["+PSA.23", "-PSA.23.4"])
    }

    @Test func aPlainTextExportWritesTheTextAndSaysItAppliedTheExclusions() throws {
        var written: [Data] = []
        let result = try PoolExport.export(Self.pool, as: .plainText, translationID: "WEB") { written.append($0) }
        #expect(result.appliedExclusions)
        #expect(written.count == 1)
        let read = try PoolTextFormat.read(written[0])
        #expect(VersePoolResolver.resolve(rules: read.ranges.map { PoolRule(range: $0) }) == VersePoolResolver.resolve(rules: Self.pool.rules))
    }
}
