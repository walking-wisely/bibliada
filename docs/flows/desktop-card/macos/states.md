# States

What outlives the process. The panel itself, its alpha and the Mission Control fade do not.

## Settings blob

One JSON value under one key in the App Group defaults domain, or in the app's own defaults when the round-trip probe fails. Shared with the widget and every other settings flow.

| Field | States | Moved by | Noticed by |
| --- | --- | --- | --- |
| `overlayEnabled` | true (default), false | toggles in the popover and Settings | the poll, within 500 ms |
| `overlayFrame` | on a visible screen; partly or wholly off every screen (display unplugged, typed X/Y); smaller than 150 per side; larger than its screen | drag/resize save, grid picker, typed fields | the poll and display changes; the panel clamps on apply, at build, on a screen change and on a display change, and never writes the clamped value back |
| `positionLocked` | true (default), false; absent in older blobs, then taken from `clickThrough` | toggles on the card, in the popover and Settings | the poll and `show()` |
| `clickThrough` | written, never read after decode | nothing since the rename | decode only |
| whole blob | readable; missing; undecodable (any required key absent or mistyped) | `SettingsStore.persist` on every change; any process that can write the domain | missing or undecodable falls back to `AppSettings.default` silently |

## Defaults domain chosen

| States | Moved by | Noticed by |
| --- | --- | --- |
| App Group suite usable; not usable, standard defaults used | signing and entitlements of the build | `SettingsStore.isShared`; a build switching between them leaves the card's frame and lock in the other domain |

## Window server placement

Not persisted by the app, but outside its control while it runs.

| States | Moved by | Noticed by |
| --- | --- | --- |
| card behind app windows and above desktop icons; above them (a level the OS clamps differently); hidden behind a full-screen app | the OS, Stage Manager, full-screen Spaces | nothing in the app |
| card on every Space; missing on some Space | `canJoinAllSpaces`, the OS | nothing in the app |
