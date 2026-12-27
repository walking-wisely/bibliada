import Foundation
import Testing

/// Records what a `PoolInterchange` does at its seams: which files it opened access to, what it
/// read and whether each outcome was handled inside that access.
@MainActor
final class InterchangeRecorder {
    /// The URLs access was opened for, in order.
    var accessed: [URL] = []
    /// The URL whose access is open now; nil outside every access.
    var open: URL?
    /// The pools handed to the store, in order.
    var added: [VersePool] = []
}

/// Pins `PoolInterchange` through its seams and real temp files: the open-with path imports each
/// file inside its own access and never lets one file stop the next, the extension picks the
/// format, a refused import adds nothing, and an export imports back under the same name.
@MainActor
struct PoolInterchangeTests {
    typealias F = PoolEditorFixtures

    /// An interchange over `store` reading real files, recording into `recorder`.
    static func interchange(
        store: VersePoolStore, recorder: InterchangeRecorder, language: AppLanguage = .en,
        writeFile: @escaping (Data, URL) throws -> Void = { try $0.write(to: $1) }
    ) -> PoolInterchange {
        PoolInterchange(
            translationID: "WEB",
            language: language,
            accessFile: { url, body in
                recorder.accessed.append(url)
                recorder.open = url
                body()
                recorder.open = nil
            },
            readFile: { try? PoolFileBytes.read(contentsOf: $0) },
            writeFile: writeFile,
            addPool: { pool in
                recorder.added.append(pool)
                return store.add(pool)
            }
        )
    }

    /// A fresh directory for one test.
    static func directory() throws -> URL {
        try PoolFormatRoundTripTests.temporaryDirectory()
    }

    /// Writes `text` to `name` in `directory` and returns its URL.
    static func file(_ name: String, _ text: String, in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
    }

    /// A pool document named `name` with one rule per key.
    static func document(_ name: String, _ keys: [String]) -> String {
        let rules = keys.map { "{\"range\": \"\($0)\"}" }.joined(separator: ", ")
        return "{\"name\": \"\(name)\", \"rules\": [\(rules)]}"
    }

    @Test func severalOpenedFilesAreEachImportedAndReportedInsideTheirOwnAccessInOrder() async throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let recorder = InterchangeRecorder()
        let urls = [
            try Self.file("Comfort.bibliadapool", Self.document("Comfort", ["PSA.23"]), in: directory),
            directory.appendingPathComponent("Missing.bibliadapool"),
            try Self.file("Broken.bibliadapool", "{\"name\": ", in: directory),
            try Self.file("Nothing.txt", "Nowhere 1:1\n", in: directory),
            try Self.file("Hope.txt", "Romans 8:28\nJohn 3:16\n", in: directory),
        ]
        var handled: [(URL, PoolImportOutcome, URL?)] = []

        Self.interchange(store: store, recorder: recorder).importFiles(at: urls) { url, outcome in
            handled.append((url, outcome, recorder.open))
        }

        #expect(recorder.accessed == urls)
        #expect(handled.map(\.0) == urls)
        #expect(handled.allSatisfy { $0.0 == $0.2 })
        let imported = handled.map { $0.1.importedPoolID != nil }
        #expect(imported == [true, false, false, false, true])
        await VersePoolStore.flushAll()
        let stored = VersePoolStore(defaults: suite.defaults).pools
        #expect(stored.map(\.name) == ["Comfort", "Hope"])
        #expect(stored.map(\.id) == handled.compactMap(\.1.importedPoolID))
        #expect(F.summary(stored[1].rules) == ["+ROM.8.28", "+JHN.3.16"])
    }

    @Test(arguments: ["Comfort.bibliadapool", "Comfort.BIBLIADAPOOL", "Comfort.BibliadaPool"])
    func aFileWithThePoolExtensionInAnyCaseIsReadAsAPoolDocument(name: String) async throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let url = try Self.file(name, Self.document("Named inside", ["PSA.23", "ROM.8.28-39"]), in: directory)
        var outcome: PoolImportOutcome?

        Self.interchange(store: store, recorder: InterchangeRecorder()).importFile(at: url) { outcome = $0 }

        let id = try #require(outcome?.importedPoolID)
        await VersePoolStore.flushAll()
        let pool = try #require(VersePoolStore(defaults: suite.defaults).pool(id: id))
        #expect(pool.name == "Named inside")
        #expect(F.summary(pool.rules) == ["+PSA.23", "+ROM.8.28-39"])
    }

    @Test(arguments: [("Morning.txt", "Morning"), ("Notes.md", "Notes"), ("list", "list")])
    func anyOtherFileIsReadAsAPlainTextListNamedAfterTheFile(name: String, poolName: String) throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let url = try Self.file(name, "- Psalm 23\n* John 3:16\n", in: directory)
        var outcome: PoolImportOutcome?

        Self.interchange(store: store, recorder: InterchangeRecorder()).importFile(at: url) { outcome = $0 }

        let id = try #require(outcome?.importedPoolID)
        let pool = try #require(store.pool(id: id))
        #expect(pool.name == poolName)
        #expect(F.summary(pool.rules) == ["+PSA.23", "+JHN.3.16"])
    }

    @Test func aFileThatCannotBeReadOrIsRefusedAddsNothingAndIsReported() async throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let recorder = InterchangeRecorder()
        let urls = [
            directory.appendingPathComponent("Missing.txt"),
            try Self.file("NoRules.bibliadapool", "{\"name\": \"Empty\", \"rules\": []}", in: directory),
            try Self.file("Unknown.bibliadapool", Self.document("Unknown", ["ZZZ.1.1"]), in: directory),
        ]
        var outcomes: [PoolImportOutcome] = []

        Self.interchange(store: store, recorder: recorder).importFiles(at: urls) { outcomes.append($1) }

        #expect(outcomes.count == urls.count)
        #expect(outcomes.allSatisfy { $0.importedPoolID == nil && !$0.alert.title.isEmpty })
        #expect(outcomes[0].alert.title == AppLanguage.en.t(PoolIOLoc.importFailedTitle))
        #expect(recorder.added.isEmpty)
        await VersePoolStore.flushAll()
        #expect(suite.defaults.object(forKey: "versePools.v1") == nil)
    }

    @Test func anImportedPoolIsReportedUnderTheIDTheStoreGaveIt() throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let url = try Self.file("Twice.bibliadapool", Self.document("Twice", ["PSA.23"]), in: directory)
        let interchange = Self.interchange(store: store, recorder: InterchangeRecorder())
        var ids: [UUID?] = []

        interchange.importFiles(at: [url, url]) { ids.append($1.importedPoolID) }

        #expect(ids.count == 2)
        #expect(Set(ids.compactMap { $0 }).count == 2)
        #expect(store.pools.map(\.id) == ids.compactMap { $0 })
    }

    @Test func pastedTextPastTheSizeLimitIsRefusedAndAddsNothing() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let recorder = InterchangeRecorder()
        let text = String(repeating: "John 3:16\n", count: PoolFileBytes.maxByteCount / 10 + 1)

        let outcome = Self.interchange(store: store, recorder: recorder).importPlainText(text, defaultName: "Pasted")

        #expect(outcome.importedPoolID == nil)
        #expect(recorder.added.isEmpty)
    }

    @Test(arguments: [("Round trip", "Round trip"), ("", "Untitled Pool"), ("  ", "Untitled Pool")])
    func anExportedDocumentImportsBackUnderItsNameSelectingTheSameVerses(name: String, importedName: String) throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        var pool = PoolFormatRoundTripTests.samplePool()
        pool.name = name
        let interchange = Self.interchange(store: store, recorder: InterchangeRecorder())
        let url = directory.appendingPathComponent(PoolNaming.suggestedFileName(for: pool, as: .bibliadaPoolDocument, in: .en))

        #expect(interchange.export(pool, as: .bibliadaPoolDocument, to: url) == nil)
        var outcome: PoolImportOutcome?
        interchange.importFile(at: url) { outcome = $0 }

        let id = try #require(outcome?.importedPoolID)
        let imported = try #require(store.pool(id: id))
        #expect(imported.name == importedName)
        #expect(PoolNaming.displayName(of: imported, in: .en) == PoolNaming.displayName(of: pool, in: .en))
        #expect(VersePoolResolver.resolve(rules: imported.rules) == VersePoolResolver.resolve(rules: pool.rules))
        #expect(F.summary(imported.rules) == F.summary(pool.rules))
    }

    @Test func aPlainTextExportImportsBackToTheSameVersesAndSaysItAppliedTheExclusions() throws {
        let directory = try Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = PoolFormatRoundTripTests.samplePool()
        let interchange = Self.interchange(store: store, recorder: InterchangeRecorder())
        let url = directory.appendingPathComponent(PoolNaming.suggestedFileName(for: pool, as: .plainText, in: .en))

        let alert = interchange.export(pool, as: .plainText, to: url)
        #expect(alert?.title == AppLanguage.en.t(PoolIOLoc.exportSucceededTitle))
        var outcome: PoolImportOutcome?
        interchange.importFile(at: url) { outcome = $0 }

        let imported = try #require(store.pool(id: try #require(outcome?.importedPoolID)))
        #expect(imported.name == pool.name)
        #expect(VersePoolResolver.resolve(rules: imported.rules) == VersePoolResolver.resolve(rules: pool.rules))
    }

    @Test func aFailedWriteIsReportedAsAFailedExport() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let interchange = Self.interchange(store: store, recorder: InterchangeRecorder(), writeFile: { _, _ in
            throw CocoaError(.fileWriteNoPermission)
        })

        let alert = interchange.export(F.pool("Comfort", "PSA.23"), as: .bibliadaPoolDocument, to: URL(fileURLWithPath: "/nowhere"))

        #expect(alert?.title == AppLanguage.en.t(PoolIOLoc.exportFailedTitle))
        #expect(alert?.message?.isEmpty == false)
    }
}
