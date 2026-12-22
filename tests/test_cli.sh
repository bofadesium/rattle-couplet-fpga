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

./couplet check --private --no-witness --json cases/slices > "$tmp/private.json" 2>/dev/null
check "--private checks take and replicate beside public functions" python3 -c "
import json
crate, = json.load(open('$tmp/private.json'))['crates']
assert crate['final_build'] == 'passed'
fn, = [f for f in crate['functions'] if f['function'] == 'zeros']
assert fn['verdict'] == 'loose'
assert fn['counterexample'] == {'inputs': {'bytes': [0]}, 'r': 0, 's': 1}"

ci_status() {
  local expected=$1
  (cd "$tmp" && "$OLDPWD/examples/ci.sh" "$2") > "$tmp/summary"
  [ "$?" -eq "$expected" ] || return 1
  python3 -c "
import json
d = json.load(open('$tmp/couplet.json'))
assert d['exit_code'] == $expected
if $expected == 1:
    assert 'bigger_weak::bigger loose' in open('$tmp/summary').read()
if $expected == 2:
    assert d['error'] and d['crates'] == []"
}
check "CI passes a tight contract" ci_status 0 examples/bigger_fixed
check "CI keeps the report on a loose contract" ci_status 1 examples/bigger_weak
check "CI reports a bad path in JSON" ci_status 2 nosuch/crate

proposal() {
  ./couplet strengthen "$crate" bigger --json --ensures "$1" > "$tmp/proposal.json"
  [ "$?" -eq "$2" ] || return 1
  python3 -c "
import json
d = json.load(open('$tmp/proposal.json'))
crate, = d['crates']
assert d['exit_code'] == $2 and crate['final_build'] == 'passed'
assert crate['functions'][0]['verdict'] == 'loose'
p = crate['proposal']
assert p['case'] == '$3' and p['uniqueness'] == '$4'
assert p.get('survivor') == $5"
}
check "an extra clause pins down the maximum" proposal '(result ≡ x) ⊎ (result ≡ y)' 0 excluded proved 0
check "a repeated clause leaves both answers" proposal 'x ≤ result' 1 remains refuted 1
check "ruling out one answer alone does not prove uniqueness" proposal 'result ≢ 1' 2 excluded unknown 0
check "a contradiction cannot pass" proposal 'result < 0' 2 excluded proved None
check "a clause cannot add a declaration" one_line "one plain AnTT" strengthen "$crate" bigger --ensures $'result ≡ x\nextra'
check "a maximal prefix pins down a private helper" ./couplet strengthen --private cases/slices zeros \
  --ensures '(n : ℕ) → n ≤ length bytes.now → take n bytes.now ≡ replicate n 0 → n ≤ result'

# --keep: prove one part stays fixed on keep_match, refuse weak/constant/bad ones, and re-check from the ledger.
keep_refuse() {
  local ledger=$1 needle=$2; shift 2
  local before=$tmp/before.json
  cp "$ledger" "$before"
  local out rc
  out=$(COUPLET_LEDGER="$ledger" ./couplet "$@" 2>&1); rc=$?
  [ "$rc" -eq 2 ] || return 1
  [ "$(printf '%s\n' "$out" | wc -l)" -eq 1 ] && printf '%s' "$out" | grep -q "$needle" && cmp -s "$before" "$ledger"
}
keep_ledger=$tmp/keep.json
echo '{}' > "$keep_ledger"
COUPLET_LEDGER="$keep_ledger" ./couplet check --no-witness cases/keep_match > /dev/null 2>&1
check "keep_match starts as COUPLET" test "$?" -eq 1
check "keep refuses result (not fixed)" keep_refuse "$keep_ledger" "stays fixed" accept match_about --reason x --keep 'result'
check "keep refuses 0" keep_refuse "$keep_ledger" "must use result" accept match_about --reason x --keep '0'
check "keep refuses most" keep_refuse "$keep_ledger" "must use result" accept match_about --reason x --keep 'most'
check "keep refuses result - result" keep_refuse "$keep_ledger" "depends on the result" accept match_about --reason x --keep 'result - result'
check "keep refuses a banned word" keep_refuse "$keep_ledger" "uses sorry" accept match_about --reason x --keep 'result + sorry'
COUPLET_LEDGER="$keep_ledger" ./couplet accept match_about --reason "keep min" --keep 'min result most' > "$tmp/keep_acc.txt" 2>&1
check "keep_match accepts min result most" test "$?" -eq 0
check "ledger stores keep" grep -q '"keep": "min result most"' "$keep_ledger"
COUPLET_LEDGER="$keep_ledger" ./couplet check --no-witness cases/keep_match > "$tmp/keep_ok.txt" 2>/dev/null
check "kept FREE VERSE exits 0" test "$?" -eq 0
check "kept FREE VERSE shows the kept part" bash -c "grep -q 'FREE VERSE' '$tmp/keep_ok.txt' && grep -q 'keeps min result most' '$tmp/keep_ok.txt'"
COUPLET_LEDGER="$keep_ledger" ./couplet check --no-witness --json cases/keep_match > "$tmp/keep_ok.json" 2>/dev/null
check "kept JSON includes keep" python3 -c "
import json; e = json.load(open('$tmp/keep_ok.json'))['crates'][0]['functions'][0]
assert e['verdict'] == 'accepted' and e['keep'] == 'min result most'"

python3 -c "
import json; p = '$keep_ledger'; d = json.load(open(p))
for v in d.values(): v['keep'] = 'result'
json.dump(d, open(p, 'w'))"
COUPLET_LEDGER="$keep_ledger" ./couplet check --no-witness cases/keep_match > "$tmp/keep_bad.txt" 2>/dev/null
check "hand-edited keep exits 1" test "$?" -eq 1
check "hand-edited keep stays COUPLET and says why" bash -c "grep -q 'COUPLET' '$tmp/keep_bad.txt' && ! grep -q 'FREE VERSE' '$tmp/keep_bad.txt' && grep -q \"kept part wasn't proved\" '$tmp/keep_bad.txt'"

python3 -c "
import json; p = '$keep_ledger'; d = json.load(open(p))
for v in d.values(): v.pop('keep', None)
json.dump(d, open(p, 'w'))"
COUPLET_LEDGER="$keep_ledger" ./couplet check --no-witness cases/keep_match > "$tmp/keep_none.txt" 2>/dev/null
check "ledger entry without keep still gives FREE VERSE" bash -c "grep -q 'FREE VERSE' '$tmp/keep_none.txt'"

python3 -c "
import json; p = '$keep_ledger'; d = json.load(open(p))
for v in d.values(): v['keep'] = 'min result most'; v['hash'] = '0000'
json.dump(d, open(p, 'w'))"
COUPLET_LEDGER="$keep_ledger" ./couplet check --no-witness cases/keep_match > "$tmp/keep_rev.txt" 2>/dev/null
check "changed hash with keep exits 1" test "$?" -eq 1
check "changed hash with keep shows REVISED" grep -q 'REVISED' "$tmp/keep_rev.txt"

keep_old_ledger=$tmp/keep_old.json
echo '{}' > "$keep_old_ledger"
COUPLET_LEDGER="$keep_old_ledger" ./couplet check --no-witness cases/keep_match_old > /dev/null 2>&1
check "keep_match_old starts as COUPLET" test "$?" -eq 1
check "keep_match_old refuses min result most" keep_refuse "$keep_old_ledger" "stays fixed" accept match_about --reason x --keep 'min result most'

rm -rf "$tmp"
echo "$failures failed"
exit $((failures > 0))
