# A verse pool is built and chosen

Draft for the owner. Not approved.

## Invariants

1. The verses the app and the widget show come only from the pool the Verses tab marks active.
2. A pool contains exactly the verses its rules say, applied in the order shown, the later rule
   winning, in whatever translation and UI language the pool is read.
3. A change the person makes to a pool or to the choice of pool is kept across quit, relaunch and
   restart, and is never undone or lost without the person deleting it.
4. Curated always exists, never changes, and is what the app falls back to; any fallback is
   visible to the person.
5. A reference the person types or picks is either added as meant or reported as not added;
   nothing is dropped or changed in silence.
6. Building and choosing pools works fully offline and sends nothing off the device.

## Attackers

- **Another program running as the same user** can rewrite `versePools.v1`, the settings blob
  and the shuffle bag in the shared defaults. In scope only for what it makes the app do
  (crash, hang, show verses from outside the pool); keeping it out is not promised.
- **Whoever can tamper with a shipped artifact**: `canon.json`, `curated-references.json`, the
  translation corpora. In scope through the signed and notarized bundle only.

Out of scope: a local administrator; the network and hostile servers (this flow makes no
network call); a hostile pool file (the import flow); the person themselves.

## Steps by OS

| Step | macOS |
| ---- | ----- |
| List pools with counts and the active mark | Settings > Verses list |
| Create, duplicate, delete a pool | tab buttons; Curated only duplicable |
| Choose the active pool | circle on a row writes `activePoolID` |
| Edit a pool's rules | separate editor window: omnibar, browser, search, rule table |
| Check the result | live count, warnings at 0 and under 10, random preview |
| Add or exclude the shown verse | popover and card right-click menus |
| Pool takes effect | next draw in the app; widget reads pools once per process |

## Open questions

- Choosing or editing the active pool leaves the current verse on screen until the next timer
  tick. Intended?
- Choosing a pool that resolves to no verses silently shows Curated as active, while the stored
  choice stays the empty pool. Intended, or should it refuse or explain?
- The widget never reloads pools, and 23 of its 24 timeline entries come from Curated, not the
  active pool. Intended for now?
- "Add current verse" and "Exclude this verse" do nothing, with no message, when the shown
  reference does not reparse. Acceptable?
- Rule deletion has no undo and every keystroke saves. Acceptable?
- "Add all results" adds at most 500 search hits. Should the cap be shown?
- Empty or duplicate pool names, and "copy" in English under the Ukrainian UI. Intended?
