# MIPS processor

A small 15-bit, MIPS-style processor in SystemVerilog, simulated as it stands. Its ALU is compared with
a reference that is proven right for every input.

```
fpga/mips/run.sh        # the testbenches, in Verilator
fpga/mips/compare.sh    # the ALU against the proven reference, in Yosys
```

Needs Verilator 5 and Yosys (tested on 5.020 and 0.33), and no Rattle. They take about 20 seconds and
2 seconds, and compare the results with `expected.txt` and `compare_expected.txt`. A match means nothing
changed. It doesn't mean the design is correct: the baseline includes the problems below.

| Folder | Contents |
|---|---|
| `rtl/`, `tb/` | Copies from [the source repo](https://github.com/bofadesium/MIPS-Processor-in-System-Verilog) at `f45f789`, with Unix line endings |
| `standin/` | A replacement for `PROGRAM_COUNTER.sv`, which the source repo lists but doesn't contain. Its behavior is a guess. |
| `check/` | The ALU checks, and a module that ends each run |
| `spec/` | The ALU's contract, the proven reference, and the reference printed as Verilog |
| `fixed/` | The ALU with its `overflow` and `zero` flags corrected |

## Results

| Testbench | Result |
|---|---|
| `alu_testbench` | 10 of 10 pass |
| `CONTROL_TB` | 8 of 8 pass, but it only checks that the opcode equals itself |
| `INST_MEM_TB` | 10 of 14 pass. The 4 others expect to read a value back with write enable off. |
| `REG_TB` | Doesn't compile: it uses `input_data` out of scope and `DUT.REGFILE`, which doesn't exist |
| `TOP_LEVEL_TB` | 10 of 11 pass with the stand-in. All 10 passes expect 0. The other expects 11 and gets 0; cause not settled. |

| ALU output | `rtl/ALU.sv` against the proven reference |
|---|---|
| `alu_result`, `sign`, `magnitude` | The same on every input |
| `overflow`, on add | The same on every input |
| `overflow`, on subtract | Wrong on half of all inputs |
| `overflow`, on everything else | Wrong whenever A and B are both negative |
| `zero` | Wrong whenever A and B are equal on a branch-equal |

`fixed/ALU.sv` is the same as the reference on every input, all five outputs.

## What that means

**Overflow uses the addition rule for every operation.** A quarter of all subtractions overflow in
silence: -16384 - 1 shows 16383 with the flag off. Another quarter are right and raise it anyway, like
15 - 30. So does comparing two negative numbers, even with themselves.

**`zero` is never 1.** The branch path is wired to `zero`, so a branch can't be taken.

**Greater-than and less-than compare unsigned**, while `sign` and `magnitude` treat values as signed. That
may be on purpose.

`alu_testbench` passes 10 of 10 because it looks only at `magnitude`. Its 15 - 30 case prints
`Overflow: 1` and passes. Compare the two ALU files to see the fix. It touches two places.

## The proven reference

A testbench assertion holds on the inputs you try. A contract is proved for all of them. The ALU has 33
input wires, so 8,589,934,592 inputs.

`spec/src/Lib.antt` holds the ALU's contract, in AnTT, the language Rattle's contracts are written in. The
result is the last fifteen bits of the true answer, and `overflow` is on exactly when the true answer
doesn't fit. `sign` and `magnitude` spell the result. `zero` is on exactly when a branch is taken. AnTT
checked these proofs:

| Theorem | What it says |
|---|---|
| `alu_right` | The reference keeps the contract for every operation, every A and every B |
| `one_answer` | Only one answer keeps the contract. In Couplet's words it is a one-liner |
| `right_iff_same` | An answer keeps the contract exactly when it is the reference's answer |
| `verilog_answer_breaks_it` | What `ALU.sv` answers to 15 - 30 breaks the contract |

The reference is a small circuit, and `spec/REFERENCE.sv` is that circuit in Verilog. `compare.sh` puts it
next to an ALU and asks Yosys to prove each output the same, or to find an input where it isn't. Given a
copy of the fixed ALU that gets only 12345 + 23456 wrong, it came back with those two numbers.

To check the proofs again, build AnTT (17 minutes on 4 cores) and point the script at it:

```
cargo build --release -p antt -p antt-core      # in the antt folder of a Rattle checkout
ANTT=/path/to/rattle/antt fpga/mips/spec/check.sh
```

It takes about seven seconds. Both of AnTT's kernels have to accept the proofs, with no axioms. Five
broken circuits have to be refused. `REFERENCE.sv` has to come out the same.

## What this rests on

Three things are trusted, not proven: `spec/print.py`, which writes the circuit as Verilog, what Verilog's
operators mean, and Yosys. `compare.sh --simulate` checks all three another way. Verilator runs both ALUs
and the reference on all 8,589,934,592 inputs, against the contract worked out in plain integers. It
agrees everywhere. That takes about three minutes on 4 cores.

## What this doesn't show

- The contract makes four choices the design may not share. `zero` means "take the branch", a guess from
  `TOP_LEVEL.sv`, since `PROGRAM_COUNTER.sv` is missing. Greater and less compare unsigned. `overflow`
  stays off for anything but add and subtract. Store, load and the unused code answer 0.
- Only the ALU has a contract. The registers, the memories and the pipeline don't. Two things there look
  wrong on reading and haven't been simulated: `TOP_LEVEL.sv` writes `magnitude` back to the registers, so
  a negative result loses its sign, and every load and store uses address 0.
- Couplet itself hasn't run on this. That needs a full Rattle build.
- AnTT is a research preview.
- None of this ran on a board.
