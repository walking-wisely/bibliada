# States

Everything here outlives the process. "Shared" means the App Group preferences domain
`<team>.group.com.bibliada.shared`; "app" means the sandboxed app's own `UserDefaults.standard`.

| Thing | States | Who moves it | Noticed by |
| ----- | ------ | ------------ | ---------- |
| Settings domain choice | shared; app fallback (unsigned build, missing entitlement, denied group) | `SettingsStore` probe, once per process | General tab warning when fallback; nothing else |
| Settings blob (shared or app) | absent (defaults in memory); valid; legacy (migrated on read); undecodable (defaults in memory, overwritten on next change) | any settings change, overlay drag | nobody: undecodable reads silently as defaults |
| Verse cache (shared or app) | absent; present, any age; undecodable (treated as absent) | Launch refresh, timer, wake, "New verse now", widget | nobody |
| Shuffle-bag state (shared or app) | absent; present for the active pool | every draw, including the one at launch | nobody |
| Probe keys | absent; left behind if the process dies between write and delete | each store's probe at launch | nobody |
| First-launch flag `hasLaunchedBefore` (app) | unset; true. True is written before About is shown, so a crash or quit in the 0.3 s gap leaves it true with About never seen | First launch is recorded | nobody |
| Settings window frame (app, `NSWindow Frame SettingsWindow`) | absent; valid; below minimum (reset at launch); off-screen (no check in our code) | AppKit on move or resize | Settings window is prepared, for the minimum only |
| Overlay frame (inside the settings blob) | on a screen; off every screen (clamped in memory, not rewritten until moved) | overlay drag and resize, Settings | Desktop card appears, by clamping |
| Login item (OS, `SMAppService.mainApp`) | not registered; enabled; requires approval; not found | the General tab toggle; the person in System Settings | General tab, only when it is open |
| Activation policy (in-process, but visible as a Dock icon) | accessory; regular while Settings or a pool editor is open, minimized included | `AppWindows`, on each own window's show and close | the person sees the Dock icon |
