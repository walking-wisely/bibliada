---

covers:

- App/main.swift
- App/AppDelegate.swift
- App/MainMenu.swift
- App/Info.plist
- App/Bibliada.entitlements
- Shared/SettingsStore.swift
- Shared/AppGroup.swift

---

# Boot

## Process starts

- Comes after: launchd starts the bundle (Finder, Spotlight, Login Items, or `open`).
- Does: `main.swift` creates `NSApplication.shared`, sets `AppDelegate`, calls `run()`. `LSUIElement` is true, so the app runs with the `.accessory` policy: no Dock icon, no menu bar of its own unless active.
- Runs as: the app process, the logged-in user, App Sandbox, hardened runtime.
- Reads / writes: Info.plist only.
- State move: none persisted.

## Settings store opens

- Comes after: Process starts (first touch of `SettingsStore.shared`, from Main menu is built).
- Does: resolves the App Group suite name from the process's own team-id entitlement, probes it with a write, read-back and delete; on success uses it, otherwise falls back to the app's own `UserDefaults.standard`. Decodes the stored settings blob, migrating legacy keys; on missing or undecodable data uses `AppSettings.default` in memory without writing it.
- Runs as: main thread, app process.
- Reads / writes: App Group preferences (the settings blob, a probe key); app preferences on fallback.
- State move: settings domain: shared or fallback, chosen once per process.

## Main menu is built

- Comes after: Settings store opens (`applicationWillFinishLaunching`).
- Does: builds the app, Edit and Window menus with every title but the app name in the stored language, and rebuilds them each time the interface language changes while the app runs. The Quit item has no key equivalent. The Settings item calls the menu bar controller, which does not exist yet and is reached through a weak reference.
- Runs as: main thread.
- Reads / writes: settings language (read).
- State move: none persisted.

## Command-Q closes the front window

- Comes after: Menu bar item appears (end of launch).
- Does: installs a local key-down monitor that consumes Command-Q (Command alone with `q`, Caps Lock aside) and closes the key Settings or pool editor window, if one is key (`AppWindows`). It never quits. Quitting is only possible from the popover, the main menu's Quit item, the Settings General tab, or the OS (Activity Monitor, logout).
- Runs as: main thread, for the life of the process.
- Reads / writes: nothing.
- State move: none persisted.
