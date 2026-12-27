#!/bin/bash
# Bans raw side effects outside the wrappers (rules in scripts/seams/*.yml) and proves each rule fires.
# Run from anywhere; also run by check-seams.sh.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# One switch: 1 makes a raw use outside the wrappers fail the build. Off until every call site is migrated.
STRICT="${STRICT:-1}"

if ! command -v semgrep >/dev/null; then echo "effect check failed: semgrep is not installed"; exit 1; fi
semgrep_run() { semgrep --metrics=off --disable-version-check --quiet --json "$@" 2>/dev/null; }

status=0
expected=$(grep -hE '^  - id: ' scripts/seams/*.yml | sed 's/^  - id: //' | sort)
fired=$(semgrep_run --config scripts/seams scripts/seams/fixtures | python3 -I scripts/seams/report.py ids | sort -u)
missing=$(comm -23 <(echo "$expected") <(echo "$fired" | grep -v '^EXEMPT-HIT'))
exempt=$(echo "$fired" | grep '^EXEMPT-HIT' || true)
if [ -n "$missing" ]; then echo "effect check failed: rules that did not flag the planted fault:"; printf '  %s\n' $missing; status=1; fi
if [ -n "$exempt" ]; then echo "effect check failed: a Live*.swift file was flagged:"; printf '  %s\n' "$exempt"; status=1; fi

report=$(semgrep_run --config scripts/seams App Shared Widget | python3 -I scripts/seams/report.py files)
if [ -n "$report" ]; then
  if [ "$STRICT" = 1 ]; then
    echo "effect check failed: raw side effects outside the wrappers"; echo "$report"; status=1
  else
    echo "effect check (not enforced; STRICT=1 enforces): raw side effects outside the wrappers"; echo "$report"
  fi
fi
[ $status -eq 0 ] && echo "effect checks passed"
exit $status
