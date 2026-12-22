# States

| Thing | States | Who moves it | Noticed by |
| ----- | ------ | ------------ | ---------- |
| Backup keys `appSettingsUnreadable`, `versePoolsUnreadable`, `verseCacheUnreadable`, `versePoolShuffleBagUnreadable`, in each store's domain (App Group or app defaults) | absent; the last lossy value, byte for byte; any property-list value another program wrote; a value released versions wrote | each store's first lossy rewrite (other flows) sets it, replacing an earlier one; Kept copy removed deletes it | Kept copies read |
| Own store keys holding a value read in part | absent; loads whole; loads in part (a kept copy in place); loads nothing | other flows and other programs; Kept copy removed rewrites or removes it | Kept copies read, only when no backup exists |
| `keptCopiesSaved` in standard defaults | absent; kind to fingerprint; a mark of a copy no longer kept; not a string dictionary (newer version, other program) | Copy marked saved; Kept copies read drops stale marks; never written when not a string dictionary | Kept copies read |
| Saved file at the chosen path | absent; written; an earlier file replaced; write failed, nothing left (atomic) | Copy written to file; the person afterwards | the person |
| Alerted kinds, in memory | none; settings; pools | Launch alert asked | the next launch starts empty |
| Sandbox access to the chosen file | granted by the panel for this run | macOS | none |
