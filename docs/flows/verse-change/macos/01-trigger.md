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
- Does: `AppState.start` calls `RefreshScheduler.schedule`. A draw is queued only when nothing is cached or the cached verse is at least one interval old; otherwise the cached verse stays and the timer is armed for what is left of the interval since its fetch. With the clock behind the cached fetch nothing is drawn and the timer is armed one interval. Then it applies the overlay and starts the settings poller.
- Runs as: app process, main actor; the draw runs on the `VerseProvider` actor.
- Reads / writes: as in the draw phase, when a draw is due.
- State move: cached verse and bag advance only when a draw is due.

## Scheduled timer fires

- Comes after: Timer is re-armed.
- Does: a `Task.sleep` ends that was armed for what was left of `refreshInterval` (1 to 1440 minutes, clamped) since the last fetch; if not replaced meanwhile, the task queues a draw behind any fetch in flight. When its turn comes the draw runs only if an interval has passed since the last fetch or the clock is behind it, so a timer behind a "New verse now" draws nothing. Then the task schedules again from the last fetch.
- Runs as: app process, main actor.
- Reads / writes: reads `refreshMinutes` from settings and the in-memory `lastFetchDate`.
- State move: cached verse and bag advance when the draw runs.

## Wake catch-up

- Comes after: the Mac wakes and the system posts `didWakeNotification`.
- Does: `RefreshScheduler.schedule`. If the time since the in-memory `lastFetchDate` is at least the interval, queues a catch-up that draws only if still due when its turn comes, and arms one interval; otherwise arms for what is left of the interval since the last fetch. A clock behind the last fetch draws nothing and arms one interval.
- Runs as: app process, main actor.
- Reads / writes: reads settings and in-memory `lastFetchDate`.
- State move: cached verse and bag advance when overdue.

## New verse now is clicked

- Comes after: the person clicks the button (or Cmd-N) in the menu bar popover, or the button on the desktop card.
- Does: `refreshNow` queues a draw behind any fetch in flight. Clicked again while an earlier "New verse now" still waits or draws, it joins that one: one verse, one widget reload, no bag entry spent for nothing. After a scheduled, wake or translation fetch it still queues a draw of its own. The draw stamps a new last fetch date, and the timer is re-armed one interval from it.
- Runs as: app process, main actor.
- Reads / writes: as in the draw phase.
- State move: cached verse and bag advance.

## Translation switch is noticed

- Comes after: `translationID` is written by the translation picker or by the "switch translation" confirmation when the interface language changes.
- Does: the settings poller, every 500 ms, compares the whole settings value with the last seen one; a changed `translationID` queues a draw, which re-arms the timer from its own fetch; a changed `refreshMinutes` arms the timer for what is left of the new interval since the last fetch, or queues a catch-up when nothing is left. A changed `activePoolID` triggers nothing here.
- Runs as: app process, main actor.
- Reads / writes: reads `SettingsStore.shared.settings` in memory.
- State move: cached verse and bag advance on a translation change.
