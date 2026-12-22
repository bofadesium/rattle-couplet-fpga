# Couplet

**Is your Rattle contract a one-liner, or a couplet?**

[Rattle](https://github.com/anthropics/rattle) proves that a function meets its `ensures` contract. But a
contract can be proved and still say very little. Couplet asks one question of every function:

> For the same input, can two different results both satisfy the contract?

If not, the contract pins the result down, and AnTT, Rattle's proof assistant, has checked a proof of it.
If so, Couplet shows the input and the two results, and Rattle verifies a body returning each. No
sampling, no guessing: both answers hold for every input the contract allows.

## 30-second demo

A first try at "the bigger of two numbers", in `examples/bigger_weak`:

```
pub fn bigger(x: u8, y: u8) -> u8
    ensures { specs.is_max x y result }
{
    if x < y { y } else { x }
}
```

```
-- specs/Lib.antt: r is at least x and at least y.
is_max x y r = (x ≤ r) × (y ≤ r)
```

The body is right and Rattle proves it. But the contract would also accept 255 every time.
`examples/bigger_fixed` adds that r is one of the two:

```
is_max x y r = (x ≤ r) × (y ≤ r) × ((r ≡ x) ⊎ (r ≡ y))
```

```
$ ./couplet check examples/bigger_weak examples/bigger_fixed
...
couplet 0.6.0: 2 functions in 2 crates

  bigger_weak::bigger   COUPLET         x=0 y=0 → both 1 and 0 pass; Rattle verified bodies returning 1 and 0
  bigger_fixed::bigger  ONE-LINER       proved by omega

1 couplet, 1 one-liner
```

## Install

Couplet runs on top of a built Rattle checkout. Building Rattle takes hours the first time; see
[Rattle's README](https://github.com/anthropics/rattle/blob/main/rattle/README.md#building-from-source).
Couplet also needs Python 3.11 or newer and `bazel` (or `bazelisk`) on the PATH.

From the top of your Rattle checkout (the folder that holds `rattle/` and `antt/`), one command installs
Couplet and runs the demo:

```
git clone https://github.com/notrabbits/rattle-couplet rattle/playground/couplet && rattle/playground/couplet/couplet check examples/bigger_weak examples/bigger_fixed
```

On a built checkout it takes about 10 seconds and ends with a COUPLET and a ONE-LINER. Couplet doesn't
change Rattle or your crates. It checks a copy of each crate in `work/`.

## Usage

```
./couplet check <crate folder>...       # from here, from Couplet's folder, from rattle/, or absolute
./couplet check --plain ...             # plain verdict names: tight, loose, unknown...
./couplet check --json ...              # machine-readable output
./couplet check --no-fail ...           # report verdicts without failing on them
./couplet check --no-witness ...        # skip building the two bodies for a loose contract
./couplet accept <function> --reason "loose on purpose: any bound will do"
```

`check` exits 1 for COUPLET or REVISED, 2 for DRAFT, WRITER'S BLOCK, a skipped crate or an error,
and 0 otherwise. The highest code wins. See [JSON and exit codes](docs/json.md).

`accept` records the contract in `couplet.ledger.json` (or the path in `COUPLET_LEDGER`). The function
shows as FREE VERSE until its contract changes, then as REVISED. Write `crate/path:inner::name` when a name
is in more than one crate.

A mistake, like a wrong path or a folder that isn't a crate, stops Couplet with one line that says what to
type instead. Colors turn off when the output isn't a terminal or when `NO_COLOR` is set. A
`couplet.toml` in the current folder or beside the script can set them:

```toml
plain = false            # true: plain verdict names
[colors]                 # by poetic or plain name, as "#rrggbb"
COUPLET = "#e0a030"
```

## What it checks

- **Results and parameters:** unsigned integers (`u8` to `u64`, `usize`), `bool`, and plain structs of those.
- **Byte slices** can be parameters or results. For `&[u8]`, Couplet compares the bytes in order.
  It tries small inputs and zero-filled slices up to 32 bytes. A uniqueness proof covers every length.
- **Where:** public functions at the top level of each module file, and methods that take `self` by value.
- **Generics:** functions generic over a level (`<level l>`). Functions generic over a type are DRAFT.
- **Existence:** for every input `requires` allows, at least one result must meet `ensures`. Only
  `#[total]` functions are guaranteed to pass this. It matters most when a contract is written before its
  code: `cases/impossible` builds and still fails it.

## Verdicts

| Verdict | Plain name | Meaning |
|---|---|---|
| WRITER'S BLOCK | impossible | Some allowed input has no result that meets the contract, or `requires` contradicts itself. |
| COUPLET | loose | Two different results pass for one input. Couplet shows both results and reports which witness bodies Rattle verified. |
| REVISED | changed | You accepted this one as loose, and its contract has changed since. |
| DRAFT | unknown | Couplet couldn't decide, and says why. Not a pass. |
| FREE VERSE | accepted | Loose on purpose: you accepted it, with a reason. |
| ONE-LINER | tight | Only one result passes for each input. AnTT checked the proof. |

The report is sorted worst first, in that order.

## What it found

In the [milestone 6 run](reports/MILESTONE6.md), Couplet could read 26 of 339 public
functions in Rattle's tests and examples. 23 were ONE-LINER, among them 10 zlib functions. Two were loose.
zlib's `equal_bytes` is probably a real gap ([rattle#1505](https://github.com/anthropics/rattle/issues/1505)):
it says the first `result` bytes are equal but not that `result` is the largest such count (at a=0, b=256
both 0 and 1 pass). `tests/programs/by_hand/clauses::small` is loose on purpose: it promises only
`result < 5` to demo ghost parameters. One was DRAFT. A run on a full adder and a 4-bit adder is in [reports/DOGFOOD.md](reports/DOGFOOD.md).

With byte slices, Couplet finds five more COUPLETs in zlib's `bytes` crate. Give `match8` eight
zeroes and compare position 0 with itself. Both 0 and 1 pass. The contract asks for matching
bytes and a bound. It never asks for the longest match. `match16`, `match32`, `match_about` and
`extend_match` also allow both answers on sample inputs.

## Contracts an AI wrote

Four runs, 20 small functions each, contracts written by Claude Sonnet 5.5 as a fresh agent with no tools
and no word of Couplet ([experiments/ai_contracts](experiments/ai_contracts/README.md)):

| Run | The writer saw | ONE-LINER | COUPLET | DRAFT | Repairs |
|---|---|---|---|---|---|
| 1 | each signature and body | 20 | 0 | 0 | 1 |
| 2 | each signature and a one-line description | 20 | 0 | 0 | 0 |
| 3 | each signature and a description of properties: 10 pinned to one answer, 10 open | 10 | 10 | 0 | 0 |
| 4 | the same, with two or more conditions in each description: 10 pinned, 10 open | 10 | 10 | 0 | 0 |

In runs 1 and 2 the writer pinned the result with `≡` to a formula taken from the body or the description.
A contract like that is tight by design, and the example in Rattle's guide is in the same style:
`result ≡ specs.larger x y`. Run 3 described properties instead. All 10 pinned contracts came out tight,
and all 10 open ones came out loose, which is what those descriptions allow. One word apart:
"the largest even number that is at most `x`" is a ONE-LINER, "any even number that is at most `x`" is
a COUPLET at x=2, where 2 and 0 both pass. Run 4 asked for two or more things at once and came out the
same: all 10 pinned tight, all 10 open loose. One model, small functions: this says nothing about larger code.

## With Claude Code

[skills/couplet/SKILL.md](skills/couplet/SKILL.md) tells Claude to run `couplet check --json` after it writes
or changes any `ensures`, to show the two answers and tighten the contract on a COUPLET, and never to call a
DRAFT tight. To add it for all your projects:

```
mkdir -p ~/.claude/skills && cp -r rattle/playground/couplet/skills/couplet ~/.claude/skills/
```

Or copy it into `.claude/skills/` of your Rattle checkout for that checkout only. Tested on
`examples/bigger_weak`: an agent following it got COUPLET, tightened the spec and got ONE-LINER.

## What it can't do yet

On Rattle's tests and examples, `python3 scan.py` reads 41 of 350 public functions.
The scan counts signatures. Run `couplet check` for verdicts.

| First blocker | Functions |
|---|---|
| Unsupported result | 165 |
| No `ensures` | 58 |
| Unsupported parameter | 33 |
| Generic over a type | 29 |
| `&self` or `&mut self` | 13 |
| `async` or `unsafe` function | 11 |

- zlib's `tables::distance_symbol` is DRAFT: its contract uses a table lookup that no strategy or attempt
  has unfolded yet.
- A crate with more than about 50 checkable functions may come out DRAFT, because AnTT prints at most 100
  errors per build. It is never reported wrongly.
- Every verdict except DRAFT rests on a lemma AnTT checked. You also trust that Couplet states each lemma
  correctly. The lemma files stay in `work/<crate>/couplet-*.antt` for review.

## How it decides

It reads each contract from what Rattle generates, not from your source text. Then it tries to prove
uniqueness by `omega`, by splitting each `⊎` with `omega` in each case, by `grind` for booleans
and slices, and by reading a "has every property of" contract as an equation. Counterexamples come from
`omega`'s failed attempts or sample inputs, and each is confirmed by its own lemma before it counts. A final
build with only the winning proofs must pass, or every verdict in that crate becomes DRAFT. It also checks
existence, as above.

## Proof attempts for DRAFT

When every strategy fails, Couplet tries the proof attempts in `attempts/<crate>/<contract name>.toml`,
at most 3 per function. An attempt is either a proof body for Couplet's own uniqueness statement, or a
counterexample that Couplet's own confirm lemma checks, so an attempt can't change what is proved. Keep the
body and unfolding to one line each. Imports are plain `from .. use ..` lines. Couplet refuses
holes and words like `unproved` or `axiom` in any case before building. Every attempt and AnTT's answer goes to `work/attempts.log`. An accepted attempt counts only if
the final build passes. The attempts so far are in `attempts/`; no model API is called.

```toml
[[attempt]]
kind = "counterexample"          # or leave kind out and give: body = "grind (hr, hs)"
inputs = { a = 0, b = 256 }
r = 1
s = 0
```

## Related work

- [rattle-mutate](https://github.com/MacHatter1/rattle-mutate) changes a function body in a temporary copy,
  keeps the contract, and records which edits still get past the verifier.
- [rattle-audit](https://github.com/dhruvildarji/rattle-audit) lists what a reviewer still has to read in a
  proved Rattle program. Its own `rattle-mutate` changes one thing at a time in a function body and asks
  Rattle to prove the result; each passing change is "a trial and no verdict".
- [Guarantee Lab](https://github.com/trapperl/guarantee-lab) also finds calls where a Rattle contract allows
  two answers. Its scanner searches number and bool inputs and results, and reports a pair the contract
  accepts. It checks a small fragment exactly; elsewhere a search that finds no pair stays unresolved. In one
  public case, native Rattle proofs confirmed both answers. It also generates other function bodies that keep
  the written contract.
- For Verus, [specdet](https://github.com/q5438722/spec-completeness-checking) does the same kind of check. It
  proves a contract allows one output per input, or gives an input and two outputs that Verus confirms.
- [rattle-witness](https://github.com/burhankhatri/rattle-witness) checks contracts against concrete
  examples, with no proof checking.
- [rattle-scan](https://github.com/gsing120/rattle-scan) flags weak-looking contracts from their text
  ("Heuristics only").
- For Dafny, [DafnyCert](https://arxiv.org/abs/2611.15548) asks the same uniqueness question, with
  certificates both ways. Also MutDafny (arXiv 2511.15403) for Dafny specs, and SpecAgent (arXiv
  2610.05132), whose completeness probe checks that a C postcondition fixes the result.

What Couplet adds: for Rattle, AnTT proves uniqueness for every input, including byte slices and structs,
so a tight contract can get a proof instead of an unresolved search. Like Guarantee Lab and specdet, it shows a
loose contract's input and two results, and on every check Rattle verifies a body that returns each one. It
also keeps a ledger of contracts that are loose on purpose.

## Tests

```
tests/run.sh
```

It checks every case in `cases/` and `examples/` against [tests/expected.txt](tests/expected.txt), then
runs the command-line tests, and fails if any verdict changes. About a minute and a half.

## License

Apache-2.0, the same as Rattle. See [LICENSE](LICENSE) and [NOTICE](NOTICE): if you redistribute Couplet,
keep the NOTICE.

Made by Angel Linares (notrabbits).
