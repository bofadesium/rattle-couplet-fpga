#!/usr/bin/env bash
# Checks the proofs in src/Lib.antt and that REFERENCE.sv is the circuit they are about.
# Usage: ANTT=/path/to/rattle/antt fpga/mips/spec/check.sh
# Build AnTT there first: cargo build --release -p antt -p antt-core. Also needs Python 3.
# ../compare.sh doesn't need AnTT. It reads the committed REFERENCE.sv.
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

refused() { # name, theorem, sed script: AnTT has to turn this broken circuit down at that theorem
	project "$1"
	sed -i "$3" "$out/$1/src/Lib.antt"
	if cmp -s src/Lib.antt "$out/$1/src/Lib.antt"; then echo "$1: the edit changed nothing" >&2; exit 1; fi
	local status=0
	antt "$1" check src >"$out/$1.log" 2>&1 || status=$?
	if [ $status -ne 1 ] || ! grep -q "in \`$2\`" "$out/$1.log"; then
		echo "$1: expected a refusal of $2, see $out/$1.log" >&2; exit 1
	fi
	echo "refused: $1"
}

project proofs
antt proofs check src >"$out/proofs.log" 2>&1 || { cat "$out/proofs.log" >&2; exit 1; }
echo "proofs accepted"

# A second look at the finished terms, by both of AnTT's kernels, with no elaborator and no axioms.
"$ANTT/target/release/antt-core" --kernel both --allow-native-ext nat --show mips.alu_right --show mips.one_answer \
	--show mips.right_iff_same --show mips.verilog_answer_breaks_it "$out/proofs/cache" >"$out/core.log" 2>&1 ||
	{ tail -5 "$out/core.log" >&2; exit 1; }
[ "$(tail -1 "$out/core.log")" = passed ] && [ "$(grep -c 'axioms: none$' "$out/core.log")" -eq 4 ] ||
	{ echo "antt-core did not pass all four theorems, see $out/core.log" >&2; exit 1; }
echo "proofs accepted again by both kernels, axioms: none"

refused add_rule_for_subtract computes_right 's/(op_is 2) (both signs_differ/(op_is 2) (both (flip signs_differ)/'
refused subtract_backwards computes_right 's/= minus A B in/= minus B A in/'
refused greater_flipped computes_right 's/yes_no (above A B)/yes_no (above B A)/'
refused zero_never_on zero_right 's/zero = both (op_is 4) (same A B)/zero = both (op_is 4) (op_is 5)/'
refused magnitude_keeps_sign alu_right 's/(minus (number 0) result) result/result result/'

antt proofs nf --whole src/Lib.antt alu 2>"$out/circuit.log" | python3 -I print.py >"$out/REFERENCE.sv"
if cmp "$out/REFERENCE.sv" REFERENCE.sv; then
	echo "REFERENCE.sv is the proven circuit"
else
	echo "REFERENCE.sv isn't the proven circuit. The new one is $out/REFERENCE.sv" >&2; exit 1
fi
