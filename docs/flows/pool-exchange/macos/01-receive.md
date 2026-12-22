---

covers:

- App/PoolImportExport.swift
- App/AppDelegate.swift
- App/VersesSettingsTab.swift
- App/Info.plist
- App/Bibliada.entitlements

---

# Receive

## Pick a file to import

- Comes after: the person presses Import… in the Verses tab of Settings.
- Does: `InterchangeControls.importFromFile` runs a modal `NSOpenPanel`, one file, no folders,
  types `.bibliadapool`, plain text, UTF-8 text, text and `.md`. Cancel ends the flow. Starts
  security-scoped access, reads the whole file with `Data(contentsOf:)`; a read error shows
  "unreadable". Branches on the extension: `bibliadapool` goes to Read a pool document,
  anything else is decoded as UTF-8 (invalid UTF-8 becomes an empty string) and goes to Read a
  plain-text list. The default name is the file name without extension.
- Runs as: app process, main thread, logged-in user, sandboxed.
- Reads / writes: reads the chosen file.
- State move: sandbox extension for the chosen URL granted by the panel, held until the read
  returns.

## Open a pool file from outside the app

- Comes after: Finder double-click, Open With, or a drop on the app icon of a file Launch
  Services maps to `com.bibliada.pool` (`CFBundleDocumentTypes`, role Editor, rank Owner).
  Cold start runs `applicationDidFinishLaunching` first.
- Does: `AppDelegate.application(_:open:)` holds the URLs until the stores exist, then calls
  `PoolImportExport.handleOpen` with the app's pool store and the current language and
  translation. `PoolInterchange.importFiles` takes each URL in turn: same read and branch as Pick a
  file to import (the `bibliadapool` extension in any case), then a modal `NSAlert` per file inside
  that file's access. A file that fails does not stop the next.
- Runs as: app process, main thread, logged-in user, sandboxed.
- Reads / writes: reads each URL.
- State move: as Pick a file to import, once per URL. The new pool is not selected anywhere.

## Take text from the clipboard

- Comes after: the person presses From clipboard in the Verses tab.
- Does: reads `NSPasteboard.general.string(forType: .string)`, empty if none, and goes to Read a
  plain-text list with the localized "pasted pool" name.
- Runs as: app process, main thread.
- Reads / writes: reads the general pasteboard.
- State move: none.
