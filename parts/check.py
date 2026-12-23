#!/usr/bin/env python3
"""Checks the parts in this folder. Each part is a circuit with a contract and a proven reference.

    parts/check.py                           every part: is design.sv the same as its reference?
    parts/check.py calculator_alu            one part
    parts/check.py calculator_alu --try X.sv your own version of that part instead
    parts/check.py --proofs                  check the proofs behind the references too

Needs Python 3.11 and Yosys. --proofs also needs AnTT, built in the Rattle checkout that Couplet sits in,
or anywhere else if ANTT says where. Exit 0: all good. 1: something differs. 2: the check couldn't run.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
WORK = HERE.parent / "work" / "parts"
THEOREMS = ["every_code", "circuit_right", "one_answer", "right_iff_same"]


class Stop(Exception):
    """The check couldn't run, so it says nothing about the part."""


def run(command, log, **options):
    """Runs a command, keeps what it printed in `log`, and returns the exit code and the text."""
    done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, **options)
    log.write_text(done.stdout)
    return done.returncode, done.stdout


def nearby(path):
    return os.path.relpath(path)


def load(name):
    folder = HERE / name
    try:
        part = tomllib.loads((folder / "part.toml").read_text())
        part["name"], part["author"]  # a KeyError names what is missing
        for broken in part["refuse"]:
            broken["name"], broken["change"], broken["to"]
        if (folder / "original.sv").exists():
            part["original_differs"]
        names = [part["module"], *part["operations"], *part["inputs"].values()]
        for group in (part["words"], part["flags"]):
            names += [*group, *group.values()]
        if set(part["inputs"]) != {"a", "b", "op"}:
            raise Stop(f"{name}/part.toml: inputs has to name a, b and op")
        count = len(part["operations"])
        if count < 2 or count & (count - 1):
            raise Stop(f"{name}/part.toml: operations has to name every code, so 2, 4, 8... of them")
        if type(part["bits"]) is not int or not 1 < part["bits"] < 65:
            raise Stop(f"{name}/part.toml: bits has to be a number from 2 to 64")
    except (OSError, tomllib.TOMLDecodeError) as error:
        raise Stop(f"{name}: can't read part.toml: {error}")
    except KeyError as error:
        raise Stop(f"{name}/part.toml: {error} is missing")
    # These names go into a Yosys script, so nothing but plain names gets through.
    for word in names:
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", str(word)):
            raise Stop(f"{name}/part.toml: {word!r} isn't a plain name")
    part["folder"], part["key"] = folder, name
    part["op_bits"] = count.bit_length() - 1
    part["outputs"] = part["words"] | part["flags"]
    return part


# ── The design against the reference


def side_by_side(part):
    """Verilog with the design next to the reference. Each output is 1 where the two agree."""
    word, op = f"[{part['bits'] - 1}:0]", f"[{part['op_bits'] - 1}:0]"
    lines = [f"module COMPARE(input wire {word} a, b, input wire {op} op, output wire {', '.join(part['outputs'])});"]
    for field in part["outputs"]:
        lines.append(f"\twire {word + ' ' if field in part['words'] else ''}{field}_1, {field}_2;")
    theirs = [f".{port}({ours})" for ours, port in part["inputs"].items()]
    theirs += [f".{port}({field}_1)" for field, port in part["outputs"].items()]
    proven = [".a(a)", ".b(b)", ".op(op)"] + [f".{field}({field}_2)" for field in part["outputs"]]
    lines.append(f"\t{part['module']} THEIRS({', '.join(theirs)});")
    lines.append(f"\tREFERENCE PROVEN({', '.join(proven)});")
    lines += [f"\tassign {field} = {field}_1 === {field}_2;" for field in part["outputs"]]
    return "\n".join(lines + ["endmodule\n"])


def compare(part, design, label):
    """Asks Yosys about each operation and output. Returns {"add overflow": None or an (a, b) that differs}."""
    work = WORK / part["key"] / label
    try:
        theirs, proven = design.read_bytes(), (part["folder"] / "reference.sv").read_bytes()
    except OSError as error:
        raise Stop(f"can't read {error.filename}: {error.strerror}")
    work.mkdir(parents=True, exist_ok=True)
    (work / "design.sv").write_bytes(theirs)
    (work / "reference.sv").write_bytes(proven)
    (work / "compare.sv").write_text(side_by_side(part))
    script = [
        "read_verilog -sv design.sv reference.sv compare.sv",
        "hierarchy -check -top COMPARE",
        "proc -norom -noopt; flatten; memory",
        "setundef -undef",  # sat reads a floating wire (z) as 0. As an unknown (x) it never counts as the same.
        "opt -keepdc; check -assert",
        "select -assert-none t:$*ff* t:$*latch* t:$mem*",  # a part with a memory needs another kind of check
    ]
    cases = [(code, op, field) for code, op in enumerate(part["operations"]) for field in part["outputs"]]
    for code, op, field in cases:
        script.append(f"log CASE {op} {field}")
        script.append(f"sat -enable_undef -set-def-inputs -prove {field} 1 -set op {code} -show a -show b")
    (work / "compare.ys").write_text("\n".join(script) + "\n")
    status, log = run(["yosys", "-s", "compare.ys"], work / "compare.log", cwd=work)
    where = f"see {nearby(work / 'compare.log')}"
    if "Assertion failed: selection is not empty" in log:
        raise Stop(f"{label} remembers something between inputs. This check is for parts that don't, {where}")
    if status:
        error = re.search(r"^.*ERROR: .*$", log, re.M)
        raise Stop(f"Yosys stopped on {label}: {error[0] if error else 'no reason given'}, {where}")
    resized = re.search(r"Resizing cell port COMPARE\.THEIRS\.(\w+)", log)
    if resized:
        raise Stop(f"{label}: {resized[1]} doesn't have the width part.toml gives it, {where}")
    answers = {}
    for block in re.split(r"^CASE ", log, flags=re.M)[1:]:
        name = " ".join(block.split("\n", 1)[0].split())
        if "SAT proof finished - no model found: SUCCESS!" in block:
            answers[name] = None
        elif "SAT proof finished - model found: FAIL!" in block:
            shown = {key: int(value) for key, value in re.findall(r"^\s*\\([ab])\s+(\d+)\s", block, re.M)}
            answers[name] = (shown["a"], shown["b"])
    if list(answers) != [f"{op} {field}" for _, op, field in cases]:
        raise Stop(f"Yosys left a case open on {label}, {where}")
    return answers


def signed(part, value):
    return value - 2 ** part["bits"] if value >> (part["bits"] - 1) else value


def check_design(part, design, label):
    answers = compare(part, design, label)
    wrong = {name: at for name, at in answers.items() if at}
    if not wrong:
        print(f"  {label}: the same as the reference, on every input")
        return True
    print(f"  {label}: differs from the reference")
    for name, (a, b) in wrong.items():
        op, field = name.split()
        print(f"    {op}: {field} is wrong at a = {signed(part, a)}, b = {signed(part, b)}")
    return False


def check_original(part):
    """The version with the known bugs. If the check stops noticing them, the check is broken."""
    wrong = {name for name, at in compare(part, part["folder"] / "original.sv", "original.sv").items() if at}
    want = set(part["original_differs"])
    if wrong == want:
        print(f"  original.sv: {len(want)} known mistakes, all caught")
        return True
    for name in sorted(want - wrong):
        print(f"  original.sv: the check missed a known mistake, {name}")
    for name in sorted(wrong - want):
        print(f"  original.sv: a mistake part.toml doesn't list, {name}")
    return False


# ── The proofs behind the reference


def find_antt():
    antt = Path(os.environ.get("ANTT") or HERE / "../../../../antt").resolve()
    if not all((antt / "target/release" / tool).is_file() for tool in ("antt", "antt-core")):
        raise Stop(
            f"--proofs needs AnTT, and it isn't built in {antt}. Set ANTT to the antt folder of a Rattle "
            "checkout, and in there run: cargo build --release -p antt -p antt-core"
        )
    return antt


class Project:
    """A copy of one part's proofs that knows where AnTT's library is, with an empty cache."""

    def __init__(self, antt, part, label, contract):
        self.antt, self.path = antt, WORK / part["key"] / label
        shutil.rmtree(self.path, ignore_errors=True)
        (self.path / "src").mkdir(parents=True)
        (self.path / "cache").mkdir()
        shutil.copyfile(HERE / "Circuit.antt", self.path / "src/Circuit.antt")
        (self.path / "src/Contract.antt").write_text(contract)
        (self.path / "src/Lib.antt").write_text("pub mod Circuit\npub mod Contract\n")
        (self.path / "antt-project.json").write_text(
            '{"name": "parts", "mounts": {"std": "%s/lib", "native": "%s/lib/native"}, "native-extensions": ["nat"]}\n'
            % (antt, antt)
        )

    def ask(self, *arguments, log):
        command = [self.antt / "target/release/antt", *arguments]
        environment = os.environ | {"ANTT_CACHE_DIR": str(self.path / "cache")}
        return run(command, self.path / log, cwd=self.path, env=environment)


def check_proofs(part, antt):
    contract = (part["folder"] / "contract.antt").read_text()
    project = Project(antt, part, "proofs", contract)
    status, log = project.ask("check", "src", log="check.log")
    if status:
        print("  contract.antt: AnTT refuses the proofs\n" + "\n".join("    " + line for line in log.splitlines()[:12]))
        return False
    # A second look at the finished proofs, by both of AnTT's kernels, allowing no axioms.
    command = [antt / "target/release/antt-core", "--kernel", "both", "--allow-native-ext", "nat"]
    for theorem in THEOREMS:
        command += ["--show", f"parts.Contract.{theorem}"]
    status, log = run([*command, project.path / "cache"], project.path / "core.log")
    if status or log.split()[-1:] != ["passed"] or len(re.findall(r"axioms: none$", log, re.M)) != len(THEOREMS):
        print(f"  contract.antt: AnTT's kernels don't pass {', '.join(THEOREMS)}, see {nearby(project.path / 'core.log')}")
        return False
    print("  contract.antt: proved for every input, and only one answer passes")

    good = True
    for broken in part["refuse"]:
        if contract.count(broken["change"]) != 1:
            raise Stop(f"{part['key']}/part.toml: \"{broken['change']}\" has to be in contract.antt exactly once")
        label = "refuse_" + re.sub(r"\W+", "_", broken["name"])
        changed = Project(antt, part, label, contract.replace(broken["change"], broken["to"]))
        status, log = changed.ask("check", "src", log="check.log")
        if status != 1 or not re.search(r"in `\w+_(right|flag)`", log):
            print(f"  broken on purpose, {broken['name']}: not refused, see {nearby(changed.path / 'check.log')}")
            good = False
    if good:
        print(f"  broken on purpose: {len(part['refuse'])} of {len(part['refuse'])} refused")

    status, log = project.ask("nf", "--whole", "src/Contract.antt", "circuit", log="circuit.log")
    if status:
        raise Stop(f"AnTT can't print the circuit, see {nearby(project.path / 'circuit.log')}")
    printed = Printer(part, log[log.find("record {"):]).verilog()  # what comes before it is AnTT's own remarks
    (project.path / "reference.sv").write_text(printed)
    committed = part["folder"] / "reference.sv"
    if not committed.exists() or committed.read_text() != printed:
        problem = "not the proven circuit" if committed.exists() else "missing"
        print(f"  reference.sv: {problem}. The proven one is {nearby(project.path / 'reference.sv')}")
        return False
    print("  reference.sv: the proven circuit")
    return good


class Printer:
    """Writes a proven circuit as Verilog. Every piece gets a wire of its own width, so Verilog's rules for
    mixing widths never come up. These two tables and Circuit.antt have to mean the same thing."""

    WORDS = {"plus": "{} + {}", "minus": "{} - {}", "pick": "{} ? {} : {}"}
    BITS = {"same": "{} == {}", "above": "{} > {}", "both": "{} & {}", "either": "{} | {}", "differ": "{} ^ {}",
            "flip": "~{}"}

    def __init__(self, part, text):
        self.part, self.wires, self.lines = part, {}, []
        self.tokens = re.findall(r"[A-Za-z_]+|\d+|[(){}=;]", text)

    def take(self, expected=None):
        token = self.tokens.pop(0) if self.tokens else "the end"
        if expected not in (None, token):
            raise Stop(f"can't print the circuit: expected {expected}, found {token}")
        return token

    def piece(self):
        """Reads one piece with its arguments and returns the name of its wire."""
        head, arguments = self.take(), []
        while self.tokens and self.tokens[0] not in (")", ";", "}"):
            if self.tokens[0] == "(":
                self.take("(")
                arguments.append(self.piece())
                self.take(")")
            else:
                token = self.take()
                arguments.append({"A": "a", "B": "b"}.get(token, token))
        bits = self.part["bits"]
        if head in ("A", "B") and not arguments:
            return head.lower()
        kind = "b"
        if head == "number" and int(arguments[0]) < 2**bits:
            kind, value = "w", f"{bits}'d{arguments[0]}"
        elif head == "op_is" and int(arguments[0]) < len(self.part["operations"]):
            value = f"op == {self.part['op_bits']}'d{arguments[0]}"
        elif head == "top" and len(arguments) == 1:
            value = f"{arguments[0]}[{bits - 1}]"
        elif head in self.WORDS and len(arguments) == self.WORDS[head].count("{}"):
            kind, value = "w", self.WORDS[head].format(*arguments)
        elif head in self.BITS and len(arguments) == self.BITS[head].count("{}"):
            value = self.BITS[head].format(*arguments)
        else:
            raise Stop(f"can't print {head} {arguments}")
        if value not in self.wires:
            self.wires[value] = f"{kind}{len(self.wires) + 1}"
            self.lines.append(f"\twire {f'[{bits - 1}:0] ' if kind == 'w' else ''}{self.wires[value]} = {value};")
        return self.wires[value]

    def verilog(self):
        part, outputs = self.part, {}
        self.take("record")
        self.take("{")
        while self.tokens and self.tokens[0] != "}":
            name = self.take()
            self.take("=")
            outputs[name] = self.piece()
            if self.tokens and self.tokens[0] == ";":
                self.take(";")
        self.take("}")
        if self.tokens or outputs.keys() != part["outputs"].keys():
            raise Stop(f"{part['key']}: the circuit's outputs aren't the ones in part.toml")
        for name, wire in outputs.items():
            if (wire[0] == "b" and wire != "b") != (name in part["flags"]):
                raise Stop(f"{part['key']}/part.toml: {name} is in the wrong list, words or flags")
        word, op = f"[{part['bits'] - 1}:0]", f"[{part['op_bits'] - 1}:0]"
        ports = [f"input wire {word} a, b", f"input wire {op} op", f"output wire {word} {', '.join(part['words'])}"]
        ports += [f"output wire {', '.join(part['flags'])}"] if part["flags"] else []
        return "\n".join([
            "// The proven circuit from contract.antt. check.py --proofs prints this file, so change the circuit instead.",
            "module REFERENCE(\n\t" + ",\n\t".join(ports) + "\n);",
            *self.lines,
            *(f"\tassign {name} = {wire};" for name, wire in outputs.items()),
            "endmodule\n",
        ])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("parts", nargs="*", metavar="part")
    parser.add_argument("--try", dest="mine", type=Path, metavar="FILE", help="check this file in place of design.sv")
    parser.add_argument("--proofs", action="store_true", help="check the proofs behind the references too")
    options = parser.parse_args()
    known = sorted(path.parent.name for path in HERE.glob("*/part.toml"))
    names = [name.rstrip("/").split("/")[-1] for name in options.parts] or known
    try:
        for name in names:
            if name not in known:
                raise Stop(f"no part called {name}. There is {', '.join(known)}")
        if options.mine and len(options.parts) != 1:
            raise Stop("--try needs the name of one part")
        if not shutil.which("yosys"):
            raise Stop("this needs Yosys: apt install yosys, or brew install yosys")
        antt = find_antt() if options.proofs else None
        good = True
        for name in names:
            part = load(name)
            fixers = f", fixed by {', '.join(part['fixed_by'])}" if part.get("fixed_by") else ""
            print(f"{part['name']}, by {part['author']}{fixers}", flush=True)
            if antt:
                good &= check_proofs(part, antt)
            if options.mine:
                good &= check_design(part, options.mine, options.mine.name)
            else:
                good &= check_design(part, part["folder"] / "design.sv", "design.sv")
                if (part["folder"] / "original.sv").exists():
                    good &= check_original(part)
        if not antt:
            print("The references were taken as proven. --proofs checks that too.")
        return 0 if good else 1
    except Stop as stop:
        print(f"check.py: {stop}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
