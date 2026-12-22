#!/usr/bin/env python3
"""Writes a proven circuit as Verilog.

Usage: print.py REFERENCE, with the normal form that AnTT prints for `alu` on standard input,
or print.py STEP, with the one for `step`. check.sh runs both.
Every node gets a wire of its own width, so Verilog's rules for mixing widths never come up.
"""
import re
import sys

WORDS = {"plus": "{} + {}", "minus": "{} - {}", "last_six": "{} & 15'd63", "pick": "{} ? {} : {}"}
BITS = {"top": "{}[14]", "same": "{} == {}", "above": "{} > {}",
        "both": "{} & {}", "either": "{} | {}", "differ": "{} ^ {}", "flip": "~{}"}
# For each module: its source, the names of the inputs, the name of the operation, and the names of the outputs.
MODULES = {
    "REFERENCE": ("src/Lib.antt", {"A": "read_data_one", "B": "read_data_two"}, "alu_op",
                  {"result": "alu_result", "magnitude": "magnitude", "zero": "zero", "overflow": "overflow",
                   "sign": "sign"}),
    "STEP": ("src/Instruction.antt", {"A": "a", "B": "b", "M": "m", "T": "t", "D": "d", "PC": "pc"}, "op",
             {"address": "address", "reg_to": "reg_to", "reg_value": "reg_value", "next": "next",
              "reg_write": "reg_write", "mem_write": "mem_write", "taken": "taken"}),
}

if len(sys.argv) != 2 or sys.argv[1] not in MODULES:
    sys.exit(__doc__)
MODULE = sys.argv[1]
SOURCE, INPUTS, OP, OUTPUTS = MODULES[MODULE]
tokens = re.findall(r"[A-Za-z_]+|\d+|[(){}=;]", sys.stdin.read())
wires, lines, bits = {}, [], set()


def take(expected=None):
    token = tokens.pop(0)
    if expected is not None and token != expected:
        sys.exit(f"print.py: expected {expected}, found {token}")
    return token


def node():
    """Reads one node with its arguments and returns the name of its wire."""
    head, arguments = take(), []
    while tokens[0] not in (")", ";", "}"):
        if tokens[0] == "(":
            take("(")
            arguments.append(node())
            take(")")
        else:
            token = take()
            if token not in INPUTS and not token.isdigit():
                sys.exit(f"print.py: {MODULE} has no input {token}")
            arguments.append(INPUTS.get(token, token))
    if head in INPUTS and not arguments:
        return INPUTS[head]
    if head == "number" and int(arguments[0]) < 2**15:
        kind, value = "w", f"15'd{arguments[0]}"
    elif head == "op_is" and int(arguments[0]) < 2**3:
        kind, value = "b", f"{OP} == 3'd{arguments[0]}"
    elif head in WORDS and len(arguments) == WORDS[head].count("{}"):
        kind, value = "w", WORDS[head].format(*arguments)
    elif head in BITS and len(arguments) == BITS[head].count("{}"):
        kind, value = "b", BITS[head].format(*arguments)
    else:
        sys.exit(f"print.py: can't print {head} {arguments}")
    if value not in wires:
        wires[value] = f"{kind}{len(wires) + 1}"
        lines.append(f"\twire {'[14:0] ' if kind == 'w' else ''}{wires[value]} = {value};")
        if kind == "b":
            bits.add(wires[value])
    return wires[value]


take("record")
take("{")
outputs = {}
while tokens[0] != "}":
    name = take()
    take("=")
    outputs[name] = node()
    if tokens[0] == ";":
        take(";")
take("}")
if tokens or outputs.keys() != OUTPUTS.keys():
    sys.exit("print.py: this isn't a whole circuit")

print(f"""// The proven circuit from {SOURCE}. print.py writes this file, so change the circuit instead.
module {MODULE}
(
	input wire [14:0] {", ".join(INPUTS.values())},
	input wire [2:0] {OP},
	output wire [14:0] {", ".join(port for name, port in OUTPUTS.items() if outputs[name] not in bits)},
	output wire {", ".join(port for name, port in OUTPUTS.items() if outputs[name] in bits)}
);""")
print("\n".join(lines))
for name, port in OUTPUTS.items():
    print(f"\tassign {port} = {outputs[name]};")
print("endmodule")
