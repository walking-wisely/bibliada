---

covers:

- Shared/Platform/KeptCopy.swift
- Shared/Platform/JSONIngest.swift
- App/Shared/KeptCopies/KeptCopies.swift
- App/Launch/AppDelegate.swift
- App/Settings/SettingsWindowController.swift
- Shared/Settings/SettingsStore.swift
- Shared/Verses/Pools/VersePoolStore.swift
- Shared/Verses/VerseCache.swift
- Shared/Verses/ShuffleBag+Storage.swift

---

# Find

## Kept copies read

- Comes after: launch, once the stores exist (`AppDelegate.launch` builds `KeptCopies` before
  `appState.start()` and the status item); again each time the Settings window is shown, and after
  every save or discard.
- Does: `KeptCopies.refresh` asks each of the four sources, in the order settings, pools, verse,
  shuffle order, for its copy. `KeptCopy.find` returns the value under the store's backup key if
  there is one, else the value under its own key when reading it left something out, else `nil`.
  The shuffle bag also offers a released `v1` bag that would lose data, while no round is stored.
  The extent is `nothing` (no value loaded), `part` (something left out) or `all` (loads, but holds
  data this version does not keep). A copy whose bytes match the saved mark (length and FNV-1a
  hash) is not told of. Marks of kinds with no copy are dropped. The notices list is replaced only
  when it changed.
- Runs as: app process, main actor, the person's user, sandboxed.
- Reads / writes: reads the four stores' own and backup keys, in the App Group suite or the app's
  own defaults, each read through `JSONIngest`; reads `keptCopiesSaved` in standard defaults and
  writes it only when a mark is dropped. The shuffle-bag source resolves its domain through
  `SharedDefaults.shuffleBag.resolve()`, which probes on the main actor the first time and on
  every call while falling back.
- State move: notices set; saved marks may lose an entry.
