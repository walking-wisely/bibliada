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
- Does: a mouse-down on the panel enters AppKit's tracking loop (`isMovableByWindowBackground`, or an edge resize from the `.resizable` mask). `OverlayPanel.mouseDown` sets `isUserInteracting` for its duration. Each `windowDidMove` / `windowDidResize` during a drag or live resize schedules a save 0.4 s later, cancelling the previous one; moves outside one are never saved. On mouse-up the frame is saved at once if the drag moved the card, and a click that did not move it writes nothing; `windowDidEndLiveResize` saves at once. A save still waiting out its debounce when the app quits is written then (`AppState.prepareForQuit` through `OverlayHost.savePendingFrame`).
- Runs as: app process, main thread, inside AppKit's event loop.
- Reads / writes: writes `overlayFrame` to the settings blob, only if it differs.
- State move: stored frame follows the panel.

## Apply a frame from Settings

- Comes after: Place on the widget grid, Type size or position, or a frame written by Drag or resize the card.
- Does: the 500 ms poll compares the whole settings value with the last one and passes `applyFrame: true` only when `overlayFrame` changed. `applySettingsChange` skips the frame while the person is dragging or live-resizing. Otherwise it places the stored frame on the display holding most of it (the panel's current display when it touches none) and, if different, sets the frame; the resulting move and resize notifications are not saved, since no drag is running.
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

- Comes after: the panel moves to another display (`windowDidChangeScreen`), a stored frame is applied, or displays are attached, removed or resized (`didChangeScreenParameters`).
- Does: clamps the panel frame into that display's visible frame (menu bar and Dock excluded), without saving. On a display change it places the stored frame again, so a card moved off a removed display returns to its stored place once that display is back.
- Runs as: app process, main actor.
- Reads / writes: reads `overlayFrame`; never writes it.
- State move: panel pulled onto a visible screen; stored frame unchanged.
