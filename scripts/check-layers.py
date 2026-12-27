#!/usr/bin/env python3
"""Static layer checks: allowed imports per folder, allowed references between folders, type docs.

Run from anywhere; also run by scripts/check-seams.sh. Exit status 1 when a rule is broken.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

SYSTEM_BASE = {"Foundation", "CoreGraphics", "Observation"}
UI = {"SwiftUI", "AppKit"}

IMPORT_RULES = [
    (r"^Shared/Platform/Live[A-Za-z]*\.swift$", SYSTEM_BASE | UI | {"ServiceManagement", "UniformTypeIdentifiers", "WidgetKit"}),
    (r"^Shared/Platform/", SYSTEM_BASE | {"Security"}),
    (r"^Shared/.*(\+SwiftUI|View)\.swift$", SYSTEM_BASE | UI),
    (r"^Shared/", SYSTEM_BASE),
    (r"^Widget/", SYSTEM_BASE | {"SwiftUI", "WidgetKit", "AppIntents", "OSLog"}),
    (r"^App/Settings/General/", SYSTEM_BASE | UI | {"ServiceManagement"}),
    (r"^App/Settings/Verses/ImportExport/PoolIOPanels\.swift$", SYSTEM_BASE | UI | {"UniformTypeIdentifiers"}),
    (r"^App/Refresh/WidgetReloader\.swift$", SYSTEM_BASE | UI | {"WidgetKit"}),
    (r"^App/", SYSTEM_BASE | UI),
]

SHARED = "Shared/"
DEPENDENCY_RULES = {
    "Shared/Platform": [],
    "Widget": [SHARED],
    "App/Menu": [SHARED],
    "App/Overlay": [SHARED],
    "App/Shared": [SHARED],
    "App/Refresh": [SHARED, "App/Overlay"],
    "App/Popover": [SHARED, "App/Refresh", "App/Overlay", "App/Settings", "App/Settings/", "App/Launch"],
    "App/Launch": [SHARED, "App/"],
}
TAB_PREFIX = "App/Settings/"

TYPE_DECL = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|private|fileprivate|internal|final|indirect|nonisolated)\s+)*"
    r"(?:struct|class|enum|protocol|actor)\s+(\w+)"
)

PROPERTY_DECL = re.compile(
    r"^\s*(?:@[\w.]+(?:\([^)]*\))?\s+)*(?:(?:public|private(?:\(set\))?|fileprivate|internal|final|static|lazy|nonisolated(?:\(unsafe\))?|weak|unowned|override)\s+)*(?:let|var)\s+(\w+)"
)
TYPE_OPEN = re.compile(r"^\s*(?:@[\w.]+(?:\([^)]*\))?\s+)*(?:(?:public|private|fileprivate|internal|final|indirect|nonisolated)\s+)*(?:struct|class|enum|protocol|actor|extension)\b")
PROPERTY_EXEMPT = {"body"}


def member_properties(lines):
    """Yields (index, name) of properties declared directly in a type body."""
    stack = []
    pending = None
    for i, raw in enumerate(lines):
        line = re.sub(r"//.*", "", raw)
        line = re.sub(r'"(?:[^"\\]|\\.)*"', '""', line)
        kind = "type" if TYPE_OPEN.match(line) else "other"
        if stack and stack[-1] == "type":
            m = PROPERTY_DECL.match(line)
            if m:
                yield i, m.group(1)
        for ch in line:
            if ch == "{":
                stack.append(kind)
                kind = "other"
            elif ch == "}":
                if stack:
                    stack.pop()


def unit(path):
    parts = path.split("/")
    if parts[0] == "App":
        if parts[1] == "Settings" and len(parts) > 3:
            return "App/Settings/" + parts[2]
        return "App/" + parts[1]
    if parts[0] == "Shared":
        return "Shared/" + parts[1]
    return parts[0]


def allowed_targets(src):
    if src in DEPENDENCY_RULES:
        return DEPENDENCY_RULES[src]
    if src.startswith("Shared/"):
        return [SHARED]
    if src == "App/Settings":
        return [SHARED, "App/Shared", "App/Settings", "App/Settings/"]
    if src.startswith(TAB_PREFIX):
        return [SHARED, "App/Shared", src]
    return [SHARED]


def permitted(src, dst):
    for a in allowed_targets(src):
        if dst == a or (a.endswith("/") and dst.startswith(a)):
            return True
    return dst == src


def strip_comments(text):
    return re.sub(r"//.*", "", text)


def main():
    failures = []

    files = []
    for top in ("App", "Shared", "Widget"):
        for r, _, fs in os.walk(top):
            files += [os.path.join(r, f) for f in fs if f.endswith(".swift")]
    files.sort()

    for f in files:
        text = open(f).read()
        allowed = next(a for pat, a in IMPORT_RULES if re.search(pat, f))
        for m in re.finditer(r"^import\s+(\w+)", text, re.M):
            if m.group(1) not in allowed:
                failures.append(f"import rule: {f} imports {m.group(1)}, allowed here: {', '.join(sorted(allowed))}")

    if re.search(r"^packages:", open("project.yml").read(), re.M):
        failures.append("project.yml declares packages; the app uses system frameworks only")

    declared = {}
    for f in files:
        for line in open(f):
            m = TYPE_DECL.match(line)
            if m and not line.lstrip().startswith("//"):
                declared.setdefault(m.group(1), set()).add(unit(f))
    unique = {t: next(iter(us)) for t, us in declared.items() if len(us) == 1 and len(t) > 3}

    for f in files:
        src = unit(f)
        text = strip_comments(open(f).read())
        for t, dst in unique.items():
            if dst != src and not permitted(src, dst) and re.search(r"\b" + re.escape(t) + r"\b", text):
                failures.append(f"layer rule: {f} ({src}) uses {t} from {dst}")

    for f in files:
        lines = open(f).read().split("\n")
        for i, line in enumerate(lines):
            if TYPE_DECL.match(line) and not re.search(r"enum CodingKeys\b", line):
                j = i - 1
                while j >= 0 and re.match(r"^\s*@\w+", lines[j]):
                    j -= 1
                if j < 0 or not lines[j].lstrip().startswith("///"):
                    failures.append(f"doc rule: {f}:{i + 1} type has no /// doc comment")

    for f in files:
        lines = open(f).read().split("\n")
        for i, name in member_properties(lines):
            if name in PROPERTY_EXEMPT:
                continue
            j = i - 1
            while j >= 0 and re.match(r"^\s*@[\w.]+", lines[j]):
                j -= 1
            if j < 0 or not lines[j].lstrip().startswith("///"):
                failures.append(f"doc rule: {f}:{i + 1} property {name} has no /// doc comment")

    if failures:
        print("layer check failed:")
        for x in failures:
            print("  " + x)
        return 1
    print("layer checks passed")
    return 0


sys.exit(main())
