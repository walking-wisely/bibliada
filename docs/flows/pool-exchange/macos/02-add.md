---

covers:

- Shared/PoolDocument.swift
- Shared/PoolTextFormat.swift
- Shared/VersePool.swift
- Shared/VersePoolResolver.swift
- Shared/VersePoolStore.swift
- Shared/ReferenceParser.swift
- Shared/PoolIOLoc.swift
- App/PoolImportExport.swift

---

# Add

## Read a pool document

- Comes after: Pick a file to import or Open a pool file from outside the app, extension
  `bibliadapool`.
- Does: `PoolDocument.decode` with `JSONDecoder`. Refuses: not an object; `name` missing or
  empty; `rules` missing; a `range` string that `VerseRange(key:)` rejects (named in the
  message); an empty `rules` array. Any other decoding error becomes "not an object". Unknown
  keys and `createdWith` are ignored. Each rule gets a fresh id; `makePool` gives a fresh pool
  id, `isBuiltIn` false. `VerseRange(key:)` checks shape only, not that the book exists.
- Runs as: app process, main thread.
- Reads / writes: the bytes in memory.
- State move: none; a refusal goes to Report the outcome.

## Read a plain-text list

- Comes after: Pick a file to import or Open a pool file from outside the app with another
  extension, or Take text from the clipboard.
- Does: `PoolTextFormat.read` splits on newlines, trims, strips leading `-`, `*`, `•`, skips
  empty lines, and passes each line to `ReferenceParser.parse` (which splits on `;` and `,`).
  Parsed ranges become include rules; each failed fragment is kept with its line number.
- Runs as: app process, main thread.
- Reads / writes: the text in memory.
- State move: none.

## Validate and add the pool

- Comes after: Read a pool document or Read a plain-text list.
- Does: `PoolValidationReport.validate` resolves the rules against `BibleCanon` and counts
  verses, then lists resolved verses absent from the current translation by looking each up
  in `TranslationCatalog`. Zero verses: refused, nothing saved. Otherwise
  `VersePoolStore.add` appends the pool; the `pools` setter encodes all pools and writes them.
- Runs as: app process, main thread.
- Reads / writes: reads canon and translation data; writes `versePools.v1` in the App Group
  defaults, or in the app's own defaults if the group probe failed at store init.
- State move: user pools gain one entry. Active pool, translation and settings unchanged; no
  widget reload is asked for.

## Report the outcome

- Comes after: Validate and add the pool, or a refusal in an earlier step.
- Does: builds title and message: success with name and verse count, then up to 12 missing
  verses and up to 12 failed lines, each with "… and N more". In the tab, a SwiftUI alert and,
  on success, the new pool is selected in the list. From Finder, a modal `NSAlert` with no
  window to attach to.
- Runs as: app process, main thread.
- Reads / writes: none.
- State move: list selection, tab path only.
