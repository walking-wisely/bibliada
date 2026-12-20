#!/bin/bash
# Compiles the pure-logic half of Shared/ into a throwaway CLI and runs
# scripts/smoke/pool-smoke.swift against it.
#
# There is no XCTest target in this project, and a full ./build.sh proves only
# that things compile — not that the reference parser understands "1Cor13:4-7".
# This is the cheap check for that: it takes a couple of seconds and needs no
# signing, no simulator, and no App Group.
#
# Only files with no AppKit/SwiftUI dependency can go in SOURCES; anything
# touching NSWindow belongs in a real build. ShuffleBag.swift and
# AppGroup.swift are the one exception worth noting: ShuffleBag's I/O
# (`draw`/`load`/`save`) does touch a UserDefaults suite, but pool-smoke.swift
# below only calls its pure state-transition half (`advance`/`fingerprint`),
# so the file is safe to include — the CLI just never exercises the I/O path.
#
# Usage: scripts/smoke/run.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

SOURCES=(
  Shared/Storage/BibleCanon.swift
  Shared/Model/VersePool.swift
  Shared/Logic/VersePoolResolver.swift
  Shared/Logic/ReferenceParser.swift
  Shared/Storage/TranslationCatalog.swift
  Shared/Model/Verse.swift
  Shared/Model/Translation.swift
  Shared/Storage/AppGroup.swift
  Shared/Logic/ShuffleBag.swift
  Shared/Logic/VerseSearch.swift
  Shared/Logic/PoolDocument.swift
  Shared/Logic/PoolTextFormat.swift
)

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Swift only allows top-level statements in a file literally named main.swift.
cp "${SOURCES[@]}" "$WORK/"
cp scripts/smoke/pool-smoke.swift "$WORK/main.swift"
# Bundle(for:) in a plain CLI resolves to the executable's directory, so the
# resources have to sit next to the binary for the canon/corpus to load.
cp Shared/Resources/canon.json Shared/Resources/curated-references.json "$WORK/"
mkdir -p "$WORK/Translations"
cp Shared/Resources/Translations/*.json "$WORK/Translations/"

swiftc -O -o "$WORK/pool-smoke" "$WORK"/*.swift
(cd "$WORK" && ./pool-smoke)
