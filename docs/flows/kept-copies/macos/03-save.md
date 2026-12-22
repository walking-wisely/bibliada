---

covers:

- App/Shared/KeptCopies/KeptCopies.swift
- App/Shared/KeptCopies/KeptCopyPanels.swift
- Shared/Platform/KeptCopy.swift
- App/Bibliada.entitlements

---

# Save

## Save destination chosen

- Comes after: Save a Copy… in the launch alert or in a Settings line.
- Does: `KeptCopies.save` reads the source's copy again. If there is none, or its value cannot be
  written as a property list, it refreshes and returns `nothingToSave`, which closes the launch
  alert and shows nothing in Settings. Else it suggests the file name in the app's language,
  `.json` for stored bytes and `.plist` for any other value, and runs a modal `NSSavePanel` that
  may create folders and shows the extension. Cancel returns `cancelled`.
- Runs as: app process, main actor; the panel is drawn by macOS's sandbox file service.
- Reads / writes: reads the store's keys again.
- State move: none. The sandbox grants write access to the chosen file.

## Copy written to file

- Comes after: Save destination chosen, with a file.
- Does: writes the bytes atomically to the chosen file, replacing one the person agreed to
  replace. A thrown error returns `failed` with its `localizedDescription`, which the launch alert
  shows before asking again and Settings shows in an alert.
- Runs as: app process, main actor.
- Reads / writes: writes the chosen file.
- State move: the file holds the kept value. The kept copy itself is not touched.

## Copy marked saved

- Comes after: Copy written to file.
- Does: sets the kind's mark in `keptCopiesSaved` to the fingerprint of the bytes written, unless
  the stored value there is not a string dictionary, then refreshes. From then on that copy is not
  told of, at launch or in Settings, until a different value is kept.
- Runs as: app process, main actor.
- Reads / writes: reads and writes `keptCopiesSaved` in standard defaults.
- State move: mark set; the notice goes.
