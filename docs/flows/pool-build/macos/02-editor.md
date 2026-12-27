---

covers:

- App/PoolEditorWindowController.swift
- App/PoolEditorView.swift
- App/ReferenceOmnibar.swift
- App/PoolDiscoverySection.swift
- App/PoolBrowserView.swift
- App/PoolSearchView.swift
- App/PoolRuleTable.swift
- Shared/ReferenceParser.swift
- Shared/VerseSearch.swift
- Shared/VersePoolResolver.swift
- Shared/VersePoolStore.swift
- Shared/BibleCanon.swift
- Shared/TranslationCatalog.swift
- Shared/PoolLoc.swift
- Shared/PoolBrowserLoc.swift

---

# Editor

## Open the editor

- Comes after: a row is highlighted in the Verses tab and the person clicks "Edit…".
- Does: opens a new window per click, bound by id to the store through `PoolEditorModel`: each read takes the pool as stored now and each edit is saved at once with `store.update`. Title, translation and language are fixed at open. Curated opens read-only with a hint and no discovery section; a pool deleted while its window is open turns read-only with a note that it was deleted. The tab keeps every controller it opened.
- Runs as: app process, main actor.
- Reads / writes: reads `VersePoolStore.pools`.
- State move: editor windows: +1 (memory only).

## Rename the pool

- Comes after: Open the editor.
- Does: each keystroke in the name field writes the pool through `store.update`. Empty and duplicate names are stored as typed; a blank one is shown as "Untitled Pool". The window title does not follow.
- Runs as: app process, main actor.
- Reads / writes: writes `versePools.v1` per keystroke.
- State move: pool name: old → new.

## Add by reference

- Comes after: Open the editor.
- Does: Return or Add parses the omnibar text with `ReferenceParser` (`;`, newline, comma split; comma continues the previous book and chapter with a bare verse or verse span (`Rom 8:28, 31-39`); book names from every bundled translation, unique prefixes, English and Ukrainian aliases (`Рим 8:28`, `Мт 5:3`); spans past a chapter's end are clamped). Each parsed range is appended as one rule, include or exclude per the checkbox. Failures stay in the field and are listed in orange until the next commit. A refused add leaves the field as typed. Book completions show while typing.
- Runs as: app process, main actor.
- Reads / writes: reads `canon.json`; writes `versePools.v1`.
- State move: rules: n → n+k.

## Add by browsing

- Comes after: Open the editor, Browse surface.
- Does: Book, Chapter, Verse columns from `canon.json`; verse rows show text in the editor's translation or "unavailable". "Add selection" merges selected verses into contiguous spans; "Add whole chapter" adds one chapter rule. An Exclude checkbox applies to the whole add. Cmd-A selects every verse of the chapter.
- Runs as: app process, main actor.
- Reads / writes: reads `canon.json` and the translation corpus; writes `versePools.v1` once per appended rule.
- State move: rules: n → n+k.

## Add by search

- Comes after: Open the editor, Search surface.
- Does: after a 200 ms debounce, `VerseSearch` scans the editor's translation, case- and diacritic-insensitive substring, stopping at 500 hits. "Add all results (N)" appends one single-verse rule per hit; "Add checked" appends the checked ones in hit order. Exclude checkbox as in browsing. Editing the query clears the checks.
- Runs as: app process; search on the `VerseSearch` actor, results back on the main actor.
- Reads / writes: reads the translation corpus (normalized copy cached in memory); writes `versePools.v1` once per appended rule.
- State move: rules: n → n+k.

## Edit the rule table

- Comes after: the pool has rules.
- Does: rows in insertion order (later rules win); each shows display string, expanded verse count and an Include/Exclude switch. Delete removes the selected rows. The switch and Delete reach rules by id at the moment of the edit. No undo, no reorder.
- Runs as: app process, main actor.
- Reads / writes: writes `versePools.v1`.
- State move: rules: flip or n → n−k.

## Watch the count and preview

- Comes after: any rule change.
- Does: footer shows the resolved verse count; 0 warns in orange, under 10 shows a hint. "Preview random" picks a random resolved reference, retrying up to 10 times on translation gaps; shows nothing if all miss.
- Runs as: app process, main actor.
- Reads / writes: reads `canon.json` and the corpus.
- State move: none.
