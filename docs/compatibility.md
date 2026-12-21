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
| `.bibliadapool` files | wherever the person keeps them |

Migrations already in the code for pre-release data stay.

## Every change to stored data

- Old data still reads: a new field has a default, and a renamed or retired key or value is
  migrated on read.
- Data the app cannot read, whether corrupt or written by a newer version, is kept untouched
  in a backup. The app runs on defaults for what it cannot read and says so in Settings. An
  older version need not understand newer data, but must not destroy it.
- What the person made or set is salvaged by item or by field. Verse pools are read one by
  one: one that cannot be read is left out and the others load. Pools that share an id all
  load, and each after the first gets a new id. Settings are read field by field: one that
  cannot be read takes its default and the others load; only a value that is not a JSON object
  loads nothing. In each case the whole stored value goes to the backup before the next change.
- Derived state, the verse cache and the shuffle bag, is replaced whole: if any of it cannot be
  read, all of it is replaced, after the same backup, with no partial recovery.
- The widget writes the same stores, so the same rules bind it.

## Malformed JSON

Every place the app or widget reads JSON is one of four kinds, and each kind has one rule. A
place that reads JSON declares its use, and with it its kind, through the one ingest wrapper,
`JSONIngest` in `Shared/Platform`; nothing else may decode, and `scripts/check-seams.sh` fails
when anything else does. A conformance suite feeds every declared use inputs built from its
samples, each with one thing wrong, and checks the rule of its kind.

- Derived state (verse cache, shuffle bag): anything unreadable makes the whole value
  unreadable. It is kept unchanged in the backup and rebuilt, with no partial recovery. A shuffle
  bag that holds a verse twice is unreadable, since dealing it would repeat that verse in a round.
- What the person made or set (settings, verse pools): salvaged by item or by field. A field
  that is missing, of the wrong type or rejected takes its default, and a pool that cannot be
  read is left out. A top level that is not a JSON object (settings) or array (pools) loads
  nothing.
- Files the person imports (`.bibliadapool`, plain text): strict. A size limit and an encoding
  check come first, and a bad file is refused with a typed failure that says where. Nothing is
  imported in part without saying so.
- Bundled resources: signed, so there is no runtime handling; a test decodes each one.

For every kind, reading never writes, and whatever a rewrite would lose is first kept byte for
byte in the backup. Unknown keys from a newer version are never an error. Whenever data is
left out, replaced or refused, the person is told in words, with a way to reach the kept copy.

## Shuffle bag keys

Released versions store the bag under `versePoolShuffleBag.v1` as the verse keys not yet dealt.
A whole-Bible pool makes that about 350 KB, rewritten on every draw. Later versions store it
under `versePoolShuffleBag.v2` as the deal order, the positions of the pool's references packed
in base64, and how many of them have been dealt, about 83 KB for the whole Bible.

- A newer version reads `v2`. When `v2` is absent it continues the `v1` bag in the order `v1`
  holds it, so a released bag carries on where it left off. When `v2` is present, readable or
  not, `v1` is not read for dealing.
- A newer version never writes or removes `v1`. That value stays byte for byte where it is, and
  one that is unreadable or holds keys a newer version added counts as kept.
- An older version does not know `v2`, so it never backs up, reports or overwrites it. It keeps
  reading and writing `v1`. While an older and a newer process run side by side (an older widget
  still running after the app updates), the two deal from separate bags: each deals every verse
  once per round of its own bag, but a verse can come once from each. Nothing is lost and nothing
  is reported. Writing `v1` as well would bring back the cost `v2` removes, so it is not done.

## Samples

Each release adds a sample of everything in the table as that version writes it, and
The unit tests (`BibliadaTests`) must still read all of them. A sample is never edited afterwards.

## Not yet met

Settings, pools, the verse cache and the shuffle bag keep data they cannot read, and readable data
they would write back without some of its keys or values (such as keys a newer version added), in a
backup before overwriting it, and each store reports that it keeps a copy, but Settings does not yet
say so. The backup holds only the last such value.
