---

covers:

- Widget/VerseTimelineProvider.swift
- Widget/WidgetTimeline.swift
- Widget/WidgetStores.swift
- Widget/VerseWidgetConfiguration.swift
- Shared/Settings/SettingsStore.swift
- Shared/Settings/AppSettings.swift
- Shared/Platform/SharedDefaults.swift
- Shared/Verses/RefreshTiming.swift
- Shared/Verses/VerseProvider.swift
- Shared/Verses/Pools/VersePoolStore.swift
- Shared/Verses/ShuffleBag.swift
- Shared/Verses/VerseCache.swift
- Shared/Translations/TranslationCatalog.swift
- App/Refresh/AppState.swift

---

# Timeline

## Reload requested

- Comes after: the previous timeline's `.after` date passes, the app calls `WidgetCenter.reloadTimelines(ofKind:)` after each of its own verse changes, or the instance is added or reconfigured.
- Does: WidgetKit wakes or reuses the extension process and calls `timeline(for:in:)` for one instance. How often it does so is decided by the system budget.
- Runs as: WidgetKit (chronod), then the widget extension.
- Reads / writes: none of ours.
- State move: none.

## Settings resolved

- Comes after: Reload requested.
- Does: `SettingsStore.shared.reload()` re-reads the App Group settings blob (or `AppSettings.default` if missing or undecodable); then the instance's Theme, Show reference and, unless "Match the app", frequency are laid over it. A theme name no longer in the presets falls back to the app theme. Interval is `widgetFrequency.interval`, floored at 60 s; the app's `refreshMinutes` rounds down to hourly, 3, 6, 12 h or daily.
- Runs as: widget extension, main actor.
- Reads / writes: reads the settings key in the App Group suite, or `UserDefaults.standard` of the extension if the round-trip probe failed at first access.
- State move: in-memory `SettingsStore.settings` replaced; reading writes nothing.

## First verse drawn

- Comes after: Settings resolved.
- Does: `WidgetTimeline.build` keeps the cached verse when it is in the translation a draw would use (the settings translation, or the default one when that is not bundled) and less than one interval old by `RefreshTiming` (also when the clock is behind its fetch); otherwise `VerseProvider.nextVerse` reads the last cached reference, takes the active pool from `VersePoolStore.shared` (not reloaded here; loaded once per process), draws a reference from the shared shuffle bag, resolves it in the settings translation, falls back to a random curated verse after six gaps, and saves it to `VerseCache`.
- Runs as: widget extension, `VerseProvider` actor plus main actor for the pool store.
- Reads / writes: reads pools and shuffle bag; writes shuffle bag state and `VerseCache` in the App Group (or extension-local defaults).
- State move: none when the cached verse is kept; otherwise the bag's round deals one more entry (or a new round starts) and the cached verse becomes this one.

## Rotation filled

- Comes after: First verse drawn.
- Does: `WidgetTimeline.build` makes up to 24 entries, `max(1, min(24, 86400 / interval))`, the first dated now and the rest at each refresh after it, counted from the last fetch: one interval after a draw made now, what is left of the interval after a kept verse, one interval from now when the clock is behind. Entries after the first come from the curated set in the first verse's translation, shuffled in memory, minus the first verse; not from the active pool and not through the shuffle bag.
- Runs as: widget extension.
- Reads / writes: bundled translation file and `curated-references.json`.
- State move: none persisted.

## Timeline returned

- Comes after: Rotation filled.
- Does: returns the entries with policy `.after(the refresh after the last entry)`, one interval after the last entry when there are several, the first refresh after now when there is one; each entry carries the full resolved settings.
- Runs as: widget extension to WidgetKit.
- Reads / writes: WidgetKit keeps the timeline.
- State move: instance's stored timeline replaced.
