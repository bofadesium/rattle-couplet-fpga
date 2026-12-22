#!/usr/bin/env bash
# Simulates the MIPS design and its corrected copy with Verilator and compares the results with expected.txt.
# Usage: fpga/mips/run.sh        Logs go to work/fpga-mips/ (ignored by git).
# Exit 0 means "same as the recorded baseline", which includes known design bugs. See README.md.
set -uo pipefail
cd "$(dirname "$0")"
out=../../work/fpga-mips
mkdir -p "$out"

build_and_run() { # name, sources...
	local name=$1; shift
	if ! verilator --binary --timing --assert -j 1 -Wno-fatal -Wno-lint -Wno-MULTITOP -Wno-COMBDLY \
		-Wno-SYMRSVDWORD -Mdir "$out/$name" --prefix "V$name" -o sim "$@" >"$out/$name.build.log" 2>&1; then
		echo "$name does not compile" >"$out/$name.result"; return
	fi
	if ! timeout 60 "$out/$name/sim" +verilator+seed+1 >"$out/$name.log" 2>&1; then
		echo "$name failed to run" >"$out/$name.result"; return
	fi
	if grep -q '^SUMMARY' "$out/$name.log"; then
		sed -n "s/^SUMMARY/$name/p" "$out/$name.log" >"$out/$name.result"
	else
		echo "$name correct=$(grep -c '^CORRECT' "$out/$name.log") incorrect=$(grep -c '^INCORRECT' "$out/$name.log")" >"$out/$name.result"
	fi
}

names=(alu_testbench CONTROL_TB INST_MEM_TB REG_TB TOP_LEVEL_TB ALU_CHECK fixed_TOP_LEVEL_TB rtl_examples fixed_examples rtl_programs fixed_programs)
for n in "${names[@]}"; do rm -f "$out/$n.result"; done
build_and_run alu_testbench rtl/ALU.sv tb/alu_testbench.sv check/STOP.sv &
build_and_run CONTROL_TB rtl/CONTROL.sv tb/CONTROL_TB.sv check/STOP.sv &
build_and_run INST_MEM_TB rtl/INSTRUCTION_MEMORY.sv tb/INST_MEM_TB.sv check/STOP.sv &
build_and_run REG_TB rtl/REGISTERS.sv tb/REG_TB.sv check/STOP.sv &
wait
build_and_run TOP_LEVEL_TB rtl/*.sv standin/*.sv tb/TOP_LEVEL_TB.sv check/STOP.sv &
build_and_run ALU_CHECK rtl/ALU.sv check/ALU_CHECK.sv &
wait
fixed=(fixed/*.sv rtl/CONTROL.sv rtl/REGISTERS.sv rtl/DATA_MEMORY.sv rtl/INSTRUCTION_MEMORY.sv)
build_and_run fixed_TOP_LEVEL_TB "${fixed[@]}" standin/*.sv tb/TOP_LEVEL_TB.sv check/STOP.sv &
build_and_run rtl_examples rtl/*.sv standin/*.sv check/EXAMPLES.sv &
build_and_run fixed_examples "${fixed[@]}" standin/*.sv check/EXAMPLES.sv &
build_and_run rtl_programs rtl/*.sv standin/*.sv check/PROGRAMS.sv &
build_and_run fixed_programs "${fixed[@]}" standin/*.sv check/PROGRAMS.sv &
wait

for n in "${names[@]}"; do cat "$out/$n.result"; done | tee "$out/actual.txt"
if diff -u expected.txt "$out/actual.txt"; then
	echo "Matches the recorded baseline."
else
	echo "Differs from expected.txt." >&2; exit 1
fi
