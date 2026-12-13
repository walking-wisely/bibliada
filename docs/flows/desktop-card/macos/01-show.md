---

covers:

- App/AppDelegate.swift
- App/AppState.swift
- App/OverlayWindowController.swift
- App/OverlayCardView.swift
- Shared/VerseCardView.swift
- App/MenuBarController.swift

---

# Show

## Start the overlay at launch

- Comes after: `AppDelegate.applicationDidFinishLaunching` calls `AppState.shared.start()`.
- Does: `start()` refreshes the verse, arms the timer, calls `applyOverlayState()`, then starts the settings poll. If `overlayEnabled`, it creates one `OverlayWindowController` and calls `show()`.
- Runs as: app process, main actor, the logged-in user, sandboxed.
- Reads / writes: reads `SettingsStore.shared.settings.overlayEnabled`.
- State move: overlay controller absent to built (only if enabled).

## Build the panel

- Comes after: Start the overlay at launch, or Switch the card on.
- Does: clamps the stored `overlayFrame` to a screen (`clampedFrame(_, forFrameOf: nil)`: the first screen the frame intersects, else main, else first; minimum 150 per side, maximum the screen's visible frame). Creates a borderless, resizable, non-activating `OverlayPanel` with a clear background, level `desktopIconWindow + 1`, collection behaviour `canJoinAllSpaces, ignoresCycle, fullScreenAuxiliary`, movable by background. Hosts `OverlayCardView(verse, settings)` in an `NSHostingView`. Registers the Mission Control observers.
- Runs as: app process, main actor.
- Reads / writes: reads settings and `AppState.shared.verse`; the clamped frame is not written back.
- State move: none persisted.

## Show the card

- Comes after: Build the panel, or Switch the card on.
- Does: `show()` applies the stored lock (`ignoresMouseEvents = positionLocked`), sets `isVisibleBySetting`, `orderBack`, sets alpha to 1 unless suppressed by Mission Control.
- Runs as: app process, main actor.
- Reads / writes: reads `positionLocked`.
- State move: panel ordered out to on screen.

## Switch the card on or off

- Comes after: the person flips "Show verse on desktop" in the menu-bar popover or in Settings, General.
- Does: writes `overlayEnabled` into `SettingsStore`, which persists at once. Within 500 ms the poll sees the change and calls `applyOverlayState()`: on builds the controller if missing and shows it; off calls `hide()` (`orderOut`). The controller is kept after hiding.
- Runs as: app process, main actor.
- Reads / writes: writes `overlayEnabled` to the settings blob.
- State move: `overlayEnabled` true/false; panel on screen / ordered out.

## Fade during Mission Control

- Comes after: Show the card.
- Does: on `NSWorkspace.didActivateApplicationNotification`, sets `isSuppressedByExpose` to whether the activated app is `com.apple.dock`, and fades alpha to 0 (0.12 s) or back to 1 (0.25 s). Any other app activation clears it. Clicking a Dock item also fades the card, by design.
- Runs as: app process, main queue.
- Reads / writes: none persisted.
- State move: alpha 1 to 0 and back.

## Clear the fade after a Space switch

- Comes after: Fade during Mission Control.
- Does: on `NSWorkspace.activeSpaceDidChangeNotification`, clears `isSuppressedByExpose`, which fades the card back in if it is switched on.
- Runs as: app process, main queue.
- Reads / writes: none.
- State move: alpha 0 to 1.

## Refresh what the card shows

- Comes after: a new verse (`AppState.performRefresh` calls `applyVerseChange`), or any settings change seen by the poll (`applySettingsChange`).
- Does: replaces the hosting view's root with a new `OverlayCardView` built from the current verse and settings. `VerseCardView` draws the gradient, text, optional reference, corner radius and opacity. Each settings change also re-applies the lock.
- Runs as: app process, main actor.
- Reads / writes: reads settings and the current verse.
- State move: none persisted.
