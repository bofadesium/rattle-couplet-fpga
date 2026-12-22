#!/usr/bin/env bash
# Checks the lab 9 calculator and compares the results with expected.txt.
# Usage: fpga/lab9/run.sh        Logs go to work/fpga-lab9/ (ignored by git).
# "source" simulates the files in rtl/. "circuit" simulates what Yosys makes of them.
# Exit 0 means "same as the recorded baseline", which includes known design bugs. See README.md.
set -uo pipefail
cd "$(dirname "$0")"
out=../../work/fpga-lab9
mkdir -p "$out"
rm -f "$out"/*.result

simulate() { # name, top modules, sources...
	local name=$1 tops=$2; shift 2
	if ! iverilog -g2012 $(printf -- '-s %s ' $tops) -o "$out/$name.vvp" "$@" >"$out/$name.build.log" 2>&1; then
		echo "$name does not compile" >"$out/$name.result"; return
	fi
	if ! timeout 60 vvp -n "$out/$name.vvp" >"$out/$name.log" 2>&1; then
		echo "$name failed to run" >"$out/$name.result"; return
	fi
	sed -n "s/^SUMMARY/$name/p" "$out/$name.log" >"$out/$name.result"
}

lab_testbench() {
	simulate lab_testbench "lab9TopLevelTestbench STOP" rtl/*.sv tb/lab9TopLevelTestbench.sv check/STOP.sv
	[ -s "$out/lab_testbench.result" ] ||
		echo "lab_testbench pass=$(grep -c 'PASS:' "$out/lab_testbench.log") fail=$(grep -c 'FAIL:' "$out/lab_testbench.log")" >"$out/lab_testbench.result"
}

circuit() {
	if ! yosys -q -p "read_verilog -sv $(echo rtl/*.sv); hierarchy -check -top lab9TopLevel; proc; flatten; opt_clean;
		memory -nomap; opt_clean; setundef -undriven -init -zero; write_verilog -noattr $out/circuit.v" >"$out/circuit.build.log" 2>&1; then
		echo "circuit does not synthesize" >"$out/circuit.result"; return
	fi
	simulate circuit CALCULATOR_CHECK "$out/circuit.v" check/CALCULATOR_CHECK.sv
}

alu_circuit() {
	if ! yosys -q -p "read_verilog -sv rtl/lab9ALU.sv; synth -top lab9ALU; write_verilog -noattr $out/alu_circuit.v" >"$out/alu_circuit.build.log" 2>&1; then
		echo "alu_circuit does not synthesize" >"$out/alu_circuit.result"; return
	fi
	simulate alu_circuit ALU_CHECK "$out/alu_circuit.v" check/ALU_CHECK.sv
}

lab_testbench &
simulate alu ALU_CHECK rtl/lab9ALU.sv check/ALU_CHECK.sv &
simulate alu_fixed ALU_CHECK fixed/lab9ALU.sv check/ALU_CHECK.sv &
alu_circuit &
simulate source CALCULATOR_CHECK rtl/*.sv check/CALCULATOR_CHECK.sv &
circuit &
wait

cat "$out"/{lab_testbench,alu,alu_circuit,alu_fixed,source,circuit}.result | tee "$out/actual.txt"
if diff -u expected.txt "$out/actual.txt"; then
	echo "Matches the recorded baseline."
else
	echo "Differs from expected.txt." >&2; exit 1
fi
