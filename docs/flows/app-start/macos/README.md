# The app starts: macOS

The menu-bar app comes up on launch, by hand or at login: it opens its stores, draws a fresh
verse, shows the desktop card and the menu bar item, and on the very first launch opens Settings
on About. Traced from `dev` at `bb2fc1d` by reading code; nothing was built or run.

```
launchd → main.swift → willFinishLaunching: SettingsStore, main menu
        → didFinishLaunching: AppState (cache, wake) → start (refresh, timer, card, polling)
                            → MenuBarController (first-launch flag, status item, Settings window)
                            → Command-Q monitor
        → +0.3 s, first launch only: Settings on About, Dock icon while open
reopen → Settings (held until launch built it)   quit → card frame save written
```

## Steps

1. Boot: Process starts, Settings store opens, Main menu is built, Command-Q closes the front window.
2. Verse and card: First verse is loaded, Launch refresh replaces the verse, Refresh timer is armed, Desktop card appears, Settings polling starts.
3. Menu bar and first launch: First launch is detected, Menu bar item appears, Settings window is prepared, First launch is recorded, About opens on first launch.
4. Launch at login: Login item status is read, Login item is registered or removed, App starts at login.
5. Quit, reopen and window close: Quit chosen, App terminates, Reopen received, Settings opened on reopen, Window close asked, Window closes, last window decided, Dock icon removed. Its manual checks are listed there.

## Out of scope

- Opening a `.bibliadapool` file that launches the app (`application(_:open:)`): the pool import flow.
- The verse draw itself, the widget timeline, the card's drag and lock, and settings edits: their own flows.
- The release build and signing that decide whether the App Group is granted.

## Not read

- `Shared/ShuffleBag.swift`, `VersePoolResolver`, `TranslationCatalog` beyond their call sites.
- `OverlayWindowController` past init, show, hide and clamping; `OverlayCardView`.
- `SettingsView` apart from `SettingsTab`, the General and About tabs.
- `Widget/` beyond the kind string, which matches.
- `build.sh`, `scripts/`, the CI workflow.
- `README.md` and `SPEC.md` still describe a network fetch and `BibliadaApp.swift`; the code has neither.
