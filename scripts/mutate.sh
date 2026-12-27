#!/bin/bash
# Mutation-tests each given Swift file or folder in its own run and prints its score and survivors.
# Reports go to a fresh temp directory, never into the repo. MUTATE_CACHE=1 keeps the tool's cache.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [ $# -eq 0 ]; then
  echo "usage: scripts/mutate.sh <file-or-folder>..." >&2
  exit 64
fi

if [ -z "${SMT_BIN:-}" ] || [ ! -x "$SMT_BIN" ]; then
  cat >&2 <<'EOF'
SMT_BIN must point to the swift-mutation-testing binary.
Get release v1.7.1 from https://github.com/ericodx/swift-mutation-testing/releases/tag/v1.7.1
and check the downloaded tarball's SHA-256 (shasum -a 256) against the digest GitHub
publishes for that asset before unpacking it.
EOF
  exit 1
fi

for path in "$@"; do
  if [ ! -e "$path" ]; then
    echo "no such file or folder: $path" >&2
    exit 1
  fi
done

tmp=${TMPDIR:-/tmp}
out=$(mktemp -d "${tmp%/}/bibliada-mutate.XXXXXX")
cache=()
[ "${MUTATE_CACHE:-0}" = 1 ] || cache=(--no-cache)
echo "reports in $out"

xcodegen generate -q

status=0
for path in "$@"; do
  name=$(echo "${path%/}" | tr '/' '_')
  run="$out/$name"
  mkdir -p "$run/tmp"
  echo "== $path"
  if ! TMPDIR="$run/tmp" "$SMT_BIN" . \
      --project Bibliada.xcodeproj --scheme Bibliada --destination "platform=macOS" \
      --xcodebuild-arg CODE_SIGNING_ALLOWED=NO --xcodebuild-arg CODE_SIGNING_REQUIRED=NO \
      --target BibliadaTests --testing-framework swift-testing --operator-tier experimental \
      --sources-path "$path" ${cache[@]+"${cache[@]}"} \
      --output "$run/report.json" --markdown-output "$run/report.md" >"$run/run.log" 2>&1; then
    echo "run failed; log: $run/run.log" >&2
    status=1
    [ -f "$run/report.json" ] || continue
  fi
  jq -r '
    .files | to_entries[] |
    .key as $file |
    [.value.mutants[].status] as $s |
    ($s | map(select(. == "Killed" or . == "Timeout" or . == "RuntimeError")) | length) as $detected |
    ($s | map(select(. == "Survived" or . == "NoCoverage")) | length) as $undetected |
    "\($file | ltrimstr("/")): \($detected)/\($detected + $undetected) killed" +
      (if $detected + $undetected > 0 then " (\(100 * $detected / ($detected + $undetected) | floor)%)" else "" end) +
      (if ($s | length) > $detected + $undetected then ", \(($s | length) - $detected - $undetected) not counted" else "" end),
    (.value.mutants[] | select(.status == "Survived" or .status == "NoCoverage") |
      "  \($file | ltrimstr("/")):\(.location.start.line):\(.location.start.column) \(.status) \(.mutatorName): \(.description)")
  ' "$run/report.json"
done
exit $status
