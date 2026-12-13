# The verse changes, macOS

The app replaces the verse it shows with another one from the active pool, in the chosen translation, on a timer, on wake when overdue, at launch, on "New verse now" and when the translation changes, and asks WidgetKit to follow.

```
trigger (launch | timer | wake | button | translation)
  -> AppState.refreshNow / armTimer
  -> VerseProvider.nextVerse
       activePool -> ShuffleBag.draw -> TranslationCatalog.verse
       (else curated random pick, else hardcoded verse)
       -> VerseCache.save
  -> AppState.verse -> popover, overlay card
  -> WidgetCenter.reloadTimelines -> widget draws its own verse
```

## Steps

- [Trigger](01-trigger.md): Launch shows the cached verse; Launch refresh; Scheduled timer fires; Wake catch-up; New verse now is clicked; Translation switch is noticed.
- [Draw](02-draw.md): Previous reference is read; Active pool is looked up; Reference is drawn from the shuffle bag; Reference is resolved in the translation; Curated fallback pick; Verse is cached.
- [Publish](03-publish.md): Shown verse is replaced; Overlay card is redrawn; Widget reload is requested; Timer is re-armed.

Also: [states](states.md), [hops](hops.md).

## Out of scope

The widget's own timeline beyond its first draw (flow "A widget shows and rotates verses"), building and choosing pools, settings persistence, the overlay window itself.

## Not read

`BibleCanon.swift`, `canon.json`, the contents of the translation JSON files and `curated-references.json`, `VersePool.swift` beyond `curated`, `OverlayWindowController.swift` beyond `applyVerseChange`, the full `SettingsView.swift`, `TranslationPickerView.swift`, `ReferenceParser.swift`, `scripts/smoke/`, `scripts/generate_*.py`. Nothing was built or run; branch `dev` at `bb2fc1d`.
