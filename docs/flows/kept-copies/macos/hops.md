# Hops

## Stores to KeptCopies

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `copy` returns the value as stored and writes nothing | Kept copies read | `KeptCopy.find`, each store | `Tests/KeptCopies/KeptCopiesStoresTests.swift::settingsThatAreNotAnObjectAreToldOfAsNotInTheExpectedFormAndSavedByteForByte` |
| The backup is the copy while one exists | Kept copies read, Save destination chosen | `KeptCopy.find` | `Tests/Platform/KeptCopyTests.swift::theBackupIsTheKeptCopyEvenWhileTheStoredValueAlsoDoesNotLoad` |
| `discard` leaves no copy of its kind | Kept copy removed | each store | `Tests/KeptCopies/KeptCopiesStoresTests.swift::discardingThroughTheModelLeavesNoCopyInAnyStore` |
| `discard` removes nothing the person was not told of | Kept copy removed | nobody: with a backup and an own key that also reads in part, the own key is rewritten | none |

## App to the save panel

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The panel opens and returns a writable file | Save destination chosen, Copy written to file | macOS, through the user-selected file entitlement, which `App/Bibliada.entitlements` does not hold | none |

## Main actor to SharedDefaults

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| No domain probe blocks the main actor | Kept copies read | `resolveDetached()` for three stores; the shuffle-bag source calls `resolve()` | none |
