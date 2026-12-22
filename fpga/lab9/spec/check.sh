#!/usr/bin/env bash
# Checks the proofs in src/Lib.antt and that alu_table.hex is the table they are about.
# Usage: ANTT=/path/to/rattle/antt fpga/lab9/spec/check.sh
# Build AnTT there first: cargo build --release -p antt -p antt-core
# ../run.sh doesn't need AnTT. It reads the committed table.
set -euo pipefail
cd "$(dirname "$0")"
# By default, the antt folder of the Rattle checkout that Couplet sits in, at rattle/playground/couplet.
ANTT=$(cd "${ANTT:-../../../../../../antt}" 2>/dev/null && pwd) && [ -x "$ANTT/target/release/antt" ] && [ -x "$ANTT/target/release/antt-core" ] ||
	{ echo "Set ANTT to the antt folder of a Rattle checkout, with antt and antt-core built." >&2; exit 2; }
out=$(cd ../../.. && pwd)/work/fpga-lab9-spec
rm -rf "$out"
mkdir -p "$out"

project() { # name: a copy of the proofs that knows where AnTT's library is, with an empty cache
	mkdir -p "$out/$1/cache"
	cp -r src "$out/$1/src"
	printf '{"name": "lab9", "mounts": {"std": "%s/lib", "native": "%s/lib/native"}, "native-extensions": ["nat"]}\n' \
		"$ANTT" "$ANTT" >"$out/$1/antt-project.json"
}

antt() { # name, command...
	local name=$1; shift
	(cd "$out/$name" && ANTT_CACHE_DIR="$out/$name/cache" "$ANTT/target/release/antt" "$@")
}

refused() { # name, sed script: AnTT has to turn this broken reference down
	project "$1"
	sed -i "$2" "$out/$1/src/Lib.antt"
	if cmp -s src/Lib.antt "$out/$1/src/Lib.antt"; then echo "$1: the edit changed nothing" >&2; exit 1; fi
	local status=0
	antt "$1" check src >"$out/$1.log" 2>&1 || status=$?
	if [ $status -ne 1 ] || ! grep -q 'in `alu_right`' "$out/$1.log"; then
		echo "$1: expected a refusal of alu_right, see $out/$1.log" >&2; exit 1
	fi
	echo "refused: $1"
}

project proofs
antt proofs check src >"$out/proofs.log" 2>&1 || { cat "$out/proofs.log" >&2; exit 1; }
echo "proofs accepted"

# A second look at the finished terms, by both of AnTT's kernels, with no elaborator and no axioms.
"$ANTT/target/release/antt-core" --kernel both --allow-native-ext nat --show lab9.alu_right --show lab9.one_answer \
	--show lab9.light_tells --show lab9.table_right "$out/proofs/cache" >"$out/core.log" 2>&1 ||
	{ tail -5 "$out/core.log" >&2; exit 1; }
[ "$(tail -1 "$out/core.log")" = passed ] && [ "$(grep -c 'axioms: none$' "$out/core.log")" -eq 4 ] ||
	{ echo "antt-core did not pass all four theorems, see $out/core.log" >&2; exit 1; }
echo "proofs accepted again by both kernels, axioms: none"

refused lab_overflow_rule 's/overflow = not (beq (sign a) (sign b))/overflow = beq (sign a) (sign b)/'
refused borrow_forgotten 's/let r = (a +ₙ (64 -ₙ b)) % 64/let r = (a +ₙ (63 -ₙ b)) % 64/'
refused greater_flipped 's/bit (ltb b a)/bit (ltb a b)/'

antt proofs nf --whole src/Lib.antt table 2>"$out/table.log" | grep -oE '[0-9]+' |
	awk '{ i = NR - 1; if (i % 64 == 0) printf "@%04x", i; printf " %02x", $1; if (i % 64 == 63) printf "\n" }' >"$out/alu_table.hex"
if cmp "$out/alu_table.hex" alu_table.hex; then
	echo "table matches: $(grep -v '^$' "$out/alu_table.hex" | wc -l) lines of 64 answers"
else
	echo "alu_table.hex isn't the proven table. The new one is $out/alu_table.hex" >&2; exit 1
fi
