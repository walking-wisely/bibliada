import SwiftUI

/// The menu-bar popover's content: a live verse preview, the overlay and lock toggles, pool
/// actions for the current verse, Settings and Quit. Draws what `actions` offers and hands every
/// control to it.
struct MenuBarContentView: View {
    /// What each control shows and does.
    let actions: PopoverActions

    var body: some View {
        let language = actions.language
        VStack(alignment: .leading, spacing: 12) {
            VerseCardView(verse: actions.verse, settings: actions.settingsStore.settings)
                .frame(width: 260, height: 180)

            Button(language.t(.newVerseNow)) {
                actions.refreshNow()
            }
            .keyboardShortcut("n", modifiers: [.command])

            Toggle(language.t(.showVerseOnDesktop), isOn: Binding(
                get: { actions.isOverlayEnabled },
                set: { actions.isOverlayEnabled = $0 }
            ))

            // The card's own menu is unreachable while locked, so unlocking lives here too.
            Toggle(language.t(.lockPosition), isOn: Binding(
                get: { actions.isPositionLocked },
                set: { actions.isPositionLocked = $0 }
            ))
            .disabled(!actions.canLockPosition)

            Divider()

            Menu(language.t(PoolBrowserLoc.menuAddCurrentVerseTo)) {
                if actions.poolsToAddTo.isEmpty {
                    Text(language.t(PoolBrowserLoc.menuNoPoolsYet))
                } else {
                    ForEach(actions.poolsToAddTo) { pool in
                        Button(PoolNaming.displayName(of: pool, in: language)) {
                            actions.addCurrentVerse(toPoolWithID: pool.id)
                        }
                    }
                }
            }
            .disabled(!actions.canAddCurrentVerse)
            Button(language.t(PoolBrowserLoc.menuExcludeThisVerse)) {
                actions.excludeCurrentVerse()
            }
            .disabled(!actions.canExcludeCurrentVerse)

            Divider()

            Button(language.t(.settingsEllipsis)) {
                actions.openSettings()
            }
            .keyboardShortcut(",", modifiers: [.command])

            Button(language.t(.quit)) {
                actions.quit()
            }
        }
        .padding(14)
        .frame(width: 288)
    }
}
