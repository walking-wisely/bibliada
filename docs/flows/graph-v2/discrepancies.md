# Graph versus code: noted, not applied

A code-reading agent compared the app-start steps with the Swift source after pass 3. These are claims from that read. Two were checked by reading the cited lines (R1, R10). None was run. The graph is unchanged. The indexer should reproduce or drop each one.

## Effects in the code that the graph does not record for the step

Paths are relative to the repo root.

| Step | Kind | What | Where |
|---|---|---|---|
| start.process | registers | file-open handler for `.bibliadapool` | App/AppDelegate.swift:22 |
| start.menus | reads | language setting | App/MainMenu.swift:15 |
| start.menus | registers | local Command-Q key monitor | App/AppDelegate.swift:15 |
| start.settings | writes, deletes | probe key in the App Group | Shared/SettingsStore.swift:189-191 |
| start.settings | writes, deletes | pool-store probe key | Shared/VersePoolStore.swift:108-110 |
| start.settings_backup (planned) | writes | unreadable settings are overwritten with defaults | Shared/SettingsStore.swift:221, 226 |
| start.first_verse | reads | translation id | App/AppState.swift:36 |
| start.first_verse | writes, deletes | verse-cache probe key | Shared/VerseCache.swift:24-26 |
| start.first_verse | observes | wake notification (recorded on start.schedule) | App/AppState.swift:40 |
| start.fresh_verse | reads | verse cache, settings | Shared/VerseProvider.swift:28-29 |
| start.fresh_verse | time | draw time stored | App/AppState.swift:70 |
| start.fresh_verse | writes, deletes | shuffle-bag probe key | Shared/ShuffleBag.swift:102-104 |
| start.schedule | reads, time | interval; 500 ms settings poll, under no step | App/AppState.swift:82, 121 |
| start.schedule | calls | poll triggers timer, overlay and refresh | App/AppState.swift:145-153 |
| start.card | reads, writes | settings; overlay frame after move | App/OverlayWindowController.swift:37, 279 |
| start.card | observes, time | app-activation and space-change; 0.4 s frame-save debounce | App/OverlayWindowController.swift:159, 181, 268 |
| start.menubar | reads, writes | pool store init; Settings window frame | App/MenuBarController.swift:118; App/SettingsWindowController.swift:68, 73 |
| login.register | writes | login item (recorded on login.choose) | App/LaunchAtLogin.swift:21-23 |

Also in code and recorded nowhere: pool-file import under `handleOpen` (Shared/PoolImportExport.swift:71, 91), and activation calls in the welcome step (App/SettingsWindowController.swift:111-112).

## Possible races

| | State | Claim |
|---|---|---|
| R1 | settings blob | the widget's `reload()` triggers `didSet`, which writes the old value back over a newer app write (checked by reading) |
| R2 | shuffle order | app and widget both load then save with no cross-process lock; the same verse can show twice |
| R3 | verse cache | last writer wins between app and widget |
| R4 | settings probe | fixed token: two processes probing together can make one treat the shared store as unusable |
| R5 | shuffle and pool probes | random token: a draw can load from one store and save to the other |
| R6 | verse draw | timer, wake and poll draws can overlap; two bag entries spent |
| R7 | cache versus display | a cancel after the cache save drops the verse before it is shown |
| R8 | first-launch flag | two processes could both read false; whether a second process starts is unknown |
| R9 | overlay frame | quitting inside the 0.4 s debounce loses the clamped frame |
| R10 | wake observer | registered on the default center, not the workspace center; if workspace notifications arrive only on the latter, the wake catch-up never runs (not tested) |

R1 to R5 are between flows and need the widget and timer flows modelled.

## Pass 5: what the code shows for the sampled pass 4 failures

Sample: 21 failures that break "verse shown" or "keeps settings", plus 6 planted false claims (all 6 refuted).
Result of the 21 by the code-reading challengers: 8 confirmed, 8 refuted, 5 doubtful. The lines below were read
by me in the worktree (the challengers' quotes all exist verbatim; 53 of 53).

| # | Where | What the code does |
|---|---|---|
| C1 | `App/AppState.swift:32` | at start the cached verse is shown whatever its translation, then `start()` draws a new verse straight away: the person sees one verse, then another |
| C2 | `Widget/VerseTimelineProvider.swift:55` | the widget draws its own verse through `nextVerse`; the popover's verse is not passed to it, so the two can differ |
| C3 | `Shared/SettingsStore.swift:207` | one store is chosen (group if the probe passes, else standard); the other is never read or merged |
| C4 | `Shared/SettingsStore.swift:214`, `:223` | settings that cannot be decoded become `.default`. In `reload()` that goes through `didSet`, so the defaults are written over the stored blob |
| C5 | `Shared/VersePoolStore.swift:41`, `:48`, `:121` | pools that cannot be decoded (newer build, corrupt, partial) become `[]`, and `reload()` writes `[]` over the stored data through `didSet`; a newer build's pools are lost, not skipped |
| C6 | `Shared/VerseProvider.swift:31`, `Shared/ShuffleBag.swift:120` | bag and cache are two separate writes with no lock or version; a denied group store drops the write silently |

C4 and C5 are the same mechanism as R1 and are worse than it: a read that fails is turned into a write of the empty value.
Neither was tested; both come from reading the lines.

Refuted by the code: "no verse is shown" (every fallback path returns a verse); a wrong widget kind in the reload
(the kind matches); the claim that the probe is a container-presence check (it is a write and read-back probe).

Doubtful, because they depend on the OS: a slow or locked container stalling the menu build (no timeout in the code, but
the OS behaviour is unknown); app and widget reading different stores when the group is denied once; two copies of the app
starting (the code has no single-instance guard, LaunchServices normally refuses a second launch); another process planting
the preferences domain; a pool-file open arriving during launch (the handler imports at once, no queue).

Two things were not measured: the planted claims named things that do not exist, which is the easy case; and four of
the six refutations came with no search evidence, so they rest on the agent's word and on my knowing they were false.
