---
name: bibliada-comments
description: Comment policy for Bibliada Swift code. Use before writing or editing any comment or doc comment in this repo, including when delegating to subagents. It overrides the stricter zero-comment default of minimal-comments.
---

# Bibliada comments

Example of a documented type:

```swift
/// A single Bible verse as shown on the card. Encoded inside `CachedVerse`, so its property names are a stored format.
struct Verse: Codable, Hashable, Sendable, Identifiable {
    /// Identity of the verse; the same as `reference`.
    var id: String { reference }

    /// Display reference such as "John 3:16".
    let reference: String
    /// Verse text with whitespace collapsed.
    let text: String
    /// Translation id such as "WEB".
    let translation: String
}
```

Rules, in order:

1. **Every type gets a full doc comment** (`///`): struct, class, enum, protocol, actor. Say what it is for, what it owns and which constraints a caller must respect. A short paragraph at most. `CodingKeys` enums are exempt. `scripts/check-layers.py` fails on a type without one.
2. **Every property gets a `///` comment**, stored or computed, `private` ones too. Say what the field is and which implicit limits it has: units, range or clamp, non-empty, sorted, what `nil` or an empty value means, a stored-format contract (a key or JSON name that released versions read), and which actor or thread owns it. State only limits you can see in the code or the repo. `var body` of a SwiftUI view is exempt. `scripts/check-layers.py` fails on a property without one.
3. **Every method, function and init gets one `///` line.** Trivial pass-through forwarders may go without.
4. **No other comments**: no inline narration, no `// MARK:` banners, no section labels.
5. **Exception: a short `//` note on a tricky part.** A platform quirk, a workaround, an ordering or lifetime rule, a stored-data constraint (keys and JSON shapes that released versions read). Keep the why in as few words as possible. When a note sits above a declaration that has a `///` doc, put it inside the body so the doc stays attached.

Never write:
- Ticket, issue or audit codes, links to `docs/` or `SPEC.md`, or any other pointer that needs a tracker to make sense.
- History or narration: "previously", "used to", "changed because", "fixed per review".
- A reason you inferred and cannot confirm from the code or the repo. State what the code does, or leave the comment out.

Before finishing, reread each comment you touched and delete any that a competent reader would not miss.

When only comments changed, check that nothing else did:

```sh
git diff -U0 | grep '^[+-]' | grep -vE '^(\+\+\+|---)' | grep -vE '^[+-]\s*(//|$)'
```

It must print nothing.
