# A widget shows and rotates verses

Draft from Phase 2, awaiting the owner's approval.

## Invariants

1. A placed widget always shows a whole, real verse with its correct reference, in the translation the person chose; never an empty card, an error, or text attributed to the wrong place.
2. The verse changes about as often as the person set in the app, within what macOS allows, and keeps changing without the app open.
3. A widget has no settings of its own; a setting changes only in the app and every widget follows it.
4. Verses shown come from the pool the person chose.
5. The widget works fully offline and sends nothing off the device.
6. Nothing the widget does changes the app's settings, pools, or the verse the app shows.

## Attackers

- Another program running as the same user: can write the App Group defaults domain (settings, pools, cache, shuffle bag) and so choose what text the widget shows. In scope only as far as the widget must not crash or show non-verse text from shipped code paths; a same-user process is otherwise trusted by macOS and out of scope.
- Whoever can tamper with a shipped artifact: the bundled translation and curated-reference JSON, and the signed app bundle. In scope; the release flow owns signing.
- Out of scope: a hostile website or server and someone on the network (no network code or entitlement in the extension), a local administrator, physical access.

## Steps by OS

| Step | macOS |
| --- | --- |
| Offer a preview in the gallery | `placeholder(in:)`, curated WEB verse, default settings |
| Get the shared settings | `SettingsStore.reload()` from App Group defaults |
| Choose the first verse | `VerseProvider.nextVerse`, shared shuffle bag, writes `VerseCache` |
| Plan the next day | up to 24 curated entries at the resolved interval |
| Show and step | WidgetKit advances entries; `VerseCardView` draws |

## Open questions

- Only the first entry of each timeline comes from the active pool; the other 23 are curated verses. Intended?
- The widget never reloads pools, so a long-lived extension process keeps the pool list it first loaded. Intended?
- Every widget reload advances the shared shuffle bag and overwrites `VerseCache`; several widgets plus the app consume one bag. Is "app and widget agree" meant as same verse, or only same bag?
- The app reloads all widget timelines on each of its own verse changes, so every widget changes with the app's verse. Intended: widgets follow the app.
- Per-widget translation does not exist; all widgets use the app's. Intended?
- The widget card applies the app's opacity and corner radius from the desktop card settings. Intended?
