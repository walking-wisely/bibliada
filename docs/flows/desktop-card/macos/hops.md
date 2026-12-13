# Hops

## Settings controls to the overlay

Popover, Settings window and card menu write `SettingsStore.shared.settings`; `AppState`'s 500 ms poll carries changes to `OverlayWindowController`.

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Every change to `overlayEnabled`, `overlayFrame` or `positionLocked` reaches the panel within one poll tick | the person flipping a toggle or dragging the grid | `AppState.observeSettings` compares whole values | none |
| A frame written back by the panel itself does not move it again | Drag or resize the card | the apply is a no-op when the panel already has the frame | none |
| A stored frame is not applied mid-drag | Drag or resize the card | `isUserInteracting`, `inLiveResize` | none |
| Notifications caused by applying a stored frame are not saved back | Apply a frame from Settings | `isApplyingStoredFrame`, cleared on the next main-queue turn | none |

## Overlay to the settings blob

`OverlayWindowController` writes the panel frame into `SettingsStore`, which encodes and writes to defaults on every `didSet`.

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The frame the person leaves the card at is the frame stored | next launch, Settings fields | `persistFrameNow` on mouse-up and live-resize end, debounced save otherwise | none |
| A blob written by any earlier version decodes | Carry over an older lock setting | `StoredSettings.init(from:)` | none |

## App to the window server

AppKit panel level, collection behaviour, `ignoresMouseEvents`, `orderBack`. Relied on, not controlled: belongs in `assumptions.md` in Phase 3.

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `desktopIconWindow + 1` keeps the card below every app window | Show the card | the OS | none |
| `ignoresMouseEvents` passes every click through | Apply the lock | the OS | none |

## Workspace notifications to the overlay

`NSWorkspace` activation and Space-change notifications drive the fade.

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Mission Control, App Exposé and Launchpad activate `com.apple.dock`, and leaving them activates something else or switches Space | Fade during Mission Control | the OS, undocumented | none |
