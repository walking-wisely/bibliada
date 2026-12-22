---

covers:

- Shared/VersePoolStore.swift
- Shared/VerseProvider.swift
- Shared/ShuffleBag.swift
- App/AppState.swift
- Widget/VerseTimelineProvider.swift

---

# Take effect

## Resolve the active pool at the next draw

- Comes after: a pool was chosen or edited, then the timer, wake catch-up, "New verse now" or a translation switch triggers a draw. Choosing or editing a pool triggers none of these.
- Does: `activePool(settings:)` returns the pool named by `activePoolID`, or Curated if the id is unknown or resolves to nothing. `VerseProvider` resolves the pool again only when its id, its rules or the translations changed since the last draw, and `ShuffleBag` starts a new round when the pool id or its resolved set changed. Detail of the draw belongs to "The verse changes".
- Runs as: app process (`VerseProvider` actor hopping to the main actor for the store).
- Reads / writes: reads the in-memory pools and settings; writes the shuffle bag state and `VerseCache`.
- State move: shuffle bag: old fingerprint → new.

## Widget reads the pools

- Comes after: WidgetKit asks for a timeline.
- Does: reloads `SettingsStore` for each timeline and `VersePoolStore` before each draw, so the widget draws from the pools as the app last saved them. The first entry is drawn from that active pool; the other 23 come from the curated list. Detail belongs to "A widget shows and rotates verses".
- Runs as: widget extension process.
- Reads / writes: reads `versePools.v1` before each draw, the settings blob each timeline; writes the shuffle bag and `VerseCache`.
- State move: none of its own.
