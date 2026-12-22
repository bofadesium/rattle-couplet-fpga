# MIPS processor

A small 15-bit, MIPS-style processor in SystemVerilog, simulated as it stands. Its ALU, and each of its
instructions, are compared with references that are proven right for every input.

```
fpga/mips/run.sh          # the testbenches, a few examples and 5,000 random programs, in Verilator
fpga/mips/compare.sh      # the ALU against its proven reference, in Yosys
fpga/mips/processor.sh    # one instruction in the whole processor against its proven reference, in Yosys
```

Needs Verilator 5 and Yosys (tested on 5.020 and 0.33), and no Rattle. None of them takes much more than half a
minute on 4 cores. They compare their results with `expected.txt`, `compare_expected.txt` and
`processor_expected.txt`. A match means nothing changed. It doesn't mean the design is correct: the baseline
includes the problems below.

| Folder | Contents |
|---|---|
| `rtl/`, `tb/` | Copies from [the source repo](https://github.com/bofadesium/MIPS-Processor-in-System-Verilog) at `f45f789`, with Unix line endings |
| `standin/` | A replacement for `PROGRAM_COUNTER.sv`, which the source repo lists but doesn't contain. Its behavior is a guess. |
| `check/` | The checks, the examples and the random programs |
| `spec/` | The contracts, the proven references, and the references printed as Verilog |
| `fixed/` | `ALU.sv` and `TOP_LEVEL.sv`, corrected |

## Results

| Testbench | Result |
|---|---|
| `alu_testbench` | 10 of 10 pass |
| `CONTROL_TB` | 8 of 8 pass, but it only checks that the opcode equals itself |
| `INST_MEM_TB` | 10 of 14 pass. The 4 others expect to read a value back with write enable off. |
| `REG_TB` | Doesn't compile: it uses `input_data` out of scope and `DUT.REGFILE`, which doesn't exist |
| `TOP_LEVEL_TB` | 10 of 11 pass with the stand-in, in `rtl/` and in `fixed/`. All 10 passes expect 0. The other expects 11 and gets 0. See "The 11" below. |

| ALU output | `rtl/ALU.sv` against the proven reference |
|---|---|
| `alu_result`, `sign`, `magnitude` | The same on every input |
| `overflow`, on add | The same on every input |
| `overflow`, on subtract | Wrong on half of all inputs |
| `overflow`, on everything else | Wrong whenever A and B are both negative |
| `zero` | Wrong whenever A and B are equal on a branch-equal |

| One instruction | `rtl/TOP_LEVEL.sv` against the proven reference |
|---|---|
| Add, subtract, load | Can leave the wrong number in the register |
| Store | Can write the wrong word of memory |
| Branch-equal | Never jumps |
| Greater, less, unused | The same, from any registers and memory |
| The number and sign on the screen | The same on every operation |

`fixed/ALU.sv` and `fixed/TOP_LEVEL.sv` are the same as their references everywhere. For the processor that
means any instruction in any slot, with anything in the registers, the memory and the pipeline, as long as
four idle slots come after every instruction. The 5,000 random programs agree. `fixed/` gets all of them
right, 255,241 instructions and 31,806 jumps. `rtl/` gets none right.

## What that means

**Overflow uses the addition rule for every operation.** A quarter of all subtractions overflow in
silence: -16384 - 1 shows 16383 with the flag off. Another quarter are right and raise it anyway, like
15 - 30. So does comparing two negative numbers, even with themselves.

**Greater-than and less-than compare unsigned**, while `sign` and `magnitude` treat values as signed. That
may be on purpose.

**A result goes to the wrong instruction.** It comes back three clocks after its instruction was decoded, but
`RegWrite` and the register number come from the instruction being decoded by then, three slots later. The
memory's write signal is two slots off in the same way. `TOP_LEVEL_TB` holds each instruction for 11 clocks,
which hides this: the later instruction is the same one.

**Negative results lose their sign.** `TOP_LEVEL.sv` writes `magnitude` back, not `alu_result`.

**Every load and store uses word 0.** The ALU answers 0 to both, and that is the address. Nothing reads the
offset.

**No branch is taken.** `zero` is never 1. With only the ALU corrected, a branch jumps, but the target comes
from the instruction two slots later.

| Instruction | Should give | `rtl/`, in one slot | `rtl/`, held for 11 clocks | `fixed/`, both ways |
|---|---|---|---|---|
| r6 = 5 + 6 | 11 | 0 | 11 | 11 |
| r6 = 15 - 30 | -15 | 0 | 15 | -15 |
| r4 = word 10 + 3 | 113 | 100, from word 0 | 100, from word 0 | 113 |
| Store in word 10 + 3 | word 13 | word 0 | word 0 | word 13 |
| Branch to slot 9 if 7 = 7 | slot 9 | no jump | no jump | slot 9 |

`fixed/TOP_LEVEL.sv` hands each instruction's control signals down the pipeline with it, writes `alu_result`
back, adds the offset, and takes a branch's target from the branch. Compare the files to see it. The comments
in `CONTROL.sv` have the ALU work out the address. Here it has an adder of its own, because the screen shows
what the ALU does and `TOP_LEVEL_TB` expects a 0 there during a store.

## The 11

The second step of `TOP_LEVEL_TB` is r6 = r1 + r4, and it expects 11. Two things stand in the way. The switch
is off, so the instruction never gets into the instruction memory. And nothing puts 5 and 6 into r1 and r4:
in Verilator they start at 0 and stay there. With the switch on, and the two numbers put in by hand, `rtl/`
shows 11.

A program can't put them there. No instruction brings a number in, so registers and memory that start at 0
stay at 0. That isn't a guess from reading: `never_11` proves it for every program, on any processor that
keeps the contract. The add-immediate that `ALU.sv` and `CONTROL.sv` sketch at code 111 would change it.

## The proven references

A testbench assertion holds on the inputs you try. A contract is proved for all of them.

`spec/src/Lib.antt` holds the ALU's contract, in AnTT, the language Rattle's contracts are written in. The
result is the last fifteen bits of the true answer, and `overflow` is on exactly when the true answer
doesn't fit. `sign` and `magnitude` spell the result. `zero` is on exactly when a branch is taken.

`spec/src/Instruction.antt` holds the contract for one instruction: which register or word gets which number,
that no other one changes, and which slot comes next. AnTT checked these proofs:

| Theorem | What it says |
|---|---|
| `alu_right`, `step_right` | The reference keeps the contract, for every input |
| `one_answer`, `one_outcome` | Nothing else does. In Couplet's words both contracts are one-liners |
| `right_iff_same`, in both files | So a design keeps the contract exactly when it does what the reference does |
| `stays_fine` | What one instruction leaves behind is a fair start for the next |
| `verilog_answer_breaks_it` | What `rtl/ALU.sv` answers to 15 - 30 breaks the contract |
| `never_11` | From registers and memory at 0, no program makes the ALU show 11 |

Each reference is a small circuit, and `spec/REFERENCE.sv` and `spec/STEP.sv` are those circuits in Verilog.
The scripts put them next to a design and ask Yosys to prove each output the same, or to find an input where
it isn't. Given a copy of the corrected ALU that gets only 12345 + 23456 wrong, it came back with those two
numbers. Nineteen broken copies of the corrected processor, one with that ALU, were all noticed.

To check the proofs again, build AnTT (17 minutes on 4 cores) and point the script at it:

```
cargo build --release -p antt -p antt-core      # in the antt folder of a Rattle checkout
ANTT=/path/to/rattle/antt fpga/mips/spec/check.sh
```

It takes about 20 seconds. Both of AnTT's kernels have to accept the proofs, with no axioms. Ten broken
circuits have to be refused. The two Verilog files have to come out the same.

## What this rests on

Some things are trusted, not proven: `spec/print.py`, which writes the circuits as Verilog, what Verilog's
operators mean, Yosys and the ABC solver it comes with, and `check/ONE_INSTRUCTION.sv` and
`check/ONE_FETCH.sv`, which read the registers and line up the clocks. Verilator checks them another way,
against plain integers: `compare.sh --simulate` runs the ALUs on all 8,589,934,592 inputs, in about three
minutes, and `run.sh` runs the random programs.

`processor.sh` checks one instruction, not a program. The check starts from any state and ends where the next
instruction's check starts, so it can be repeated for as long as a program runs. That last step is an
argument, not a proof in AnTT. The random programs back it up.

## What this doesn't show

- The contracts make choices the design may not share. A branch jumps to the slot in its last four bits,
  0 to 15. An offset is signed, -8 to 7. Slots and addresses wrap around at 64. Greater and less compare
  unsigned and store nothing. `overflow` stays off for anything but add and subtract. Load and store show 0.
- `PROGRAM_COUNTER.sv` is a stand-in, so what a branch does rests on a guess.
- The corrected processor doesn't wait for a result or pass one along early. A program has to leave four idle
  slots after every instruction. Codes 101, 110 and 111 make good idle slots. All zeros doesn't: that is a store.
- With the switch on, the processor runs what it loads. A branch that jumps back while the program goes in
  keeps the rest from being loaded.
- `reset` clears one register and one word of memory, not all of them. Neither copy changes that.
- Couplet itself hasn't run on this. That needs a full Rattle build.
- AnTT is a research preview.
- None of this ran on a board. `TOP_LEVEL.qsf` gives a pin to `switch_write_enable`, which `TOP_LEVEL.sv`
  doesn't have, and none to `switch` or `reset`.
