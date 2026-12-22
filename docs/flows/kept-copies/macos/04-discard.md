---

covers:

- App/Shared/KeptCopies/KeptCopyPanels.swift
- App/Shared/KeptCopies/KeptCopySection.swift
- App/Shared/KeptCopies/KeptCopies.swift
- Shared/Platform/KeptCopy.swift
- Shared/Settings/SettingsStore.swift
- Shared/Verses/Pools/VersePoolStore.swift
- Shared/Verses/VerseCache.swift
- Shared/Verses/ShuffleBag+Storage.swift

---

# Discard

## Discard confirmed

- Comes after: Discard… in the launch alert or in a Settings line.
- Does: at launch a modal warning `NSAlert` asks "Discard the Kept Copy?" with Discard
  (destructive, no key) and Cancel (Return). In Settings a SwiftUI `confirmationDialog` offers
  Discard (destructive role) and Cancel (cancel role). Cancel brings the launch alert back, or
  closes the dialog.
- Runs as: app process, main actor.
- Reads / writes: none.
- State move: none.

## Kept copy removed

- Comes after: Discard confirmed.
- Does: `KeptCopy.discard` removes the backup key, then, if the value under the store's own key
  does not all load, replaces it: settings and pools write what the store read over it, the verse
  cache and the shuffle round are removed so the app rebuilds them. When the shuffle copy is a
  released bag with no round stored, an empty round is stored instead, leaving the released bag in
  place. The store's `keepsUnreadable…` flag is set again, and `KeptCopies` refreshes, which drops
  the kind's saved mark.
- Runs as: app process, main actor.
- Reads / writes: deletes the backup key; may write or delete the own key; may write
  `keptCopiesSaved`.
- State move: no kept copy of that kind; the line and next launch's alert go.
