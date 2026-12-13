---

covers:

- App/main.swift
- App/AppDelegate.swift
- App/AppState.swift
- App/MenuBarController.swift
- App/OverlayCardView.swift
- App/SettingsView.swift
- App/VersesSettingsTab.swift
- Shared/AppSettings.swift
- Shared/SettingsStore.swift

---

# Trigger

## Launch shows the cached verse

- Comes after: the process starts; `AppDelegate.applicationDidFinishLaunching` first touches `AppState.shared`.
- Does: `AppState.init` loads the cached verse and its `fetchedAt` as `verse` and `lastFetchDate`. With no cache it takes `VerseProvider.bundledRandom` in the chosen translation from the curated list and sets `lastFetchDate` to the distant past. Registers for `NSWorkspace.didWakeNotification`.
- Runs as: app process, logged-in user, main actor.
- Reads / writes: reads the cached verse (App Group defaults, else standard defaults) and settings; reads bundled `curated-references.json` and a translation file when there is no cache.
- State move: none persisted; in-memory verse set.

## Launch refresh

- Comes after: Launch shows the cached verse.
- Does: `AppState.start` calls `refreshNow`, so every launch draws a new verse whatever the time since the last one, then arms the timer, applies the overlay and starts the settings poller.
- Runs as: app process, main actor; the draw runs on the `VerseProvider` actor.
- Reads / writes: as in the draw phase.
- State move: cached verse and bag advance.

## Scheduled timer fires

- Comes after: Timer is re-armed.
- Does: a `Task.sleep` of `refreshInterval` (1 to 1440 minutes, clamped) ends; if not cancelled, the task awaits a draw and then re-arms itself.
- Runs as: app process, main actor.
- Reads / writes: reads `refreshMinutes` from settings at arm time.
- State move: cached verse and bag advance.

## Wake catch-up

- Comes after: the Mac wakes and the system posts `didWakeNotification`.
- Does: if the time since the in-memory `lastFetchDate` is at least the interval, calls `refreshNow`; in all cases re-arms the timer a full interval from now.
- Runs as: app process, main actor.
- Reads / writes: reads settings and in-memory `lastFetchDate`.
- State move: cached verse and bag advance when overdue.

## New verse now is clicked

- Comes after: the person clicks the button (or Cmd-N) in the menu bar popover, or the button on the desktop card.
- Does: `refreshNow` cancels any in-flight manual draw and starts a new one. It does not touch the scheduled timer.
- Runs as: app process, main actor.
- Reads / writes: as in the draw phase.
- State move: cached verse and bag advance.

## Translation switch is noticed

- Comes after: `translationID` is written by the translation picker or by the "switch translation" confirmation when the interface language changes.
- Does: the settings poller, every 500 ms, compares the whole settings value with the last seen one; a changed `translationID` calls `refreshNow`, a changed `refreshMinutes` re-arms the timer. A changed `activePoolID` triggers nothing here.
- Runs as: app process, main actor.
- Reads / writes: reads `SettingsStore.shared.settings` in memory.
- State move: cached verse and bag advance on a translation change.
