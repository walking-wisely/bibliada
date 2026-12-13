---

covers:

- App/AppState.swift
- App/OverlayWindowController.swift
- App/MenuBarController.swift
- Widget/VerseTimelineProvider.swift

---

# Publish

## Shown verse is replaced

- Comes after: Verse is cached.
- Does: back on the main actor, drops the result if the task was cancelled; otherwise sets `AppState.verse` and `lastFetchDate`. The popover's card observes `verse` and redraws.
- Runs as: app process, main actor.
- Reads / writes: in-memory only.
- State move: none persisted.

## Overlay card is redrawn

- Comes after: Shown verse is replaced.
- Does: if the overlay controller exists, replaces the card's root view with the new verse and current settings, leaving frame and appearance alone.
- Runs as: app process, main actor.
- Reads / writes: reads settings in memory.
- State move: none persisted.

## Widget reload is requested

- Comes after: Overlay card is redrawn.
- Does: asks WidgetKit to reload timelines of kind `com.bibliada.verse-widget`. When the system grants it, the widget process calls `nextVerse` itself, which draws another reference from the same bag and overwrites the cached verse, then fills later entries from the curated list.
- Runs as: app process sends; the widget extension process runs the timeline when the system decides.
- Reads / writes: none from the app side.
- State move: none from the app side; the widget's own draw moves the bag and the cached verse.

## Timer is re-armed

- Comes after: a scheduled draw finished, a wake was handled, or `refreshMinutes` changed.
- Does: cancels the sleeping task and starts a new one for the current interval. A manual or launch draw does not re-arm.
- Runs as: app process, main actor.
- Reads / writes: reads `refreshMinutes`.
- State move: in-memory task replaced.
