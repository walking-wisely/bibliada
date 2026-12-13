# A release is built and published: macOS

Turns a commit into a Developer ID signed, notarized and stapled `.dmg` and `.zip` with
`SHA256SUMS`, and publishes them as a GitHub Release when the run is for a `v*` tag. By hand,
the same script can also build the Mac App Store package.

Traced from the code on branch `dev` on 2026-12-13. The release files are identical on
`origin/main`. Nothing was built, signed or run.

```
tag push ─┐                                   ┌─ Upload workflow artifacts (always)
dispatch ─┼─ runner setup ─ release.sh ───────┤
          │   (keychain,     preflight         └─ Publish GitHub Release (tag + success)
by hand ──┴── API key)       generate ─ archive ─ export ─ verify
                             notarize app ─ staple ─ zip ─ dmg ─ notarize dmg ─ checksums
```

## Steps

1. [Trigger](01-trigger.md): `Tag push starts the release workflow`,
   `Manual dispatch starts the release workflow`, `Owner runs the release script by hand`
2. [Runner setup](02-runner-setup.md): `Check out and select Xcode`, `Install XcodeGen`,
   `Import Developer ID certificate into a temporary keychain`, `Write App Store Connect API key`,
   `Derive version and build number`
3. [Build](03-build.md): `Release preflight`, `Prepare the release directory`,
   `Generate the Xcode project`, `Archive`, `Export with Developer ID`, `Verify the signature`
4. [Notarize and package](04-notarize-package.md): `Notarize the app`,
   `Staple and assess the app`, `Zip the app`, `Build and sign the disk image`,
   `Notarize and staple the disk image`
5. [Publish](05-publish.md): `Write checksums and manifest`, `Locate artifacts`,
   `Upload workflow artifacts`, `Publish GitHub Release`, `Clean up keychain and API key`
6. [App Store variant](06-app-store.md): `App Store preflight`,
   `Archive and export for the App Store`, `Keep the App Store package`

Also: [states](states.md), [hops](hops.md).

## Out of scope

- `build.sh`: a local Release or Debug build installed into `/Applications`, unsigned without a
  Team ID. It publishes nothing.
- `scripts/generate_canon.py`, `generate_curated_references.py`, `regenerate_verses.py`: run by
  hand; their outputs are committed and the build only copies them. `regenerate_verses.py` reads
  `Shared/Resources/verses.json`, which no longer exists.
- What the app does once installed; updates (there is no updater in the app).
- Distribution of the download link beyond GitHub Releases.

## Not read

- `docs/publishing/PIPELINE.md`, `CHECKLIST.md`, `store-listing-draft.md`: the code is the source.
- App and widget Swift sources, and the generator scripts beyond their headers and I/O lines.
- Apple and GitHub documentation; behaviour of `xcodebuild`, `notarytool`, `gh` and Gatekeeper is
  as the script uses it, not checked.
- Secret values, the GitHub-hosted `macos-15` image, the Apple developer account state.
