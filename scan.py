#!/usr/bin/env python3
"""Counts which real functions couplet can check, without building anything. Prints the reach table."""
import collections, re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from couplet import ROOT, read_functions, root_file

reasons, checkable, crates = collections.Counter(), [], 0
for top in ["tests/programs", "examples", "tests/first_programs"]:
    for build in sorted((ROOT / top).rglob("BUILD.bazel")):
        d, root = build.parent, root_file(build.parent)
        if not root or not re.search(r"(rattle_library|rattle_binary|program_test)\(\s*name", build.read_text()):
            continue
        crates += 1
        for f in read_functions(root.read_text()):
            why = f.skip or "checkable"
            why = re.sub(r"parameter \w+: .*? is", "a parameter is", why)
            why = re.sub(r"result type .*? is", "the result is", why)
            reasons[why] += 1
            if not f.skip:
                checkable.append(f"{d.relative_to(ROOT)}:{f.name}")
print(f"{crates} crates, {sum(reasons.values())} top-level pub fns in root files")
for why, n in reasons.most_common():
    print(f"| {n} | {why} |")
print("checkable:", " ".join(checkable))
