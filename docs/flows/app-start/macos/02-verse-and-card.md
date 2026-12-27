---

covers:

- App/AppState.swift
- App/OverlayWindowController.swift
- Shared/VerseCache.swift
- Shared/VerseProvider.swift
- Shared/VersePoolStore.swift

---

# Verse and card

## First verse is loaded

- Comes after: Main menu is built (`applicationDidFinishLaunching` touches `AppState.shared`).
- Does: reads the cached verse from the App Group (or app defaults on a failed probe). With a cache, shows that verse and its fetch time; without, picks a random curated verse in the stored translation and sets the last fetch time to the distant past. Subscribes to system wake.
- Runs as: main thread.
- Reads / writes: the cached-verse blob (read), a probe key (write and delete).
- State move: none persisted.

## Launch refresh replaces the verse

- Comes after: First verse is loaded (`AppState.start`).
- Does: starts an async refresh only when nothing is cached or the cached verse is at least one interval old; a cached verse that is younger, or dated after now, stays. The refresh draws from the active pool through the shuffle bag, saves the result to the verse cache, updates the card and asks WidgetKit to reload the verse widget's timelines.
- Runs as: main-actor task; `VerseProvider` actor for the draw.
- Reads / writes: verse cache (read, write), pools and shuffle-bag state, settings (read); WidgetKit reload request.
- State move: verse cache: new verse, `fetchedAt` = now.

## Refresh timer is armed

- Comes after: Launch refresh replaces the verse, or the cached verse is kept.
- Does: sleeps for what is left of the refresh interval (clamped `refreshMinutes`) since the last fetch, one interval when the clock is behind it, then refreshes and schedules again from the last fetch. Every later fetch re-arms it the same way.
- Runs as: main-actor task.
- Reads / writes: settings (read).
- State move: none persisted.

## Desktop card appears

- Comes after: Refresh timer is armed.
- Does: if `overlayEnabled` (default true), creates the overlay panel at the stored frame clamped to a visible screen, applies the position lock, orders it to the back and makes it opaque. The clamped frame is not written back. If disabled, nothing is created.
- Runs as: main thread.
- Reads / writes: settings (read).
- State move: none persisted at launch.

## Settings polling starts

- Comes after: Desktop card appears.
- Does: every 500 ms compares settings in memory with the last copy and re-arms the timer, shows or hides the card, refreshes on a translation change, and applies appearance.
- Runs as: main-actor task, for the life of the process.
- Reads / writes: settings in memory only.
- State move: none persisted.
