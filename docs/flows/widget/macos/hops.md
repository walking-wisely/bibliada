# Hops

## App asks WidgetKit to reload

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Kind string `com.bibliada.verse-widget` is the same in `AppState` and `VerseWidget` | Reload requested | two literals, no shared constant | none |
| App calls reload after every verse change of its own | widget staying close to the app | `AppState.performRefresh` | none |

## App and widget share the App Group defaults

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Both processes resolve the same suite name from their signatures | Settings resolved, First verse drawn | `AppGroup.suiteName`, entitlements of both targets | none |
| Both decode the settings blob the app wrote, including older schemas | Settings resolved | `StoredSettings` decoder, compiled into both targets from `Shared/` | none |
| Widget sees the pools the app last saved | First verse drawn | nobody: the widget never calls `VersePoolStore.reload()` | none |
| App and widget draw from one shuffle bag with the same fingerprint | First verse drawn | `ShuffleBag.fingerprint` (stable FNV-1a) | `scripts/smoke/run.sh` covers `advance` only |
| Writes by one process are visible to the other on next read | Settings resolved, First verse drawn | `cfprefsd` | none |

## Widget extension to WidgetKit

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Timeline has at least one entry, dates ascending | Entry advanced | `WidgetTimeline.build` | `Tests/Widget/WidgetTimelineTests.swift` |
| The next timeline is asked for after the last entry, never at once | Reload requested | `WidgetTimeline.reloadDate` | `Tests/Widget/WidgetTimelineTests.swift` |
| Each entry is self-contained (verse plus settings) so rendering reads no store | Card drawn | `VerseEntry` | none |
| A placed widget's stored theme name and frequency raw value keep meaning the same choice | Settings resolved | `ThemeEntity`, `FrequencyOption`, `docs/compatibility.md` | `Tests/Widget/VerseWidgetConfigurationTests.swift` |

## Extension reads its own bundle

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Translation JSON and `curated-references.json` are in the extension bundle | First verse drawn, Rotation filled, Gallery placeholder | `project.yml` adds `Shared/` to the widget target | none |
| Every curated reference exists in every bundled translation | Rotation filled | `scripts/generate_curated_references.py` at generation time | none at build |
