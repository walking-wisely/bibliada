# Hops

## Settings control to store

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| A write replaces the whole `AppSettings`, and only the field the control owns differs | every other field's owner | SwiftUI `Binding` over `settingsStore.settings` | none |
| Values are within their documented ranges | `AppState` timer, `VerseCardView`, overlay frame clamp | each control's range; `IntField`/`InlineNumericField` clamp; `refreshInterval` clamps again | none |

## Store to App Group defaults

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| App and widget use the same suite name and key | widget | `AppGroup` and `SettingsStore` compiled into both targets from `Shared/` (`project.yml`) | none |
| The blob written can be read back, by older and newer builds | both processes | `StoredSettings` hand-written encoder and decoder with legacy keys | none |
| A write from one process is not lost to a later write from the other | the person | nobody: whole-blob last-writer-wins; the app never re-reads disk | none |

## App process to widget extension

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The widget shows the app's latest settings | the person | partly: only a verse change requests a reload; other changes wait for WidgetKit's own reload | none |
| The widget kind string matches | `AppState.performRefresh` | nobody: the literal `com.bibliada.verse-widget` is duplicated in `AppState` and `VerseWidget` | none |
| The app's "widgets can't read your settings" warning reflects the widget | the person | nobody: the probe tests the app process only | none |

## Store to app poller

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Every in-app change reaches the timer and card within about 500 ms | the person | `AppState.observeSettings` polling the in-memory value | none |
| Applying a stored frame does not fight a drag | the person | poller skips unchanged ticks; overlay skips while interacting | none |
