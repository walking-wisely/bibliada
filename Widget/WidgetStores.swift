import Foundation

/// The widget extension's settings and pool stores and its verse provider, one of each per process.
/// The stores are built on first use over defaults resolved with `SharedDefaults.resolveDetached()`,
/// so the shared-defaults probe never runs on the main actor; calls made while that runs wait for it.
/// The pool store is read again before each draw, so the widget draws from the pools as the app
/// last saved them, the same as the settings it reloads for each timeline.
@MainActor
final class WidgetStores {
    /// The holder of this extension process.
    static let shared = WidgetStores()

    /// The verse provider, drawing from `activePool()` and writing the shared cache and bag.
    nonisolated static let verseProvider = VerseProvider(
        activePool: { await WidgetStores.shared.activePool() },
        verseCache: VerseCache(),
        shuffleBag: ShuffleBagStore()
    )

    /// Builds both stores; nil until the first call to `stores()`, then kept for the process.
    private var building: Task<(settings: SettingsStore, pools: VersePoolStore), Never>?

    /// The settings store.
    func settingsStore() async -> SettingsStore {
        await stores().settings
    }

    /// The pool named by the stored settings, or the curated one, from the pools as stored now.
    func activePool() async -> VersePool {
        let stores = await stores()
        stores.pools.reload()
        return stores.pools.activePool(settings: stores.settings.settings)
    }

    /// Both stores, built once over defaults resolved off the main actor.
    private func stores() async -> (settings: SettingsStore, pools: VersePoolStore) {
        if let building { return await building.value }
        let task = Task { @MainActor in
            let settings = await SharedDefaults.settings.resolveDetached()
            let pools = await SharedDefaults.versePools.resolveDetached()
            return (
                settings: SettingsStore(defaults: settings.defaults, isShared: settings.isShared),
                pools: VersePoolStore(defaults: pools.defaults)
            )
        }
        building = task
        return await task.value
    }
}
