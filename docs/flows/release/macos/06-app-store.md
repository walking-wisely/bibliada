---

covers:

- scripts/release.sh
- scripts/ExportOptions-app-store.plist
- .github/workflows/release.yml

---

# App Store variant

Reached by hand with `--variant app-store` or `both`. The CI job `app-store` exists but has
`if: false`; when enabled it would import two more certificates and run
`release.sh --variant app-store --upload` with entitlement overrides pointing at files that do
not exist.

## App Store preflight

- Comes after: `Release preflight`
- Does: requires an `Apple Distribution: … (<team>)` codesigning identity; only warns if no `3rd Party Mac Developer Installer` certificate; warns if `project.yml` has `ENABLE_APP_SANDBOX: NO` or `BIBLIADA_APP_ENTITLEMENTS` is unset
- Runs as: owner
- Reads / writes: keychain, `project.yml`
- State move: none

## Archive and export for the App Store

- Comes after: `App Store preflight`
- Does: same `Generate the Xcode project` and `Archive`; export with `ExportOptions-app-store.plist` (`app-store-connect`, Apple Distribution, installer cert, own version and build numbers, symbols uploaded); `destination=upload` when `--upload`
- Runs as: owner; network to App Store Connect
- Reads / writes: `TMP_DIR/export-app-store/`
- State move: with `--upload`, a build is in App Store Connect and nothing is written locally; else a signed `.pkg` exists

## Keep the App Store package

- Comes after: `Archive and export for the App Store`, without `--upload`
- Does: copies the first `.pkg` to `dist/<v>-<b>/Bibliada-<version>-app-store.pkg`; then `Write checksums and manifest`; with `--upload` alone, checksums are skipped
- Runs as: owner
- Reads / writes: release dir
- State move: package kept locally, not notarized (App Review does that)
