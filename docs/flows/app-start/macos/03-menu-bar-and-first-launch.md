---

covers:

- App/MenuBarController.swift
- App/SettingsWindowController.swift
- App/SettingsView.swift

---

# Menu bar and first launch

## First launch is detected

- Comes after: Settings polling starts (`MenuBarController.init`).
- Does: reads `hasLaunchedBefore` from the app's own defaults (not the App Group). Missing or false means first launch.
- Runs as: main thread.
- Reads / writes: app preferences (read).
- State move: none yet.

## Menu bar item appears

- Comes after: First launch is detected.
- Does: adds a square status item with the template `book.closed` symbol; left and right click both toggle a transient popover holding the verse preview and actions.
- Runs as: main thread.
- Reads / writes: settings, pools and current verse (read, when the popover renders).
- State move: none persisted.

## Settings window is prepared

- Comes after: Menu bar item appears.
- Does: creates the Settings window eagerly, hidden, on the About tab on first launch and on Appearance otherwise. Restores its saved frame, or centres a default size if none is saved or the saved one is below the minimum.
- Runs as: main thread.
- Reads / writes: app preferences: `NSWindow Frame SettingsWindow` (read; written by AppKit on move or resize).
- State move: none at launch.

## First launch is recorded

- Comes after: Settings window is prepared, only on first launch.
- Does: writes `hasLaunchedBefore = true` immediately, before anything is shown.
- Runs as: main thread.
- Reads / writes: app preferences (write).
- State move: first-launch flag: unset → true.

## About opens on first launch

- Comes after: First launch is recorded, 0.3 s later.
- Does: closes the popover, has `AppWindows` switch the activation policy to `.regular` (Dock icon appears), activates the app twice by two APIs, and orders the Settings window front, on the About tab. Closing the last own window (Settings or a pool editor) switches back to `.accessory`. On later launches nothing opens; the menu bar item is the only sign the app started.
- Runs as: main thread.
- Reads / writes: settings language (read).
- State move: activation policy: accessory → regular while the window is open.
