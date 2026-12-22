# Lab 9 calculator

A small calculator for the DE2-115 board: set the switches, press a button to store an entry, press
again to read back the answer. It holds eight entries and does 6-bit math. Nothing here uses Rattle yet.

```
fpga/lab9/run.sh
```

Needs Icarus Verilog and Yosys (tested on 12.0 and 0.33). It takes about a second and compares the
results with `expected.txt`. A match means nothing changed. It doesn't mean the design is correct: the
baseline includes the problems below.

| Folder | Contents |
|---|---|
| `rtl/`, `tb/` | Copies of the lab files, with Unix line endings and without two commented-out lines in `readWriteFSM.sv` |
| `check/` | A check of the whole calculator, a check of the ALU, and a module that ends the lab testbench |

## Results

| Check | Result |
|---|---|
| The circuit Yosys builds from the source | All 8 lab entries and all 421 random entries read back right: A, B, the answer and its sign |
| The source, simulated directly | 4 of 8 lab entries and 238 of 421 random entries read back right |
| ALU answers | Right on all 32,768 inputs, which is every input it has |
| ALU overflow light | Wrong on 2,048 subtractions and 4,096 comparisons |
| The lab testbench | 0 of 8 pass, and no version of this design could pass it |

## What that means

**The circuit works. The source simulates differently.** `lab9Control.sv` sets `w_en` with `=` in a
clocked block and with `<=` elsewhere. In Icarus the memory then sees a store one clock early, and each
read shows the entry after the one it should. Another simulator may order it the other way. Using `<=`
for all four assignments to `w_en` and `r_en` in the `write` and `read` states fixes the simulation.
Yosys proves the control block is the same circuit either way.

**Overflow uses the addition rule for every operation.** 2 - 5 lights it, and so does comparing two
negative numbers. This version is right on every input:

```systemverilog
assign overflow = (operation == 3'b000) ? (A[5] == B[5] && result[5] != A[5]) :
                  (operation == 3'b001) ? (A[5] != B[5] && result[5] != A[5]) : 1'b0;
```

**The lab testbench can't pass.** Every check expects a blank digit, `1111111`, and `displayLogic` never
shows one. It also moves the switches before the last entry is stored.

**Greater-than and less-than compare unsigned**, while the display treats values as signed. -1 > 5 comes
out true. A and B also show without a minus sign. Both may be on purpose.

None of this ran on a board. The reference is ordinary SystemVerilog, not a proof.
