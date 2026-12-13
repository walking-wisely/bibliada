---

covers:

- Widget/BibliadaWidgetBundle.swift
- Widget/VerseWidgetConfiguration.swift
- Widget/VerseTimelineProvider.swift
- Widget/Info.plist
- Widget/BibliadaWidget.entitlements

---

# Configure

## Gallery placeholder

- Comes after: the person opens the widget gallery, or WidgetKit needs a redacted loading view.
- Does: `placeholder(in:)` returns one entry: a random curated verse in WEB with `AppSettings.default`.
- Runs as: widget extension (sandboxed XPC), the logged-in user.
- Reads / writes: bundled `curated-references.json` and `web.json`; writes nothing.
- State move: none.

## Instance configured

- Comes after: the person adds the widget or chooses Edit Widget.
- Does: WidgetKit shows `VerseWidgetConfigurationIntent`: Theme (`ThemeEntity`, default "Match the app", list built from `GradientTheme.presets` at query time), Change verse every (`FrequencyOption`, default "Match the app"), Show verse reference (default true).
- Runs as: WidgetKit host for the UI; widget extension for `ThemeEntityQuery`.
- Reads / writes: WidgetKit stores the chosen intent per instance; our code writes nothing.
- State move: per-instance intent saved by WidgetKit.

## Configuration snapshot

- Comes after: Instance configured, or the gallery asks for a preview.
- Does: `snapshot(for:in:)` resolves effective settings without reloading the store, then shows the cached verse (`VerseCache`), or a random curated verse in the settings translation if none is cached.
- Runs as: widget extension.
- Reads / writes: reads App Group defaults through `SettingsStore` (first access only) and `VerseCache`; writes the `SettingsStore` probe key on first access.
- State move: none intended.
