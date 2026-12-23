# Lab 9 calculator

A small calculator for the DE2-115 board: set the switches, press a button to store an entry, press
again to read back the answer. It holds eight entries and does 6-bit math. Its ALU is compared with a
reference that is proven right for every input.

```
fpga/lab9/run.sh
```

Needs Icarus Verilog and Yosys (tested on 12.0 and 0.33), and no Rattle. It takes about a second and
compares the results with `expected.txt`. A match means nothing changed. It doesn't mean the design is
correct: the baseline includes the problems below.

| Folder | Contents |
|---|---|
| `rtl/`, `tb/` | Copies of the lab files, with Unix line endings and without two commented-out lines in `readWriteFSM.sv` |
| `check/` | A check of the whole calculator, a check of the ALU, and a module that ends the lab testbench |
| `spec/` | The ALU's contract, the proven reference, and the table of its answers |
| `fixed/` | The ALU with its overflow light corrected |

## Results

| Check | Result |
|---|---|
| The circuit Yosys builds from the source | All 8 lab entries and all 421 random entries read back right: A, B, the answer and its sign |
| The source, simulated directly | 4 of 8 lab entries and 238 of 421 random entries read back right |
| ALU answers | Match the proven reference on all 32,768 inputs, which is every input it has |
| ALU overflow light | Wrong on 2,048 subtractions, 4,096 comparisons and 2,048 unused codes |
| The circuit Yosys builds from the ALU | The same as the source, right and wrong |
| `fixed/lab9ALU.sv` | Matches the proven reference on every input, the light included |
| The lab testbench | 0 of 8 pass, and no version of this design could pass it |

## What that means

**The circuit works. The source simulates differently.** `lab9Control.sv` sets `w_en` with `=` in a
clocked block and with `<=` elsewhere. In Icarus the memory then sees a store one clock early, and each
read shows the entry after the one it should. Another simulator may order it the other way. Using `<=`
for all four assignments to `w_en` and `r_en` in the `write` and `read` states fixes the simulation.
Yosys proves the control block is the same circuit either way.

**Overflow uses the addition rule for every operation.** -32 - 1 shows 31 with the light off, and 1,023
other subtractions are wrong in silence too. Another 1,024 are right and light it anyway, like 2 - 5. So
does comparing two negative numbers. This version is right on every input:

```systemverilog
assign overflow = (operation == 3'b000) ? (A[5] == B[5] && result[5] != A[5]) :
                  (operation == 3'b001) ? (A[5] != B[5] && result[5] != A[5]) : 1'b0;
```

**The lab testbench can't pass.** Every check expects a blank digit, `1111111`, and `displayLogic` never
shows one. It also moves the switches before the last entry is stored.

**Greater-than and less-than compare unsigned**, while the display treats values as signed. -1 > 5 comes
out true. A and B also show without a minus sign. Both may be on purpose.

## The proven reference

A testbench assertion holds on the inputs you try. A contract is proved for all of them.
`spec/src/Lib.antt` holds the ALU's contract, in AnTT, the language Rattle's contracts are written in:
the result is the last six bits of the true answer, and the light is on exactly when the true answer
doesn't fit. AnTT checked these proofs:

| Theorem | What it says |
|---|---|
| `alu_right` | The reference keeps the contract for every operation, every A and every B |
| `one_answer` | Only one answer keeps the contract. In Couplet's words it is a one-liner |
| `light_tells` | On adds and subtracts, the light is off exactly when the result is the true answer |
| `table_right` | Every word of `spec/alu_table.hex` keeps the contract for its switch setting |
| `lab_answer_breaks_it` | 31 with the light off breaks the contract for -32 - 1. That is what `lab9ALU.sv` answers |
| `two_answers` | A contract that never mentions the light lets that answer pass, and the right one too |

The last one is why the light matters. Check only the result and this ALU looks perfect.

## Check the numbers yourself

**The count** needs Icarus Verilog, and no Yosys or Rattle. It runs the ALU on every input and compares it
with the reference's answers:

```
git clone -b fpga-lab9 https://github.com/bofadesium/rattle-couplet-fpga calculator
cd calculator/fpga/lab9
iverilog -g2012 -s ALU_CHECK -o alu_check rtl/lab9ALU.sv check/ALU_CHECK.sv
vvp -n alu_check
```

Icarus warns about line 36 of the ALU, which doesn't affect the count. Two of the lines it prints:

```
SUMMARY cases=32768 result=0 overflow_add=0 overflow_sub=2048 overflow_compare=4096 overflow_unused_ops=2048
SUMMARY subtract_light_off_but_wrong=1024 subtract_light_on_but_right=1024
```

Every number after `cases` counts places where the ALU and the reference differ. No answer differs. The
light differs on 2,048 of the 4,096 subtractions, and the second line splits them in half. It also differs
on comparisons and unused codes, where the contract keeps it off.

**The proof** needs AnTT. Build it in the `antt` folder of a [Rattle](https://github.com/anthropics/rattle)
checkout, which takes about half an hour on 4 cores:

```
cargo build --release -p antt -p antt-core
```

Then, from `fpga/lab9` again, run the check. It takes under a minute:

```
ANTT=/path/to/rattle/antt spec/check.sh
```

Both of AnTT's kernels have to accept the proofs, with no axioms. Three broken references have to be
refused, one of them with the lab's overflow rule. The table that the count reads has to come out the same.

## What this doesn't show

- The proofs are about the reference. The Verilog is compared with it in simulation, on every input.
- The contract makes three choices the lab may not share: greater and less compare unsigned, the light
  stays off for anything but add and subtract, and the unused codes answer 0.
- Only the ALU has a contract. The memory, the buttons and the display don't.
- Couplet itself hasn't run on this. That needs a full Rattle build.
- AnTT is a research preview.
- None of this ran on a board.
