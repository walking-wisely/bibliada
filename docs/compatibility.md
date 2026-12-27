# Compatibility

Any released version from 1.0 onward upgrades directly to any later one, skipped versions
included: the new version rebuilds its state from what the old one stored, and nothing the
person set or made is lost.

## What it covers

| Data | Where |
| ---- | ----- |
| Settings | App Group preferences, app preferences on fallback |
| Verse pools | same |
| Verse cache | same |
| Shuffle-bag state | same |
| First-launch flag | app preferences |
| Marks of kept copies the person saved | app preferences |
| `.bibliadapool` files | wherever the person keeps them |
| Each placed widget's retired choices | WidgetKit, per placed widget; no longer read |

Migrations already in the code for pre-release data stay.

The storage probe also writes keys named `<base>.<pid>`, such as `sharedDomainProbe.4211`, for the
moment of one probe and removes them. They are not data: nothing reads them afterwards, and a
leftover one is safe to delete.

## Every change to stored data

- Old data still reads: a new field has a default, and a renamed or retired key or value is
  migrated on read.
- Data the app cannot read, whether corrupt or written by a newer version, is kept untouched
  in a backup. The app runs on defaults for what it cannot read and tells the person, as
  "Kept copies" says. An older version need not understand newer data, but must not destroy it.
- What the person made or set is salvaged by item or by field. Verse pools are read one by
  one: one that cannot be read is left out and the others load. Pools that share an id all
  load, and each after the first gets a new id; a pool added under an id already taken is stored
  under a new id worked out the same way. Settings are read field by field: one that
  cannot be read takes its default and the others load; only a value that is not a JSON object
  loads nothing. In each case the whole stored value goes to the backup before the next change.
- Derived state, the verse cache and the shuffle bag, is replaced whole: if any of it cannot be
  read, all of it is replaced, after the same backup, with no partial recovery. A shuffle bag is
  unreadable when it is not a bag at all, when any key left in it is not in "GEN.1.1" form or
  appears twice, or, in the shape under `versePoolShuffleBag.v2`, when its order does not hold
  each position once or its count of dealt entries is out of range; it is kept and the next draw
  starts a new bag. A bag that reads but no longer fits is not unreadable: when its fingerprint
  differs from the one worked out from the active pool's id and the references the enabled
  translations have, or when it holds a reference outside those or is of another length, the next
  draw starts a new bag in its place without keeping a copy, since nothing in it is lost.
- The widget writes the same stores, so the same rules bind it.

## Malformed JSON

Every place the app or widget reads JSON is one of four kinds, and each kind has one rule. A
place that reads JSON declares its use, and with it its kind, through the one ingest wrapper,
`JSONIngest` in `Shared/Platform`; nothing else may decode, and `scripts/check-seams.sh` fails
when anything else does. A conformance suite feeds every declared use inputs built from its
samples, each with one thing wrong, and checks the rule of its kind.

- Derived state (verse cache, shuffle bag): anything unreadable makes the whole value
  unreadable. It is kept unchanged in the backup and rebuilt, with no partial recovery. A shuffle
  bag that holds a verse twice is unreadable rather than deduplicated, since dealing it would
  repeat that verse in a round and keeping the rest would be a partial recovery.
- What the person made or set (settings, verse pools): salvaged by item or by field. A field
  that is missing, of the wrong type or rejected takes its default, and a pool that cannot be
  read is left out. A top level that is not a JSON object (settings) or array (pools) loads
  nothing.
- Files the person imports (`.bibliadapool`, plain text): strict. A size limit and an encoding
  check come first, and a bad file is refused with a typed failure that says where and why: the
  line of the first byte that is not text, the line where JSON that does not parse stops, the
  field (`name`, `createdWith`, `rules`), or the rule by its number in `rules` and its field. The
  refusal's words name the same place. Pasted text meets the same size limit, counted in UTF-8
  bytes, and the same failure. Nothing is imported in part without saying so: plain-text lines
  that do not read are listed by line number with the reason, in a refusal as in a success.
- Bundled resources: signed, so there is no runtime handling; a test decodes each one.

A UTF-8 byte-order mark at the start of stored JSON or of an imported file is read past, and the
value loads as it would without it. In a stored pool list, a pool holding bytes that are not UTF-8
is left out like any pool that cannot be read, and the other pools load.

For every kind, reading never writes, and whatever a rewrite would lose is first kept byte for
byte in the backup. A value that decoding changes also counts as lost, such as a pool given a new
id because an earlier pool has its id. Unknown keys from a newer version are never an error.
Whenever data is left out, replaced or refused, the person is told in words, with a way to reach
the kept copy.

## Kept copies

A kept copy is the stored value a store keeps unchanged because this version could not read all of
it, or would lose part of it on a rewrite: in the backup, or still under the store's own key when
part of it did not load.

- At launch the app shows one alert for each kept copy of settings or pools, once per launch. It
  names what could not be read and what the app did: ran on defaults, kept the readable parts, or
  kept everything it knows when the copy holds data it does not use. When the stored value is not a
  JSON object (settings) or array (pools), the alert says it was not in the expected form and that
  none of it loaded.
- Kept copies of derived state (the current verse, the shuffle order) get no alert, since the app
  rebuilds them and nothing the person made is lost. Settings tells of them in one line.
- Settings shows a line for each kept copy, settings in General and the others in Verses, until it
  is saved or discarded. The alert and the line offer the same two actions.
- Save a copy writes the kept value to a file the person picks: stored bytes byte for byte, and a
  value that is not bytes as its XML property list. It never changes the kept copy. Once saved,
  the alert and the line stay away until a different value is kept.
- Discard, after a confirmation, is the only way a kept copy is removed. When the copy is still the
  stored value, Discard writes over it what the app read (settings, pools), or removes it so the app
  rebuilds it (current verse, shuffle order). The backup holds only the last such value, so a later
  value that cannot be read replaces an earlier copy; nothing else touches it.
- The saved marks sit in app preferences under `keptCopiesSaved`, a dictionary from the kind
  (`settings`, `pools`, `verse`, `shuffleOrder`) to the length and 64-bit FNV-1a hash of the saved
  bytes, written as one string: the byte count in decimal, `-`, then the hash in lowercase hex
  without leading zeros, such as `1-af63dc4c8601ec8c` for the single byte `a`. A mark goes when its
  copy does. A mark under a kind this version does not know is kept as it is. Marks that cannot be
  read, a value that is not a dictionary of strings, count as none, so the person is told again,
  and are never written over.

## Shuffle bag keys

Released versions store the bag under `versePoolShuffleBag.v1` as the verse keys not yet dealt.
A whole-Bible pool makes that about 350 KB, rewritten on every draw. Later versions store it
under `versePoolShuffleBag.v2` as the deal order, the positions of the pool's references packed
in base64, and how many of them have been dealt, about 83 KB for the whole Bible.

- A newer version reads `v2`. When `v2` is absent it continues the `v1` bag in the order `v1`
  holds it, so a released bag carries on where it left off. When `v2` is present, readable or
  not, `v1` is not read for dealing.
- A newer version never writes or removes `v1`. That value stays byte for byte where it is. While
  `v2` is absent, a `v1` value that is unreadable or holds keys a newer version added is the kept
  shuffle-order copy where it is, and the first `v2` write copies it to the backup first, so it is
  still told of afterwards. Discarding that copy deletes the backup and, when the copy is still
  the `v1` value, stores an empty round under `v2` instead of removing `v1`, so the next draw
  starts a new bag and `v1` is no longer read.
- An older version does not know `v2`, so it never backs up, reports or overwrites it. It keeps
  reading and writing `v1`. While an older and a newer process run side by side (an older widget
  still running after the app updates), the two deal from separate bags: each deals every verse
  once per round of its own bag, but a verse can come once from each. Nothing is lost and nothing
  is reported. Writing `v1` as well would bring back the cost `v2` removes, so it is not done.

## Widget choices

Released versions let each placed widget carry its own theme, change-verse frequency and
reference choice, which WidgetKit stores per placed widget. A widget has no settings of its own
any more: it follows the app's theme, refresh setting and "Show verse reference".

- The stored values are no longer read and are never written. The widget's kind,
  `com.bibliada.verse-widget`, does not change, so a widget placed by a released version stays
  placed and follows the app from the first timeline after the update. Whatever it was set to is
  dropped, not migrated: a widget left on "Match the app" shows what it showed, and one that had
  its own choice changes to the app's.
- The widget is declared with `StaticConfiguration`, which carries no parameters, so "Edit Widget"
  offers nothing. An `AppIntentConfiguration` with an empty intent was the other way: it keeps the
  intent type and its stored values alive for nothing, and it can still show an "Edit Widget"
  menu with nothing in it. WidgetKit identifies a placed widget by its kind, and a kind declared
  again with a configuration that takes no parameters ignores what was stored, so no placed
  widget is orphaned.
- The values released versions stored, for the record: theme, a preset's name or
  `__useAppSettings__`; change verse every, `useAppSettings`, `hourly`, `every3Hours`,
  `every6Hours`, `every12Hours` or `daily`; show verse reference, a Boolean. A version that
  brings per-widget choices back must read them under these names.
- The app's own `showReference` setting, already in the settings blob, now also decides whether
  widgets show the reference; no field was added.

## Samples

Each release adds a sample of everything in the table as that version writes it, and
The unit tests (`BibliadaTests`) must still read all of them. A sample is never edited afterwards.

## Not yet met

The backup holds only the last value a store could not read or would write back without some of its
data, so an earlier kept copy the person neither saved nor discarded is lost when a later one
replaces it.
