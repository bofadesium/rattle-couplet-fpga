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

Compared with a proven reference on all 32,768 inputs, every answer matches. The light is wrong on 2,048
of the 4,096 subtractions. Half of those are wrapped answers with no warning. The other half are right
answers with the light on.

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
- The calculator's ALU has a contract and a reference, written by hand in AnTT. AnTT checked that the
  reference meets the contract, that only one answer does, and that a contract silent about the light
  lets both the wrong light and the right one pass.
- Couplet has not run on that ALU yet. COUPLET for the silent contract is what we expect, not a result.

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
