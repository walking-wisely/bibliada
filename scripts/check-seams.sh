#!/bin/bash
# Fails when a layering or injection rule is broken. Run from anywhere; also run by build.sh.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

status=0
fail() { echo "seam check failed: $1"; shift; printf '  %s\n' "$@"; status=1; }

hits=$(grep -rlE '^import (SwiftUI|AppKit|WidgetKit)' Shared --include='*.swift' | grep -vE '(\+SwiftUI|View)\.swift$' || true)
[ -n "$hits" ] && fail "a Shared/ file that is not a view or a +SwiftUI extension imports a UI framework" $hits

hits=$(grep -rn 'UserDefaults(suiteName' App Widget Shared --include='*.swift' | grep -v '^Shared/Platform/SharedDefaults.swift' | grep -vE ':[0-9]+:\s*///' || true)
[ -n "$hits" ] && fail "UserDefaults(suiteName:) outside SharedDefaults" "$hits"

hits=$(grep -rnE '\b(SettingsStore|VersePoolStore|VerseSearch)\.shared\b' App Widget Shared --include='*.swift' \
  | grep -vE '^(App/Launch/AppDelegate\.swift|Widget/[A-Za-z]+\.swift|Shared/Verses/VerseProvider\.swift):' \
  | grep -vE ':[0-9]+:\s*///' || true)
[ -n "$hits" ] && fail "a store singleton is used outside the composition roots" "$hits"

hits=$(grep -rnE '\bDate\(\)' App Widget Shared --include='*.swift' \
  | grep -vE '^(App/Launch/AppDelegate\.swift|Shared/Platform/SharedDefaults\.swift):' \
  | grep -vE ':[0-9]+:\s*///' || true)
[ -n "$hits" ] && fail "Date() outside the composition root and the storage probe" "$hits"

scripts/check-layers.py || status=1

[ $status -eq 0 ] && echo "seam checks passed"
exit $status
