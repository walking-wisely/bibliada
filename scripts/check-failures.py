#!/usr/bin/env python3
"""Checks that the flow graph's handled failures and the tests agree.

A failure whose verdict status is `handled` must name tests in `handled_by` as `path#function`
separated by `;`, and each must exist. A failure that names tests must be marked `handled`.
Run by scripts/check-seams.sh. Exit status 1 when a rule is broken.
"""
import csv
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GRAPH = os.path.join(ROOT, "docs/flows/graph-v2")


def table(name):
    with open(os.path.join(GRAPH, name), newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


def main():
    status = {v["claim_id"]: v["status"] for v in table("verdict.tsv") if v["claim_table"] == "failure"}
    problems = []
    for row in table("failure.tsv"):
        fid, refs = row["id"], [r.strip() for r in row["handled_by"].split(";") if r.strip()]
        handled = status.get(fid) == "handled"
        if handled and not refs:
            problems.append(f"{fid}: handled but names no test in handled_by")
        if refs and not handled:
            problems.append(f"{fid}: names tests but its status is '{status.get(fid)}', not handled")
        for ref in refs:
            path, _, function = ref.partition("#")
            full = os.path.join(ROOT, path)
            if not function or not os.path.isfile(full):
                problems.append(f"{fid}: '{ref}' is not path#function of an existing file")
            elif not re.search(rf"\bfunc {re.escape(function)}\b", open(full).read()):
                problems.append(f"{fid}: no test function '{function}' in {path}")
    for p in problems:
        print(f"failure check: {p}")
    if problems:
        sys.exit(1)
    print("failure checks passed")


main()
