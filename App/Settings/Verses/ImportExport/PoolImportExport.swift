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
        interchange.importFiles(at: urls) { _, outcome in
            PoolIOPanels.present(outcome.alert, okTitle: interchange.language.t(PoolIOLoc.ok))
        }
    }
}
