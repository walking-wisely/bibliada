#!/bin/bash
# Fails when docs/effects.tsv and the wrapper methods in the code disagree, or a target is not a graph node.
cd "$(dirname "${BASH_SOURCE[0]}")/.."
exec python3 -I scripts/check-manifest.py
