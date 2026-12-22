# Hops

## Launch services to app process

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `LSUIElement` keeps the app out of the Dock and the app switcher | Process starts, the whole menu-bar design | Info.plist | none |
| A second launch of the running app reaches it as a reopen event | Reopen received | AppKit, `applicationShouldHandleReopen` | manual check 1 in `05-quit-reopen-close.md` |

## App process to App Group preferences

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The suite name built from the team-id entitlement matches the group in the entitlements file | Settings store opens, First verse is loaded, widget | `AppGroup`, signing | none |
| A failed probe falls back to app defaults for all three stores alike | Settings store opens, First verse is loaded, the pool store | each store's own copy of the probe | none |

## App process to widget extension

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The launch refresh's reload request names the widget's kind `com.bibliada.verse-widget` | Launch refresh replaces the verse | a string literal in `AppState`, matched by hand in `Widget/` | none |

## Main actor to verse provider actor

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| A newer refresh cancels an older one before it overwrites the verse | Launch refresh replaces the verse, Settings polling starts | `manualRefreshTask` cancel; the cache write inside `nextVerse` is not cancelled | none |

## App process to login items service

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `isEnabled` reflects what will happen at next login | Login item status is read | `LaunchAtLogin`, by re-reading after each change | none |
