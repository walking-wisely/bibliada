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
| state (11, 1 planned) | `settings_shared`, `settings_app_private`, `pools_shared`, `pools_app_private`, `verse_cache_shared`, `verse_cache_app_private`, `shuffle_bag_shared`, `shuffle_bag_app_private`, `first_launch_flag`, `login_item`, `unreadable_backup` (planned) |
| party (9) | `launchd`, `login_item_service`, `system_settings_login_items`, `app_group`, `widgetkit`, `menu_bar`, `dock`, `screen_layout`, `network` |
| resource (2) | `curated_verses`, `translations` |

Settings, pools, verse cache and shuffle bag are each two nodes, one `_shared` (the App Group copy, used by app and widget)
and one `_app_private` (the app's own fallback), because the widget reads only the shared copy (end `ok_on_app_copy`) and the two copies
can differ (gap 16). The first-launch flag is one node: it is always in the app's own preferences. The
widget stays `actor:other_process` as the reader in `outside_use`; `party:widgetkit` is the macOS
service the reload request goes to, so there is no second widget node.

Draft-default guesses (marked in `node.reason`, `state_value.descr` or `outside_use.reason`):

| Guess | Where |
|---|---|
| Each item has a shared node and an app-private node | the 8 `_shared` and `_app_private` states |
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
| 16 | `state:settings_app_private` | Which copy wins when the group is granted or refused again, and is either copied into the other? |
| 17 | `state:unreadable_backup` | Where and how many backups, does the notice read the backup or a marker, when is it cleared? |
| 18 | `state:verse_cache_shared` | Is the cached verse's draw time stored with it, apart, or only in memory? |
| 19 | `step:start.menus` | Is the launch-time language a setting, macOS's per-app language, or the system language? |
| 20 | `actor:other_process` | Which states does the widget write? |
| 21 | `resource:curated_verses` | Is the curated list also a pool; is every offered translation shipped? |
| 22 | `state:settings_shared` | Is the card's place kept in settings or elsewhere? |

Gate after pass 2a: `unreferenced_invariant` 6 to 0, `unhomed_state` 0, `wrong_kind` 0. `uncovered_ref`
went from 0 to 168 because no step has effect edges until pass 2b writes `intends`; the offline
invariant's `party:network` rows are expected to stay and need an owner waiver or a role change, as
`model.md` describes for a prohibition.

## Checks run

Loaded into SQLite with `PRAGMA foreign_keys=ON` and the spec's `facts.sql`, `.import --skip 1` in
tab mode: no CHECK or FK errors, `unplaced` and `unmade` empty, every step in one flow, every end on a
step of its flow and reachable from the first step, every step either continues in its walk or carries
an end, no `none` row without a reason.

## Pass 2b

Node contracts in `intends.tsv` (80 rows), written from the step names and purposes, the control
edges, the invariants and the pass 2a inventory. No code was read. Every effect row names a node from
`node.tsv`; `shows` rows that name something with no node (a window, the toggle) keep a plain label
and give no edge. Ten gap rows were appended (`gap:2b.01` to `gap:2b.10`).

### Rows per step

| Step | Rows | Effects |
|---|---|---|
| `start.process` | 3 | trigger input `opened pool file`, passes it on; shows no Dock icon |
| `start.settings` | 6 | probes `party:app_group`; reads both settings stores; outputs `settings`, `chosen store`, `unreadable stored settings` |
| `start.settings_backup` (planned) | 3 | takes the unreadable settings; writes `state:unreadable_backup`; outputs default `settings` |
| `start.menus` | 1 | registers the main menu with `party:menu_bar` |
| `start.first_verse` | 8 | reads both verse caches, `curated_verses`, `translations`; outputs `verse`, `cached verse` |
| `start.refresh_due` (planned) | 3 | inputs `cached verse`, `settings`; reads the clock |
| `start.fresh_verse` | 13 | reads both pools, reads and writes both shuffle bags, writes both verse caches, reads `translations`; outputs `verse`, `cached verse` |
| `start.widget_reload` | 1 | calls `party:widgetkit` |
| `start.schedule` | 4 | inputs `cached verse`, `settings`; timer and wake |
| `start.card` | 4 | inputs `settings`, `verse`; reads `party:screen_layout`; shows the card |
| `start.menubar` | 3 | input `verse`; shows the status item; takes the person's click |
| `start.pool_handoff` (planned) | 2 | input `opened pool file`; outputs it to the pool import flow |
| `start.first_launch_check` | 1 | reads the flag |
| `start.welcome` | 3 | 0.3 s delay; shows Settings on About and the Dock icon |
| `start.write_flag` | 1 | writes the flag |
| `login.choose` | 2 | trigger input `login choice`, passes it on |
| `login.register` | 3 | input `login choice`; calls the login item service; outputs `register error` |
| `login.read_status` | 3 | calls the service; reads `state:login_item`; outputs `login status` |
| `login.show_result` | 4 | inputs `login status`, `register error`; shows the toggle and the button |
| `login.open_login_items` (planned) | 2 | takes the click; calls `party:system_settings_login_items` |
| `quit.choose` | 1 | takes Quit from `party:menu_bar` |
| `quit.terminate` | 1 | the status item goes away |
| `reopen.request` | 1 | observes the reopen event from `party:launchd` |
| `reopen.open_settings` (planned) | 2 | shows Settings and the Dock icon |
| `window.close_request` | 2 | takes the close; outputs `front own window` |
| `window.close` | 2 | input `front own window`; the window closes |
| `window.last_check` | 0 | a decision on the app's open windows, which is not a node |
| `window.dock_hidden` | 1 | the Dock icon goes away |

Settings and the verse travel as inputs: one step reads each store and later steps take what it
outputs, so each fact has one source. When a step reads "the group copy or the app copy", both nodes
are listed; which one is used is the `chosen store` input, which the rows cannot express as a branch.

### Trigger inputs that need an owner waiver

| Check | Subject | Why |
|---|---|---|
| `unproduced_input` | `flow:app_start\|step:start.process\|opened pool file` | the file arrives with the launch from LaunchServices; no step produces it |
| `unproduced_input` | `flow:login_opt_in\|step:login.choose\|login choice` | the person's on or off comes with the trigger |

### Gate

| Check | Before 2b | After 2b |
|---|---|---|
| `uncovered_ref` | 168 | 138 |
| `unproduced_input` | 0 | 2 |
| `free_target`, `unread_state`, `unwritten_state`, `unplaced`, `unreferenced_invariant`, `unhomed_state` | 0 | 0 |
| `gap` (open or `needs_owner`) | 22 | 32 |
| total open | 190 | 172 |

The 138 `uncovered_ref` rows stay open: no row could close them without stating an effect the step's
purpose does not have. By invariant, with the gap that asks the owner:

| Invariant | Rows | Reason | Gap |
|---|---|---|---|
| `inv:start.verse_shown` | 78 | steps that take settings and the verse as inputs, and steps that preserve it by not delaying or asking | `2b.04`, `2b.05` |
| `inv:start.keeps_settings` | 25 | kept by not writing; a prohibition | `2b.02` |
| `inv:app.findable` | 13 | must not hide the status item or add a Dock icon; a prohibition | `2b.06` |
| `inv:login.opt_in` | 11 | choice and status pass as inputs; register changes the item through the service | `2b.07`, `2b.08` |
| `inv:start.offline` | 9 | no step may touch `party:network` | `2b.01` |
| `inv:start.welcome_once` | 2 | welcome runs on the check's branch; settings_backup opens no window | `2b.09` |

### New gaps

| Id | Subject | Question |
|---|---|---|
| 2b.01 | `inv:start.offline` | Waive the nine network rows or change the roles |
| 2b.02 | `inv:start.keeps_settings` | Waive the 25 not-writing rows, or which step should read a store again |
| 2b.03 | `step:start.settings_backup` | Only settings has a branch to the backup; who sets aside an unreadable pool, cache or bag? |
| 2b.04 | `inv:start.verse_shown` | Should `uncovered_ref` accept an input an earlier read produced, or waive? |
| 2b.05 | `inv:start.verse_shown` | Waive the steps that preserve by not delaying or asking, or narrow the refs |
| 2b.06 | `inv:app.findable` | Waive the steps that must not hide the item or add a Dock icon |
| 2b.07 | `inv:login.opt_in` | Waive or narrow the login refs |
| 2b.08 | `step:login.register` | Should asking a party to change a state be a `writes` on it? |
| 2b.09 | `inv:start.welcome_once` | Waive, or make welcome's role `preserves` |
| 2b.10 | `step:start.schedule` | Add a party for sleep and wake notifications, or keep `actor:time` |

### Guesses and rows that may be padding

| Row | Doubt |
|---|---|
| `start.process shows party:dock` | The purpose says "without a Dock icon"; with an `LSUIElement` key the step may make no call at all |
| `start.menus registers party:menu_bar` | The main menu is taken to live in the macOS menu bar party, next to the status item |
| `start.first_verse` and `start.fresh_verse` `reads resource:translations` | Assumes verse text comes from the shipped translations (gap:2a.21) |
| `start.menubar takes_input actor:person` | The click comes later; kept because "either click opens the popover" is the step's purpose |
| `start.welcome time actor:time` | The 0.3 s delay is in the purpose; little for pass 3 to ask |
| `quit.choose takes_input party:menu_bar` | Also covers the `inv:app.findable` ref; kept because the step is defined as taking Quit there |
| `quit.terminate shows party:menu_bar` | No check needs it; the purpose says the status item goes away |
| `login.read_status` both `calls` the service and `reads state:login_item`, while `login.register` only calls it | The read is the step's own data; the write belongs to the service (gap 2b.08) |
| `start.schedule observes wake` from `actor:time` | No party node for the notification (gap 2b.10) |
| `start.first_verse` has no `shows party:menu_bar` | It fills the popover before the status item exists; `start.menubar` shows it |
| `start.menus` has no input for the launch-time language | Not known where it comes from (gap:2a.19) |

The page was rendered with `flowgraph page` to a scratch file; it is not committed.

## Settings flow (`flow:settings_change`)

Written from the code at `fe6af77` (App/Settings, Shared/Settings, Shared/Platform, App/Refresh, App/Overlay,
Widget), not from `../settings/`, whose trace predates the store split. Every row is claimed; the owner has
answered nothing yet.

| Table | Rows | What |
|---|---|---|
| `node.tsv` | 22 | 18 steps `step:settings.*`; states `settings_kept`, `settings_widget_own`, `widget_config`, `widget_timeline` |
| `flow.tsv`, `flow_step.tsv`, `edge.tsv`, `flow_end.tsv` | 1, 18, 22, 7 | the walk, app side then widget side |
| `invariant.tsv` | 8 | `inv:settings.*`, all drafts; each is asked in `gap:settings.01` to `.08` |
| `invariant_node.tsv`, `invariant_ref.tsv` | 144, 14 | every invariant against every step |
| `intends.tsv`, `state_home.tsv`, `state_value.tsv`, `outside_use.tsv` | 70, 4, 10, 2 | contracts and the new states |
| `question.tsv`, `pruned.tsv` | 586 + 18, 1884 | catalog questions, and 18 owner questions `q:owner:settings.*` |
| `answer.tsv` | 586 | one per catalog question |
| `failure.tsv` | 66 | 51 open, 15 handled and pinned by tests in `handled_by` |
| `assumption.tsv` | 25 | per-step targets `as:settings.<step>.aN` |
| `verdict.tsv` | 677 | answers, failures and assumptions, all `claimed` |
| `gap.tsv`, `clarification.tsv`, `clarification_option.tsv` | 18, 18, 51 | the owner questions, status `unanswered`, cards `card:setNN` in round 4, the recommended option marked |

The catalog predicates were applied by hand: `control` is a step that takes input, shows or calls;
`boundary or foreign_state` one that reads, writes, shows or calls a state or party, or takes input; `races`
the four steps where app and widget touch the same state (`persist`, `widget_read`, `translation_fetch`,
`widget_timeline`). Answers come from three walkers and a breaker, and a verifier checked the serious failures,
the eight breaker routes, and a sample of handled and n/a answers. One breaker route was refuted and left out: a
dragged card's frame is saved as soon as the drag ends. Mechanisms that start with `(untested)` are theories.
Two failures were observed with a script copying `NumericInput`, and carry `observed`.

`inv:settings.usable` is an eighth draft, over the skill's seven, because twelve accessibility and language
findings break no other invariant; `gap:settings.08` recommends making it app-wide instead.

## Release flows

Written from the code on 2026-12-23 (`release.yml`, `ci.yml`, `scripts/release.sh`, `build.sh`,
`project.yml`, both entitlements files, both `Info.plist` files, the export options and
`scripts/generate_*.py`), with `../release/README.md` and `../release/macos/` as the step list.
Nothing was built, signed or run; repository facts come from read-only `gh` queries. The owner was not
available: every invariant is a draft and every owner question is a `needs_owner` gap with a
recommended option and its reason.

| Flow | Steps | Ends |
|---|---|---|
| `flow:release` | 24 `step:rel.*`: three triggers, runner setup, `release.sh` stages, publish, cleanup | `published`, `not_published`, `by_hand_built`, `by_hand_refused`, `by_hand_failed` |
| `flow:release_app_store` | 5 `step:as.*`, by hand only | `uploaded`, `pkg_kept`, `refused` |
| `flow:ci_checks` | 4 `step:ci.*`, the three jobs drawn in order | `reported`, `cancelled` |
| `flow:resources_regen` | 1 `step:gen.regenerate` | `regenerated` |

New nodes: 5 actors for the release attackers (`repo_writer`, `third_party_code`, `public_reader`,
`owner`, `network_attacker`), 9 parties, 3 resources and 19 states. The app's actors are kept for
the catalog's own actor tags; a failure names the release actor that fits in `failure.actor`.

Draft invariants (11): `inv:rel.signed_notarized`, `inv:rel.owner_chose`, `inv:rel.one_commit`,
`inv:rel.secrets_contained`, `inv:rel.entitlements`, `inv:rel.checksums`,
`inv:rel.right_to_distribute` (the release README's seven), `inv:as.entitlements_match`,
`inv:as.owner_uploads`, `inv:ci.checks_run`, `inv:gen.indexes_match`. Each has an approval gap,
`gap:2a.rel01` to `gap:2a.rel11`; the README's open questions and the supply chain questions are
`gap:2a.rel12` to `gap:2a.rel24`. The two system invariants get `none` rows for every release step.

Pass 3 was generated with the tool's `generate` on these steps only (1338 questions, 3320 pruned);
the gate is not green, so the tool's own command would have refused. Six walkers answered every
question (276 failures, 587 handled, 475 n/a), a breaker that saw only the invariants, the attackers
and the code added 19 free failures (`fl:free:*`), and a verifier checked 35 findings and 35 answers.
Its corrections are in the rows: one finding changed to n/a, one narrowed, nine answers changed and three reasons rewritten,
and `ci.yml` is on `dev` (without the test job), not only on feature branches. Every row is
`claimed`, set by the runner; every failure is `open`.

Rows marked `draft-default`: the 14 `as:rel.*` and `as:ci.*` assumptions and
`state:generated_indexes`. Not modelled: `build.sh` (local install, publishes nothing),
`regenerate_verses.py`, `docs/publishing/`.
