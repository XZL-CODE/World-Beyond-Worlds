#!/usr/bin/env python3
"""The calls of the game on one page: head comments, signals, public variables and functions of core/ and creatures/.
   python3 tools/api.py [file.gd ...] > api.txt"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LINE = re.compile(r"^(static func|func|signal|static var|@export var|var) ([a-z]\w*)(.*)$")


def digest(path):
    head, out, note = [], [], []
    begun = False
    for l in path.read_text().split("\n"):
        if l.startswith("##") and not l.startswith("## ---"):
            (note if begun else head).append(l[2:].strip())
            continue
        if not l.strip() or l.startswith(("class_name", "extends")):
            begun = begun or bool(head)
            note = []
            continue
        m = LINE.match(l)
        if m:
            begun = True
            body = re.sub(r"\s{2,}##", "     ##", l.rstrip())
            if "func" in m.group(1):
                body = body.rstrip(":").replace(" -> void", "")
            if len(body) > 240:
                body = body[:237] + "..."
            out.append("  " + body + ("     ## " + " ".join(note) if note and "##" not in body else ""))
        note = []
    return ["  " + h for h in head] + out


files = [ROOT / f for f in sys.argv[1:]] or sorted(p for d in ("core", "creatures") for p in (ROOT / d).rglob("*.gd"))
for path in files:
    print("=== " + str(path.relative_to(ROOT)))
    print("\n".join(digest(path)))
