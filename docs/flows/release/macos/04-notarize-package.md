---

covers:

- scripts/release.sh

---

# Notarize and package

## Notarize the app

- Comes after: `Verify the signature`, skipped with `--skip-notarize`
- Does: `ditto --keepParent` the app to a zip in `TMP_DIR`; `notarytool submit --wait --timeout` with JSON output; appends the submission ID to `submission-ids.txt`; on any status other than `Accepted` fetches the notary log into the release dir, prints it and exits
- Runs as: runner user or owner; network to Apple's notary service
- Reads / writes: zip; `dist/<v>-<b>/submission-ids.txt`, `notarytool-app-<id>.json` on failure
- State move: Apple holds a notary ticket for the app's code hash

## Staple and assess the app

- Comes after: `Notarize the app`
- Does: `stapler staple` and `validate` on the app; `spctl --assess --type execute`, exits if rejected, only warns if the source is not `Notarized Developer ID`
- Runs as: runner user or owner
- Reads / writes: app bundle gains the ticket
- State move: app is stapled

## Zip the app

- Comes after: `Staple and assess the app`, or `Verify the signature` when notarization is skipped
- Does: `ditto -c -k --keepParent` into `dist/<v>-<b>/Bibliada-<version>.zip`
- Runs as: runner user or owner
- Reads / writes: release dir
- State move: zip artifact exists; it holds a stapled app only when notarization ran

## Build and sign the disk image

- Comes after: `Zip the app`
- Does: stages the app with `ditto` and an `/Applications` symlink; `hdiutil create` UDZO HFS+, volume `Bibliada <version>`; `codesign --force --timestamp` with the preflight SHA-1 identity; `codesign --verify`
- Runs as: runner user or owner
- Reads / writes: `dist/<v>-<b>/Bibliada-<version>.dmg`
- State move: signed dmg exists

## Notarize and staple the disk image

- Comes after: `Build and sign the disk image`, skipped with `--skip-notarize`
- Does: same `notarize` routine for the dmg; `stapler staple` and `validate`
- Runs as: runner user or owner; network to Apple
- Reads / writes: dmg gains the ticket; submission ID appended
- State move: dmg is stapled
