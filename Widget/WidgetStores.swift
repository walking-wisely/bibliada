import Foundation

/// The widget extension's stores and its verse provider, one of each per process. The stores are
/// built on first use over stores resolved with `SharedDefaults.resolveDetached()`, so the
/// shared-defaults probe never runs on the main actor; calls made while that runs wait for it. They
/// are read through a `WidgetStoreReader`, which decides when they are re-read.
@MainActor
final class WidgetStores {
    /// The holder of this extension process.
    static let shared = WidgetStores()

    /// The verse provider, drawing from `activePool()` and writing the shared cache and bag.
    nonisolated static let verseProvider = VerseProvider(
        activePool: { await WidgetStores.shared.reader().activePool() },
        verseCache: VerseCache(),
        shuffleBag: ShuffleBagStore()
    )

    /// Builds the reader over both stores; nil until the first call to `reader()`, then kept for the process.
    private var building: Task<WidgetStoreReader, Never>?

    /// The reader over both stores, built once over defaults resolved off the main actor.
    func reader() async -> WidgetStoreReader {
        if let building { return await building.value }
        let task = Task { @MainActor in
            let settings = await SharedDefaults.settings.resolveDetached()
            let pools = await SharedDefaults.versePools.legacyResolveDetached()
            return WidgetStoreReader(
                settingsStore: await SettingsStore(store: settings.store, isShared: settings.isShared),
                poolStore: VersePoolStore(defaults: pools.defaults)
            )
        }
        building = task
        return await task.value
    }
}
