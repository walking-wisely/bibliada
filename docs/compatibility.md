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
  in a backup. The app runs on defaults and says so in Settings. An older version need not
  understand newer data, but must not destroy it.
- The widget writes the same stores, so the same rules bind it.

## Samples

Each release adds a sample of everything in the table as that version writes it, and
The unit tests (`BibliadaTests`) must still read all of them. A sample is never edited afterwards.

## Not yet met

Unreadable settings are kept in a backup and the store reports them, but Settings does not
yet say so. Readable settings that carry keys from a newer version lose those keys on the
next change. Unreadable pools become an empty list, so adding one pool erases the others.
Pools have no backups, and there are no samples.
