# App-start flow graph v2: pass 1 (flow skeleton)

Draft for the owner. A redo of pass 1, written from `../app-start/README.md`, the owner's rulings and
the previous draft in `../graph/`, not from the code. Column names follow the spec's `facts.sql`.
`../graph/` is left as it was.

Owner rulings applied: `as:start_visible` (2 s) depends on `as:env_cpu` and `as:env_resources`; the 8
ends of the app-start and login flows keep their ids and descriptions; every invariant has an
`invariant_node` row for each step in its scope.

## Files

| File | Rows | What it holds |
|---|---|---|
| `node.tsv` | 34 | 28 steps (5 planned) and 6 actors. No state, party or resource nodes: they belong to pass 2a, and no control edge needs a party |
| `actor.tsv` | 6 | person, macOS, local attacker, the widget as other process, time, foreign or stale state |
| `edge.tsv` | 35 | control edges only: `then`, `on_fail`, `starts` |
| `flow.tsv` | 5 | app start, login opt-in, reopen, quit, window close |
| `flow_step.tsv` | 28 | the walk of each flow; every step is in exactly one flow |
| `flow_end.tsv` | 16 | named ends, each on a step of its flow |
| `assumption.tsv` | 19 | 1 owner target, 2 owner facts, 7 facts from the README, 1 commitment, 8 planned targets |
| `assumption_dep.tsv` | 2 | the 2 s target rests on the two environment facts |
| `assumes.tsv` | 53 | step to assumption |
| `invariant.tsv` | 6 | the README's six invariants, no others |
| `invariant_node.tsv` | 93 | every invariant against every step in its scope |
| `gap.tsv` | 15 | questions for the owner, all `needs_owner` |

## Draft defaults and conflicts

None of these is an owner ruling. Rows that carry one say `draft-default` in `node.reason`,
`assumption.origin`, or at the start of `flow_end.descr`.

| # | Default | Where |
|---|---|---|
| a1 | Each "Decided, not yet built" item is a planned target (`planned = 1`, origin `draft-default`) | `as:welcome_login_button`, `as:login_approval_shown`, `as:keep_cached_verse`, `as:reopen_opens_settings`, `as:cmdq_closes_window`, `as:pool_launch_starts_first`, `as:unreadable_backed_up`, `as:menu_language_live` |
| a2 | New planned steps for decided items | `step:start.settings_backup`, `step:start.refresh_due`, `step:start.pool_handoff`, `step:login.open_login_items`, `step:reopen.open_settings` |
| a3 | Conflict: the step table draws a fresh verse every launch; the decided list keeps the cached verse until its interval passes. Modelled the decided target: `refresh_due` decides, `fresh_verse` runs only when due | `step:start.refresh_due`, `step:start.fresh_verse` |
| a4 | Conflict: the step table starts the full interval from launch; under a3 the next refresh follows the cached verse. Modelled the target, asked in gap 04 | `step:start.schedule` |
| a5 | Conflict: the step table drops Command-Q with a local monitor; the decided list has it close the front window. Modelled the target | `step:start.menus`, `step:window.close_request` |
| a6 | Conflict: today the toggle shows on when approval is needed; the decided list shows it off with an "Open Login Items..." button. Modelled the target | `step:login.show_result`, end `needs_approval` |
| a7 | The first-launch button is a second way into the login flow, not a separate step | `step:login.choose`, `step:start.welcome` |
| a8 | New flow `flow:reopen` for "opening the app while it runs opens Settings", with ends `settings_opened` and `settings_raised` | `flow:reopen` |
| a9 | New flow `flow:quit`: Quit from the menu bar item, also started by macOS at log out. One end, `quit` (gap 13) | `flow:quit` |
| a10 | New flow `flow:window_close`: close button, Command-W or Command-Q; ends `nothing_to_close`, `dock_kept`, `dock_gone` | `flow:window_close` |
| a11 | A failed first-launch flag write is end `welcome_may_repeat`, not an invariant (gap 02) | `flow_end` |
| a12 | Invariant 5 ("while the app runs ...") is system level, so it covers every step of all five flows. The other four app-start invariants stay on `flow:app_start`, invariant 4 on `flow:login_opt_in` | `inv:app.findable` |
| a13 | The approved ends moved to the steps that now decide them: `later_launch_ok` to `first_launch_check`, `ok_on_defaults` to the planned `settings_backup`, `first_launch_ok` to `write_flag`, the four login ends to `show_result`. Ids and descriptions are unchanged | `flow_end.tsv` |
| a14 | Added end `login_items_opened` for the planned button | `flow:login_opt_in` |
| a15 | The flag is written after the welcome window opens, and the pool hand-over sits before the first-launch check (gaps 03, 09) | `flow_step.tsv` |
| a16 | Actors follow the spec's five lenses: the README's unsandboxed process is the local attacker, the widget is the other process. The README's foreign or stale state is a sixth actor | `actor.tsv` |
| a17 | The README's "Accepted" item (flag stored apart from settings) is a commitment, `as:flag_apart`. Its `satisfies` row is not written: this pass has no `satisfies.tsv` | `assumption.tsv` |
| a18 | `gap.pass` is `2a` because the schema allows only `2a` and `2b` | `gap.tsv` |

Not modelled: "the main menu changes language at once" concerns a language change while the app runs,
which none of these flows covers (gap 15).

## Gaps

| Id | Kind | Subject | Question |
|---|---|---|---|
| 01 | other | `flow:app_start` | `ok_on_defaults` and `ok_on_app_copy` sit on steps the walk passes through and combine with first or later launch. Keep, or split into combined ends? |
| 02 | other | `step:start.write_flag` | A failed flag write lets the welcome window open again later. Acceptable under invariant 3, or a failure to handle? |
| 03 | vague_purpose | `step:start.write_flag` | Is the flag written before or after the welcome window opens? |
| 04 | vague_purpose | `step:start.schedule` | Next refresh when the cached verse's interval runs out, or a full interval after launch? |
| 05 | other | `step:start.fresh_verse` | No branch for a draw that yields no verse (empty or unreadable pool, missing translation) |
| 06 | other | `step:start.refresh_due` | Is a cached verse in a translation no longer chosen due for refresh? |
| 07 | other | `inv:start.verse_shown` | Which step keeps a macOS data-access prompt away at start, or is it accepted? |
| 08 | other | `step:start.fresh_verse` | Is the shuffle bag something the person set? May an unreadable bag be overwritten? |
| 09 | vague_purpose | `step:start.pool_handoff` | Hand-over before or after the first-launch window? |
| 10 | uncovered_invariant | `inv:login.opt_in` | Its flow scope leaves out `step:start.welcome`, which offers the login button. System level? |
| 11 | other | `step:login.show_result` | No step reads the status again after a change in System Settings, so the toggle can go stale |
| 12 | vague_purpose | `step:quit.choose` | Where does Quit sit (popover button or status item menu), and does it exist today? |
| 13 | other | `flow:quit` | One end. Can a quit be refused or delayed? |
| 14 | other | `step:window.close_request` | Is the desktop card one of the app's own windows (Command-Q, Dock icon)? |
| 15 | other | `as:menu_language_live` | The decided menu-language item belongs to no flow here |

Three steps have only `none` rows, so the owner is asked which invariant covers them:
`step:reopen.request`, `step:quit.terminate`, `step:window.close`.

## Pass 2a

The state, party and resource inventory, written from `../app-start/README.md`, the pass 1 rows,
`../../compatibility.md` (which the intent links for the upgrade promise) and questions (a) and (b) of
`../graph/pass2-questions.md`. No code was read. No `intends` rows: those are pass 2b.

New files: `state_home.tsv` (11), `state_value.tsv` (45), `invariant_ref.tsv` (21), `outside_use.tsv`
(10). Appended: 22 nodes, 1 assumption (`as:widget_sees_group_only`, draft-default), 7 gaps.

| Kind | Nodes |
|---|---|
| state (11, 1 planned) | `settings_group`, `settings_app`, `pools_group`, `pools_app`, `verse_cache_group`, `verse_cache_app`, `shuffle_bag_group`, `shuffle_bag_app`, `first_launch_flag`, `login_item`, `unreadable_backup` (planned) |
| party (9) | `launchd`, `login_item_service`, `system_settings_login_items`, `app_group`, `widgetkit`, `menu_bar`, `dock`, `screen_layout`, `network` |
| resource (2) | `curated_verses`, `translations` |

Settings, pools, verse cache and shuffle bag are each two nodes, one in the App Group and one in the
app's own copy, because the widget reads only the group copy (end `ok_on_app_copy`) and the two copies
can differ (gap 16). The first-launch flag is one node: it is always in the app's own preferences. The
widget stays `actor:other_process` as the reader in `outside_use`; `party:widgetkit` is the macOS
service the reload request goes to, so there is no second widget node.

Draft-default guesses (marked in `node.reason`, `state_value.descr` or `outside_use.reason`):

| Guess | Where |
|---|---|
| Each item has a group node and an app-copy node | the 8 `_group` and `_app` states |
| The draw time of the cached verse is part of the verse cache, not its own state | `verse_cache_*` (gap 18) |
| The card's place is part of settings | `settings_*` (gap 22) |
| The backup and the "Settings says so" notice are one planned node, stored where is not decided | `state:unreadable_backup` (gap 17) |
| The person, or a newer build, reads the backup | `outside_use` |
| Translation text is shipped in the bundle | `resource:translations` (gap 21) |
| `party:network` exists as the subject of the offline invariant; no step should touch it | `inv:start.offline` |
| System Settings Login Items is not planned; only the app opening it is | `party:system_settings_login_items` |
| A shuffle bag can be readable yet belong to another pool | `state_value` `other` |
| Owners: the person for settings and pools (their flows are outside these five), `fresh_verse` for cache and bag, `write_flag` for the flag, macOS for the login item | `state_home.tsv` |

Not added: a node for the launch-time menu language (gap 19); `provides` rows for widget writes
(gap 20); the shuffle bag as a `keeps_settings` subject (gap 08 asks); `registry_fact` rows, as no
`intends` text exists yet to map.

New gaps, all kind `other` (the gate's `close-gaps` set them to `needs_owner`):

| Id | Subject | Question |
|---|---|---|
| 16 | `state:settings_app` | Which copy wins when the group is granted or refused again, and is either copied into the other? |
| 17 | `state:unreadable_backup` | Where and how many backups, does the notice read the backup or a marker, when is it cleared? |
| 18 | `state:verse_cache_group` | Is the cached verse's draw time stored with it, apart, or only in memory? |
| 19 | `step:start.menus` | Is the launch-time language a setting, macOS's per-app language, or the system language? |
| 20 | `actor:other_process` | Which states does the widget write? |
| 21 | `resource:curated_verses` | Is the curated list also a pool; is every offered translation shipped? |
| 22 | `state:settings_group` | Is the card's place kept in settings or elsewhere? |

Gate after pass 2a: `unreferenced_invariant` 6 to 0, `unhomed_state` 0, `wrong_kind` 0. `uncovered_ref`
went from 0 to 168 because no step has effect edges until pass 2b writes `intends`; the offline
invariant's `party:network` rows are expected to stay and need an owner waiver or a role change, as
`model.md` describes for a prohibition.

## Checks run

Loaded into SQLite with `PRAGMA foreign_keys=ON` and the spec's `facts.sql`, `.import --skip 1` in
tab mode: no CHECK or FK errors, `unplaced` and `unmade` empty, every step in one flow, every end on a
step of its flow and reachable from the first step, every step either continues in its walk or carries
an end, no `none` row without a reason.
