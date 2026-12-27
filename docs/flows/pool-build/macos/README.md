# A verse pool is built and chosen: macOS

The person makes named sets of verses from rules (include or exclude a book, chapter, span or
verse), and picks which set the app draws from. Pools live in App Group defaults beside the
settings; Curated is built in, read-only, and the fallback.

```
Settings > Verses ──create/duplicate/delete/choose──▶ VersePoolStore ──▶ versePools.v1
      │                                                    ▲                  │
      └─Edit…─▶ editor window: omnibar, browse, search, ───┘                  │
                rule table, count and preview                                 │
popover / card menu ─add or exclude shown verse───────────┘                  │
settings blob: activePoolID ──▶ next draw (app) ◀──────────────────────────────┤
                                widget timeline (pools read once per process) ◀┘
```

## Steps

1. [Pool list](01-pool-list.md): Open the Verses tab, Create a pool, Duplicate a pool, Delete a pool, Choose the active pool.
2. [Editor](02-editor.md): Open the editor, Rename the pool, Add by reference, Add by browsing, Add by search, Edit the rule table, Watch the count and preview.
3. [In context](03-in-context.md): Add the shown verse to a pool, Exclude the shown verse.
4. [Take effect](04-take-effect.md): Resolve the active pool at the next draw, Widget reads the pools.

Also [states](states.md), [hops](hops.md) and [failure modes](failures.md), which also covers pool exchange.

## Out of scope

Import and export (own flow). How the draw and the shuffle bag behave beyond picking up the pool
("The verse changes"), and the widget timeline ("A widget shows and rotates verses").

## Not read

Tests and `scripts/smoke/`; `scripts/generate_canon.py` and the content of `canon.json` and
`curated-references.json`; `Localization.swift`, `PoolLoc` and `PoolBrowserLoc` strings beyond
names; `SettingsWindowController` beyond its activation note; `TranslationCatalog` internals
beyond `verse`, `randomVerse` and the curated list; `docs/*.md`. Nothing was built or run;
everything here is code-read.
