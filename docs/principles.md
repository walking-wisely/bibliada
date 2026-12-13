# Principles

What Bibliada is reviewed against. UX comes first; security and compliance are a floor.

## Tenets

When two conflict, the lower number wins.

| # | Tenet |
| - | ----- |
| 1 | The verse is readable wherever it appears. |
| 2 | What the person set or made is never lost or changed without them. |
| 3 | Bibliada stays quiet: no unasked windows, focus stealing or notifications after first launch. |
| 4 | A failure the person cares about is visible and says what to do. |
| 5 | Everything works with a keyboard and VoiceOver. |
| 6 | It behaves as a Mac app is expected to. |

## Standards

| For | Standard | How binding |
| --- | -------- | ----------- |
| Behaviour | [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines) | What tenet 6 is judged by |
| Looking for problems | Nielsen's ten usability heuristics | Prompts only, they decide nothing |
| Accessibility | [WCAG 2.2](https://www.w3.org/TR/WCAG22/) level AA, read through [WCAG2ICT](https://www.w3.org/TR/wcag2ict-22/) (advisory) | A failed criterion is a finding |
| Accessibility claims | Apple's Accessibility Nutrition Labels that apply on Mac: VoiceOver, Voice Control, dark interface, differentiate without colour, sufficient contrast, reduced motion | A label is declared only when every flow passes it |
| Security | App Sandbox, hardened runtime, minimal entitlements, notarization | Required |

No OWASP list: the app is local, has no accounts and has no network entitlement.

## Compliance floor

- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/).
- No network and no data collection.
- Every bundled translation has a recorded source and license. Not met today.

A privacy manifest (`PrivacyInfo.xcprivacy`) is optional on macOS and is not required here.

## Attackers

In scope:

- **A hostile pool file or pasted text.**
- **Stored data that is stale, foreign or corrupt**, including edits by another program run by
  the same user. The goal is no crash and no loss; see [compatibility.md](compatibility.md).
- **Tampering with a release**, in the release flow only.

Out of scope: an administrator or root user, a compromised macOS, physical access, and a network
attacker on the app.

Stored data is not encrypted. It holds themes and verse lists, encryption would not stop
deletion or damage, and a lost key would break tenet 2.

## Findings

A UX or accessibility finding gives the steps to observe it and names the tenet or WCAG
criterion it breaks. Anything else, taste included, is listed as a suggestion. The owner can
promote a suggestion; a kind that keeps being promoted means a tenet is missing.

This rule is reviewed after app start, by looking at what landed in each list.

## What must be fixed

Before work moves to the next flow, every finding that breaks tenet 1 or 2 or a WCAG A or AA
criterion is fixed. The rest get the owner's verdict: fix, accept or later.

## Contrast

Built-in themes reach 4.5:1 between the text and both ends of the gradient. Colours and opacity
the person chooses stay free, with a warning when the text is hard to read. Low opacity is
checked over a real wallpaper, not only calculated.

Not met today: the teal theme's white text is 3.65:1 at one end.

## Checking

UX is reviewed flow by flow. A shared piece, such as the verse card, is checked once, under the
first flow that shows it. Scenarios run in a disposable macOS VM, with no step left to the owner.

VoiceOver is checked two ways, since labels existing says nothing about what is heard:

- **What it says:** the text of each phrase, read from VoiceOver by AppleScript.
- **How it sounds:** its audio, recorded in the VM and transcribed on this Mac, in both
  languages. No audio leaves the machine.
