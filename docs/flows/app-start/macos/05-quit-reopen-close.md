---

covers:

- App/Launch/AppDelegate.swift
- App/Launch/SettingsOpener.swift
- App/Shared/Windows/AppWindows.swift
- App/Settings/SettingsWindowController.swift
- App/Settings/Verses/PoolEditor/PoolEditorWindowController.swift
- App/Overlay/OverlayFrameSaver.swift
- App/Refresh/AppState.swift

---

# Quit, reopen and window close

The three flows `flow:quit`, `flow:reopen` and `flow:window_close` of the graph, as the code runs
them. The app's own windows are Settings and the pool editors; the desktop card and the popover
are not.

## Quit chosen

- Comes after: the person clicks Quit in the popover, the General tab, or the main menu (shown only
  while a window is open); or macOS quits the app at log out, restart or shutdown.
- Does: `NSApplication.terminate`. Command-Q never quits (see Window close asked).
- Runs as: main thread.
- Reads / writes: nothing.
- State move: none.

## App terminates

- Comes after: Quit chosen.
- Does: `applicationWillTerminate` calls `AppState.prepareForQuit()`, which has the card write a frame
  save still waiting out its 0.4 s debounce. A refresh still in flight is not waited for: the next
  launch finds the verse due and draws again.
- Runs as: main thread.
- Reads / writes: settings (the card frame, only when a save is pending).
- State move: overlay frame: last move kept instead of dropped.

## Reopen received

- Comes after: the person opens Bibliada while it runs (Finder, Spotlight, Launchpad, `open`).
- Does: `applicationShouldHandleReopen` asks `SettingsOpener` to open Settings and tells AppKit it
  handled the event. Before launch has built Settings, the request is held and runs once when it is.
- Runs as: main thread.
- Reads / writes: nothing.
- State move: none.

## Settings opened on reopen

- Comes after: Reopen received.
- Does: `MenuBarController.openSettings()` closes the popover and shows Settings through
  `AppWindows`: the Dock icon is asked for first, then the app activates and the window comes front.
  An open Settings window comes front instead.
- Runs as: main thread.
- Reads / writes: settings language (read), kept copies (read).
- State move: activation policy: regular while an own window is open.

## Window close asked

- Comes after: the close button, Command-W, or Command-Q.
- Does: Command-Q (Command alone with Q, Caps Lock aside) is consumed by the local key monitor and
  closes the key own window through `performClose`; with none key, nothing closes. Command with
  Shift, Option or Control and Q passes on and does nothing. Command-W goes to the key window
  through the Window menu; the card is not closable, so with it key nothing closes.
- Runs as: main thread.
- Reads / writes: nothing.
- State move: none.

## Window closes, last window decided, Dock icon removed

- Comes after: Window close asked.
- Does: the window's `windowWillClose` tells `AppWindows`, which asks for the Dock icon while any own
  window is still open and hides it after the last one. A minimized window counts as open.
- Runs as: main thread.
- Reads / writes: Settings window frame (AppKit).
- State move: activation policy: accessory once no own window is open.

## Manual checks

Each needs a running app; none is covered by a unit test.

1. Double-click Bibliada in Finder while it runs: Settings opens with a Dock icon. Again with
   Settings behind another app: it comes front.
2. Open the app twice within a second of launching it: Settings opens once launch finishes.
3. Open a pool editor from Verses, close Settings: the Dock icon stays until the editor closes.
4. Minimize Settings: the Dock icon stays and holds the minimized window.
5. With Settings key, press Command-Q: Settings closes, the app stays in the menu bar. With only the
   popover or the card in front, Command-Q does nothing. Caps Lock on gives the same result.
6. Drag the card and choose Quit within 0.4 s: after relaunch the card is where it was left.
7. Log out with the app running: it quits without delaying log out.
8. VoiceOver: the Quit button in the popover and the General tab is read by its title.
