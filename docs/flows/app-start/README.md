# The app starts, first and later launches

Draft for the owner's approval. Not yet approved.

## Invariants

1. After any launch, by hand or at login, a verse in the person's chosen translation is in the menu bar popover and, when the card is on, on the desktop, with no network and no question asked.
2. Starting never changes what the person set: settings, pools and the card's place stay as they were left.
3. The first time the app ever runs, the person sees a window that says what Bibliada is. Later launches open no window.
4. Bibliada starts at login only after the person has turned that on in Settings, and the toggle shows what macOS will do at the next login.
5. While the app runs, the person can always find it in the menu bar and quit it from there. A Dock icon appears only while one of its own windows is open.
6. Starting sends nothing off the device.

## Attackers

- **Another process of the same user, not sandboxed:** can rewrite the app's and the App Group's preferences (settings, verse cache, shuffle bag, first-launch flag) between launches. In scope: what a tampered or corrupt blob does at start.
- **A stale or foreign state:** preferences left by an older build, an unsigned build, or another Mac via migration. In scope.

Out of scope: an administrator or root user, a compromised macOS, physical access, a tampered app bundle (the release flow's signing and notarization), a crafted `.bibliadapool` file that launches the app (the pool import flow). No network attacker: the app has no network entitlement and starts no request.

## Steps

| Step | macOS |
| ---- | ----- |
| Process starts | AppKit `main.swift`, `LSUIElement`, sandboxed |
| Settings are opened | App Group defaults, probed, app defaults as fallback |
| Menus and quit key | main menu in the launch-time language; Command-Q dropped by a local monitor |
| First verse shown | cached verse, else random curated |
| Fresh verse drawn | every launch, from the active pool; widget reload requested |
| Refresh schedule starts | full interval from launch; wake catch-up |
| Desktop card shown | if enabled, at the stored frame clamped to a screen |
| Menu bar item shown | status item, popover on either click |
| First launch welcomed | Settings on About after 0.3 s, Dock icon while open; flag in app defaults |
| Launch at login | opt-in toggle, `SMAppService.mainApp` |

## Open questions

- Every launch, login included, replaces the verse even if the cached one is minutes old. Intended?
- Opening the app again while it runs (Finder, Spotlight) shows nothing: there is no reopen handler. Intended, or should it open the popover or Settings?
- Command-Q is ignored everywhere, including with Settings frontmost, and the Quit menu item has no shortcut. Intended?
- The first-launch flag is written before About appears, and lives in the app's own defaults while settings live in the App Group, so the two can disagree after a reset or reinstall. Acceptable?
- The main menu keeps the language it had at launch until the next launch. Intended?
- Settings that no longer decode are silently replaced by defaults and overwritten on the next change. Intended?
- Compliance: launch at login is opt-in, which matches the App Store rule against starting at login without consent. Check this against the current Review Guidelines text before submission.
