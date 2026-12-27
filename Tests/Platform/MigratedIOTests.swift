import Foundation
import Testing

/// Pins each migrated file, panel, pasteboard and login item call through the recording fakes.
@MainActor
struct MigratedIOTests {
    /// An interchange over `store` whose file reads and writes go to `files`.
    static func interchange(store: VersePoolStore, files: RecordingFileAccess) -> PoolInterchange {
        PoolInterchange.live(store: store, settings: SettingsStore(defaults: DefaultsSuite().defaults, isShared: false), files: files)
    }

    @Test func anExportedPoolDocumentImportsAgainThroughTheFakeFiles() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let files = RecordingFileAccess()
        let store = VersePoolStore(defaults: suite.defaults)
        let interchange = Self.interchange(store: store, files: files)
        let url = URL(fileURLWithPath: "/export/Comfort.bibliadapool")
        let pool = PoolEditorFixtures.pool("Comfort", "PSA.23", "ROM.8.28-39")

        _ = interchange.export(pool, as: .bibliadaPoolDocument, to: url)
        var outcome: PoolImportOutcome?
        interchange.importFile(at: url) { outcome = $0 }

        #expect(files.calls.first == "write /export/Comfort.bibliadapool")
        #expect(files.calls.contains { $0.hasPrefix("read /export/Comfort.bibliadapool upTo ") })
        let id = try #require(outcome?.importedPoolID)
        let imported = try #require(store.pool(id: id))
        #expect(imported.name == "Comfort")
        #expect(PoolEditorFixtures.summary(imported.rules) == ["+PSA.23", "+ROM.8.28-39"])
    }

    @Test func aMissingFileIsUnreadableThroughTheFakeFiles() {
        let files = RecordingFileAccess()
        #expect(PoolFileAccess(files: files).read(URL(fileURLWithPath: "/none")) == nil)
        #expect(files.calls == ["read /none upTo \(PoolFileBytes.maxByteCount + 1)"])
    }

    @Test func readingStopsOneBytePastTheLimitThroughTheFakeFiles() throws {
        let files = RecordingFileAccess(files: ["/big": Data(repeating: 0x41, count: 100)])
        #expect(try PoolFileBytes.read(contentsOf: URL(fileURLWithPath: "/big"), limit: 10, files: files).count == 11)
    }

    @Test func keptCopiesWriteAtomicallyThroughTheFakeFiles() throws {
        let files = RecordingFileAccess()
        try KeptCopyPanels.write(Data("x".utf8), to: URL(fileURLWithPath: "/kept"), files: files)
        #expect(files.calls == ["write /kept"])
        #expect(try files.read(URL(fileURLWithPath: "/kept")) == Data("x".utf8))
    }

    @Test func thePanelsAndPasteboardGoThroughSystemServices() {
        let services = RecordingSystemServices()
        services.openPanelResult = URL(fileURLWithPath: "/in.txt")
        services.savePanelResult = URL(fileURLWithPath: "/out")
        services.pasteboard = "John 3:16"

        #expect(PoolIOPanels.chooseImportFile(services: services) == URL(fileURLWithPath: "/in.txt"))
        #expect(PoolIOPanels.clipboardText(services: services) == "John 3:16")
        #expect(PoolIOPanels.chooseExportDestination(for: PoolEditorFixtures.pool("Hope", "JHN.3.16"), as: .plainText, language: .en, services: services)
            == URL(fileURLWithPath: "/out"))
        #expect(KeptCopyPanels.chooseDestination(suggestedName: "copy.json", services: services) == URL(fileURLWithPath: "/out"))
        #expect(services.calls.count == 4)
        #expect(services.calls[0] == "chooseFileToOpen")
        #expect(services.calls[1] == "pasteboardText")
        #expect(services.calls[3] == "chooseFileToSave copy.json")
    }

    @Test(arguments: [
        (LoginItemState.enabled, LoginItemStatus.enabled), (.requiresApproval, .requiresApproval),
        (.notRegistered, .notRegistered), (.notFound, .notFound),
    ])
    func theLoginItemMapsTheSystemState(state: LoginItemState, status: LoginItemStatus) {
        let services = RecordingSystemServices()
        services.loginState = state
        #expect(SystemLoginItem(services: services).status == status)
    }

    @Test func theLoginItemRegistersUnregistersAndOpensSettingsThroughSystemServices() throws {
        let services = RecordingSystemServices()
        let item = SystemLoginItem(services: services)
        try item.register()
        try item.unregister()
        item.openLoginItemsSettings()
        #expect(services.calls == ["registerLoginItem", "unregisterLoginItem", "openLoginItemsSettings"])
    }

    @Test func aBundledResourceReadsThroughFileAccess() {
        let files = RecordingFileAccess()
        let bundle = BundledResourceShapeTests.bundle
        let canon = JSONIngest.bundledResource(.canon, named: "canon", in: bundle, as: CanonDocument.self, files: files)
        #expect(canon == nil)
        #expect(files.calls.count == 1)
        #expect(files.calls[0].hasPrefix("read "))
    }
}
