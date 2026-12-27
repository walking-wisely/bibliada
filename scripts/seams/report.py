#!/usr/bin/env python3
"""Reads semgrep JSON on stdin. `ids`: prints each rule id that fired, `EXEMPT-HIT id` for a LiveExempt file.
`files`: prints one line per file with its violation count and the rule:line list."""
import collections
import json
import sys

data = json.load(sys.stdin)
if sys.argv[1] == "ids":
    for r in data["results"]:
        rule = r["check_id"].split(".")[-1]
        print(("EXEMPT-HIT " + rule) if "LiveExempt" in r["path"] else rule)
else:
    per = collections.defaultdict(list)
    for r in data["results"]:
        per[r["path"]].append(r["check_id"].split(".")[-1].removeprefix("effects-") + ":" + str(r["start"]["line"]))
    for path in sorted(per):
        print(f"  {path}: {len(per[path])} ({', '.join(per[path])})")
