# States

| Thing | States | Who moves it | Noticed by |
| ----- | ------ | ------------ | ---------- |
| `versePools.v1` (JSON array of user pools) in the App Group defaults, or `UserDefaults.standard` when the group probe fails | absent (no user pools); valid; undecodable (read as no pools, next write overwrites it); a stale copy in the app process | every store mutation, whole array each time | nothing on decode failure; the widget reloads before each draw, the app does not reload |
| A stored pool | has rules that resolve to ≥1 verse; empty (no rules); rules that resolve to nothing (all excluded, or keys the canon lacks); name empty or shared with another pool | Verses tab, editor, in-context menus | editor footer warns at 0; list shows the count |
| `activePoolID` in the settings blob | nil (Curated); a live user pool; an id no longer stored (deleted elsewhere, blob from another machine); a live pool that resolves to nothing | Choose the active pool, Delete a pool | the list's circle shows Curated for both fallback cases; nothing tells the person why |
| Shuffle bag state (round under `versePoolShuffleBag.v2`; a released bag under `v1` is read only while `v2` is absent) | absent; matches the active pool; fingerprint stale (pool or rules changed, reshuffles at next draw); in the wrong domain when the probe fails | each draw in app or widget | nothing |
| Group domain chosen per store | shared; fallen back to standard | probe at each store's init | `SettingsStore.isShared` only; pools and bag do not report it |
| Editor windows | open on a live pool; open on a deleted pool (read-only, says it was deleted); two open on the same pool | Open the editor, Delete a pool | the deleted note; controllers never released until the tab view goes |
| Bundled `canon.json`, `curated-references.json`, corpora | present; missing or undecodable (canon empty, curated empty, hardcoded John 3:16) | the build | nothing at runtime |
