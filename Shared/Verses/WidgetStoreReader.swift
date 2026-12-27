import Foundation

/// What WidgetKit asks the widget for, which decides whether the stores are re-read first.
enum WidgetRequest: Sendable {
    /// A quick preview from what the widget already holds.
    case snapshot
    /// A new timeline, which may draw a new verse.
    case timeline

    /// Whether the stores are re-read before the request is answered; only a timeline re-reads them.
    var rereadsStores: Bool { self == .timeline }
}

/// The widget's settings and pool stores, one of each per process, read the way each request needs.
/// Before a timeline both are re-read, so its settings and the pool its new verse is drawn from are
/// what the app stored last, a pool edited, added or removed since the widget started included. A
/// snapshot reads them as they are. Re-reading writes nothing, as the stores promise. Main actor only.
@MainActor
final class WidgetStoreReader {
    /// The widget's settings store.
    let settingsStore: SettingsStore
    /// The widget's pool store.
    let poolStore: VersePoolStore

    /// Reads through the two stores given.
    init(settingsStore: SettingsStore, poolStore: VersePoolStore) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
    }

    /// The settings to answer `request` with, after re-reading the stores when it asks for that.
    func settings(for request: WidgetRequest) async -> AppSettings {
        if request.rereadsStores {
            await settingsStore.reload()
            await poolStore.reload()
        }
        return settingsStore.settings
    }

    /// The pool named by the settings as last read, or the curated one.
    func activePool() -> VersePool {
        poolStore.activePool(settings: settingsStore.settings)
    }
}
