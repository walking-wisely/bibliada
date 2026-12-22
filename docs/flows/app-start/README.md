# The app starts, first and later launches

Draft for the owner's approval. Not yet approved.

## Invariants

1. After any launch, by hand or at login, a verse in the person's chosen translation is in the menu bar popover and, when the card is on, on the desktop, with no network and no question asked.
2. Starting never changes what the person set: settings, pools and the card's place stay as they were left, and stored data the app cannot read is kept, not overwritten.
3. The first time the app ever runs, the person sees a window that says what Bibliada is. Later launches open no window of their own accord.
4. Bibliada starts at login only after the person has turned that on, from the first-launch window or from Settings, and the toggle shows what macOS will do at the next login.
5. While the app runs, the person can always find it in the menu bar and quit it from there. A Dock icon appears only while one of its own windows is open.
6. Starting sends nothing off the device.

## Attackers

- **Another process of the same user, not sandboxed:** can rewrite the app's and the App Group's preferences (settings, verse cache, shuffle bag, first-launch flag) between launches. In scope: what a tampered or corrupt blob does at start.
- **A stale or foreign state:** preferences left by an older or newer build, an unsigned build, or another Mac via migration. In scope. The upgrade promise is in [compatibility.md](../../compatibility.md).
- **A crafted `.bibliadapool` file that launches the app.** In scope: it must not stop or delay the start. What the file can do to pools belongs to the pool import flow.

Out of scope: an administrator or root user, a compromised macOS, physical access, a tampered app bundle (the release flow's signing and notarization). No network attacker: the app has no network entitlement and starts no request.

## Steps

| Step | macOS |
| ---- | ----- |
| Process starts | AppKit `main.swift`, `LSUIElement`, sandboxed |
| Settings are opened | App Group defaults, probed, app defaults as fallback |
| Menus and quit key | main menu in the launch-time language; Command-Q closes the key own window, never quits |
| First verse shown | cached verse, else random curated |
| Fresh verse drawn | every launch, from the active pool; widget reload requested |
| Refresh schedule starts | full interval from launch; wake catch-up |
| Desktop card shown | if enabled, at the stored frame clamped to a screen |
| Menu bar item shown | status item, popover on either click |
| First launch welcomed | Settings on About after 0.3 s, Dock icon while open; flag in app defaults |
| Launch at login | opt-in toggle, `SMAppService.mainApp` |

## Decided, not yet built

The steps and the `macos/` pages describe the code as it is; these change it.

- The first-launch window has an "Open Bibliada at login" button that turns it on directly. It is off until clicked, and the person is not prompted again.
- When macOS reports that the login item requires approval, the toggle shows off and an "Open Login Items…" button sits beside it (`SMAppService.openSystemSettingsLoginItems()`). Today the toggle shows on, which breaks invariant 4.
- A launch keeps the cached verse until its refresh interval has passed.
- Opening the app while it runs opens Settings. Built: `macos/05-quit-reopen-close.md`.
- Command-Q closes the front window and leaves the app running. Built for Settings and the pool editors; the desktop card is not closed by it.
- A launch by opening a pool file finishes starting before it imports.
- Stored data the app cannot read is left untouched in a backup, the app runs on defaults, and Settings says so.
- The main menu changes language at once.

## Accepted

- The first-launch flag is stored apart from settings, so a reset or reinstall can show About again or skip it.

## App Store rule

Review Guideline 2.4.5(iii), read on 2026-12-13: apps "may not auto-launch or have other code run automatically at startup or login without consent". A button the person clicks is consent.
