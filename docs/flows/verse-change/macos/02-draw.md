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
- Does: loads the cached verse's display reference ("John 3:16") to avoid repeating it. Only the curated fallback pick uses it.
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
- Does: resolves the pool again, loads the persisted bag, reshuffles all resolved references when the fingerprint (pool id plus resolved keys) differs or the bag is empty, pops one key, and saves the rest.
- Runs as: `VerseProvider` actor.
- Reads / writes: reads and writes the bag in App Group defaults, else standard defaults; the domain is probed by a write-read round trip on every access.
- State move: bag `remaining` shrinks by one, or is replaced by a fresh shuffle.

## Reference is resolved in the translation

- Comes after: Reference is drawn from the shuffle bag.
- Does: looks the key up in the chosen translation's bundled file (decoded and indexed once per process, under a lock) and builds a `Verse` with the translation's own book name. On a miss it draws again, up to six draws in total.
- Runs as: `VerseProvider` actor.
- Reads / writes: reads `Translations/<id>.json` from the bundle; each retry also advances the bag.
- State move: bag shrinks once per retry.

## Curated fallback pick

- Comes after: the active pool resolves to nothing, or six draws missed in the translation, or the bag returned nothing.
- Does: `TranslationCatalog.randomVerse` picks uniformly from the curated list, retrying up to ten times to avoid the previous reference and up to five times per pick on a translation miss. If the curated list or the translation file is unavailable, returns a hardcoded John 3:16 in WEB.
- Runs as: `VerseProvider` actor.
- Reads / writes: reads bundled curated list and translation file. Does not touch the bag.
- State move: none.

## Verse is cached

- Comes after: a verse was chosen by either path.
- Does: writes the verse with the current time as `fetchedAt`, then returns it to the caller.
- Runs as: `VerseProvider` actor.
- Reads / writes: writes the cached verse to App Group defaults, else standard defaults.
- State move: cached verse replaced.
