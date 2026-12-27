---

covers:

- App/VersesSettingsTab.swift
- App/SettingsView.swift
- Shared/VersePool.swift
- Shared/VersePoolStore.swift
- Shared/VersePoolResolver.swift
- Shared/AppSettings.swift
- Shared/SettingsStore.swift
- Shared/BibleCanon.swift
- Shared/TranslationCatalog.swift
- Shared/PoolLoc.swift

---

# Pool list

## Open the Verses tab

- Comes after: the person opens Settings and picks the Verses tab.
- Does: lists `allPools` (Curated, rebuilt from `curated-references.json`, then the stored pools), each with its resolved verse count; a filled circle marks `activePool(settings:)`. On appear, highlights the active pool's row when that pool is stored, else Curated (`PoolList.initialSelection`). A pool with a blank name is listed as "Untitled Pool" (`PoolNaming`).
- Runs as: app process, main actor, the person's user.
- Reads / writes: reads `versePools.v1` (loaded once at `VersePoolStore` init) and `activePoolID` from the settings blob; resolves every pool's rules against `canon.json` on each render.
- State move: none.

## Create a pool

- Comes after: Open the Verses tab.
- Does: appends a pool named "New Pool" (localized) with no rules and highlights it. Does not open the editor and does not make it active.
- Runs as: app process, main actor.
- Reads / writes: writes the whole pool array to `versePools.v1`.
- State move: stored pools: n → n+1, the new one empty.

## Duplicate a pool

- Comes after: a row is highlighted.
- Does: copies the highlighted pool's rules under a new id, named "<name> copy" with the English word whatever the UI language; the only way to an editable Curated. Copy of Curated is named from the stored English name "Curated".
- Runs as: app process, main actor.
- Reads / writes: writes `versePools.v1`.
- State move: stored pools: n → n+1.

## Delete a pool

- Comes after: a user pool is highlighted; button disabled for Curated.
- Does: asks for confirmation, removes the pool, clears `activePoolID` if it was active, clears the highlight. Editor windows already open on it stay open and say it was deleted.
- Runs as: app process, main actor.
- Reads / writes: writes `versePools.v1`, and the settings blob when it was active.
- State move: stored pools: n → n−1; active: that pool → Curated.

## Choose the active pool

- Comes after: Open the Verses tab.
- Does: clicking a row's circle sets `activePoolID` (nil for Curated). The circle then shows `activePool(settings:)`, which is Curated when the chosen pool resolves to no verses. The verse on screen does not change until the next draw.
- Runs as: app process, main actor.
- Reads / writes: writes the settings blob through `SettingsStore.settings`.
- State move: `activePoolID`: old → chosen id or nil.
