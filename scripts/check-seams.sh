#!/bin/bash
# Fails when a layering or injection rule is broken. Run from anywhere; also run by build.sh.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

status=0
fail() { echo "seam check failed: $1"; shift; printf '  %s\n' "$@"; status=1; }

hits=$(grep -rlE '^import (SwiftUI|AppKit|WidgetKit)' Shared --include='*.swift' | grep -vE '(\+SwiftUI|View)\.swift$|^Shared/Platform/Live[A-Za-z]*\.swift$' || true)
[ -n "$hits" ] && fail "a Shared/ file that is not a view or a +SwiftUI extension imports a UI framework" $hits

hits=$(grep -rn 'UserDefaults(suiteName' App Widget Shared --include='*.swift' | grep -v '^Shared/Platform/LiveKeyValueStores.swift' | grep -vE ':[0-9]+:\s*//' || true)
[ -n "$hits" ] && fail "UserDefaults(suiteName:) outside SharedDefaults" "$hits"

hits=$(grep -rnE '\b(SettingsStore|VersePoolStore|VerseSearch)\.shared\b' App Widget Shared --include='*.swift' \
  | grep -vE '^(App/Launch/AppDelegate\.swift|Widget/[A-Za-z]+\.swift):' \
  | grep -vE ':[0-9]+:\s*///' || true)
[ -n "$hits" ] && fail "a store singleton is used outside the composition roots" "$hits"

hits=$(grep -rnE '\bDate\(\)' App Widget Shared --include='*.swift' \
  | grep -vE '^(App/Launch/AppDelegate\.swift|Shared/Platform/SharedDefaults\.swift):' \
  | grep -vE ':[0-9]+:\s*///' || true)
[ -n "$hits" ] && fail "Date() outside the composition root and the storage probe" "$hits"

ingest='^Shared/Platform/(JSONIngest|LiveFileAccess)\.swift:'
hits=$(grep -rnE '\bJSONDecoder\b|\bJSONSerialization\b|\bData\(contentsOf' App Widget Shared --include='*.swift' \
  | grep -vE "$ingest" | grep -vE ':[0-9]+:\s*//' || true)
[ -n "$hits" ] && fail "JSON or a file is read outside JSONIngest" "$hits"

hits=$(grep -rnE 'try\?[[:space:]]+([^[:space:]]*\.(decode|decodeIfPresent)\(|[A-Z][A-Za-z0-9_.]*\(from:)' Shared --include='*.swift' \
  | grep -vE "$ingest" | grep -vE ':[0-9]+:\s*//' || true)
[ -n "$hits" ] && fail "try? swallows a decode failure; let the type salvage it with do-catch or go through JSONIngest" "$hits"

# A main-actor initializer is an @MainActor init, or any init inside an @MainActor type.
hits=$(find App Widget Shared -name '*.swift' -print0 | xargs -0 awk '
  FNR == 1 { depth = 0; pending = 0; delete actorDepth; inInit = 0 }
  /^[[:space:]]*\/\// { next }
  {
    line = $0
    if (line ~ /@MainActor/) pending = 1
    isType = line ~ /(^|[[:space:]])(class|struct|enum|actor|extension)[[:space:]]/
    isInit = line ~ /(^|[[:space:]])init[?!]?\(/
    mainActorScope = 0
    for (d in actorDepth) if (d + 0 < depth) mainActorScope = 1
    if (isType && pending) actorDepth[depth] = 1
    if (isInit && !inInit && (pending || mainActorScope)) { inInit = 1; initDepth = depth }
    if (isType || isInit || line ~ /(func|var|let)[[:space:]]/) pending = 0
    if (inInit && line ~ /\.resolve\(\)/) print FILENAME ":" FNR ":" line
    opens = gsub(/\{/, "{", line); closes = gsub(/\}/, "}", line)
    depth += opens - closes
    if (inInit && depth <= initDepth && (opens + closes) > 0) inInit = 0
    for (d in actorDepth) if (depth <= d + 0) delete actorDepth[d]
  }' || true)
[ -n "$hits" ] && fail "SharedDefaults.resolve() runs its blocking probe inside a main-actor initializer" "$hits"

hits=$(grep -rnE '\.resolve\(\)' App Widget --include='*.swift' | grep -vE ':[0-9]+:\s*//' || true)
[ -n "$hits" ] && fail "App or Widget calls SharedDefaults.resolve(), which blocks; use resolveDetached()" "$hits"

hits=$(grep -rn 'com\.bibliada\.verse-widget' App Widget Shared --include='*.swift' | grep -v '^Shared/Verses/WidgetKind\.swift:' | grep -vE ':[0-9]+:\s*//' || true)
[ -n "$hits" ] && fail "the widget kind string is typed outside WidgetKind; read WidgetKind.verse" "$hits"

scripts/check-layers.py || status=1
scripts/check-failures.py || status=1
scripts/check-manifest.sh || status=1
scripts/check-effects.sh || status=1

[ $status -eq 0 ] && echo "seam checks passed"
exit $status
