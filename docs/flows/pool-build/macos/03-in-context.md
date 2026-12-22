---

covers:

- App/MenuBarController.swift
- App/OverlayCardView.swift
- Shared/ReferenceParser.swift
- Shared/VersePoolStore.swift
- Shared/PoolBrowserLoc.swift

---

# In context

## Add the shown verse to a pool

- Comes after: the menu-bar popover or the card's right-click menu is open.
- Does: "Add current verse to ▸" lists user pools only ("No pools yet" otherwise). Picking one reparses the shown verse's display reference (`Verse.reference`, e.g. "John 3:16" or the Kulish name) through `ShownVerseRules` and appends an include rule. If the reference does not name exactly one verse, or the pool is gone, nothing happens and nothing is said; every bundled translation's references parse back. No check for a duplicate rule.
- Runs as: app process, main actor.
- Reads / writes: reads the shown verse; writes `versePools.v1`.
- State move: that pool's rules: n → n+1.

## Exclude the shown verse

- Comes after: same menus.
- Does: appends an exclude rule for the shown verse to the active pool, read from the live settings. Disabled while the active pool is Curated (including when a chosen pool resolves to nothing). Same silent no-op on a parse miss. The shown verse stays on screen.
- Runs as: app process, main actor.
- Reads / writes: reads the shown verse and `activePoolID`; writes `versePools.v1`.
- State move: active pool's rules: n → n+1; its resolved set shrinks by one, so its fingerprint changes.
