---

covers:

- .github/workflows/release.yml

---

# Runner setup

## Check out and select Xcode

- Comes after: `Tag push starts the release workflow` or `Manual dispatch starts the release workflow`
- Does: `actions/checkout@v4` with full history; `xcode-select -switch /Applications/Xcode_26.app`; prints Xcode and notarytool versions
- Runs as: runner user, `sudo` for `xcode-select`
- Reads / writes: repo into the workspace; system Xcode selection
- State move: workspace holds the ref's tree

## Install XcodeGen

- Comes after: `Check out and select Xcode`
- Does: `brew install xcodegen`, unpinned version
- Runs as: runner user
- Reads / writes: Homebrew network fetch; installs a binary later run with the signing keychain unlocked
- State move: xcodegen on PATH

## Import Developer ID certificate into a temporary keychain

- Comes after: `Install XcodeGen`
- Does: fails if `DEVELOPER_ID_CERT_P12_BASE64`, `DEVELOPER_ID_CERT_PASSWORD` or `KEYCHAIN_PASSWORD` is empty; decodes the p12 to `$RUNNER_TEMP`; creates and unlocks `bibliada-signing.keychain-db` (relock after 6 h); imports with `-T` for codesign, security, productbuild; sets the partition list; puts it first in the user search list and makes it the default keychain; deletes the p12; exports `BIBLIADA_KEYCHAIN`
- Runs as: runner user
- Reads / writes: three secrets in step env; p12 file (deleted); keychain file; user keychain search list and default
- State move: signing identity available to codesign for the rest of the job

## Write App Store Connect API key

- Comes after: `Import Developer ID certificate into a temporary keychain`
- Does: fails if `ASC_KEY_P8_BASE64` is empty; decodes to `$RUNNER_TEMP/asc-api-key.p8`, mode 600; exports `BIBLIADA_ASC_KEY_PATH`
- Runs as: runner user
- Reads / writes: one secret; key file
- State move: API key on disk until `Clean up keychain and API key`

## Derive version and build number

- Comes after: `Write App Store Connect API key`
- Does: fails if `BIBLIADA_TEAM_ID` secret is empty; version = `inputs.version`, else tag name without the leading `v` on a tag ref, else unset (release.sh falls back to `project.yml`); build = `GITHUB_RUN_NUMBER`; sets `BIBLIADA_ALLOW_RELEASED=1`, notary timeout 45m; adds `--skip-notarize` if the input says so; runs `release.sh --variant developer-id`
- Runs as: runner user
- Reads / writes: secrets `BIBLIADA_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` into env
- State move: none; no check that the tag's version equals `project.yml`'s `MARKETING_VERSION`
