# States

Everything below lives in one `UserDefaults` suite: the App Group `<team>.group.com.bibliada.shared` when the round-trip probe succeeds, otherwise the process's own `UserDefaults.standard`. The app and the extension each choose separately.

| Thing | States | Who moves it | Anything notices |
| --- | --- | --- | --- |
| Settings blob (`SettingsStore` key) | absent; current; older schema (migrated on decode); undecodable | app writes on every change; widget rewrites the same value on reload | Undecodable reads as `AppSettings.default` silently, in both processes. App shows a warning only when its own probe fails |
| Pools (`versePools.v1`) | absent; current; undecodable; active id names a deleted or empty pool | app | Undecodable reads as no pools; unknown id falls back to curated. Widget process keeps the copy it loaded first |
| Shuffle bag (round under `versePoolShuffleBag.v2`; released bag under `v1` read only while `v2` is absent) | absent; matches active pool; stale fingerprint (reshuffle); used up (reshuffle) | app and widget, each draw | none |
| Cached verse (`VerseCache`) | absent; set by app; set by widget | app and widget, each draw | none; the app uses it only to avoid repeats |
| Probe keys | absent; left behind if a process dies between set and remove | each process at first access of each store | none |
| Options stored by a released version for a placed widget | absent; present, from an older release | nobody: not read, not written | none; the widget follows the app |
| Stored timeline per instance | fresh; past its last entry, awaiting reload; reload deferred by budget | WidgetKit | none of ours |
| Extension process | not running; running with loaded `VersePoolStore` and `SettingsStore` singletons | WidgetKit | none |
