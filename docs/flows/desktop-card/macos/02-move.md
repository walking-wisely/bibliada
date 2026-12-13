---

covers:

- App/OverlayWindowController.swift
- App/AppState.swift
- App/SettingsView.swift
- Shared/SettingsStore.swift
- Shared/AppSettings.swift

---

# Move

## Drag or resize the card

- Comes after: Show the card, with the lock off.
- Does: a mouse-down on the panel enters AppKit's tracking loop (`isMovableByWindowBackground`, or an edge resize from the `.resizable` mask). `OverlayPanel.mouseDown` sets `isUserInteracting` for its duration. Each `windowDidMove` / `windowDidResize` schedules a save 0.4 s later, cancelling the previous one. On mouse-up `mouseDown` returns and calls `persistFrameNow()`; `windowDidEndLiveResize` does the same.
- Runs as: app process, main thread, inside AppKit's event loop.
- Reads / writes: writes `overlayFrame` to the settings blob, only if it differs.
- State move: stored frame follows the panel.

## Apply a frame from Settings

- Comes after: Place on the widget grid, Type size or position, or a frame written by Drag or resize the card.
- Does: the 500 ms poll compares the whole settings value with the last one and passes `applyFrame: true` only when `overlayFrame` changed. `applySettingsChange` skips the frame while the person is dragging or live-resizing. Otherwise it clamps the stored frame to the panel's current screen and, if different, sets `isApplyingStoredFrame`, cancels any pending save and sets the frame; the flag clears on the next main-queue turn so the resulting move/resize notifications are not saved.
- Runs as: app process, main actor.
- Reads / writes: reads `overlayFrame`; the clamped frame is not written back.
- State move: panel frame follows the stored frame.

## Place on the widget grid

- Comes after: the person opens Settings, Size & Position, on macOS 26 only (`WidgetGrid.isMeasuredSystem`); other versions show a note instead.
- Does: `WidgetGridPicker` draws the card's screen ruled into 180-point cells and turns a drag across it into a card frame (`n × 180 − 18` per side, inset 9). Writes live, once per distinct rectangle, through the settings binding.
- Runs as: app process, main actor, Settings window.
- Reads / writes: writes `overlayFrame`.
- State move: stored frame set to a grid slot.

## Type size or position

- Comes after: the person opens Settings, Size & Position.
- Does: width and height fields accept 150 up to the visible size of the card's screen; X and Y accept −20000 to 20000. A value is committed on Return or focus loss, rounded and clamped; the stepper writes at once. Works whether or not the card is locked.
- Runs as: app process, main actor, Settings window.
- Reads / writes: writes `overlayFrame`.
- State move: stored frame set to typed values.

## Keep the card on a screen

- Comes after: the panel moves to another display (`windowDidChangeScreen`), or a stored frame is applied.
- Does: clamps the panel frame into that screen's visible frame (menu bar and Dock excluded) and schedules a save. No handler listens for display reconfiguration (`didChangeScreenParameters`) in the overlay; only the Settings tab re-reads screens.
- Runs as: app process, main actor.
- Reads / writes: may write `overlayFrame`.
- State move: stored frame pulled onto a visible screen.
