---

covers:

- App/MenuBarController.swift
- App/SettingsWindowController.swift
- App/SettingsView.swift
- App/TranslationPickerView.swift
- App/VersesSettingsTab.swift
- App/OverlayCardView.swift
- App/OverlayWindowController.swift
- Shared/SettingsStore.swift

---

# Change

## The Settings window opens

- Comes after: "Settings…" in the menu bar popover or the app menu (Cmd-,)
- Does: shows one reused window; switches activation policy to `.regular` while it is open and back to `.accessory` on close; first launch opens the About tab
- Runs as: app process, main thread
- Reads / writes: window frame autosave `SettingsWindow` and the first-launch flag, both in `UserDefaults.standard`
- State move: window hidden to shown; Dock icon appears while open

## A Settings control writes the whole settings value

- Comes after: The Settings window opens
- Does: every tab binds to `settingsStore.settings`; a change assigns a full new `AppSettings`. Appearance: theme, colours, angle, font, text colour, corner radius, opacity, text size. Size & Position: overlay frame (grid or fields). Verses: active pool. Verse changes: refresh minutes, clamped to 1...1440. General: interface language (then an offer to switch translation), desktop card on/off, position lock, reference on the card, translation
- Runs as: app process, main thread
- Reads / writes: in-memory settings
- State move: in-memory settings changed; triggers The store persists on every write

## Number fields commit on Return or blur

- Comes after: the person types into a numeric field
- Does: text is kept locally until Return or focus loss, then rounded, clamped to the field's range and written; stepper arrows and sliders write at once, sliders on every movement
- Runs as: app process, main thread
- Reads / writes: in-memory settings
- State move: none until commit; unparseable text reverts to the stored value

## Other surfaces write settings

- Comes after: the person acts outside the Settings window
- Does: the menu bar popover toggles the desktop card and the position lock; the card's right-click menu toggles the lock; dragging or resizing the card writes `overlayFrame` back (debounced); deleting the active pool resets `activePoolID` to nil
- Runs as: app process, main thread
- Reads / writes: in-memory settings
- State move: as for A Settings control writes the whole settings value

## The store persists on every write

- Comes after: any assignment to `settings`
- Does: `didSet` encodes `StoredSettings` to JSON and sets it under the settings key; an encode failure is dropped silently
- Runs as: the process that assigned (app, or the widget during The widget re-reads the store)
- Reads / writes: writes the settings blob in the chosen domain
- State move: blob on disk replaced whole, last writer wins; the other process is not told
