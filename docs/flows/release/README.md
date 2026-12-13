# A release is built and published

Draft for the owner's approval. Not yet approved.

## Invariants

1. Every download published for Bibliada is signed with the owner's Developer ID, notarized and
   stapled, app and disk image both, so it opens on a person's Mac without a Gatekeeper
   override, also offline.
2. A release is published only because the owner chose to publish that version; a dry run, a
   failed run or someone else's push publishes nothing.
3. A published version names exactly one commit and one set of binaries: the tag, the version
   inside the app, the build number and the commit in `RELEASE.txt` agree, and the same version
   is never shipped twice with different bytes.
4. Signing certificates, their passwords and the App Store Connect key are never readable
   outside the signing steps: not in logs, artifacts, the repo, or on a runner after the job.
5. The shipped app and widget carry the entitlements the source declares (sandbox and the
   Team-ID-prefixed App Group) and no others.
6. `SHA256SUMS` published with a release matches the files published with it.
7. Everything a release distributes, including the bundled verse texts, is something the owner
   has the right to distribute where it is offered.

## Attackers

- **Someone with push or write access**, or a stolen GitHub session or token of one: pushes a
  `v*` tag or dispatches the workflow and gets the secrets used on their commit.
- **Compromised third-party code in the job**: a GitHub action referenced by tag or the Homebrew
  `xcodegen` formula, running while the signing keychain is unlocked.
- **A reader of public output**: the repo is public, so workflow logs and artifacts are visible.
- **The owner by mistake**: tags the wrong commit, reuses a version, dispatches a dry run on a
  tag, runs by hand from a different tree than CI.
- **A network attacker** between the runner and Apple or GitHub: limited to what TLS lets
  through; mainly delay and failure.

Out of scope: a compromised owner Mac or Apple account; compromise of GitHub, its hosted
runner images or Apple's notary service; pull requests from forks (the workflow does not run
on `pull_request`); what the installed app does at runtime.

## Steps

| Abstract step | macOS |
| ------------- | ----- |
| Something asks for a release | `v*` tag push, manual dispatch, or `scripts/release.sh` by hand |
| Credentials are made available | temp keychain plus p8 on the runner; owner's login keychain by hand |
| Version and build are fixed | tag or input, `GITHUB_RUN_NUMBER`; `project.yml` or flags by hand |
| The app is built and signed | xcodegen, `xcodebuild archive`, export with Developer ID |
| The signature is checked | `codesign` and `spctl` |
| Apple notarizes it | `notarytool` for the app, then the dmg; both stapled |
| Packages are made | `.zip`, signed `.dmg`, `SHA256SUMS`, `RELEASE.txt` |
| It is published | GitHub Release on a tag; workflow artifact always |
| App Store build | by hand only; CI job disabled |

## Open questions

1. CI runs on any `v*` tag, on any branch; the stated intent is to build on merge into `main`.
   Should a merge into `main` build only, publish, or both, and may a tag off `main` publish?
2. A manual dispatch on a tag ref reaches `Publish GitHub Release`, including with
   `skip_notarize`, which would publish an unnotarized build. Intended?
3. Nothing checks that the tag's version equals `project.yml`'s, and the dispatch `version`
   input can differ from the tag. Which is the version of record?
4. `release.sh` by hand, then tagging as it suggests, builds the same version twice with
   different build numbers (local `1` or a timestamp, then the CI run number). Which build is
   the release?
5. No secrets are set and `main` has no protection today. Is the pipeline meant to be live, and
   who besides the owner may push tags?
6. The App Store path: the CI job's stated blockers are stale (sandbox, category and icons are now
   present) and its entitlement override files do not exist. By hand only for now?
7. Compliance: `kjv.json` says `public-domain-outside-england` while `App/Info.plist` says all
   texts are public domain, and nothing records how the texts were produced. The KJV is under
   Crown letters patent in the UK. Confirm the distribution terms (a lawyer if unsure) before
   publishing worldwide.
