#!/usr/bin/env bash
# Compares the ALU with the proven circuit, spec/REFERENCE.sv, on every input it has.
# Usage: fpga/mips/compare.sh              Yosys proves each output equal or finds an input where it differs.
#        fpga/mips/compare.sh --simulate   Verilator then runs all 8,589,934,592 inputs too. Takes minutes.
# Logs go to work/fpga-mips-compare/ (ignored by git).
# Exit 0 means "same as compare_expected.txt", which includes known design bugs. See README.md.
set -euo pipefail
cd "$(dirname "$0")"
case ${1:-} in '') tools=yosys ;; --simulate) tools="yosys verilator" ;; *) sed -n '3,4s/^# //p' "$0" >&2; exit 2 ;; esac
for tool in $tools; do command -v $tool >/dev/null || { echo "This needs $tool." >&2; exit 2; }; done
out=../../work/fpga-mips-compare
rm -rf "$out"
mkdir -p "$out"
ops=(store add subtract load equal greater less unused)
outputs=(result sign magnitude overflow zero)

prove() { # design folder: one line for each operation and output, "store result same" or "... differs A B"
	local log=$out/$1.log
	{
		echo "read_verilog -sv $1/ALU.sv spec/REFERENCE.sv check/COMPARE.sv"
		echo "hierarchy -check -top COMPARE; proc; flatten; opt; check -assert"
		for op in "${!ops[@]}"; do
			for output in "${outputs[@]}"; do
				echo "log CASE ${ops[op]} $output"
				echo "sat -enable_undef -set-def-inputs -prove $output 1 -set op $op -show a -show b"
			done
		done
	} >"$out/$1.ys"
	yosys -q -l "$log" -s "$out/$1.ys" >/dev/null 2>&1 || { tail -5 "$log" >&2; exit 1; }
	awk '/^CASE /{ if (name) print name; name = $2 " " $3 }
		/SAT proof finished - no model found: SUCCESS!/{ print name, "same"; name = "" }
		/SAT proof finished - model found: FAIL!/{ name = name " differs" }
		name && $1 == "\\a"{ name = name " " $2 }
		name && $1 == "\\b"{ print name, $2; name = "" }
		END{ if (name) print name }' "$log" >"$out/$1.cases"
	[ "$(grep -cE ' (same|differs [0-9]+ [0-9]+)$' "$out/$1.cases")" -eq $((${#ops[@]} * ${#outputs[@]})) ] ||
		{ echo "Yosys left a case open, see $log" >&2; exit 1; }
}

table() { # design folder
	echo "$1/ALU.sv"
	printf '%-10s' operation "${outputs[@]}" | sed 's/ *$//'; echo
	for op in "${ops[@]}"; do
		printf '%-10s' "$op" $(awk -v op="$op" '$1 == op { print $3 }' "$out/$1.cases") | sed 's/ *$//'; echo
	done
}

for design in rtl fixed; do prove $design; done
{ table rtl; echo; table fixed; } | tee "$out/actual.txt"
echo
awk '$3 == "differs" { a = $4 > 16383 ? $4 - 32768 : $4; b = $5 > 16383 ? $5 - 32768 : $5
	printf "rtl/ALU.sv, %s: %s differs at A = %d, B = %d\n", $1, $2, a, b }' "$out/rtl.cases"
diff -u compare_expected.txt "$out/actual.txt" || { echo "Differs from compare_expected.txt." >&2; exit 1; }
echo "Matches compare_expected.txt."
[ "${1:-}" = --simulate ] || exit 0

simulate() { # design folder: one line for each operation and output, "store result 0", counting wrong answers
	verilator --binary --timing -O3 -j 0 -Wno-fatal -Wno-lint -Wno-COMBDLY -CFLAGS -O3 -Mdir "$out/$1.sim" -o sim \
		--top-module EVERY_INPUT "$1/ALU.sv" spec/REFERENCE.sv check/EVERY_INPUT.sv >"$out/$1.build.log" 2>&1 ||
		{ tail -5 "$out/$1.build.log" >&2; exit 1; }
	seq 0 7 | xargs -P "$(nproc)" -I{} sh -c "'$out/$1.sim/sim' +op={} >'$out/$1.sim/{}.log'" ||
		{ echo "A simulation of $1/ALU.sv failed, see $out/$1.sim" >&2; exit 1; }
	for op in "${!ops[@]}"; do
		sed -n "s/^COUNT $op //p" "$out/$1.sim/$op.log" | tr ' ' '\n' | sed "s/^/${ops[op]} /; s/=/ /"
	done >"$out/$1.counts"
}

echo
for design in rtl fixed; do
	simulate $design
	echo "$design/ALU.sv, wrong answers out of 1,073,741,824 for each operation"
	printf '%-10s' operation "${outputs[@]}" | sed 's/ *$//'; echo
	for op in "${ops[@]}"; do
		printf '%-10s' "$op" $(awk -v op="$op" '$1 == op && $2 != "circuit" { print $3 }' "$out/$design.counts") | sed 's/ *$//'; echo
	done
	# Yosys says "same" exactly where the simulation finds nothing wrong, and the proven circuit is never wrong.
	awk 'NR == FNR { verdict[$1 " " $2] = $3; next }
		$2 == "circuit" { cases++; if ($3 != 0) bad = 1; next }
		{ cases++; if ((verdict[$1 " " $2] == "same") != ($3 == 0)) bad = 1 }
		END { exit bad || cases != 48 }' "$out/$design.cases" "$out/$design.counts" ||
		{ echo "Verilator and Yosys disagree on $design/ALU.sv, see $out" >&2; exit 1; }
	echo "Verilator agrees with Yosys, and the proven circuit is right on every input."
	echo
done
