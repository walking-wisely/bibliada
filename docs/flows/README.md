# Runtime flows

One folder per product flow, with one subfolder per OS that realizes it: its steps, states, hops,
failure modes, threats, data handling and assumptions. Written and re-verified with the
`flow-docs` skill.

Nine flows are traced, with draft invariants. The failure modes of app-start and kept-copies are
recorded as rows in `graph-v2/`; none other has been analysed yet.

## The flows

Derived from the code on 2026-12-13 by reading it; nothing was built or run for this list. `built`
means a call chain exists in source, not that it was observed working. Only macOS is built (floor
15.0 in `project.yml`); the widget runs as a separate extension process. `wip` and `pools` in a cell mark work that joined
the `dev` branch after this list was first written.

| Flow                                          | macOS                                                                                          | Crosses                                                                                                                                                |
| --------------------------------------------- | ---------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| The verse changes                             | built: timer, catch-up on wake, "New verse now", translation switch. pools: drawn from the active pool through a shuffle bag | `App/AppState`, `Shared/VerseProvider`, `TranslationCatalog`, `VerseCache`, bundled `Resources/`, WidgetKit reload; pools adds `ShuffleBag`, `VersePoolStore`, `VersePoolResolver` |
| A widget shows and rotates verses             | built: 24-entry timeline, per-widget theme, frequency and reference. pools: pool-aware draw    | `Widget/`, `Shared/SettingsStore`, `VerseProvider`, `VerseCache`, `AppGroup`, WidgetKit                                                                |
| The desktop card is shown, moved and locked   | built                                                                                          | `App/OverlayWindowController`, `OverlayCardView`, `MenuBarController`, `AppState`, `Shared/SettingsStore`, `VerseCardView`                               |
| Settings are changed and reach app and widget | built: App Group defaults with a fallback to per-app defaults                                  | `App/SettingsView`, `SettingsWindowController`, `TranslationPickerView`, `AppState` (polls), `Shared/SettingsStore`, `AppSettings`, `AppGroup`, `Widget/` |
| The app starts, first and later launches      | built: About opens on first launch. wip: AppKit entry point, main menu, Cmd-Q ignored, launch at login | wip `App/main`, `AppDelegate`, `MainMenu`, `LaunchAtLogin` (`SMAppService`); `App/MenuBarController`, `SettingsWindowController`, `AppState`              |
| A verse pool is built and chosen              | pools: Verses tab, editor window, omnibar, browser, search, add or exclude from popover and card | pools `App/VersesSettingsTab`, `PoolEditor*`, `PoolBrowserView`, `PoolSearchView`, `ReferenceOmnibar`, `PoolRuleTable`, `Shared/VerseSearch`; `VersePool`, `VersePoolStore`, `ReferenceParser`, `BibleCanon` |
| A verse pool is imported or exported          | pools: open and save panels, clipboard, opening a `.bibliadapool` file                    | pools `App/PoolImportExport`, `AppDelegate` open hook, `Info.plist` document type; `Shared/PoolDocument`, `PoolTextFormat`, `VersePoolStore`             |
| A release is built and published              | built: CI on a `v*` tag (Developer ID, notarized) or by hand (App Store variant)              | `build.sh`, `scripts/release.sh`, `.github/workflows/release.yml`, `project.yml`, both entitlements files, `scripts/generate_*.py`                        |
| Unreadable stored data is kept, shown, saved or discarded ([kept-copies](kept-copies/README.md)) | built: launch alert for settings and pools, a Settings line for every kept copy, save panel, discard | `Shared/Platform/KeptCopy`, `JSONIngest`, `App/Shared/KeptCopies`, `AppDelegate`, `GeneralSettingsTab`, `VersesSettingsTab`, the four stores |

### For the owner before a flow is picked

- No script in the repo produces `Shared/Resources/Translations/*.json`, so where the bundled
  texts came from and under what terms is not recorded.
