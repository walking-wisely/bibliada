import Foundation
import Testing

/// Pins export then import over the real codecs and real files: what a pool selects before export is what the
/// imported pool selects, for the document form and for the plain-text form in every bundled translation.
struct PoolFormatRoundTripTests {
    /// A pool exercising every rule shape, with exclusions and a verse added back.
    static func samplePool() -> VersePool {
        let keys: [(String, Bool)] = [
            ("PSA", false), ("PSA.137", true), ("PSA.137.1", false), ("ROM.8.28-39", false),
            ("ROM.8.30", true), ("JHN.3.16", false), ("ACT.8.37", false), ("PRO.3", false),
        ]
        return VersePool(name: "Round trip", rules: keys.map { PoolRule(range: VerseRange(key: $0.0)!, isExclusion: $0.1) })
    }

    /// A fresh directory for one test.
    static func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bibliada-poolformat-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func anExportedPoolFileImportsAsAPoolSelectingTheSameVersesUnderTheSameName() throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pool = Self.samplePool()
        let file = directory.appendingPathComponent("Round trip.bibliadapool")
        try PoolDocument(pool: pool).encoded().write(to: file)

        let imported = try PoolDocument.decode(from: Data(contentsOf: file)).makePool()
        #expect(imported.name == pool.name)
        #expect(imported.id != pool.id)
        #expect(VersePoolResolver.resolve(rules: imported.rules) == VersePoolResolver.resolve(rules: pool.rules))
    }

    @Test func importingAFileExportedByTheFirstReleaseSelectsWhatItsRulesSay() throws {
        let pool = try PoolDocument.decode(from: PoolSamples.data("exported-by-1.0")).makePool()
        let resolved = Set(VersePoolResolver.resolve(rules: pool.rules).map(\.key))
        #expect(resolved.contains("PSA.23.1"))
        #expect(resolved.contains("GEN.1.1"))
        #expect(resolved.contains("ROM.8.39"))
        #expect(!resolved.contains("PSA.137.1"))
        #expect(!PoolValidationReport.validate(rules: pool.rules, translationID: "WEB").resolvesToNothing)
    }

    @Test func aPoolExportedAsTextImportsBackToTheSameVersesInEveryTranslation() {
        let pool = Self.samplePool()
        let expected = VersePoolResolver.resolve(rules: pool.rules)
        let ranges = expected.map(VerseRange.init)
        for translation in BundledTranslations.all {
            let text = PoolTextFormat.write(ranges, translationID: translation.id)
            let result = PoolTextFormat.read(text)
            #expect(result.failures.isEmpty, "translation \(translation.id)")
            let back = VersePoolResolver.resolve(rules: result.ranges.map { PoolRule(range: $0) })
            #expect(back == expected, "translation \(translation.id)")
        }
    }

    @Test func aPoolFileThatSurvivesEveryTruncationNeverImportsAsAPartialPool() throws {
        let whole = try PoolDocument(pool: Self.samplePool()).encoded()
        for length in stride(from: 0, to: whole.count, by: 7) {
            #expect(throws: PoolDocumentError.self) { try PoolDocument.decode(from: whole.prefix(length)) }
        }
    }
}
