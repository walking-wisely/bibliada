# Unreadable stored data is kept, shown, saved or discarded

When a store finds stored data it cannot read in full, or would lose part of on a rewrite, it
keeps that value unchanged (a kept copy). This flow tells the person of each kept copy, at launch
for settings and pools and in Settings for every kind, and lets them save it to a file or discard
it. Traced from the code at `fe6af77` (2026-12-23); nothing was built or run. The rules it follows
are in `docs/compatibility.md`, "Malformed JSON" and "Kept copies".

Draft from Phase 2. The owner was not available: every invariant below is a draft with a
recommended answer, recorded as a `needs_owner` gap in `../graph-v2/gap.tsv`.

## Invariants

1. A kept copy stays exactly as it was kept until the person confirms Discard. Showing it, saving
   it, cancelling, a failed save, Later and quitting never change or remove it.
2. While a copy of settings or pools is kept and not saved, every launch shows one alert for it
   that names what could not be read and what the app did. While any copy is kept and not saved,
   Settings shows a line for it.
3. Save a Copy either writes the kept value to the file the person picked (the stored bytes byte
   for byte, else its XML property list) or tells the person why it did not. Only a written file
   stops the telling.
4. Discard removes only the kept copy, and only after the person confirms. It never removes or
   rewrites data the person was not told of.
5. The alert, the confirmation and the Settings line are in the app's language (English or
   Ukrainian), every choice in them can be made with the keyboard and with VoiceOver, and neither
   Return nor Escape discards.
6. A kept copy leaves the app's preferences only into the file the person picked; nothing is sent
   off the device.

## Attackers

- **A stale or foreign state** left by an older or newer version or another Mac: the usual source
  of a kept copy. In scope.
- **Another program on the device**, run by the same user: it can write any property-list value
  under the store keys, the backup keys and `keptCopiesSaved`, of any size. In scope for what it
  can make the app hide, lose or freeze on.
- **The person**, cancelling, repeating or quitting at any point.

Out of scope: an administrator or root; a compromised macOS; the network (the app has no network
entitlement).

## Steps by OS

| Step | macOS |
| ---- | ----- |
| Kept copies read | `KeptCopies.refresh` over the four stores' `KeptCopy.find`, saved marks in standard defaults |
| Launch alert asked | `KeptCopyPanels.presentLaunchAlerts`, a modal `NSAlert` 0.5 s after launch |
| Settings line shown | `KeptCopySection` in the General and Verses tabs |
| Save destination chosen | `NSSavePanel` |
| Copy written to file | `Data.write(to:options: .atomic)` |
| Copy marked saved | `keptCopiesSaved` in standard defaults |
| Discard confirmed | `NSAlert` at launch, SwiftUI `confirmationDialog` in Settings |
| Kept copy removed | each store's `discardUnreadable…`, through `KeptCopy.discard` |

## Open questions

The questions for the owner, each with a recommended answer, are the `gap:2a.kc*` and
`gap:2b.kc*` rows of `../graph-v2/gap.tsv`. Failure modes are the `failure.tsv` rows on the
`step:kept.*` nodes.
