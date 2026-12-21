import Foundation
import SwiftUI

/// The app's entry points into pool import and export: the Verses tab's
/// Import and Export controls, and opening `.bibliadapool` files from Finder.
@MainActor
enum PoolImportExport {
    /// The Import and Export controls for the Verses tab.
    @ViewBuilder
    static func interchangeControls(
        store: VersePoolStore, settingsStore: SettingsStore, selection: Binding<UUID?>
    ) -> some View {
        InterchangeControls(store: store, settingsStore: settingsStore, selection: selection)
    }

    /// Imports files opened from Finder or the Dock, reporting each in an `NSAlert` since no view may be open.
    static func handleOpen(urls: [URL], store: VersePoolStore, settings: SettingsStore) {
        let interchange = PoolInterchange.live(store: store, settings: settings)
        for url in urls {
            interchange.importFile(at: url) { outcome in
                PoolIOPanels.present(outcome.alert, okTitle: interchange.language.t(PoolIOLoc.ok))
            }
        }
    }
}

extension PoolInterchange {
    /// An interchange wired to the real file system, pool store and current settings.
    static func live(store: VersePoolStore, settings: SettingsStore) -> PoolInterchange {
        PoolInterchange(
            translationID: settings.settings.translationID,
            language: settings.settings.language,
            accessFile: PoolFileAccess.withSecurityScope,
            readFile: PoolFileAccess.read,
            writeFile: PoolFileAccess.write,
            addPool: { store.add($0) }
        )
    }
}

/// File access for pool interchange from inside the sandbox.
enum PoolFileAccess {
    /// Runs `body` with security-scoped access to `url`, which panel and Finder URLs need in the sandbox.
    static func withSecurityScope(_ url: URL, _ body: () -> Void) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        body()
    }

    /// The contents of `url` up to one byte past the import limit, or nil if it cannot be read.
    static func read(_ url: URL) -> Data? {
        try? PoolFileBytes.read(contentsOf: url)
    }

    /// Writes `data` to `url` atomically.
    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }
}
