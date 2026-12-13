# States

| Thing | States | Who moves it | Noticed by |
| ----- | ------ | ------------ | ---------- |
| User pools, `versePools.v1` in App Group defaults (or app defaults) | absent; list of pools; undecodable blob (read as no pools) | Validate and add the pool; the pool-build flow | app at launch; widget on its next timeline reload |
| Store backing chosen at init | App Group; per-app fallback | `VersePoolStore.init` probe | nothing reports which; widget reads only the group |
| `.bibliadapool` type registration | registered to this app; to another copy (debug, older build); unregistered | Launch Services | Finder icon and Open With; code also declares the type at runtime |
| Sandbox extension on a chosen or opened file | granted for the panel or open event; started; stopped | panel, Launch Services, the read steps | nothing |
| Exported file | absent; written; replaced; partial (not expected, write is atomic); write failed | Export a pool | nothing in the app |
| General pasteboard | any text or none | other programs, the person | read once on press |
| Active pool id in settings | unchanged by this flow; may point at nothing | other flows | `activePool` falls back to curated |
