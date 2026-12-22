---

covers:

- Widget/BibliadaWidgetBundle.swift
- Shared/Verses/VerseCardView.swift
- Shared/Settings/GradientTheme.swift
- Shared/Settings/GradientTheme+SwiftUI.swift

---

# Render

## Entry advanced

- Comes after: Timeline returned, when an entry's date arrives.
- Does: WidgetKit switches to the next entry without calling our code. Exact timing and whether it happens while the desktop is hidden or the Mac sleeps are the system's.
- Runs as: WidgetKit.
- Reads / writes: the stored timeline.
- State move: shown entry changes; nothing of ours is told.

## Card drawn

- Comes after: Entry advanced, or Timeline returned for the first entry.
- Does: `VerseWidgetEntryView` draws `VerseCardView` with the entry's verse and settings, background `theme.gradient` via `containerBackground`. The card applies the app's font, font scale, corner radius and opacity; the reference is shown upper-cased when enabled. Families: small, medium, large, extra large. Debug builds log the rendered size.
- Runs as: widget extension renders; WidgetKit archives and displays.
- Reads / writes: none beyond the entry; debug log under `com.bibliada.widget`.
- State move: none.
