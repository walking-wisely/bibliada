# Hops

No test in the repo covers any of these; `Test` says `none` throughout.

## Git push to GitHub Actions

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| A `v*` tag means the owner wants that commit published | `Publish GitHub Release` | nobody: no tag or branch protection | none |
| The workflow that runs is the one at the tagged commit | owner | GitHub | none |

## Workflow secrets to runner steps

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Secrets reach only the step that declares them in `env` | owner | `release.yml` step scoping | none |
| Secret values are not printed | owner | GitHub log masking; steps print only identity names and hashes | none |

## Workflow to release script

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `BIBLIADA_KEYCHAIN`, `BIBLIADA_ASC_KEY_PATH`, `_ID`, `_ISSUER_ID`, `BIBLIADA_TEAM_ID`, `BIBLIADA_VERSION`, `BIBLIADA_BUILD` are set as `release.sh` expects | `release.sh` | `release.yml` | none |
| Exactly one directory under `dist/` after a run | `Locate artifacts` | `release.sh` writes one; fresh checkout | none |
| Exit status 0 means artifacts are fit to publish | `Publish GitHub Release` | `release.sh` `set -e` and `die`; not true with `--skip-notarize` | none |

## Release script to XcodeGen and project.yml

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `DEVELOPMENT_TEAM` comes from `BIBLIADA_TEAM_ID` | `Archive` | `project.yml` `${BIBLIADA_TEAM_ID}` | none |
| Entitlement overrides take effect | App Store variant | nobody: `project.yml` does not reference them; the script warns | none |

## Release script to xcodebuild and Apple developer services

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Archive and export sign app and widget with the entitlements files and hardened runtime | `Verify the signature` | `project.yml`, Xcode | none |
| The identity chosen at export is the preflight's team | `Build and sign the disk image` | export options `teamID` | none |

## Release script to Apple notary service

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `Accepted` in the JSON means a ticket exists for the submitted bytes | `Staple and assess the app` | Apple; `stapler validate` re-checks | none |

## Runner to GitHub Releases and artifacts

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| Assets uploaded are the files hashed in `SHA256SUMS` | people downloading | same job, same directory | none |
| Only intended files are uploaded | owner | globs `*.dmg`, `*.zip`, `SHA256SUMS` for the release; `dist/**` for the artifact | none |

## Third-party code in the job

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| `actions/checkout@v4`, `actions/upload-artifact@v4` and Homebrew `xcodegen` are the expected code | every later step, the unlocked keychain | upstream; pinned by tag, not by commit | none |

## Download to a user's Mac

| Contract | Who relies on it | Who guarantees it | Test |
| -------- | ---------------- | ----------------- | ---- |
| The dmg and the app inside open under Gatekeeper, also offline | people installing | stapled tickets; `spctl` assessment of the app only | none |
