#!/usr/bin/env python3
"""Checks docs/effects.tsv against the code and the flow graph.

Every non-private func and computed var of a type that conforms to `EffectWrapper` needs a row whose
symbol is `Type.member`; every row names such a member; every store row's target is a node id of
docs/flows/graph-v2/node.tsv or starts with `const:`. Primitive rows have target `-`.
Run by scripts/check-manifest.sh. Exit status 1 when a rule is broken.
"""
import csv
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

COLUMNS = ["symbol", "layer", "effect_kind", "domain", "target", "note"]
LAYERS = {"primitive", "store"}
KINDS = {"read", "write", "delete", "call"}
DOMAINS = {"shared", "app_private", "file", "system", "time", "const"}

# While the graph renames its state nodes, a target spelled with the new suffix also matches a node
# spelled with the old one. Delete this mapping once the rename has merged.
GRAPH_NODE_RENAMES = [("_shared", "_group"), ("_app_private", "_app")]

TYPE_LINE = re.compile(r"\b(?:struct|class|enum|actor|protocol)\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*([^{]*)")
FUNC_LINE = re.compile(r"\bfunc\s+(\w+)")
VAR_LINE = re.compile(r"\bvar\s+(\w+)\s*:[^={}]*\{\s*$")


def clean(line):
    line = re.sub(r'"(?:[^"\\]|\\.)*"', '""', line)
    return re.sub(r"//.*", "", line)


def wrapper_members():
    found = set()
    for top in ("App", "Shared", "Widget"):
        for r, _, fs in os.walk(os.path.join(ROOT, top)):
            for name in fs:
                if name.endswith(".swift"):
                    found |= members_of(os.path.join(r, name))
    return found


def members_of(path):
    found = set()
    stack = []
    for raw in open(path):
        line = clean(raw)
        m = TYPE_LINE.search(line)
        entry = None
        if m and re.search(r"\bEffectWrapper\b", m.group(2)):
            entry = m.group(1)
        if stack and stack[-1][0] == "wrapper" and not re.search(r"\b(?:private|fileprivate)\b", line):
            f = FUNC_LINE.search(line) or VAR_LINE.search(line)
            if f:
                found.add(f"{stack[-1][1]}.{f.group(1)}")
        for ch in line:
            if ch == "{":
                stack.append(("wrapper", entry) if entry else ("other", None))
                entry = None
            elif ch == "}" and stack:
                stack.pop()
    return found


def node_ids():
    with open(os.path.join(ROOT, "docs/flows/graph-v2/node.tsv"), newline="") as f:
        return {row["id"] for row in csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE)}


def target_known(target, nodes):
    if target in nodes or target.startswith("const:"):
        return True
    return any(target.endswith(new) and target[: -len(new)] + old in nodes for new, old in GRAPH_NODE_RENAMES)


def main():
    problems = []
    with open(os.path.join(ROOT, "docs/effects.tsv"), newline="") as f:
        reader = csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE)
        header = next(reader)
        if header != COLUMNS:
            problems.append(f"docs/effects.tsv header must be {COLUMNS}")
        rows = [r for r in reader if r]
    nodes = node_ids()
    symbols = set()
    for n, row in enumerate(rows, 2):
        if len(row) != len(COLUMNS):
            problems.append(f"docs/effects.tsv:{n}: {len(row)} columns, expected {len(COLUMNS)}")
            continue
        symbol, layer, kind, domain, target, _ = row
        if symbol in symbols:
            problems.append(f"docs/effects.tsv:{n}: duplicate row for {symbol}")
        symbols.add(symbol)
        if layer not in LAYERS:
            problems.append(f"docs/effects.tsv:{n}: layer {layer!r} is not one of {sorted(LAYERS)}")
        if kind not in KINDS:
            problems.append(f"docs/effects.tsv:{n}: effect_kind {kind!r} is not one of {sorted(KINDS)}")
        if domain not in DOMAINS:
            problems.append(f"docs/effects.tsv:{n}: domain {domain!r} is not one of {sorted(DOMAINS)}")
        if layer == "primitive" and target != "-":
            problems.append(f"docs/effects.tsv:{n}: a primitive row's target is '-'")
        if layer == "store" and not target_known(target, nodes):
            problems.append(f"docs/effects.tsv:{n}: target {target!r} is not a node in docs/flows/graph-v2/node.tsv")
    code = wrapper_members()
    for s in sorted(code - symbols):
        problems.append(f"{s} is a wrapper member with no row in docs/effects.tsv")
    for s in sorted(symbols - code):
        problems.append(f"docs/effects.tsv names {s}, which is not a member of an EffectWrapper type")
    if problems:
        print("manifest check failed:")
        for p in problems:
            print("  " + p)
        return 1
    print("manifest checks passed")
    return 0


sys.exit(main())
