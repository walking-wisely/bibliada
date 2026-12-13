---

covers:

- scripts/release.sh
- project.yml
- App/Bibliada.entitlements
- Widget/BibliadaWidget.entitlements
- App/Info.plist
- Widget/Info.plist
- scripts/ExportOptions-developer-id.plist

---

# Build

## Release preflight

- Comes after: `Derive version and build number` or `Owner runs the release script by hand`
- Does: picks notary auth (API key if `BIBLIADA_ASC_KEY_PATH` or `_ID` set, else keychain profile `bibliada-notary`); checks tools; Team ID is 10 uppercase alphanumerics; finds the SHA-1 of the first `Developer ID Application: … (<team>)` identity; for a keychain profile, checks it exists; refuses a dirty tree unless `BIBLIADA_ALLOW_DIRTY`; refuses an existing `v<version>` tag or release dir unless `BIBLIADA_ALLOW_RELEASED`
- Runs as: runner user or owner
- Reads / writes: keychain identities; `git status`; `project.yml` for default version and build
- State move: none

## Prepare the release directory

- Comes after: `Release preflight`
- Does: creates `TMP_DIR` under `$TMPDIR`; deletes and recreates `dist/<version>-<build>/`
- Runs as: runner user or owner
- Reads / writes: `dist/`, temp dir (removed on exit unless `BIBLIADA_KEEP_TMP`)
- State move: any earlier artifacts for the same version and build are gone

## Generate the Xcode project

- Comes after: `Prepare the release directory`
- Does: exports entitlement overrides if set (warns that `project.yml` ignores them); `xcodegen generate` with `BIBLIADA_TEAM_ID`
- Runs as: runner user or owner
- Reads / writes: `project.yml`; writes `Bibliada.xcodeproj/` (gitignored)
- State move: generated project matches the checked-out tree

## Archive

- Comes after: `Generate the Xcode project`
- Does: `xcodebuild archive`, Release, scheme `Bibliada` (app plus embedded `BibliadaWidget.appex`), `-allowProvisioningUpdates`, API key flags if set, `--keychain` in `OTHER_CODE_SIGN_FLAGS` if set; command-line `DEVELOPMENT_TEAM`, `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`, `CODE_SIGN_STYLE=Automatic`; sandbox and hardened runtime from `project.yml`; entitlements from the two checked-in files
- Runs as: runner user or owner; talks to Apple's developer services for profiles
- Reads / writes: sources, bundled `Shared/Resources/` (committed, not regenerated); `.build-release/`; archive in `TMP_DIR`; may create or renew provisioning profiles in the Apple account
- State move: signed archive exists

## Export with Developer ID

- Comes after: `Archive`
- Does: copies `ExportOptions-developer-id.plist`, fills `teamID` and `destination=export` with `plutil`, lints it; `xcodebuild -exportArchive` with `-allowProvisioningUpdates` and API key flags
- Runs as: runner user or owner
- Reads / writes: archive; `TMP_DIR/export-developer-id/Bibliada.app`
- State move: Developer ID signed app exists

## Verify the signature

- Comes after: `Export with Developer ID`
- Does: `codesign --verify --deep --strict`; requires `Authority=Developer ID Application`, `runtime` flag and a `Timestamp=`; verifies the appex and its timestamp if present, only warns if the appex is missing; prints the `application-groups` entitlement, only warns if unreadable
- Runs as: runner user or owner
- Reads / writes: the exported app
- State move: none; the sandbox entitlement and the group value are shown, not compared
