# States

Each defaults item lives in the App Group suite when the process's write-read probe succeeds, else in that process's own standard defaults. App and widget probe separately, so they can end up in different domains.

| Thing | States | Who moves it | Does anything notice |
| --- | --- | --- | --- |
| Cached verse (`VerseCache`) | absent; valid; undecodable; in a translation other than the current one; written by the widget, not the app | `VerseProvider.nextVerse` in app and widget | absent or undecodable: the app falls back to a curated pick silently. A stale translation is shown at launch until the launch draw lands |
| Shuffle bag (`ShuffleBagStore`: round under `versePoolShuffleBag.v2`, released bag under `v1` read only while `v2` is absent) | absent; matches the active pool; fingerprint stale (pool switched or edited); used up; undecodable; written by the other process mid-draw | each draw, in app and widget | stale, empty, absent or undecodable all reshuffle silently. Nothing notices a lost update between processes |
| Settings blob | `translationID`, `refreshMinutes`, `activePoolID` as stored; unknown translation id; unknown pool id; absent (defaults) | Settings window; read here only | unknown pool id: curated pool used silently. Unknown translation id: every lookup misses and the curated fallback ends at the hardcoded WEB verse |
| Pools blob (`versePools.v1`) | absent; valid; undecodable; active pool resolves to nothing | pool editor flows; read here only | undecodable reads as no pools; empty active pool falls back to curated. Neither is shown to the person |
| App Group domain | usable; denied (unsigned or unentitled build) | build and signing | `SettingsStore.isShared` reports it for settings only; cache and bag fall back silently |
| Bundled translation files and curated list | present; missing; undecodable | the build | nothing at runtime; a missing curated list empties the curated pool and leads to the hardcoded verse |
| Widget timeline | current; stale until WidgetKit honours a reload | WidgetKit, on the app's request or its own schedule | no |

In memory only, lost on quit: `AppState.verse`, `lastFetchDate`, the timer task, the manual draw task, the poller's last-seen settings.
