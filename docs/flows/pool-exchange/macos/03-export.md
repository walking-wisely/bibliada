---

covers:

- App/PoolImportExport.swift
- Shared/PoolDocument.swift
- Shared/PoolTextFormat.swift
- Shared/VersePoolResolver.swift

---

# Export

## Export a pool

- Comes after: the person picks a format in the Export… menu of the Verses tab.
- Does: takes the pool selected in the list, or curated if none. Runs a modal `NSSavePanel`
  with `PoolNaming.suggestedFileName`: the pool's name, "Untitled Pool" when blank, with `/` and
  `:` replaced and leading dots dropped, plus `.bibliadapool` or `.txt`. Cancel ends the flow. `.bibliadapool`:
  pretty-printed JSON `{name, createdWith, rules}`, `name` never blank, each rule a `range` key and `exclude: true`
  for exclusions. `.txt`: the rules resolved to single verses in canon order, one display
  reference per line in the current translation's book names. Writes atomically; a failure is reported
  with the system's reason.
- Runs as: app process, main thread, sandboxed.
- Reads / writes: reads the pool from the store; writes the chosen file.
- State move: a file exists at the chosen place, or the old one there is replaced.
