# Hops

## Main actor to VerseProvider actor

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `nextVerse` always returns a verse, never throws or blocks on the network | `AppState.performRefresh`, the widget's timeline | `VerseProvider.pick` fallback chain, `TranslationCatalog.hardcodedFallback` | none |
| A second "New verse now" while one waits or fetches joins it, so one verse is drawn, shown and reloaded | `AppState.refreshNow` | `isManualRefreshPending`; no refresh is cancelled, and every draw that begins is applied | `AppStateTests` |

## VerseProvider actor to main actor (pool lookup)

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `activePool` never returns a pool that resolves to nothing | `VerseProvider.pick`, `ShuffleBag.advance` | `VersePoolStore.activePool` | `scripts/smoke/pool-smoke.swift` (not read) |
| The pool list in memory matches what the editor last saved | `VersePoolStore.activePool` in the app | same process writes and reads; the widget calls `reload` | none |

## App process to App Group defaults (shared with the widget)

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| One bag is shared by app and widget, so neither repeats what the other drew | `ShuffleBag` doc, menu bar and widget | load-pop-save with no lock across processes | `advance` only, via the smoke script (not read) |
| The cached verse is the one the app is showing | widget `snapshot`, `nextVerse` avoid-previous, `AppState.init` | last writer wins, app or widget | none |
| Both processes resolve the same domain | every shared read | each process's own probe | none |

## App to WidgetKit to widget process

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| After a change, the widget shows the new verse | the person, comparing menu bar and widget | the widget keeps the cached verse while it is not due and is in the chosen translation (`RefreshTiming.needsNewVerse`); WidgetKit still budgets reloads | `RefreshTimingTests` |

## Code to bundled resources

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Every curated reference exists in every bundled translation | `TranslationCatalog.randomVerse`, `curatedVerses` | `scripts/generate_curated_references.py` at generation time | none at runtime |
| Each `BundledTranslations.all` id has a `Translations/<id lowercased>.json` | translation lookups | hand-kept list | none |

## System wake notification to AppState

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| An overdue interval is caught up on wake, and otherwise the timer is armed for what is left since the last fetch | Wake catch-up | `RefreshScheduler.schedule` against the in-memory `lastFetchDate` | `RefreshSchedulerTests`, `AppStateTests` |
