# A verse pool is imported or exported: macOS

Product page: [../README.md](../README.md).

Moves one pool between the app and a file or the clipboard. Import adds a new pool to the
shared store; export writes a file the person names. All in the app process on the main
thread; the widget sees an import only through the store.

```
Import… ──NSOpenPanel──┐
Finder open ──hook─────┼─> read bytes ─> .bibliadapool? ─yes─> PoolDocument.decode ─┐
From clipboard ────────┘                    └─no──> PoolTextFormat.read ───────────┤
                                                                                   v
                              validate (canon, translation) ─0 verses─> refuse     |
                                         └─> VersePoolStore.add ─> report  <────────┘
Export… ─> NSSavePanel ─> JSON rules | resolved verse list ─> write file
```

## Steps

- [Receive](01-receive.md): Pick a file to import, Open a pool file from outside the app, Take
  text from the clipboard.
- [Add](02-add.md): Read a pool document, Read a plain-text list, Validate and add the pool,
  Report the outcome.
- [Export](03-export.md): Export a pool.

Failure modes are listed with pool building: [../../pool-build/macos/failures.md](../../pool-build/macos/failures.md).

## Out of scope

Building and editing pools, choosing the active pool and how the widget draws from it: see
`pool-build` and the verse flows.

## Not read

`ReferenceParser` beyond `parse`, `parseOne` and `displayString` signatures; `BibleCanon`,
`TranslationCatalog` storage and the translation JSON; `PoolIOLoc` message texts; the rest of
`VersesSettingsTab`; `SettingsStore`; the widget's reload of the pool store;
`docs/verse-pool-*.md`. Nothing was built or run, so the entitlement question on the product
page is unanswered.
