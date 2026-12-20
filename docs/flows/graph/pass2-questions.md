# Pass 2 questions

## (a) Edges the graph is missing
- step:start.first_verse reads state:settings: the verse must be in the person's chosen translation (inv:start.verse_shown), and the cache alone does not say which translation is current.
- step:start.schedule reads state:settings, if the refresh interval is a setting.
- step:start.card needs the verse to show: either an input from first_verse/fresh_verse or `reads state:verse_cache`.
- step:login.register reads state:login_item after the call, so the toggle shows what macOS will actually do (inv:login.opt_in, ends needs_approval and failed).
- No `shows`, `takes_input`, `observes`, `registers` or `time` edges exist at all. Every shows row (popover, card, status item, Settings window, toggle), the click on the status item, the wake observer and the timer are edge-less.
- step:start.schedule has no edge back to step:start.fresh_verse, so repeat refreshes and the wake catch-up are not in the graph.

## (b) States or parties that seem missing
- Bundled verse text and curated list (first_verse "random curated one", fresh_verse "active pool"). Read-only state or a resource node?
- The App Group store and the app's own copy are one node, state:settings. End ok_on_app_copy says they behave differently (the widget cannot see one). Two states?
- A marker that stored settings were unreadable, so Settings can "say so" (end ok_on_defaults). Where does it live?
- Time of the last refresh, needed for the wake catch-up to decide whether a verse is due.
- Launch-time language for the menus: a setting, the system locale, or a separate state?
- Screen layout for the card ("kept on a screen"): a party such as the window server?
- System Settings > Login Items as a party, for needs_approval ("points to Login Items").
- Where state:first_launch_flag and state:verse_cache live (group or app container) matters when the group is denied.
- No state_value rows exist yet; each persisted state needs absent/valid/legacy/undecodable/other.

## (c) Steps too vague for a firm contract
- step:start.process: does it intend anything besides coming up, such as starting without a Dock icon (inv:start.findable)?
- step:start.fresh_verse: is a new verse drawn on every launch, replacing the one first_verse just showed? What does "reload requested" depend on?
- step:start.schedule: where the interval comes from, and what "catch-up" compares against.
- step:start.card: does "kept on a screen" move the card without writing the new place back? Writing it would touch state:settings, which keeps_settings may forbid.
- step:start.menus: what the quit key is (a key equivalent in a hidden main menu?), and how the menus matter for a menu-bar app.
- invariant_node refers to a "card flow" that is not in flow.tsv.

## (d) Invariant needs no contract covers
- inv:start.findable: quitting from the menu bar needs a quit control in the popover or a menu. No step owns it. I put `shows quit control` on menubar as a guess.
- inv:start.findable: "a Dock icon only while one of its own windows is open" needs the icon to go away when the window closes. No step or flow covers closing the welcome window.
- inv:start.welcome_once: if the flag write fails (group denied, sandbox), the welcome window repeats on every launch. No contract says where the flag is written or what happens when the write fails.
- inv:start.keeps_settings: fresh_verse writes state:shuffle_bag. If the stored bag cannot be read, does overwriting it count as overwriting "stored data the app cannot read"?
- inv:login.opt_in: if the person changes Login Items in System Settings while the app runs, the toggle goes stale. No step observes that.
- inv:start.verse_shown "no question asked": no contract forbids a dialog, for example a sandbox or group-access prompt.
- inv:start.offline: covered only by the absence of network effects. No contract names the widget call as staying on the device.
