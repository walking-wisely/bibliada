import SwiftUI

/// The desktop overlay's card: the shared `VerseCardView` plus a context menu to
/// lock its position, fetch a new verse and add or exclude the verse in a pool.
/// A locked card ignores the mouse, so unlocking must also be offered by the
/// menu-bar menu and Settings.
struct OverlayCardView: View {
    /// Verse shown on the card.
    let verse: Verse
    /// Settings snapshot the card is drawn and localized with.
    let settings: AppSettings
    /// Live store the lock toggle reads and writes.
    let settingsStore: SettingsStore
    /// Pools offered by the add and exclude items.
    let poolStore: VersePoolStore
    /// Fetches a new verse; run by the "New verse now" item.
    let refreshNow: () -> Void

    var body: some View {
        VerseCardView(verse: verse, settings: settings)
            .contextMenu {
                Toggle(settings.language.t(.lockPosition), isOn: Self.positionLockedBinding(settingsStore))
                Button(settings.language.t(.newVerseNow)) {
                    refreshNow()
                }

                Divider()

                addToPoolMenu
                Button(settings.language.t(PoolBrowserLoc.menuExcludeThisVerse)) {
                    excludeCurrentVerse()
                }
                .disabled(excludeTargetPool == nil)
            }
    }

    /// Submenu with one item per user pool; the built-in pool is absent because it can't be appended to.
    @ViewBuilder
    private var addToPoolMenu: some View {
        let pools = ShownVerseRules.addTargets(in: poolStore)
        Menu(settings.language.t(PoolBrowserLoc.menuAddCurrentVerseTo)) {
            if pools.isEmpty {
                Text(settings.language.t(PoolBrowserLoc.menuNoPoolsYet))
            } else {
                ForEach(pools) { pool in
                    Button(PoolNaming.displayName(of: pool, in: settings.language)) {
                        ShownVerseRules.add(verse, toPoolWithID: pool.id, in: poolStore)
                    }
                }
            }
        }
    }

    /// The active user pool from the live settings, or nil so the exclude item disables.
    private var excludeTargetPool: VersePool? {
        ShownVerseRules.excludeTarget(in: poolStore, settings: settingsStore.settings)
    }

    /// Appends the shown verse as an exclusion rule to the active user pool.
    private func excludeCurrentVerse() {
        ShownVerseRules.exclude(verse, in: poolStore, settings: settingsStore.settings)
    }

    /// Binding over the live store, since a captured binding would go stale when the hosting view rebuilds.
    static func positionLockedBinding(_ store: SettingsStore) -> Binding<Bool> {
        Binding(
            get: { store.settings.positionLocked },
            set: { newValue in
                var settings = store.settings
                settings.positionLocked = newValue
                store.settings = settings
            }
        )
    }
}
