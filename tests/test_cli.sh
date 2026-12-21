#!/bin/bash
# Quick checks of couplet's flags. Run from anywhere: tests/test_cli.sh (tests/run.sh runs it too)
# Uses one small crate (cases/bigger_weak, a COUPLET) and a throwaway ledger and folder.
set -u
cd "$(dirname "$0")/.."
crate=cases/bigger_weak
tmp=$(mktemp -d)
export COUPLET_LEDGER=$tmp/ledger.json
failures=0
check() {  # check NAME COMMAND...: passes if the command succeeds
  local name=$1; shift
  if "$@" > /dev/null 2>&1; then echo "pass  $name"; else echo "FAIL  $name"; failures=$((failures + 1)); fi
}
run() { ./couplet check --no-witness "$@" $crate 2> /dev/null; }

check "--version prints the version" bash -c './couplet --version | grep -Eq "^couplet [0-9]+[.][0-9]+[.][0-9]+$"'
run > $tmp/poetic.txt
check "COUPLET exits 1" test "$?" -eq 1
check "poetic name by default" grep -q "COUPLET" $tmp/poetic.txt
check "no color when output is not a terminal" bash -c "! grep -q $'\x1b\\[' $tmp/poetic.txt"
run --plain > $tmp/plain.txt
check "--plain gives plain names" bash -c "grep -q ' loose ' $tmp/plain.txt && ! grep -q COUPLET $tmp/plain.txt"
run --json > $tmp/out.json
check "--json is valid JSON with the verdict" python3 -c "
import json; d = json.load(open('$tmp/out.json')); assert d['crates'][0]['functions'][0]['verdict'] == 'loose'"

# Colors: `script` gives couplet a terminal.
script -qc "./couplet check --no-witness $crate 2>/dev/null" /dev/null > $tmp/tty.txt
check "color on a terminal" grep -q $'\x1b\\[1;38;2;224;160;48m' $tmp/tty.txt
NO_COLOR=1 script -qc "./couplet check --no-witness $crate 2>/dev/null" /dev/null > $tmp/nocolor.txt
check "NO_COLOR turns color off" bash -c "grep -q COUPLET $tmp/nocolor.txt && ! grep -q $'\x1b\\[1;38' $tmp/nocolor.txt"

# couplet.toml in the current folder: plain names and a custom color.
mkdir -p $tmp/cfg && printf 'plain = true\n[colors]\nloose = "#ff0000"\n' > $tmp/cfg/couplet.toml
(cd $tmp/cfg && script -qc "$OLDPWD/couplet check --no-witness $crate 2>/dev/null" /dev/null) > $tmp/cfg.txt
check "couplet.toml sets plain names" grep -q "loose" $tmp/cfg.txt
check "couplet.toml sets a color" grep -q $'\x1b\\[1;38;2;255;0;0m' $tmp/cfg.txt

# The ledger: accept, then FREE VERSE; change the stored hash, then REVISED.
./couplet accept bigger --reason "test: loose on purpose" > /dev/null
check "accept writes the ledger" grep -q "loose on purpose" $COUPLET_LEDGER
run > $tmp/accepted.txt
check "FREE VERSE exits 0" test "$?" -eq 0
check "accepted shows FREE VERSE" grep -q "FREE VERSE" $tmp/accepted.txt
python3 -c "
import json; p = '$COUPLET_LEDGER'; d = json.load(open(p))
for v in d.values(): v['hash'] = '0000'
json.dump(d, open(p, 'w'))"
run > $tmp/changed.txt
check "REVISED exits 1" test "$?" -eq 1
check "a changed contract shows REVISED" grep -q "REVISED" $tmp/changed.txt
# Mistakes give one plain line, never a traceback.
one_line() {  # one_line NEEDLE ARGS...: couplet ARGS fails with a single line holding NEEDLE
  local needle=$1; shift
  local out
  out=$(./couplet "$@" 2>&1)
  [ "$?" -eq 2 ] || return 1
  [ "$(printf '%s\n' "$out" | wc -l)" -eq 1 ] && printf '%s' "$out" | grep -q "$needle"
}
COUPLET_LEDGER=$tmp/empty.json ./couplet check "$crate" > "$tmp/witness.txt" 2>/dev/null
check "witness bodies appear in the table" grep -q "Rattle verified bodies returning" "$tmp/witness.txt"
check "a wrong path is one line" one_line "there is no folder" check nosuch/crate
check "a folder that isn't a crate is one line" one_line "no BUILD.bazel" check cases
check "a crate outside Rattle is one line" one_line "outside the Rattle checkout" check "$tmp"
check "a path from Couplet's folder works" bash -c "COUPLET_LEDGER=$tmp/empty.json ./couplet check --no-witness cases/bigger_weak 2>/dev/null | grep -q COUPLET"

status_is() {
  local expected=$1
  shift
  ./couplet check --no-witness "$@"
  [ "$?" -eq "$expected" ]
}
check "ONE-LINER exits 0" status_is 0 cases/bigger_fixed
check "accept refuses a tight function" one_line "bigger is tight, not loose" accept bigger --reason x
check "accept refuses an absent function" one_line "wasn't in the last check" accept nosuchfn --reason x
check "WRITER'S BLOCK exits 2" status_is 2 cases/impossible
check "DRAFT exits 2" status_is 2 cases/draft
check "bad path exits 2 even with --no-fail" status_is 2 --no-fail nosuch/crate
check "--no-fail keeps the report and exits 0" status_is 0 --no-fail cases/draft

rm -rf "$tmp"
echo "$failures failed"
exit $((failures > 0))
