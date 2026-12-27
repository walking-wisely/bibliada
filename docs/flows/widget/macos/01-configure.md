---

covers:

- Widget/BibliadaWidgetBundle.swift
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

## Instance placed

- Comes after: the person adds the widget.
- Does: the widget is a `StaticConfiguration` of kind `com.bibliada.verse-widget`, so WidgetKit offers no options for it: nothing about a placed widget can be changed outside the app. A widget placed by a released version keeps its kind and follows the app from its next timeline; the options it stored are not read.
- Runs as: WidgetKit host.
- Reads / writes: none of ours.
- State move: a widget instance exists; its look and schedule come from the app's settings.

## Configuration snapshot

- Comes after: Instance placed, or the gallery asks for a preview.
- Does: `snapshot(for:in:)` reads the app's settings without reloading the store, then shows the cached verse (`VerseCache`), or a random curated verse in the settings translation if none is cached.
- Runs as: widget extension.
- Reads / writes: reads App Group defaults through `SettingsStore` (first access only) and `VerseCache`; writes the `SettingsStore` probe key on first access.
- State move: none intended.
