# Couplet for chip design

Couplet asks whether a contract allows two answers. A chip's spec can leave the same gap. This page is for
someone who knows Couplet and has never designed a chip.

## You have already specified a circuit

The [adder run](../reports/DOGFOOD.md) is chip design. A full adder is one of the first circuits a designer
learns, and the 4-bit adder is four of them in a row, each passing its carry to the next.

Its first contract described the sum and forgot the carry out. With every input bit false, a carry of
true or false both passed, so Couplet said COUPLET.

## The words you need

- **Verilog** looks like code, but it describes a circuit. (SystemVerilog is its newer form.)
- An **FPGA** is a chip you can rewire after it is made. Load a design and it becomes that circuit.
- An **ALU** is the part that does arithmetic. Two numbers and an operation go in, an answer comes out.
  Nothing is remembered between calls, so you can read it as a pure function.
- A **testbench** is a test: feed the circuit some inputs, compare the outputs.

## A bug the answers don't show

Take a small calculator built for an FPGA. Its ALU works on 6-bit numbers, from -32 to 31, and has two
outputs: the answer, and an overflow light that means "the true answer didn't fit".

-32 - 1 is -33, which doesn't fit. The circuit wraps around and shows 31. That much is normal, and it is
what the light is for. The light stays off.

Compared with a [proven reference][contract] on all 32,768 inputs, every answer matches. The light is wrong
on 2,048 of the 4,096 subtractions. Half of those are wrapped answers with no warning. The other half are
right answers with the light on. You can [check that yourself](#check-the-numbers-yourself).

Now suppose the contract described the answer and forgot the light. This circuit would meet it. So would
a correct one. It is the forgotten carry again.

## If you think in metrology

In optical CD metrology you don't see the profile. You measure a spectrum, then look for a modeled profile
that fits it. Some parameters are correlated: change two of them together and the spectrum barely moves.
Then two different profiles both fit, and a good fit alone can't say which one is on the wafer.

A contract is like that spectrum. The results that satisfy it are the profiles that fit.

| Metrology | Couplet |
|---|---|
| Two different profiles fit the same spectrum | COUPLET: two results pass for one input |
| Only one profile fits | ONE-LINER: at most one result passes |
| Bring in a second measurement to separate them | Add a condition to the contract, then check again |
| A unique fit to the wrong model is still wrong | A ONE-LINER can still pin the wrong answer |

The picture stops there. A fit has noise and a tolerance. Couplet's question is exact, and a ONE-LINER is
a proof for every input, not for the ones someone sampled. A testbench is closer to measuring a few sites
on a wafer: good evidence about those sites, silence about the rest.

## Who checks what

| Question | What answers it |
|---|---|
| Does the contract allow only one answer? | Couplet |
| Does the reference meet the contract? | A proof, checked by AnTT |
| Does the circuit match the reference? | A comparison, outside Couplet |

Couplet checks the promise. It never sees the circuit. The other two rows only mean as much as the first.

## What has been tried

- The adder contracts ran through Couplet: two COUPLETs, then two ONE-LINERs once tightened.
- The calculator's ALU has a contract and a reference, written in AnTT. AnTT checked that the reference
  meets the contract ([`alu_right`][alu_right]), that only one answer does ([`one_answer`][one_answer]), and
  that a contract silent about the light lets both the wrong light and the right one pass
  ([`two_answers`][two_answers]).
- Couplet has not run on that ALU yet. COUPLET for the silent contract is what we expect, not a result.

## Check the numbers yourself

The calculator is in [one folder][calculator] on a fork of Couplet. Its [contract and proof][contract] are
one file. Read parts 1 and 2, the contract and the reference. The rest is the proof, which AnTT checks. The
[circuit][circuit] is 41 lines.

**The count.** This runs the circuit on every input and compares it with the reference's answers. It needs
[Icarus Verilog](https://github.com/steveicarus/iverilog) and no Rattle.

```
git clone https://github.com/bofadesium/rattle-couplet-fpga calculator
cd calculator
git checkout 008bd988819b335f5c7685ef50071c3543263703
cd fpga/lab9
iverilog -g2012 -s ALU_CHECK -o alu_check rtl/lab9ALU.sv check/ALU_CHECK.sv
vvp -n alu_check
```

Two of the lines it prints:

```
SUMMARY cases=32768 result=0 overflow_add=0 overflow_sub=2048 overflow_compare=4096 overflow_unused_ops=2048
SUMMARY subtract_light_off_but_wrong=1024 subtract_light_on_but_right=1024
```

Every number after `cases` counts places where the circuit and the reference differ. No answer differs.
The light differs on 2,048 subtractions, and the second line splits them in half.

The contract makes some choices of its own. Greater and less compare A and B as 0 to 63, the way the circuit
does. The light stays off for anything but adding and subtracting, which is why comparisons and unused
operation codes show up in the first line too.

**The proof.** Build AnTT in the `antt` folder of a Rattle checkout, which takes about half an hour on 4 cores:

```
cargo build --release -p antt -p antt-core
```

Then, from `fpga/lab9` again, for a check that takes under a minute:

```
ANTT=/path/to/rattle/antt spec/check.sh
```

AnTT checks the proof and refuses three broken references, one of them with this circuit's overflow rule.
The script also confirms that the answers used in the count are the reference's. The count itself is a
simulation, so for that part you trust Icarus.

## What's missing for hardware

These are ideas, not plans.

- **A link to Verilog.** Couplet reads Rattle contracts. Comparing a circuit with a reference is separate
  work today.
- **Signed numbers and odd widths.** Couplet reads unsigned integers from `u8` to `u64`, `usize`, `bool`, and
  plain structs of those. Hardware also uses signed values and sizes like 6 or 15 bits.
- **Time.** Many circuits remember things and change on each tick of a clock. A contract here describes one
  call, so it covers an ALU more easily than a whole processor. This is the hard one.
- **Outputs left open on purpose.** Designers call these "don't cares", like the answer for an unused operation
  code. `accept` already records a loose contract with a reason, and `--keep` holds one part of it fixed.
  Whether that is enough for hardware is untested.

[calculator]: https://github.com/bofadesium/rattle-couplet-fpga/tree/008bd988819b335f5c7685ef50071c3543263703/fpga/lab9
[contract]: https://github.com/bofadesium/rattle-couplet-fpga/blob/008bd988819b335f5c7685ef50071c3543263703/fpga/lab9/spec/src/Lib.antt
[circuit]: https://github.com/bofadesium/rattle-couplet-fpga/blob/008bd988819b335f5c7685ef50071c3543263703/fpga/lab9/rtl/lab9ALU.sv
[alu_right]: https://github.com/bofadesium/rattle-couplet-fpga/blob/008bd988819b335f5c7685ef50071c3543263703/fpga/lab9/spec/src/Lib.antt#L137-L152
[one_answer]: https://github.com/bofadesium/rattle-couplet-fpga/blob/008bd988819b335f5c7685ef50071c3543263703/fpga/lab9/spec/src/Lib.antt#L164-L173
[two_answers]: https://github.com/bofadesium/rattle-couplet-fpga/blob/008bd988819b335f5c7685ef50071c3543263703/fpga/lab9/spec/src/Lib.antt#L200-L210
