#!/usr/bin/env python3
"""Couplet: checks how strong a Rattle function's `ensures` contract is.

For each pub function, it asks AnTT one question: can two different results both meet the
contract for the same input? It never edits the crate: it works on a copy under work/.

    couplet check <crate>...                 verdicts for each crate (a folder under rattle/)
    couplet accept <fn> --reason "..."       mark a loose function (a COUPLET) as loose on purpose
"""

import argparse
import hashlib
import itertools
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent            # playground/couplet
ROOT = HERE.parent.parent                         # the rattle/ Bazel module
WORK = HERE / "work"                              # copies of crates; safe to delete
EVIDENCE = HERE / "evidence"                      # witness implementations for LOOSE
REPORTS = HERE / "reports"
LEDGER = HERE / "couplet.ledger.json"
LAST_RUN = WORK / "last_run.json"

# Unsigned integer types and their width in bits. A clause sees them as ℕ below 2^bits.
WIDTHS = {"u8": 8, "u16": 16, "u32": 32, "u64": 64}
CRATE_LIMIT = 600   # seconds for all of one crate's builds; then the rest is DRAFT
BATCH_LIMIT = 1500  # seconds: no new crate starts after this, so a run stays under 30 minutes


# ---------------------------------------------------------------- reading the .rt source

class Function:
    def __init__(self, name, params, ret, attrs, has_ensures, has_requires, body_open):
        self.name = name            # e.g. "bigger"
        self.params = params        # [(name, type)]
        self.ret = ret              # type of the result, e.g. "u8"
        self.total = "#[total]" in attrs
        self.has_ensures = has_ensures
        self.has_requires = has_requires
        self.body_open = body_open  # index of the body's `{` in the source text
        self.skip = None            # a reason, if couplet can't check it


def strip_comments(text):
    # Replace comments with spaces so that indexes still match the original text.
    return re.sub(r"//[^\n]*", lambda m: " " * len(m.group()), text)


def matching_close(text, open_index, open_char, close_char):
    depth = 0
    for i in range(open_index, len(text)):
        if text[i] == open_char:
            depth += 1
        elif text[i] == close_char:
            depth -= 1
            if depth == 0:
                return i
    raise ValueError("unbalanced " + open_char)


def split_top(text, sep):
    """Split at `sep`, but not inside brackets."""
    parts, depth, start, i = [], 0, 0, 0
    while i < len(text):
        c = text[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif depth == 0 and text.startswith(sep, i):
            parts.append(text[start:i])
            start = i + len(sep)
            i += len(sep)
            continue
        i += 1
    parts.append(text[start:])
    return [p.strip() for p in parts]


CLAUSE_WORDS = r"(requires|ensures|spec|total_if|panics_only_if|io|limited_to|allows|canceled)"


def read_functions(source):
    """Find the pub functions at the top level of a crate's root file."""
    text = strip_comments(source)
    functions, depth, i = [], 0, 0
    pattern = re.compile(r"\bpub\s+fn\s+([A-Za-z_][A-Za-z0-9_]*)")
    while i < len(text):
        c = text[i]
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
        elif depth == 0:
            m = pattern.match(text, i)
            if m and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] == "_")):
                fn, i = read_one(text, m)
                functions.append(fn)
                continue
        i += 1
    return functions


def read_one(text, m):
    name = m.group(1)
    # The attributes are the `#[...]` lines just above.
    above = text[:m.start()].rstrip().split("\n")
    attrs = []
    while above and above[-1].strip().startswith("#["):
        attrs.append(above.pop().strip())
    i = m.end()
    generic = text[i] == "<"
    if generic:
        i = matching_close(text, i, "<", ">") + 1
    open_paren = text.index("(", i)
    close_paren = matching_close(text, open_paren, "(", ")")
    params = []
    for p in split_top(text[open_paren + 1:close_paren], ","):
        if not p:
            continue
        if ":" not in p:
            params.append((p, "self"))
        else:
            pname, ptype = p.split(":", 1)
            params.append((pname.strip().removeprefix("mut ").strip(), ptype.strip()))
    # After the parameters: `-> T`, then clauses with braces, then the body's `{`.
    i = close_paren + 1
    clauses, ret, body_open = [], None, None
    head_start = i
    while i < len(text):
        if text[i] == "{":
            before = text[head_start:i]
            word = re.search(CLAUSE_WORDS + r"(\s+[A-Za-z_][A-Za-z0-9_-]*)?\s*$", before)
            close = matching_close(text, i, "{", "}")
            if word:
                clauses.append(word.group(1))
                head_start = close + 1
                i = close + 1
                continue
            body_open = i
            break
        i += 1
    signature = text[close_paren + 1:body_open]
    r = re.match(r"\s*->\s*([A-Za-z0-9_]+)", signature)
    ret = r.group(1) if r else None
    fn = Function(name, params, ret, attrs, "ensures" in clauses, "requires" in clauses, body_open)
    if generic:
        fn.skip = "generic function"
    elif not fn.has_ensures:
        fn.skip = "no ensures"
    elif ret not in WIDTHS:
        fn.skip = f"result type {ret} is not an unsigned integer (u8 to u64)"
    else:
        for pname, ptype in params:
            if ptype not in WIDTHS:
                fn.skip = f"parameter {pname}: {ptype} is not an unsigned integer (u8 to u64)"
                break
    end = matching_close(text, body_open, "{", "}") + 1 if body_open is not None else len(text)
    return fn, end


# ---------------------------------------------------------------- the crate and its copy

def module_path(crate_dir):
    return crate_dir.resolve().relative_to(ROOT)


def crate_target(crate_dir):
    build = (crate_dir / "BUILD.bazel").read_text()
    m = re.search(r"(rattle_library|rattle_binary|program_test)\(\s*name\s*=\s*\"([^\"]+)\"", build)
    if not m:
        raise SystemExit(f"{crate_dir}: no rattle_library, rattle_binary or program_test in BUILD.bazel")
    return m.group(2)


def root_file(crate_dir):
    for name in ["lib.rt", "main.rt"]:
        if (crate_dir / "src" / name).exists():
            return crate_dir / "src" / name
    return None


def make_copy(crate_dir, tag=""):
    """Copy the crate under work/, so that nothing in the real crate changes."""
    name = re.sub(r"[^A-Za-z0-9_]", "_", str(module_path(crate_dir))) + tag
    copy = WORK / name
    if copy.exists():
        shutil.rmtree(copy)
    shutil.copytree(crate_dir, copy, ignore=shutil.ignore_patterns("bazel-*"))
    lib = copy / "proofs" / "Lib.antt"
    lib.parent.mkdir(exist_ok=True)
    if lib.exists():
        lib.write_text("pub mod Couplet\n" + lib.read_text())
    else:
        lib.write_text("pub mod Couplet\nfrom RattleGenerated.Prelude use ThisTarget\n"
                       "mod proofs ⦃this_target : ThisTarget⦄ where\n")
    return copy


def bazel_build(copy, target, timeout=CRATE_LIMIT):
    label = f"//{module_path(copy)}:{target}"
    start = time.time()
    try:
        run = subprocess.run(["bazel", "build", label], cwd=ROOT, capture_output=True,
                             text=True, timeout=max(timeout, 1))
        output, ok = run.stdout + run.stderr, run.returncode == 0
    except subprocess.TimeoutExpired as e:
        output, ok = f"TIMEOUT after {timeout:.0f} s\n", False
    return ok, output, time.time() - start


def errors_by_line(output, file_name):
    """Each AnTT error as (file, line, text)."""
    found = []
    for block in re.split(r"\n(?=error)", output):
        if not block.startswith("error"):
            continue
        where = re.search(r"-->\s*(\S+?):(\d+):\d+", block)
        if where:
            found.append((where.group(1), int(where.group(2)), block))
    return found


# ---------------------------------------------------------------- AnTT text

HEADER = """from RattleGenerated.Prelude use ThisTarget
mod Couplet ⦃this_target : ThisTarget⦄ where

from RattleGenerated.Prelude use inl, inr, ℕ, ◌≡◌, ◌≢◌, ◌≤◌, ◌<◌, ◌⊎◌
from RattleDescriptions.Calls use ThisCall
from RattleOwnership.Formula.Forms use Trivial
from Rattle.{crate}.contracts use {names}
"""


class Lemmas:
    """Builds Couplet.antt, remembering which lines belong to which lemma."""

    def __init__(self, crate, functions):
        names = ", ".join(f"{f.name}-ensures, {f.name}-requires" for f in functions)
        self.text = HEADER.format(crate=crate, names=names)
        self.ranges = []  # (first line, last line, key)

    def add(self, key, text):
        first = self.text.count("\n") + 2
        self.text += "\n" + text.rstrip() + "\n"
        self.ranges.append((first, self.text.count("\n"), key))

    def key_at(self, line):
        for first, last, key in self.ranges:
            if first <= line <= last:
                return key
        return None


def binders(f):
    """The lemma's names for the inputs, prefixed so they can't clash with ours."""
    return [f"in_{p}" for p, _ in f.params]


def ranges(f, names):
    return [f"{n} < {2 ** WIDTHS[t]}" for n, (_, t) in zip(names, f.params)]


def common(f):
    ins = binders(f)
    return ins, " ".join(ins), f"(ct : Trivial {{𝓁}}) (cc : ThisCall)"


def probe_lemmas(f, lemmas):
    ins, args, ctx = common(f)
    lemmas.add(("probe-ens", f.name),
               f"couplet-probe-ens-{f.name} {{𝓁}} : {ctx} ({' '.join(ins + ['res_r'])} : ℕ) → "
               f"{f.name}-ensures ct cc {args} res_r → ⊥\n"
               f"couplet-probe-ens-{f.name} ct cc {args} res_r h = h")
    lemmas.add(("probe-req", f.name),
               f"couplet-probe-req-{f.name} {{𝓁}} : {ctx} {'(' + ' '.join(ins) + ' : ℕ)' if ins else ''} → "
               f"{f.name}-requires ct cc {args} → ⊥\n"
               f"couplet-probe-req-{f.name} ct cc {args} h = h")


def vacuous_lemma(f):
    ins, args, ctx = common(f)
    hyps = " → ".join(ranges(f, ins) + [f"{f.name}-requires ct cc {args}"])
    names = [f"rg{i}" for i in range(len(ins))] + ["hq"]
    group = f"({' '.join(ins)} : ℕ) → " if ins else ""
    return (f"pub couplet-vacuous-{f.name} {{𝓁}} : {ctx} {group}{hyps} → ⊥\n"
            f"couplet-vacuous-{f.name} ct cc {args} {' '.join(names)} = omega ({', '.join(names)})")


def unique_head(f, suffix, req):
    ins, args, ctx = common(f)
    rb = 2 ** WIDTHS[f.ret]
    hyps = ranges(f, ins) + [f"res_r < {rb}", f"res_s < {rb}", f"{f.name}-requires ct cc {args}",
                             f"{f.name}-ensures ct cc {args} res_r", f"{f.name}-ensures ct cc {args} res_s"]
    names = [f"rg{i}" for i in range(len(ins))] + ["rgr", "rgs", "hq", "hr", "hs"]
    facts = [n for n in names if not (n == "hq" and req.startswith("Unit"))]   # omega refuses a Unit
    head = (f"pub couplet-{suffix}-{f.name} {{𝓁}} : {ctx} ({' '.join(ins + ['res_r', 'res_s'])} : ℕ) → "
            f"{' → '.join(hyps)} → res_r ≡ res_s\n"
            f"couplet-{suffix}-{f.name} ct cc {args} res_r res_s {' '.join(names)} = ")
    return head, facts


def unique_omega(f, req):
    head, names = unique_head(f, "unique", req)
    return head + f"omega ({', '.join(names)})"


def unique_split(f, shape, req, limit=64):
    """Case-split each ⊎ of hr and hs, then omega in each case. None if there is no ⊎."""
    head, names = unique_head(f, "unique-split", req)
    counter = itertools.count()
    leaves = [0]

    def gen(pending, facts):
        while pending:
            term, tree = pending[0]
            pending = pending[1:]
            kind = tree[0]
            if kind == "lift":
                pending = [(term + ".lower", tree[1])] + pending
            elif kind == "and":
                pending = [(f"{term}.{i}", t) for i, t in enumerate(tree[1])] + pending
            elif kind == "or":
                a, b = f"cs{next(counter)}", f"cs{next(counter)}"
                rest = [x for x in facts if x != term]   # a split variable can't be used in its own arms
                left = gen([(a, tree[1])] + pending, rest + [a])
                right = gen([(b, tree[2])] + pending, rest + [b])
                return f"elim {term} [ inl {a} ↦ {left} | inr {b} ↦ {right} ]"
        leaves[0] += 1
        return f"omega ({', '.join(facts)})"

    if not has_or(shape):
        return None
    body = gen([("hr", shape), ("hs", shape)], names)
    if leaves[0] > limit:
        return None
    return head + body


# ---------------------------------------------------------------- the shape of a contract

def parse_shape(text):
    """Turn AnTT's computed type into ("lift", t) | ("and", [t]) | ("or", a, b) | ("atom", s)."""
    text = text.strip()
    while text.startswith("(") and matching_close(text, 0, "(", ")") == len(text) - 1:
        text = text[1:-1].strip()
    m = re.match(r"Lift \{[^}]*\} \(", text)
    if m and matching_close(text, m.end() - 1, "(", ")") == len(text) - 1:
        return ("lift", parse_shape(text[m.end():-1]))
    # AnTT prints `A ⊎ B × C` for `A ⊎ (B × C)`: × binds tighter, and ⊎ groups to the right.
    ors = split_top(text, " ⊎ ")
    if len(ors) > 1:
        return ("or", parse_shape(ors[0]), parse_shape(" ⊎ ".join(ors[1:])))
    ands = split_top(text, " × ")
    if len(ands) > 1:
        return ("and", [parse_shape(a) for a in ands])
    return ("atom", text)


def has_or(shape):
    kind = shape[0]
    return kind == "or" or (kind == "lift" and has_or(shape[1])) or \
        (kind == "and" and any(has_or(t) for t in shape[1]))


def proof_of(shape_text):
    """A term that proves a contract at concrete numbers, if it holds there."""
    if shape_text is None:
        return "grind"
    t = shape_text.strip()
    if t.startswith("Unit"):
        return "tt"
    if t.startswith("Lift"):
        return "record { lower = grind }"
    return "grind"


def computed_types(output, lemmas, file_name):
    """From the probes' refusals, the computed type of each ensures and requires."""
    found = {}
    for path, line, block in errors_by_line(output, file_name):
        if not path.endswith(file_name):
            continue
        key = lemmas.key_at(line)
        m = re.search(r"computed as far as they go, the two types are `[^`]*` \(expected\) and `([^`]*)`\s*\(found\)", block)
        if key:
            found[key] = m.group(1) if m else None   # refused, but in a way we can't read
    return found


def counterexample(block, f):
    m = re.search(r"at ((?:`[^`]+` = \d+(?:, )?)+)", block)
    if not m:
        return None
    values = dict(re.findall(r"`([^`]+)` = (\d+)", m.group(1)))
    inputs = {p: int(values.get(f"in_{p}", 0)) for p, _ in f.params}
    if "res_r" not in values and "res_s" not in values:
        return None
    return {"inputs": inputs, "r": int(values.get("res_r", 0)), "s": int(values.get("res_s", 0))}


def confirm_lemma(f, cex, req_text, ens_text, tag):
    """AnTT checks that this input meets requires, and that both results meet ensures."""
    args = " ".join(str(cex["inputs"][p]) for p, _ in f.params)
    rb = 2 ** WIDTHS[f.ret]
    r, s = cex["r"], cex["s"]
    parts = [(f"{v} < {2 ** WIDTHS[t]}", "omega") for (p, t) in f.params for v in [cex["inputs"][p]]]
    parts += [(f"{r} < {rb}", "omega"), (f"{s} < {rb}", "omega"), (f"◌≢◌ {{A = ℕ}} {r} {s}", "λ e. absurd (omega e)"),
              (f"{f.name}-requires ct cc {args}", proof_of(req_text)),
              (f"{f.name}-ensures ct cc {args} {r}", proof_of(ens_text)),
              (f"{f.name}-ensures ct cc {args} {s}", proof_of(ens_text))]
    return (f"pub couplet-confirm{tag}-{f.name} {{𝓁}} : (ct : Trivial {{𝓁}}) (cc : ThisCall) → "
            f"{' × '.join('(' + p + ')' for p, _ in parts)}\n"
            f"couplet-confirm{tag}-{f.name} ct cc = ({', '.join(q for _, q in parts)})")


def impossible_lemma(f, inputs, req_text, tag):
    """At this input, requires holds and no result meets ensures."""
    args = " ".join(str(inputs[p]) for p, _ in f.params)
    rb = 2 ** WIDTHS[f.ret]
    return (f"pub couplet-impossible{tag}-{f.name} {{𝓁}} : (ct : Trivial {{𝓁}}) (cc : ThisCall) → "
            f"({f.name}-requires ct cc {args}) × ((res_r : ℕ) → res_r < {rb} → {f.name}-ensures ct cc {args} res_r → ⊥)\n"
            f"couplet-impossible{tag}-{f.name} ct cc = ({proof_of(req_text)}, λ res_r rgr hr. omega (rgr, hr))")


def candidate_inputs(f, limit=27):
    choices = [[0, 1, 2 ** WIDTHS[t] - 1] for _, t in f.params]
    return [dict(zip([p for p, _ in f.params], combo)) for combo in itertools.islice(itertools.product(*choices), limit)]


# ---------------------------------------------------------------- one crate

def check_crate(crate_dir, witness=True, log=lambda text: print(text, file=sys.stderr)):
    crate_dir = (ROOT / crate_dir).resolve() if not Path(crate_dir).is_absolute() else Path(crate_dir)
    target, root = crate_target(crate_dir), root_file(crate_dir)
    if root is None:
        return {"crate": str(module_path(crate_dir)), "error": "no src/lib.rt or src/main.rt", "functions": []}
    functions = read_functions(root.read_text())
    checked = [f for f in functions if not f.skip]
    results = {f.name: {"function": f.name, "verdict": "unknown", "why": "not checked: " + f.skip} for f in functions if f.skip}
    crate_name = target
    report = {"crate": str(module_path(crate_dir)), "target": target, "functions": []}
    if not checked:
        report["functions"] = list(results.values())
        return report

    copy = make_copy(crate_dir)
    couplet_file = copy / "proofs" / "Couplet.antt"
    deadline = time.time() + CRATE_LIMIT

    def run(lemmas, label):
        couplet_file.write_text(lemmas.text)
        ok, output, secs = bazel_build(copy, target, deadline - time.time())
        log(f"  {label}: {'ok' if ok else 'refused'} in {secs:.0f} s")
        (copy / f"couplet-{label}.log").write_text(output)
        (copy / f"couplet-{label}.antt").write_text(lemmas.text)
        errors = errors_by_line(output, "Couplet.antt")
        outside = [e for e in errors if not e[0].endswith("Couplet.antt")]
        return ok, output, errors, outside

    # 1. Probe: what does each contract compute to?
    lemmas = Lemmas(crate_name, checked)
    for f in checked:
        probe_lemmas(f, lemmas)
    ok, output, errors, outside = run(lemmas, "probe")
    # The probes are wrong on purpose, so AnTT must refuse them. A passing build means that this crate's
    # proofs aren't checked (as with `proved = False`), and then no lemma would mean anything.
    if outside or output.startswith("TIMEOUT") or ok:
        reason = ("the crate doesn't build as it is" if outside else
                  "over the 10 minute limit for one crate" if not ok else
                  "its proofs aren't checked (the deliberately wrong probes passed)")
        for f in checked:
            results[f.name] = {"function": f.name, "verdict": "unknown", "why": reason}
        report["functions"] = list(results.values())
        report["log"] = str(copy / "couplet-probe.log")
        return report
    types = computed_types(output, lemmas, "Couplet.antt")
    shapes, contract_text = {}, {}
    for f in checked:
        # No refusal at all means the type is ⊥ already. A refusal we can't read leaves it unknown.
        ens = types.get(("probe-ens", f.name), "⊥")
        req = types.get(("probe-req", f.name), "⊥")
        shapes[f.name] = (req or "?", ens or "?", parse_shape(ens) if ens else ("atom", "?"))
        contract_text[f.name] = f"requires: {req}\nensures: {ens}"

    # 2. Vacuous, impossible and unique, all in one build.
    lemmas = Lemmas(crate_name, checked)
    for f in checked:
        req, ens, shape = shapes[f.name]
        if not req.startswith("Unit"):
            lemmas.add(("vacuous", f.name), vacuous_lemma(f))
        if not f.total:
            for k, inputs in enumerate(candidate_inputs(f)):
                lemmas.add(("impossible", f.name, k), impossible_lemma(f, inputs, req, k))
        lemmas.add(("unique", f.name), unique_omega(f, req))
        split = unique_split(f, shape, req)
        if split:
            lemmas.add(("unique-split", f.name), split)
    ok, output, errors, outside = run(lemmas, "check")
    failed = {}
    for path, line, block in errors:
        key = lemmas.key_at(line) if path.endswith("Couplet.antt") else None
        if key:
            failed.setdefault(key, []).append(block)
    proved = {r[2] for r in lemmas.ranges if r[2] not in failed}
    if outside or output.startswith("TIMEOUT"):
        proved = set()

    # 3. Confirm each counterexample, so that LOOSE is checked too.
    candidates = {}
    for f in checked:
        found = []
        for key in [("unique", f.name), ("unique-split", f.name)]:
            for block in failed.get(key, []):
                cex = counterexample(block, f)
                if cex and cex["r"] != cex["s"] and cex not in found:
                    found.append(cex)
        candidates[f.name] = found[:3]
    confirm = Lemmas(crate_name, checked)
    for f in checked:
        req, ens, _ = shapes[f.name]
        if ("unique", f.name) not in proved and ("unique-split", f.name) not in proved:
            for k, cex in enumerate(candidates[f.name]):
                confirm.add(("confirm", f.name, k), confirm_lemma(f, cex, req, ens, k))
    confirmed = set()
    if confirm.ranges:
        ok, output, errors, outside = run(confirm, "confirm")
        bad = {confirm.key_at(line) for path, line, _ in errors if path.endswith("Couplet.antt")}
        if not outside:
            confirmed = {r[2] for r in confirm.ranges if r[2] not in bad}

    # 4. Decide, then rebuild with only the winning proofs: that build has to pass.
    final = Lemmas(crate_name, checked)
    keep = {}
    for f in checked:
        req, ens, shape = shapes[f.name]
        entry = {"function": f.name, "contract": contract_text[f.name],
                 "hash": hashlib.sha256(contract_text[f.name].encode()).hexdigest()[:16]}
        impossible = [k for k in proved if k[0] == "impossible" and k[1] == f.name]
        if ("vacuous", f.name) in proved:
            entry.update(verdict="impossible", strategy="omega", why="requires is contradictory: no input is allowed")
            keep[f.name] = [("vacuous", f.name)]
        elif impossible:
            k = sorted(impossible)[0]
            entry.update(verdict="impossible", strategy="omega",
                         why="no result meets ensures at this input", example=candidate_inputs(f)[k[2]])
            keep[f.name] = [k]
        elif ("unique", f.name) in proved:
            entry.update(verdict="tight", strategy="omega")
            keep[f.name] = [("unique", f.name)]
        elif ("unique-split", f.name) in proved:
            entry.update(verdict="tight", strategy="split ⊎ + omega")
            keep[f.name] = [("unique-split", f.name)]
        else:
            done = sorted(k for k in confirmed if k[1] == f.name)
            if done:
                cex = candidates[f.name][done[0][2]]
                entry.update(verdict="loose", strategy="omega counterexample, confirmed by grind",
                             counterexample=cex)
                keep[f.name] = [done[0]]
            else:
                entry.update(verdict="unknown", why=unknown_reason(failed, f))
                keep[f.name] = []
        if entry["verdict"] in ("tight", "loose"):
            entry["existence"] = "holds: total and verified" if f.total else "not refuted at 0, 1 and max"
        entry["strategies"] = {
            "omega": "proved" if ("unique", f.name) in proved else "not proved",
            "split ⊎ + omega": ("proved" if ("unique-split", f.name) in proved else "not proved")
            if has_or(shape) else "no ⊎ to split"}
        results[f.name] = entry

    for f in checked:
        req, ens, shape = shapes[f.name]
        for key in keep[f.name]:
            kind = key[0]
            if kind == "vacuous":
                final.add(key, vacuous_lemma(f))
            elif kind == "impossible":
                final.add(key, impossible_lemma(f, candidate_inputs(f)[key[2]], req, key[2]))
            elif kind == "unique":
                final.add(key, unique_omega(f, req))
            elif kind == "unique-split":
                final.add(key, unique_split(f, shape, req))
            elif kind == "confirm":
                final.add(key, confirm_lemma(f, candidates[f.name][key[2]], req, ens, key[2]))
    ok, output, errors, outside = run(final, "final")
    report["final_build"] = "passed" if ok else "FAILED"
    if not ok:
        why = ("over the 10 minute limit for one crate" if output.startswith("TIMEOUT")
               else "the final build of the winning proofs failed")
        for f in checked:
            results[f.name].update(verdict="unknown", why=why)
            results[f.name].pop("counterexample", None)
    elif witness:
        for f in checked:
            if results[f.name]["verdict"] == "loose":
                results[f.name]["witness"] = build_witness(crate_dir, target, root, f,
                                                           results[f.name]["counterexample"], log)

    report["functions"] = [results[f.name] for f in functions]
    return report


def unknown_reason(failed, f):
    blocks = failed.get(("unique", f.name), []) + failed.get(("unique-split", f.name), [])
    text = " ".join(blocks)
    if "limit" in text:
        return "a tactic hit its step limit"
    if "does not follow" in text:
        return "omega found no proof, and no counterexample it printed held up"
    if blocks:
        return "AnTT refused the lemma: " + blocks[0].split("\n")[0][:120]
    return "no strategy applied"


# ---------------------------------------------------------------- witnesses for LOOSE

def build_witness(crate_dir, target, root, f, cex, log):
    """Two bodies that differ only at the counterexample input: one returns r, one s.
    If Rattle verifies both, the contract really allows two results there."""
    EVIDENCE.mkdir(exist_ok=True)
    test = " && ".join(f"{p} == {cex['inputs'][p]}" for p, _ in f.params) or "true"
    outcome = {}
    for which in ["r", "s"]:
        copy = make_copy(crate_dir, f"__witness_{f.name}_{which}")
        source = (copy / "src" / root.name).read_text()
        patch = f" if {test} {{ return {cex[which]}; }}"
        patched = source[:f.body_open + 1] + patch + source[f.body_open + 1:]
        (copy / "src" / root.name).write_text(patched)
        (copy / "proofs" / "Couplet.antt").write_text(
            "from RattleGenerated.Prelude use ThisTarget\nmod Couplet ⦃this_target : ThisTarget⦄ where\n")
        ok, output, secs = bazel_build(copy, target)
        log(f"  witness {f.name} returning {cex[which]}: {'accepted' if ok else 'refused'} in {secs:.0f} s")
        name = f"{re.sub(r'[^A-Za-z0-9_]', '_', str(module_path(crate_dir)))}__{f.name}__returns_{cex[which]}"
        (EVIDENCE / f"{name}.rt").write_text(patched)
        tail = "\n".join(output.strip().splitlines()[-15:])
        (EVIDENCE / f"{name}.log").write_text(tail + "\n")
        outcome[str(cex[which])] = "accepted" if ok else "refused"
        shutil.rmtree(copy)   # the real crate was never touched; drop the patched copy
    return outcome


# ---------------------------------------------------------------- ledger

def load_ledger():
    return json.loads(LEDGER.read_text()) if LEDGER.exists() else {}


def apply_ledger(report):
    ledger = load_ledger()
    for entry in report["functions"]:
        key = f"{report['crate']}:{entry['function']}"
        if key in ledger and entry.get("verdict") == "loose":
            if ledger[key]["hash"] == entry["hash"]:
                entry["verdict"] = "accepted"
                entry["why"] = ledger[key]["reason"]
            else:
                entry["verdict"] = "changed"
                entry["why"] = (f"the contract changed since it was accepted ({ledger[key]['reason']}); "
                                f"run `couplet accept {entry['function']} --reason ...` again if it is still meant to be loose")


def accept(fn, reason):
    if not LAST_RUN.exists():
        raise SystemExit("run `couplet check` first")
    last = json.loads(LAST_RUN.read_text())
    crate_hint, _, name = fn.rpartition(":")
    matches = [(r["crate"], e) for r in last for e in r["functions"]
               if e["function"] == name and (not crate_hint or r["crate"].endswith(crate_hint))]
    if not matches:
        raise SystemExit(f"{fn} wasn't in the last check")
    if len(matches) > 1:
        raise SystemExit(f"{fn} is in several crates; write CRATE:{name}, e.g. " +
                         ", ".join(f"{c}:{name}" for c, _ in matches))
    crate, entry = matches[0]
    if entry.get("verdict") not in ("loose", "changed", "accepted"):
        raise SystemExit(f"{fn} is {entry.get('verdict')}, not loose, so there is nothing to accept")
    ledger = load_ledger()
    ledger[f"{crate}:{name}"] = {"hash": entry["hash"], "contract": entry["contract"],
                                 "counterexample": entry.get("counterexample"), "reason": reason,
                                 "accepted": time.strftime("%Y-%m-%d %H:%M")}
    LEDGER.write_text(json.dumps(ledger, indent=2, ensure_ascii=False) + "\n")
    print(f"accepted {crate}:{name}: {reason}")


# ---------------------------------------------------------------- output

__version__ = "0.1.0"

# plain key: (poetic name, plain name, default color). Listed worst first, the order of the report.
VERDICTS = {
    "impossible": ("WRITER'S BLOCK", "impossible", "#e5534b"),   # red
    "loose":      ("COUPLET", "loose", "#e0a030"),               # amber
    "changed":    ("REVISED", "changed", "#e8d44d"),             # yellow
    "unknown":    ("DRAFT", "unknown", "#8b8b8b"),               # grey
    "accepted":   ("FREE VERSE", "accepted", "#b9a3e3"),         # soft purple
    "tight":      ("ONE-LINER", "tight", "#57ab5a"),             # green
}


def load_settings(plain_flag):
    """couplet.toml, from the current folder or beside this script. `--plain` wins."""
    import tomllib
    settings = {"plain": False, "colors": {}}
    for place in [Path.cwd() / "couplet.toml", HERE / "couplet.toml"]:
        if place.exists():
            with open(place, "rb") as f:
                found = tomllib.load(f)
            settings["plain"] = bool(found.get("plain", False))
            settings["colors"] = found.get("colors", {})
            break
    if plain_flag:
        settings["plain"] = True
    return settings


def color_for(key, settings):
    """The color for a verdict: couplet.toml may name it by its poetic or plain name."""
    poetic, plain, default = VERDICTS[key]
    colors = settings["colors"]
    for name in [key, plain, poetic.lower(), poetic]:
        if name in colors:
            return colors[name]
    return default


def paint(text, hex_color, use_color):
    if not use_color:
        return text
    r, g, b = (int(hex_color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    return f"\x1b[1;38;2;{r};{g};{b}m{text}\x1b[0m"


def detail_of(e):
    if "counterexample" in e:
        c = e["counterexample"]
        ins = " ".join(f"{k}={v}" for k, v in c["inputs"].items()) or "(no inputs)"
        text = f"{ins} → both {c['r']} and {c['s']} pass"
        if "witness" in e:
            accepted = [v for v, ok in e["witness"].items() if ok == "accepted"]
            text += f"; Rattle verified bodies returning {' and '.join(accepted)}" if len(accepted) == 2 \
                else "; witness bodies: " + ", ".join(f"{v} {ok}" for v, ok in e["witness"].items())
        if e["verdict"] in ("accepted", "changed"):
            text += f" ({e['why']})"
        return text
    if "example" in e:
        ins = " ".join(f"{k}={v}" for k, v in e["example"].items())
        return f"{ins} → {e['why']}"
    if e["verdict"] == "tight":
        return f"proved by {e['strategy']}"
    return e.get("why", "")


def show(reports, settings):
    use_color = sys.stdout.isatty() and not os.environ.get("NO_COLOR")
    plain = settings["plain"]
    rows = []
    for r in reports:
        crate = r["crate"].rsplit("/", 1)[-1]
        for e in r["functions"]:
            rows.append((list(VERDICTS).index(e["verdict"]), f"{crate}::{e['function']}", e))
    rows.sort(key=lambda row: (row[0], row[1]))
    total = len(rows)
    print(f"couplet {__version__}: {total} function{'s' * (total != 1)} in {len(reports)} crate{'s' * (len(reports) != 1)}")
    print()
    name_width = max([len(name) for _, name, _ in rows] + [0])
    label = lambda key: VERDICTS[key][1] if plain else VERDICTS[key][0]
    verdict_width = max(len(label(k)) for k in VERDICTS)
    for _, name, e in rows:
        word = label(e["verdict"]).ljust(verdict_width)
        print(f"  {name.ljust(name_width)}  {paint(word, color_for(e['verdict'], settings), use_color)}  {detail_of(e)}")
    counts = [(k, sum(1 for _, _, e in rows if e["verdict"] == k)) for k in VERDICTS]
    print()
    print(", ".join(paint(f"{n} {label(k).lower()}", color_for(k, settings), use_color) for k, n in counts if n))


def main():
    parser = argparse.ArgumentParser(prog="couplet", description=__doc__.split("\n\n")[0])
    parser.add_argument("--version", action="version", version=f"couplet {__version__}")
    sub = parser.add_subparsers(dest="command", required=True)
    check = sub.add_parser("check", help="check each pub function's contract")
    check.add_argument("crates", nargs="+", help="crate folders, relative to rattle/ or absolute")
    check.add_argument("--no-witness", action="store_true", help="skip building witnesses for loose contracts")
    check.add_argument("--plain", action="store_true", help="plain verdict names: tight, loose, unknown...")
    check.add_argument("--json", action="store_true", help="print machine-readable JSON instead of the table")
    acc = sub.add_parser("accept", help="mark a loose function as loose on purpose")
    acc.add_argument("fn", help="the function's name, or CRATE:NAME")
    acc.add_argument("--reason", required=True)
    args = parser.parse_args()

    if args.command == "accept":
        accept(args.fn, args.reason)
        return
    settings = load_settings(args.plain)
    WORK.mkdir(exist_ok=True)
    REPORTS.mkdir(exist_ok=True)
    log = lambda text: print(text, file=sys.stderr)   # progress goes to stderr, results to stdout
    reports = []
    batch_start = time.time()
    for crate in args.crates:
        if time.time() - batch_start > BATCH_LIMIT:
            log(f"{crate}: not started, the run is near 30 minutes")
            reports.append({"crate": crate, "functions": [], "skipped": "not started: the run was near 30 minutes"})
            continue
        log(f"{crate}:")
        start = time.time()
        report = check_crate(Path(crate), witness=not args.no_witness, log=log)
        report["seconds"] = round(time.time() - start)
        apply_ledger(report)
        reports.append(report)
        name = re.sub(r"[^A-Za-z0-9_]", "_", report["crate"])
        (REPORTS / f"{name}.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    LAST_RUN.write_text(json.dumps(reports, indent=2, ensure_ascii=False) + "\n")
    if args.json:
        for r in reports:
            for e in r["functions"]:
                e["name"] = VERDICTS[e["verdict"]][0]
        print(json.dumps({"version": __version__, "crates": reports}, indent=2, ensure_ascii=False))
    else:
        show(reports, settings)


if __name__ == "__main__":
    main()
