# Parts

A few chip parts, each with a promise, a proof and a check for its circuit.

A circuit can give the right answer and still keep quiet about when it's wrong. Both parts here came from a
design that did.

```
parts/check.py
```

It needs Python 3.11 and Yosys (`apt install yosys` or `brew install yosys`, tested on 0.33 and 0.72), and no
Rattle. It takes a few seconds.

| Part | Author | What it does | What the check found in the original |
|---|---|---|---|
| [calculator_alu](calculator_alu) | bofadesium | 6-bit math with an overflow light | Only add always gets the light right. -32 - 1 shows 31, and the light stays off. |
| [mips_alu](mips_alu) | bofadesium | 15-bit math for a small processor | The same overflow mistake, and it never says to take a branch |

An overflow nobody hears about is [a known kind of security bug](https://cwe.mitre.org/data/definitions/190.html).
The check catches it here. That doesn't make these security parts.

## New to Verilog

Verilog looks like code but describes a circuit. An ALU is the part that does arithmetic: two numbers and an
operation go in, an answer comes out, and nothing is remembered. Read it as a pure function.

You don't have to read the Verilog to review a part. Read the promise. The check does the rest.

## What's in a part

| File | What it is |
|---|---|
| `contract.antt` | The promise, a reference circuit that keeps it, and the proofs, in AnTT |
| `reference.sv` | The reference circuit in Verilog. `check.py --proofs` prints it. Nobody edits it. |
| `design.sv` | The part itself, the file you'd use |
| `original.sv` | Where a part had bugs, the version that has them. The check has to catch every one. |
| `part.toml` | The author, the names of the wires, and the known mistakes |

Three questions, three answers:

| Question | What answers it |
|---|---|
| Does the promise allow only one answer? | `one_answer`, a proof AnTT checks |
| Does the reference keep the promise? | `circuit_right`, a proof AnTT checks |
| Is the design the same as the reference? | Yosys, on every input |

The first is Couplet's question. Here it's proved by hand, because Couplet reads Rattle and these contracts are
plain AnTT. Couplet hasn't run on them.

`calculator_alu/contract.antt` ends with `two_answers`: forget the light, and both the right answer and the
silent one pass.

## Try your own version

Write a version of a part, or have Copilot draft one. Then ask:

```
parts/check.py calculator_alu --try my_alu.sv
```

It says "the same", or names the output that's wrong and one input that shows it. An output left unknown or
floating counts as wrong. Who wrote the draft doesn't matter. The check decides.

## Add or fix a part

1. Copy the folder of the part closest to yours. Put your name in `part.toml` as `author`. If you fix someone
   else's part, add a line `fixed_by = ["you"]` and leave their name where it is.
2. Write the promise first: part 1 of `contract.antt`. Say what every output does for every operation.
3. Write the circuit from the pieces in [Circuit.antt](Circuit.antt), then prove `every_code`, `circuit_right`,
   `one_answer` and `right_iff_same`.
4. List a few broken circuits under `[[refuse]]`. The proofs have to refuse each one.
5. Run `parts/check.py --proofs your_part`. The first time, it prints `reference.sv` and says where. Copy it in.
6. Add a row to the table above.

If you change `check.py`, run `python3 parts/test_check.py`. It tries to fool the check with broken drafts.

`--proofs` needs AnTT, which is much quicker to build than the rest of Rattle: about 20 minutes on 4 cores. In the
`antt` folder of a Rattle checkout, run `cargo build --release -p antt -p antt-core`. If Couplet doesn't sit in
that checkout, set `ANTT` to that folder.

**Reviewing one?** Run `--proofs`. Without it the check trusts `reference.sv` as it stands. Then read part 1 of the
contract and what the four theorems say. A proof is only as good as the promise behind it.

## Wanted

| What | Kind | Why it helps |
|---|---|---|
| Adder with a carry in and a carry out | New part | The smallest useful part. `Circuit.antt` needs a third input. |
| Signed greater and less | Choice to settle | Both ALUs compare as unsigned, so -1 > 5 is true. The contracts copy that. It may not be what anyone wants. |
| Couplet's verdict on these promises | Missing check | They'd have to be written as Rattle contracts first |
| FIFO, a short queue | New part, hard | It remembers things, so its promise has to talk about time. The check can't do that yet. |

## What this doesn't show

- Yosys, and the short printer in `check.py` that writes `reference.sv`, are trusted, not proved.
- A promise can be tight and still be the wrong promise. These make choices: unused operations answer 0, and
  overflow stays off for anything but add and subtract.
- The check reads the circuit's logic. It says nothing about speed, power or timing, and none of this ran on a board.
- It only takes parts that remember nothing between inputs.
- AnTT is a research preview.
