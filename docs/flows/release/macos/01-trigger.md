---

covers:

- .github/workflows/release.yml
- scripts/release.sh

---

# Trigger

## Tag push starts the release workflow

- Comes after: someone with push rights runs `git push` of a ref matching `v*` (any commit, any branch)
- Does: GitHub starts job `developer-id` on `macos-15`; the `app-store` job is skipped (`if: false`). Concurrency group `release-<ref>`, no cancel
- Runs as: GitHub Actions, `GITHUB_TOKEN` with `contents: write` for the whole job
- Reads / writes: reads the tagged commit's `release.yml`; writes a workflow run
- State move: git tag `v<version>` exists on origin; workflow run queued

## Manual dispatch starts the release workflow

- Comes after: someone with write access runs the workflow from the Actions tab on any branch or tag ref
- Does: same job; optional inputs `version` (overrides the version) and `skip_notarize`
- Runs as: GitHub Actions, same token and permissions
- Reads / writes: reads `release.yml` from the chosen ref
- State move: workflow run queued; GitHub Release only if the chosen ref is a tag (see `Publish GitHub Release`)

## Owner runs the release script by hand

- Comes after: owner on their Mac sets `BIBLIADA_TEAM_ID` and either a notarytool keychain profile or `BIBLIADA_ASC_KEY_*`
- Does: `scripts/release.sh [--variant developer-id|app-store|both] [--skip-notarize] [--upload] [--version] [--build] [--auto-build]`; same stages as CI from `Release preflight` on, without the GitHub steps
- Runs as: owner's user account, login keychain
- Reads / writes: as in later phases; output in `./dist/<version>-<build>/`
- State move: none until preflight; at the end it prints a suggestion to tag and push, which starts `Tag push starts the release workflow`
