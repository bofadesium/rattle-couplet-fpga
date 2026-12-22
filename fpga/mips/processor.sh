#!/usr/bin/env bash
# Compares one instruction in the whole processor with the proven circuit, spec/STEP.sv.
# Usage: fpga/mips/processor.sh        Takes about 30 seconds on 4 cores.
# Yosys builds each check in check/ONE_INSTRUCTION.sv and check/ONE_FETCH.sv from any starting state.
# ABC, which comes with Yosys, proves that it never fails or finds a way to make it fail.
# Logs go to work/fpga-mips-processor/ (ignored by git).
# Exit 0 means "same as processor_expected.txt", which includes known design bugs. See README.md.
set -euo pipefail
cd "$(dirname "$0")"
for tool in yosys yosys-abc; do command -v $tool >/dev/null || { echo "This needs $tool." >&2; exit 2; }; done
export out=../../work/fpga-mips-processor
rm -rf "$out"
mkdir -p "$out"
ops=(store add subtract load equal greater less unused)

probe() { # wire in the check, memory in the design, its size: a Yosys line that connects them
	local words
	words=$(for ((n = $3 - 1; n >= 0; n--)); do printf '\\DUT.%s[%d],' "$2" $n; done)
	echo "connect -nounset -set $1 ${words%,}"
}

check() { # design folder, top module, operation, clocks: one line for each output, "output same" or "output differs"
	local design=$1 top=$2 op=$3 clocks=$4 name=$out/$1.$2.$3 number output
	{
		echo "read_verilog -sv $design/TOP_LEVEL.sv $design/ALU.sv rtl/CONTROL.sv rtl/REGISTERS.sv rtl/DATA_MEMORY.sv"
		echo "read_verilog -sv standin/PROGRAM_COUNTER.sv check/READ.sv check/$top.sv"
		if [ "$top" = ONE_INSTRUCTION ]; then
			echo "read_verilog -sv spec/STEP.sv spec/REFERENCE.sv"
			echo "hierarchy -check -top $top -chparam OP $op"
		else
			echo "read_verilog -sv rtl/INSTRUCTION_MEMORY.sv"
			echo "hierarchy -check -top $top"
		fi
		echo "proc; flatten; memory_collect; memory_map -formal"
		if [ "$top" = ONE_INSTRUCTION ]; then
			probe all_registers REGMEM.register 16
			probe all_memory DATAMEM.mem 64
		else
			probe all_slots INSTMEM.memory 64
			echo 'connect -nounset -set decoded \DUT.instruction_output'
		fi
		echo 'connect -nounset -set pc \DUT.pc_output'
		# Whatever isn't set at the start can be anything, and Yosys may not pick a value for it.
		echo "opt_clean; check -assert; setundef -undriven -anyseq; formalff -clk2ff -ff2anyinit"
		echo "techmap; opt -keepdc; formalff -anyinit2ff -fine; simplemap; aigmap; opt_clean"
		echo "write_aiger -zinit -symbols $name.aig"
	} >"$name.ys"
	yosys -q -l "$name.log" -s "$name.ys" >/dev/null 2>&1 || { tail -3 "$name.log" >&2; return 1; }
	grep -a '^o[0-9]* ' "$name.aig" | while read -r number output; do
		yosys-abc -c "read_aiger $name.aig; cone -s -O ${number#o}; scleanup; frames -i -F $clocks; orpos; fraig; iprove" \
			>"$name.$output.log" 2>&1
		if grep -q '^UNSATISFIABLE' "$name.$output.log"; then echo "$output same"
		elif grep -q '^SATISFIABLE' "$name.$output.log"; then echo "$output differs"
		else echo "$output open"; fi
	done >"$name.cases"
}
export -f probe check

for design in rtl fixed; do
	for op in "${!ops[@]}"; do echo "$design ONE_INSTRUCTION $op 11"; done
	echo "$design ONE_FETCH - 3"
done | xargs -P "$(nproc)" -L 1 bash -c 'set -euo pipefail; check "$@"' _ ||
	{ echo "Yosys stopped, see $out" >&2; exit 1; }

verdict() { # design folder, top module, operation, output
	awk -v output="$4" '$1 == output { print $2 }' "$out/$1.$2.$3.cases"
}

table() { # design folder
	local op columns=(registers memory next screen) column cells
	echo "$1/TOP_LEVEL.sv"
	printf '%-10s' operation "${columns[@]}" | sed 's/ *$//'; echo
	for op in "${!ops[@]}"; do
		cells=()
		for column in "${columns[@]}"; do cells+=("$(verdict "$1" ONE_INSTRUCTION "$op" "$column")"); done
		printf '%-10s' "${ops[op]}" "${cells[@]}" | sed 's/ *$//'; echo
	done
	echo "fetching an instruction: $(verdict "$1" ONE_FETCH - fetched), loading one: $(verdict "$1" ONE_FETCH - kept)"
}

# Every question needs an answer, and every check has to reach its last clock. One that can't run proves nothing.
[ "$(cat "$out"/*.cases | grep -cE ' (same|differs)$')" -eq $((2 * (${#ops[@]} * 5 + 3))) ] &&
	[ "$(cat "$out"/*.cases | grep -c '^ran differs$')" -eq $((2 * (${#ops[@]} + 1))) ] ||
	{ echo "A check was left open or never ran to its end, see $out" >&2; exit 1; }
{ table rtl; echo; table fixed; } | tee "$out/actual.txt"
echo
diff -u processor_expected.txt "$out/actual.txt" || { echo "Differs from processor_expected.txt." >&2; exit 1; }
echo "Matches processor_expected.txt."
