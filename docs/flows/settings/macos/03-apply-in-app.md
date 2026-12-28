---

covers:

- App/AppState.swift
- App/OverlayWindowController.swift
- App/MenuBarController.swift
- App/MainMenu.swift
- Shared/VerseCardView.swift

---

# Apply in the app

## Views redraw from the observed store

- Comes after: The store persists on every write
- Does: SwiftUI views that read the `@Observable` store (Settings tabs, the Appearance preview, the menu bar popover card) redraw with the new value
- Runs as: app process, main thread
- Reads / writes: in-memory settings
- State move: none persisted; the app menu is rebuilt in the new language at once; the Settings window title is built from `language` only when created or shown, so it does not follow a language change at once

## The app poller notices a change

- Comes after: up to 500 ms after a write
- Does: compares the whole `AppSettings` to the last seen value; on a difference: refresh minutes changed → The timer is re-armed; `overlayEnabled` changed → card shown or hidden; translation changed → The translation change fetches a new verse; always hands the settings to the card, moving it only when the stored frame changed and no drag or live resize is in progress
- Runs as: app process, a main-actor task for the life of the process
- Reads / writes: in-memory settings only; never re-reads disk
- State move: card restyled, shown or hidden; position lock applied

## The timer is re-armed

- Comes after: The app poller notices a change (refresh minutes)
- Does: replaces the sleeping refresh task with one armed for what is left of the new interval (`refreshInterval`, clamped 1 min to 24 h) since the last fetch; when that much has already passed, queues a catch-up behind any fetch in flight, which draws only if still due when its turn comes
- Runs as: app process, main-actor task
- Reads / writes: none
- State move: next scheduled verse change moves to the last fetch + the new interval, or to now when that has passed

## The translation change fetches a new verse

- Comes after: The app poller notices a change (translation)
- Does: queues a draw behind any fetch in flight, draws the next verse from the active pool in the new translation, caches it, updates the card, asks WidgetKit to reload `com.bibliada.verse-widget` and re-arms the timer one interval from this fetch
- Runs as: app process
- Reads / writes: writes the verse cache and shuffle bag in the shared domain
- State move: shown verse changes; triggers WidgetKit is asked to reload
