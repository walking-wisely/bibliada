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

## Samples

Each release adds a sample of everything in the table as that version writes it, and
The unit tests (`BibliadaTests`) must still read all of them. A sample is never edited afterwards.

## Not yet met

Settings, pools, the verse cache and the shuffle bag keep data they cannot read, and readable data
they would write back without some of its keys or values (such as keys a newer version added), in a
backup before overwriting it, and each store reports that it keeps a copy, but Settings does not yet
say so. The backup holds only the last such value.
