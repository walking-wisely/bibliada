---

covers:

- scripts/release.sh
- .github/workflows/release.yml

---

# Publish

## Write checksums and manifest

- Comes after: `Notarize and staple the disk image`, or `Build and sign the disk image` when notarization is skipped
- Does: `shasum -a 256` of every `.dmg`, `.zip`, `.pkg` in the release dir into `SHA256SUMS`; writes `RELEASE.txt` with version, build, UTC time, `HEAD` commit, Team ID, Xcode version, variant, and `Notarized: yes` or `NO … DO NOT DISTRIBUTE`
- Runs as: runner user or owner
- Reads / writes: release dir
- State move: release dir complete; by hand, the run ends here and prints the tag-and-push suggestion

## Locate artifacts

- Comes after: `Write checksums and manifest`
- Does: takes the first directory under `dist/` as the release dir and outputs it
- Runs as: runner user
- Reads / writes: `dist/`
- State move: none

## Upload workflow artifacts

- Comes after: `Locate artifacts`, and runs even when earlier steps failed
- Does: `actions/upload-artifact@v4` of `dist/**` as `bibliada-developer-id`, kept 30 days
- Runs as: GitHub Actions
- Reads / writes: everything under `dist/`: dmg, zip, `SHA256SUMS`, `RELEASE.txt`, `submission-ids.txt`, notary logs
- State move: workflow artifact stored on GitHub; the repo is public

## Publish GitHub Release

- Comes after: `Upload workflow artifacts`, only if `github.ref_type == 'tag'` and every earlier step succeeded
- Does: `gh release create <ref name> --verify-tag` titled `Bibliada <tag>`, notes from `RELEASE.txt`, assets `*.dmg`, `*.zip`, `SHA256SUMS`
- Runs as: `GITHUB_TOKEN`
- Reads / writes: GitHub Releases
- State move: public release with downloadable assets; fails if a release for the tag already exists

## Clean up keychain and API key

- Comes after: every earlier step, always
- Does: `security delete-keychain` on the temp keychain; removes the p8 and p12 files
- Runs as: runner user
- Reads / writes: `$RUNNER_TEMP`
- State move: credentials gone from the runner; the user keychain search list and default are not restored
