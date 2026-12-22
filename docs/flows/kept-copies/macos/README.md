# Unreadable stored data is kept, shown, saved or discarded: macOS

Product flow: [../README.md](../README.md). Traced from `fe6af77` by reading code on 2026-12-23;
nothing was built or run.

## Purpose

The person learns that Bibliada could not read part of what it stored, sees what it did instead,
and either keeps a file of the stored value, removes it, or leaves it for later. All of it runs in
the app process on the main actor; the widget takes no part.

## Diagram

```
launch ─> KeptCopies.init ─refresh─> 4 stores: KeptCopy.find (backup key, else own key read in part)
                                 └─> saved marks (keptCopiesSaved, standard defaults) ─> notices
  +0.5 s ─> settings or pools notice not yet alerted ─> NSAlert: Save a Copy… | Discard… | Later
Settings shown ─refresh─> General: settings line; Verses: pools, verse, shuffle order lines
Save a Copy… ─> NSSavePanel ─cancel─> (alert again | nothing)
                    └─> write bytes or XML plist ─fail─> reason alert ─> (alert again | nothing)
                              └─> mark fingerprint ─> refresh
Discard… ─> confirm ─cancel─> (alert again | nothing)
              └─> store.discardUnreadable… ─> delete backup key; own key rewritten or removed ─> refresh
```

## Steps

1. [Find](01-find.md): Kept copies read
2. [Tell](02-tell.md): Launch alert asked; Settings line shown
3. [Save](03-save.md): Save destination chosen; Copy written to file; Copy marked saved
4. [Discard](04-discard.md): Discard confirmed; Kept copy removed

Also: [states.md](states.md), [hops.md](hops.md). The graph rows of this flow are
`flow:kept_copies` and the `step:kept.*` nodes in `../../graph-v2/`.

## Out of scope

How a store comes to keep a copy (its first lossy rewrite, in the settings, pool, verse and draw
flows) and how it reads its value: `docs/compatibility.md` and the stores' own flows. The App Group
probe is in `app-start`.

## Not read

`StoredSettings` and the pool list salvage beyond `read`; `ShuffleBag.round(continuing:)`;
`MainMenu`, `MenuBarController` and `SettingsView` beyond the kept-copy lines; the widget. The
save panel's behaviour in the shipped sandbox was not observed; see `hops.md`.
