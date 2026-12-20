import SwiftUI
import AppKit

/// The content of the menu-bar popover: a small live verse preview plus the
/// handful of actions/toggles the SPEC calls for.
struct MenuBarContentView: View {
    let openSettings: () -> Void

    private var appState = AppState.shared
    private var settingsStore = SettingsStore.shared
    private var poolStore = VersePoolStore.shared

    // The synthesized memberwise init would be `private` here (it touches the
    // `private` `appState`/`settingsStore` properties), which even within
    // this file is scoped to this struct's own declaration — not visible from
    // `MenuBarController`, which constructs this view. Spelling it out avoids
    // that.
    init(openSettings: @escaping () -> Void) {
        self.openSettings = openSettings
    }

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

            // Also on the card's own right-click menu, but that one goes away
            // while the card is locked — this is the way back.
            Toggle(language.t(.lockPosition), isOn: OverlayCardView.positionLockedBinding)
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

    /// "Add current verse to ▸ [pool]" — one item per user-created pool. The
    /// built-in curated pool never appears here: `VersePoolStore.append` is a
    /// no-op for it (see `VersePoolStore.update`), so offering it would
    /// silently do nothing.
    @ViewBuilder
    private var addToPoolMenu: some View {
        Menu(language.t(PoolBrowserLoc.menuAddCurrentVerseTo)) {
            if poolStore.pools.isEmpty {
                Text(language.t(PoolBrowserLoc.menuNoPoolsYet))
            } else {
                ForEach(poolStore.pools) { pool in
                    Button(pool.name) {
                        addCurrentVerse(toPoolWithID: pool.id)
                    }
                }
            }
        }
    }

    /// The pool "Exclude this verse" writes into: the active pool, but only
    /// when it's user-created — the curated one can be active with no pool
    /// selected yet, and it can't be mutated, so the item disables instead of
    /// silently doing nothing.
    private var excludeTargetPool: VersePool? {
        let pool = poolStore.activePool(settings: settingsStore.settings)
        return pool.isBuiltIn ? nil : pool
    }

    /// `appState.verse.reference` is a display string ("John 3:16"), not a
    /// canonical `VerseReference` — reparsing it through `ReferenceParser`
    /// reuses the one parser that already knows every bundled translation's
    /// book names, rather than teaching this view its own book-name lookup.
    private func currentRange() -> VerseRange? {
        ReferenceParser.parseOne(appState.verse.reference)
    }

    private func addCurrentVerse(toPoolWithID id: UUID) {
        guard let range = currentRange() else { return }
        poolStore.append(rule: PoolRule(range: range), toPoolWithID: id)
    }

    private func excludeCurrentVerse() {
        guard let pool = excludeTargetPool, let range = currentRange() else { return }
        poolStore.append(rule: PoolRule(range: range, isExclusion: true), toPoolWithID: pool.id)
    }
}
