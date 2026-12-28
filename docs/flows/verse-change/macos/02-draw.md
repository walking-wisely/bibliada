---

covers:

- Shared/VerseProvider.swift
- Shared/VersePoolStore.swift
- Shared/VersePool.swift
- Shared/VersePoolResolver.swift
- Shared/ShuffleBag.swift
- Shared/TranslationCatalog.swift
- Shared/Translation.swift
- Shared/Verse.swift
- Shared/VerseCache.swift
- Shared/AppGroup.swift
- Shared/Resources/curated-references.json
- Shared/Resources/Translations/

---

# Draw

## Previous reference is read

- Comes after: any trigger calls `VerseProvider.nextVerse` with one translation id.
- Does: loads the cached verse to avoid repeating its reference. The bag draw and the curated fallback pick both use it.
- Runs as: `VerseProvider` actor, in whichever process called (app or widget).
- Reads / writes: reads the cached verse.
- State move: none.

## Active pool is looked up

- Comes after: Previous reference is read.
- Does: hops to the main actor and asks `VersePoolStore.activePool`. Returns the pool named by `activePoolID`, or the built-in curated pool when the id is nil, unknown, or its rules resolve to no verse.
- Runs as: main actor of the calling process.
- Reads / writes: reads the in-memory pool list (loaded from `versePools.v1` at init) and settings; resolves the pool's rules against `canon.json`. The curated pool is rebuilt from `curated-references.json` each call.
- State move: none.

## Reference is drawn from the shuffle bag

- Comes after: Active pool is looked up.
- Does: takes the deck, the pool references the enabled translations have, from the last draw when the pool id, its rules and the translations are unchanged, and otherwise resolves the pool and builds it again. Loads the stored round (`versePoolShuffleBag.v2`), or, when none is stored, continues the bag a released version left (`versePoolShuffleBag.v1`) in its order. Starts a new round, a fresh shuffle of the deck, when the fingerprint (pool id plus deck keys) or the length differs or the round is used up. Passes over the cached verse's reference when another is left, deals the next entry and saves the round.
- Runs as: `VerseProvider` actor.
- Reads / writes: reads and writes the round under `v2` in App Group defaults, else standard defaults; reads `v1` only while `v2` is absent and never writes it. The round is the deal order packed in base64 plus how many are dealt, about 83 KB for a whole-Bible pool.
- State move: the round's dealt count goes up by one, or a new round replaces it.

## Reference is resolved in the translation

- Comes after: Reference is drawn from the shuffle bag.
- Does: looks the key up in the chosen translation's bundled file (decoded and indexed once per process, under a lock) and builds a `Verse` with the translation's own book name. On a miss it draws again, up to six draws in total.
- Runs as: `VerseProvider` actor.
- Reads / writes: reads `Translations/<id>.json` from the bundle; each retry also advances the bag.
- State move: bag shrinks once per retry.

## Curated fallback pick

- Comes after: the active pool resolves to nothing, or six draws missed in the translation, or the bag returned nothing.
- Does: `TranslationCatalog.randomVerse` picks uniformly from the curated list, retrying up to ten times to avoid the cached verse's reference in any translation (found as the curated reference whose text in the cached verse's translation is that verse) and up to five times per pick on a translation miss. If the curated list or the translation file is unavailable, returns a hardcoded John 3:16 in WEB.
- Runs as: `VerseProvider` actor.
- Reads / writes: reads bundled curated list and translation file. Does not touch the bag.
- State move: none.

## Verse is cached

- Comes after: a verse was chosen by either path.
- Does: writes the verse with the current time as `fetchedAt`, then returns it to the caller.
- Runs as: `VerseProvider` actor.
- Reads / writes: writes the cached verse to App Group defaults, else standard defaults.
- State move: cached verse replaced.
