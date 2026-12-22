#!/usr/bin/env python3
"""Writes the proven circuit as Verilog.

Reads the normal form of `alu` that AnTT prints, on standard input. check.sh runs it.
Every node gets a wire of its own width, so Verilog's rules for mixing widths never come up.
"""
import re
import sys

WORDS = {"plus": "{} + {}", "minus": "{} - {}", "pick": "{} ? {} : {}"}
BITS = {"top": "{}[14]", "same": "{} == {}", "above": "{} > {}",
        "both": "{} & {}", "either": "{} | {}", "differ": "{} ^ {}", "flip": "~{}"}
INPUTS = {"A": "read_data_one", "B": "read_data_two"}
OUTPUTS = {"result": "alu_result", "magnitude": "magnitude", "zero": "zero", "overflow": "overflow", "sign": "sign"}

tokens = re.findall(r"[A-Za-z_]+|\d+|[(){}=;]", sys.stdin.read())
wires, lines = {}, []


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
            arguments.append(INPUTS.get(token, token))
    if head in INPUTS and not arguments:
        return INPUTS[head]
    if head == "number" and int(arguments[0]) < 2**15:
        kind, value = "w", f"15'd{arguments[0]}"
    elif head == "op_is" and int(arguments[0]) < 2**3:
        kind, value = "b", f"alu_op == 3'd{arguments[0]}"
    elif head in WORDS and len(arguments) == WORDS[head].count("{}"):
        kind, value = "w", WORDS[head].format(*arguments)
    elif head in BITS and len(arguments) == BITS[head].count("{}"):
        kind, value = "b", BITS[head].format(*arguments)
    else:
        sys.exit(f"print.py: can't print {head} {arguments}")
    if value not in wires:
        wires[value] = f"{kind}{len(wires) + 1}"
        lines.append(f"\twire {'[14:0] ' if kind == 'w' else ''}{wires[value]} = {value};")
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

print("""// The proven circuit from src/Lib.antt. print.py writes this file, so change the circuit instead.
module REFERENCE
(
	input wire [14:0] read_data_one, read_data_two,
	input wire [2:0] alu_op,
	output wire [14:0] alu_result, magnitude,
	output wire zero, overflow, sign
);""")
print("\n".join(lines))
for name, port in OUTPUTS.items():
    print(f"\tassign {port} = {outputs[name]};")
print("endmodule")
