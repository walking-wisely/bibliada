---

covers:

- App/AppState.swift
- Widget/BibliadaWidgetBundle.swift
- Widget/VerseTimelineProvider.swift
- Widget/VerseWidgetConfiguration.swift
- Shared/SettingsStore.swift
- Shared/VerseCardView.swift

---

# Reach the widget

## WidgetKit is asked to reload

- Comes after: any app verse change (timer, wake catch-up, "New verse now", translation change); nothing else
- Does: `WidgetCenter.reloadTimelines(ofKind: "com.bibliada.verse-widget")`. A change of theme, font, opacity, corner radius, text size, pool or refresh minutes does not call it; the widget picks those up at its next reload, whenever that comes
- Runs as: app process, then the system's widget host
- Reads / writes: none
- State move: a timeline reload is requested; macOS decides when it runs

## The widget re-reads the store

- Comes after: WidgetKit runs `timeline(for:in:)` (on request, at the end of the last timeline, or on its own budget)
- Does: `SettingsStore.shared.reload()` reads and decodes the blob; assigning it fires `didSet`, so the widget writes the same blob straight back. `snapshot` does not reload and uses whatever the extension last read
- Runs as: widget extension process, sandboxed, main actor
- Reads / writes: reads, then rewrites, the settings blob in its own chosen domain
- State move: widget's in-memory settings = disk, or `AppSettings.default` if it cannot decode; that default is then written to disk

## Per-widget options are laid over

- Comes after: The widget re-reads the store
- Does: theme: "Match the app" or a preset (an unknown preset name falls back to the app theme); reference: always the widget's own option, the app's toggle never reaches it; frequency: the widget's own option or, on "Match the app", refresh minutes rounded down to hourly, 3, 6, 12 h or daily. Font, text size, opacity, corner radius, translation and active pool come from the app
- Runs as: widget extension process
- Reads / writes: the instance's intent configuration, held by WidgetKit
- State move: per-entry settings fixed

## The timeline is built

- Comes after: Per-widget options are laid over
- Does: draws the first verse from the active pool in the chosen translation (writing the verse cache and shuffle bag), then up to 23 more from the curated list in the same translation, spaced at the widget interval; reload policy is after the last entry. The placeholder uses `AppSettings.default`
- Runs as: widget extension process
- Reads / writes: verse cache and shuffle bag in the shared domain
- State move: every entry carries the settings of this moment until the next reload

## The entry is rendered

- Comes after: The timeline is built
- Does: `VerseCardView` draws theme gradient, text colour, font (system design or family by name), text size, reference, corner radius and opacity; WidgetKit sets size and shape, `overlayFrame` is not used. The widget's gallery and option labels are English literals and do not follow the app's language
- Runs as: system widget host
- Reads / writes: none
- State move: what the person sees on the desktop widget
