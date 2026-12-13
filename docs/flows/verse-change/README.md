# The verse changes

Draft for the owner. Not approved.

## Invariants

1. A change always shows a real verse with its reference: never blank, never an error.
2. The verse shown is in the translation the person chose.
3. The verse comes from the pool the person chose, and no verse in it comes up again until every verse in it has.
4. While the Mac is awake the verse changes once per chosen interval; after sleep it changes at once if the interval has passed; "New verse now" changes it at once.
5. The menu bar popover, the desktop card and the widget agree on which verse is current.
6. Choosing a verse needs no network and sends nothing off the Mac.

## Attackers

- **Another app running as the same user** can rewrite the App Group or app defaults (cached verse, bag, pools, settings) and so choose what text is shown. Relevant because the text is presented as Scripture.
- **A crafted pool file** the person opens: its import is another flow, but what it stores is drawn from here.
- **The person by mistake**: odd intervals, deleting the active pool, switching translation or pool mid-cycle.

Out of scope: administrator or root, physical access, a modified app bundle (code signing and notarization belong to the release flow), the network (this flow makes no requests), Apple's WidgetKit scheduling.

## Steps by OS

| Step | macOS |
| --- | --- |
| Trigger | launch, `Task.sleep` timer, `didWakeNotification`, popover or card button, settings poller on translation change |
| Pick the pool | `VersePoolStore.activePool`, curated when unset, unknown or empty |
| Draw without repeats | `ShuffleBag` persisted in App Group defaults, shared with the widget |
| Resolve text | bundled translation JSON via `TranslationCatalog` |
| Fallback | curated random pick, then hardcoded John 3:16 (WEB) |
| Remember | `VerseCache` in App Group defaults |
| Show | `AppState.verse`, overlay `applyVerseChange`, `WidgetCenter.reloadTimelines` |

## Open questions

- Every launch draws a new verse at once, even if the interval has not passed. Intended?
- "New verse now" does not reset the timer, so a scheduled change can follow seconds later. Intended?
- Choosing another pool, or editing or excluding from the active one, does not change the shown verse until the next trigger. Intended?
- The widget reload makes the widget draw its own verse from the shared bag, so the widget and the menu bar show different verses and each app change uses two bag entries. Which surface is meant to lead?
- When the pool's verses are missing in the translation, or the bag fails, the fallback shows a curated verse outside the chosen pool. Should it say so?
- The last resort is John 3:16 in WEB, even when Kulish is chosen. Acceptable?
- A reshuffle can deal the verse just shown first, so it repeats across a cycle boundary. Intended?
