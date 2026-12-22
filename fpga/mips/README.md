# MIPS baseline

A small 15-bit, MIPS-style processor in SystemVerilog, simulated as it stands. Nothing here uses
Rattle yet.

```
fpga/mips/run.sh
```

Needs Verilator 5 (tested on 5.020). It runs the testbenches and compares the results with
`expected.txt`. A match means nothing changed. It doesn't mean the design is correct: the baseline
includes the problems below.

| Folder | Contents |
|---|---|
| `rtl/`, `tb/` | Copies from [the source repo](https://github.com/bofadesium/MIPS-Processor-in-System-Verilog) at `f45f789`, with Unix line endings |
| `standin/` | A replacement for `PROGRAM_COUNTER.sv`, which the source repo lists but doesn't contain. Its behavior is a guess. |
| `check/` | A new ALU check, and a module that ends each run |

## Results

| Testbench | Result |
|---|---|
| `alu_testbench` | 10 of 10 pass |
| `CONTROL_TB` | 8 of 8 pass, but it only checks that the opcode equals itself |
| `INST_MEM_TB` | 10 of 14 pass. The 4 others expect to read a value back with write enable off. |
| `REG_TB` | Doesn't compile: it uses `input_data` out of scope and `DUT.REGFILE`, which doesn't exist |
| `TOP_LEVEL_TB` | 10 of 11 pass with the stand-in. All 10 passes expect 0. The other expects 11 and gets 0; cause not settled. |

## What the ALU check finds

`ALU_CHECK` tries 100,501 corner and random cases. The result, sign and magnitude match every time.
The flags don't:

- `overflow` uses the addition rule for every operation. 15 - 30 reports overflow, and so does comparing
  two equal negative numbers.
- `zero` is never 1. The branch path is wired to `zero`, so a branch can't be taken.
- Greater-than and less-than compare unsigned, while `sign` and `magnitude` treat values as signed. That
  may be on purpose.

The check compares against ordinary SystemVerilog on sampled inputs. It is a test, not a proof.
