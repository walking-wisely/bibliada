import Foundation
import SwiftUI

/// The app's entry points into pool interchange, and the production wiring
/// of `PoolInterchange`.
///
/// `interchangeControls` is the seam docs/verse-pool-contracts.md defines:
/// Track 1's `VersesSettingsTab` ships it as `EmptyView()` and, at merge,
/// calls straight through to `PoolImportExport.interchangeControls` in its
/// place.
@MainActor
enum PoolImportExport {
    @ViewBuilder
    static func interchangeControls(
        store: VersePoolStore, settingsStore: SettingsStore, selection: Binding<UUID?>
    ) -> some View {
        InterchangeControls(store: store, settingsStore: settingsStore, selection: selection)
    }

    // MARK: - Double-click / "Open With" entry point

    /// Called from `AppDelegate.application(_:openURLs:)` when the user
    /// double-clicks a `.bibliadapool` file or drops one on the app/Dock
    /// icon — the payoff of registering the document type in `Info.plist`.
    /// Runs the same import-and-validate path as the Verses tab's Import…
    /// button and presents the result as a standalone `NSAlert`, since at
    /// this point in the app's lifecycle there is no guarantee the Settings
    /// window (or any SwiftUI view) is even open to attach a report to.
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

enum PoolFileAccess {
    /// Panel and Finder URLs arrive already authorized for this access, but
    /// the start/stop pair is still required to actually use them inside the
    /// sandbox.
    static func withSecurityScope(_ url: URL, _ body: () -> Void) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        body()
    }

    static func read(_ url: URL) -> Data? {
        try? Data(contentsOf: url)
    }

    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }
}
