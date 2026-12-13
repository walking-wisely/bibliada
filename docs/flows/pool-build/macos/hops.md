# Hops

## Editor and menus to VersePoolStore

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Every mutation of `pools` persists the whole array | all editors, the widget | `didSet { persist() }` | none found |
| Curated cannot change | Curated readers, the draw | `update` and `append` find no stored Curated; UI disables controls | none found |
| A binding for a deleted id falls back to Curated, read-only | an open editor | `PoolEditorWindowController` getter | none found |

## Verses tab to SettingsStore

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `activePoolID` nil means Curated; unknown or empty means Curated | the draw, the list's circle, in-context exclude | `VersePoolStore.activePool` | none found |
| A deleted active pool clears `activePoolID` | the stored blob | `VersesSettingsTab.deletePool` | none found |

## App process to widget process through the App Group

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The widget draws from the pool the app shows as active | the person with a widget | nobody: the widget never reloads `VersePoolStore` | none |
| Both processes share one shuffle bag | no-repeat promise | same key and domain when both probes pass | none found |

## Shown verse back to a reference

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `Verse.reference` display string parses to exactly the verse shown, in every bundled translation | Add and Exclude the shown verse | `ReferenceParser` matching every translation's book names | none found |

## Main actor to VerseSearch actor

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| A stale search never overwrites a newer one | Add by search | task cancel before assign | none found |

## App to bundled resources

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `canon.json` covers every verse in every bundled corpus (union) | browser, parser, resolver | `scripts/generate_canon.py` | not read |
