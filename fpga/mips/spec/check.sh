#!/usr/bin/env bash
# Checks the proofs in src/ and that REFERENCE.sv and STEP.sv are the circuits they are about.
# Usage: ANTT=/path/to/rattle/antt fpga/mips/spec/check.sh
# Build AnTT there first: cargo build --release -p antt -p antt-core. Also needs Python 3.
# ../compare.sh and ../processor.sh don't need AnTT. They read the committed REFERENCE.sv and STEP.sv.
set -euo pipefail
cd "$(dirname "$0")"
# By default, the antt folder of the Rattle checkout that Couplet sits in, at rattle/playground/couplet.
ANTT=$(cd "${ANTT:-../../../../../../antt}" 2>/dev/null && pwd) && [ -x "$ANTT/target/release/antt" ] && [ -x "$ANTT/target/release/antt-core" ] ||
	{ echo "Set ANTT to the antt folder of a Rattle checkout, with antt and antt-core built." >&2; exit 2; }
out=$(cd ../../.. && pwd)/work/fpga-mips-spec
rm -rf "$out"
mkdir -p "$out"

project() { # name: a copy of the proofs that knows where AnTT's library is, with an empty cache
	mkdir -p "$out/$1/cache"
	cp -r src "$out/$1/src"
	printf '{"name": "mips", "mounts": {"std": "%s/lib", "native": "%s/lib/native"}, "native-extensions": ["nat"]}\n' \
		"$ANTT" "$ANTT" >"$out/$1/antt-project.json"
}

antt() { # name, command...
	local name=$1; shift
	(cd "$out/$name" && ANTT_CACHE_DIR="$out/$name/cache" "$ANTT/target/release/antt" "$@")
}

refused() { # name, file, theorem, sed script: AnTT has to turn this broken circuit down at that theorem
	project "$1"
	sed -i "$4" "$out/$1/src/$2"
	if cmp -s "src/$2" "$out/$1/src/$2"; then echo "$1: the edit changed nothing" >&2; exit 1; fi
	local status=0
	antt "$1" check src >"$out/$1.log" 2>&1 || status=$?
	if [ $status -ne 1 ] || ! grep -q "src/$2:.*in \`$3\`" "$out/$1.log"; then
		echo "$1: expected a refusal of $3, see $out/$1.log" >&2; exit 1
	fi
	echo "refused: $1"
}

project proofs
antt proofs check src >"$out/proofs.log" 2>&1 || { cat "$out/proofs.log" >&2; exit 1; }
echo "proofs accepted"

# A second look at the finished terms, by both of AnTT's kernels, with no elaborator and no axioms.
theorems=(alu_right one_answer right_iff_same verilog_answer_breaks_it Instruction.step_right Instruction.wire_right
	Instruction.one_outcome Instruction.right_iff_same Instruction.stays_fine Instruction.never_11)
show=()
for theorem in "${theorems[@]}"; do show+=(--show "mips.$theorem"); done
"$ANTT/target/release/antt-core" --kernel both --allow-native-ext nat "${show[@]}" "$out/proofs/cache" >"$out/core.log" 2>&1 || { tail -5 "$out/core.log" >&2; exit 1; }
[ "$(tail -1 "$out/core.log")" = passed ] && [ "$(grep -c 'axioms: none$' "$out/core.log")" -eq ${#theorems[@]} ] ||
	{ echo "antt-core did not pass all ${#theorems[@]} theorems, see $out/core.log" >&2; exit 1; }
echo "proofs accepted again by both kernels, axioms: none"

refused add_rule_for_subtract Lib.antt computes_right 's/(op_is 2) (both signs_differ/(op_is 2) (both (flip signs_differ)/'
refused subtract_backwards Lib.antt computes_right 's/= minus A B in/= minus B A in/'
refused greater_flipped Lib.antt computes_right 's/yes_no (above A B)/yes_no (above B A)/'
refused zero_never_on Lib.antt zero_right 's/zero = both (op_is 4) (same A B)/zero = both (op_is 4) (op_is 5)/'
refused magnitude_keeps_sign Lib.antt alu_right 's/(minus (number 0) result) result/result result/'
refused offset_never_negative Instruction.antt place_right 's/(minus D (number 16)) D in/D D in/'
refused load_into_d Instruction.antt registers_right 's/reg_to = pick (op_is 3) T D/reg_to = D/'
refused load_also_stores Instruction.antt memory_right 's/mem_write = op_is 0/mem_write = either (op_is 0) (op_is 3)/'
refused branch_without_looking Instruction.antt wire_right 's/taken : Bit = both (op_is 4) (same A B)/taken : Bit = op_is 4/'
refused slots_never_wrap Instruction.antt not_taken_right 's/last_six (plus PC (number 1))/plus PC (number 1)/'

printed() { # file, circuit, module: what AnTT says the circuit is, written as Verilog, has to be the committed file
	antt proofs nf --whole "src/$1" "$2" 2>"$out/$3.log" | python3 -I print.py "$3" >"$out/$3.sv"
	cmp "$out/$3.sv" "$3.sv" || { echo "$3.sv isn't the proven circuit. The new one is $out/$3.sv" >&2; exit 1; }
	echo "$3.sv is the proven circuit"
}
printed Lib.antt alu REFERENCE
printed Instruction.antt step STEP
