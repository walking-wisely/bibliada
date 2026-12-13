---

covers:

- App/OverlayCardView.swift
- App/MenuBarController.swift
- App/SettingsView.swift
- App/OverlayWindowController.swift
- Shared/SettingsStore.swift
- Shared/AppSettings.swift
- Shared/Localization.swift

---

# Lock

## Lock from the card

- Comes after: Show the card, with the lock off.
- Does: the card's right-click menu has a "Lock position" toggle bound to `SettingsStore.shared.settings.positionLocked`. The same menu offers "New verse now", "Add current verse to" a pool and "Exclude this verse". Once locked, this menu cannot be opened.
- Runs as: app process, main actor.
- Reads / writes: writes `positionLocked`.
- State move: unlocked to locked.

## Lock or unlock from the menu bar

- Comes after: the person opens the menu-bar popover.
- Does: the same toggle, disabled while the card is switched off.
- Runs as: app process, main actor.
- Reads / writes: writes `positionLocked`.
- State move: locked / unlocked.

## Lock or unlock from Settings

- Comes after: the person opens Settings, General.
- Does: the same toggle with a hint under it, disabled while the card is switched off.
- Runs as: app process, main actor.
- Reads / writes: writes `positionLocked`.
- State move: locked / unlocked.

## Apply the lock

- Comes after: Show the card, or any settings change seen by the poll.
- Does: `applyPositionLock` sets `panel.ignoresMouseEvents = positionLocked`. Locked, every click, drag and right-click passes to whatever is beneath. Frame changes from Settings still apply.
- Runs as: app process, main actor.
- Reads / writes: reads `positionLocked`.
- State move: panel takes mouse events / ignores them.

## Carry over an older lock setting

- Comes after: the settings blob is read at launch.
- Does: a blob without `positionLocked` takes the value of the retired `clickThrough`. A blob that cannot be decoded falls back to `AppSettings.default`: switched on, locked, frame 360 × 360 at (1540, 60).
- Runs as: app process, at `SettingsStore` init.
- Reads / writes: reads the settings blob; writes it on the next change.
- State move: legacy `clickThrough` to `positionLocked`.
