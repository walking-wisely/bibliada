# A verse pool is imported or exported

The person moves a verse pool in or out of Bibliada: a `.bibliadapool` file, a plain-text list
of references from a file or the clipboard, or a file opened from Finder. Traced from the code
on `dev` (2026-12-13); nothing was built or run.

## Invariants

1. An import either adds exactly one new pool and says how many verses it holds, or changes
   nothing. It never edits, replaces or deletes an existing pool, and never touches the
   curated pool.
2. Every reference in the imported text or file that the app does not take in is named to the
   person, with its line where there is one. Nothing is dropped silently.
3. An import that would select no verses is refused with a message; no empty pool is saved.
4. Importing does not change which pool is active, the translation, or any other setting.
   The verses the person sees keep coming from where they came from before.
5. A pool exported as `.bibliadapool` and imported again selects the same verses; a
   plain-text export imported again selects the same verses.
6. Whatever a file or the clipboard holds, opening it cannot crash or freeze the app, and the
   app reads only the file the person chose and only as pool data.
7. An export writes one file, where the person chose, holding only that pool's name, its
   rules (or its verse list) and the app version.

## Attackers

- **Whoever made the file or the text.** A `.bibliadapool` or `.txt` arrives by chat, mail or
  download and is opened or pasted by the person. This is the main one: the bytes are hostile
  and can be any size or shape.
- **Another program on the device**, run by the same user: it can put text on the clipboard,
  write or swap a file the person is about to import, or read an exported file.
- **Whoever can tamper with a shipped artifact**: the bundled canon and translation data the
  import validates against.

Out of scope: a local administrator or anyone with root; someone on the network (this flow
makes no connection); the person deliberately damaging their own pools.

## Steps by OS

| Step                                  | macOS                                                                 |
| ------------------------------------- | --------------------------------------------------------------------- |
| Pick a file to import                 | Import… in the Verses tab, `NSOpenPanel`                              |
| Open a pool file from outside the app | Finder double-click or drop on the app; `application(_:open:)`        |
| Take text from the clipboard          | From clipboard button, `NSPasteboard.general`                         |
| Read a pool document                  | `PoolDocument.decode`, JSON                                           |
| Read a plain-text list                | `PoolTextFormat.read` through `ReferenceParser`                       |
| Validate and add the pool             | `PoolValidationReport`, `VersePoolStore.add`, App Group defaults      |
| Report the outcome                    | SwiftUI alert in the tab, or a modal `NSAlert` for Finder opens       |
| Export a pool                         | Export… menu, `NSSavePanel`, `.bibliadapool` JSON or `.txt`           |

## Decided, not yet built

- A file or clipboard text over 5 MB is refused with a message. A small file with a huge
  number of rules is tested too, since validation runs on the main thread and the size limit
  alone may not prevent a freeze.
- A launch by opening a pool file finishes starting before it imports.

## Open questions

- Neither entitlements file has `com.apple.security.files.user-selected.read-write` (or
  read-only) while the app is sandboxed. Do the open and save panels work in the shipped
  build? Not built or run here.
- A rule whose book id is not in the canon (`"XYZ.1"`) decodes, resolves to no verses and is
  not reported. Intended, or should it be named like a bad line?
- A failed export write (`try? data.write`) says nothing. Intended?
- Plain-text export writes the resolved verse list, one verse per line, so exclusions and
  whole-book rules are flattened (Psalms becomes about 2,500 lines). Intended?
- Export… with no pool selected exports the curated pool. Intended?
- An imported pool is not made active or selected for display; on a Finder open it is not
  even selected in the list. Intended?
- Importing the same file twice adds two pools with the same name. Intended?
- `App/Bibliada-AppStore.entitlements`, named by the release workflow, does not exist in the
  repo. Which entitlements does the shipped build carry?
