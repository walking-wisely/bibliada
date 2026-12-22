import SwiftUI
import AppKit

/// The menu-bar popover's content: a live verse preview, the overlay and lock
/// toggles, pool actions for the current verse, Settings and Quit.
struct MenuBarContentView: View {
    /// Source of the previewed verse and of manual refreshes.
    let appState: AppState
    /// Live settings the toggles read and write.
    let settingsStore: SettingsStore
    /// Pools offered by the add and exclude items.
    let poolStore: VersePoolStore
    /// Closes the popover and opens the Settings window.
    let openSettings: () -> Void

    /// Interface language from the current settings.
    private var language: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VerseCardView(verse: appState.verse, settings: settingsStore.settings)
                .frame(width: 260, height: 180)

            Button(language.t(.newVerseNow)) {
                appState.refreshNow()
            }
            .keyboardShortcut("n", modifiers: [.command])

            Toggle(language.t(.showVerseOnDesktop), isOn: overlayEnabledBinding)

            // The card's own menu is unreachable while locked, so unlocking lives here too.
            Toggle(language.t(.lockPosition), isOn: OverlayCardView.positionLockedBinding(settingsStore))
                .disabled(!settingsStore.settings.overlayEnabled)

            Divider()

            addToPoolMenu
            Button(language.t(PoolBrowserLoc.menuExcludeThisVerse)) {
                excludeCurrentVerse()
            }
            .disabled(excludeTargetPool == nil)

            Divider()

            Button(language.t(.settingsEllipsis)) {
                openSettings()
            }
            .keyboardShortcut(",", modifiers: [.command])

            Button(language.t(.quit)) {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(14)
        .frame(width: 288)
    }

    /// Binding that writes the overlay switch through to the settings store.
    private var overlayEnabledBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.overlayEnabled },
            set: {
                var updated = settingsStore.settings
                updated.overlayEnabled = $0
                settingsStore.settings = updated
            }
        )
    }

    /// Submenu with one item per user pool; the built-in pool is absent because it can't be appended to.
    @ViewBuilder
    private var addToPoolMenu: some View {
        let pools = ShownVerseRules.addTargets(in: poolStore)
        Menu(language.t(PoolBrowserLoc.menuAddCurrentVerseTo)) {
            if pools.isEmpty {
                Text(language.t(PoolBrowserLoc.menuNoPoolsYet))
            } else {
                ForEach(pools) { pool in
                    Button(PoolNaming.displayName(of: pool, in: language)) {
                        ShownVerseRules.add(appState.verse, toPoolWithID: pool.id, in: poolStore)
                    }
                }
            }
        }
    }

    /// The active pool if it is user-created, else nil so the exclude item disables.
    private var excludeTargetPool: VersePool? {
        ShownVerseRules.excludeTarget(in: poolStore, settings: settingsStore.settings)
    }

    /// Appends the current verse as an exclusion rule to the active user pool.
    private func excludeCurrentVerse() {
        ShownVerseRules.exclude(appState.verse, in: poolStore, settings: settingsStore.settings)
    }
}
