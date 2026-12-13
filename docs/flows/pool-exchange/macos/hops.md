# Hops

No test target exists in the repo, so no contract is held by a test.

## Launch Services to app open hook

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Only files of type `com.bibliada.pool` arrive, each with read access | Open a pool file from outside the app | Launch Services, sandbox | none |
| The hook may run before any window exists | `handleOpen` uses `NSAlert` | AppKit | none |

## Open and save panels to app

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The URL returned is the file the person chose and is readable or writable from the sandbox | Pick a file to import, Export a pool | Powerbox, entitlements | none |

## Pasteboard to app

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The text read is what the person copied | Take text from the clipboard | nobody | none |

## File bytes to Shared decoders

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Any bytes produce a pool or a specific refusal, never a crash | Read a pool document, Read a plain-text list | `PoolDocument`, `PoolTextFormat`, `ReferenceParser` | none |
| A decoded rule names verses that exist, or is reported | Validate and add the pool | `VerseRange(key:)` checks shape only | none |

## App to pool store to widget process

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| An added pool is persisted with all earlier pools intact | Validate and add the pool | `VersePoolStore.persist` | none |
| Widget reads the same store | widget flow | App Group probe at init | none |
