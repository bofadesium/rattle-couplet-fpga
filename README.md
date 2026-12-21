# Couplet

**Is your Rattle contract tight, or does it let more than one answer through?**

[Rattle](https://github.com/anthropics/rattle) proves that a function meets its `ensures` contract. But a
contract can be proved and still say very little. Couplet asks one question of every function:

> For the same input, can two different results both satisfy the contract?

If the answer is no, the contract pins the result down, and Couplet has an AnTT-checked proof of it. If
the answer is yes, Couplet shows the input and the two results, and Rattle verifies two function bodies,
one returning each. Couplet never guesses from samples: both answers are checked by AnTT, Rattle's proof
assistant, for every input the contract allows.

## 30-second demo

A first try at "the bigger of two numbers":

```
pub fn bigger(x: u8, y: u8) -> u8
    ensures { specs.is_max x y result }        // is_max x y r = (x ≤ r) × (y ≤ r)
```

```
$ ./couplet check playground/couplet/cases/bigger_weak
  bigger_weak::bigger  COUPLET   x=0 y=0 → both 1 and 0 pass; Rattle verified bodies returning 1 and 0
```

At x=0, y=0 the contract allows 1 as well as 0. Say that the result is one of the inputs:

```
is_max x y r = (x ≤ r) × (y ≤ r) × ((r ≡ x) ⊎ (r ≡ y))
```

```
$ ./couplet check playground/couplet/cases/bigger_fixed
  bigger_fixed::bigger  ONE-LINER   proved by omega
```

## Verdicts

| Verdict | Plain name | Meaning |
|---|---|---|
| WRITER'S BLOCK | impossible | Some allowed input has no result that meets the contract, or `requires` is contradictory. |
| COUPLET | loose | Two different results pass for one input. Shown with the input, both results and two verified bodies. |
| REVISED | changed | You accepted this one as loose, and its contract has changed since. |
| DRAFT | unknown | Couplet couldn't decide, and says why. |
| FREE VERSE | accepted | Loose on purpose: you accepted it, with a reason. |
| ONE-LINER | tight | Only one result passes for each input. AnTT checked the proof. |

The report is sorted worst first, in that order.

## What it found

On Rattle's own tests and examples (see [reports/MILESTONE6.md](reports/MILESTONE6.md)), 26 of 339 public
functions are in reach today. 23 are ONE-LINER, among them 10 zlib functions. Two are loose:
`tests/programs/by_hand/clauses::small` promises only `result < 5`, and zlib's `equal_bytes` says the first
`result` bytes are equal but not that `result` is the largest such count (at a=0, b=256 both 0 and 1
pass). One is DRAFT. A dogfood run on a full adder and a 4-bit adder is in
[reports/DOGFOOD.md](reports/DOGFOOD.md).

## Install

Couplet runs on top of a built Rattle checkout. Building Rattle takes hours the first time; see
[Rattle's README](https://github.com/anthropics/rattle/blob/main/rattle/README.md#building-from-source).

```
git clone https://github.com/anthropics/rattle
cd rattle/rattle/playground
git clone https://github.com/notrabbits/rattle-couplet couplet
cd couplet
./couplet --version
```

It needs Python 3.11 or newer and `bazel` (or `bazelisk`) on the PATH. It doesn't change Rattle itself:
each crate is copied into `work/` and checked there.

## Usage

```
./couplet check <crate folder>...       # folders relative to rattle/, or absolute
./couplet check --plain ...             # plain verdict names: tight, loose, unknown...
./couplet check --json ...              # machine-readable output
./couplet check --no-witness ...        # skip building the two bodies for a loose contract
./couplet accept <function> --reason "loose on purpose: any bound will do"
```

`accept` records the contract in `couplet.ledger.json` (or the path in `COUPLET_LEDGER`). The function shows as FREE VERSE until its contract
changes, then as REVISED. Write `crate/path:inner::name` when a name is in more than one crate.

Colors turn off when the output isn't a terminal or when `NO_COLOR` is set.

## Config file

`couplet.toml`, in the current folder or beside the script:

```toml
plain = false            # true: plain verdict names

[colors]                 # by poetic or plain name, as "#rrggbb"
COUPLET = "#e0a030"
tight = "#57ab5a"
```

## What it checks

- **Results and parameters:** unsigned integers (`u8` to `u64`, `usize`), `bool`, and plain structs of those.
- **Where:** public functions at the top level of each module file, and methods that take `self` by value.
- **Generics:** functions generic over a level (`<level l>`). Functions generic over a type are DRAFT.
- **Existence:** for every input `requires` allows, at least one result must meet `ensures`. Only
  `#[total]` functions are guaranteed to pass this. It matters most when a contract is written before its
  code: `cases/impossible` builds and still fails it.

How it decides: it reads each contract from what Rattle generates, not from your source text. Then it
tries to prove uniqueness by `omega`, by splitting each `⊎` with `omega` in each case, by `grind` when a
`bool` is involved, and by reading a "has every property of" contract as an equation. Counterexamples
come from `omega`'s failed attempts or sample inputs. Each is confirmed by its own lemma before it counts.
A final build with only the winning proofs must pass, or every verdict in that crate becomes DRAFT.

## Proof attempts for DRAFT

When every strategy fails, Couplet tries the proof attempts in `attempts/<crate>/<contract name>.toml`,
at most 3 per function. An attempt is either a proof body for Couplet's own uniqueness statement, or a
counterexample that Couplet's own confirm lemma checks, so an attempt can't change what is proved. Words
like `unproved` or `axiom`, and imports other than plain `from .. use ..` lines, are refused before
building. Every attempt and AnTT's answer goes to `reports/attempts.log`. An accepted attempt counts
only if the final build passes. The attempts so far were written by hand by Claude; no model API is called.

```toml
[[attempt]]
author = "who wrote it"
kind = "counterexample"          # or leave kind out and give: body = "grind (hr, hs)"
inputs = { a = 0, b = 256 }
r = 1
s = 0
```

## Honest limits

- DRAFT functions need a proof by hand, given as an attempt. zlib's `tables::distance_symbol` is DRAFT:
  its contract uses a table lookup that no strategy or attempt has unfolded yet.
- Only pure functions with the types above are covered. References, slices, `&self`, `Option`, `Result`,
  floats and type generics are not, yet.
- A crate with more than about 50 checkable functions may come out DRAFT, because AnTT prints at most 100
  errors per build. It is never reported wrongly.
- Every verdict except DRAFT rests on a lemma AnTT checked. You also trust that Couplet states each lemma
  correctly; the lemma files are kept in `work/<crate>/couplet-*.antt` for review.

## Related work

- [rattle-audit](https://github.com/dhruvildarji/rattle-audit) lists what a reviewer still has to read in a
  proved Rattle program. Its `rattle-mutate` changes one thing at a time in a function body and asks Rattle
  to prove the result; each passing change is "a trial and no verdict".
- [rattle-mutate](https://github.com/MacHatter1/rattle-mutate) changes a function body in a temporary copy,
  keeps the contract, and records which edits still get past the verifier.
- [rattle-scan](https://github.com/gsing120/rattle-scan) flags weak-looking contracts from their text
  ("Heuristics only").
- [rattle-witness](https://github.com/burhankhatri/rattle-witness) checks contracts against concrete
  examples, with no proof checking.
- [Guarantee Lab](https://github.com/trapperl/guarantee-lab) generates other function bodies that keep the
  written contract (mutation testing), on a Node.js interpreter.
- For other languages: [DafnyCert](https://arxiv.org/abs/2611.15548), which asks the same uniqueness
  question, and MutDafny (arXiv 2511.15403) for Dafny specs, and SpecAgent (arXiv 2610.05132), whose
  completeness probe checks that a C postcondition fixes the result.

What Couplet adds: for Rattle, it proves uniqueness for every input with AnTT instead of trying samples
or mutants. When a contract is loose, it shows the exact input and two bodies that Rattle verifies. It
also keeps a ledger of contracts that are loose on purpose.

## Tests

```
tests/test_cli.sh                                          # the command-line flags and the ledger
./couplet check --no-witness $(ls -d cases/* | sed 's|^|playground/couplet/|')
```

Expected: 2 writer's block, 11 couplet, 8 one-liner across the cases.

## License

Apache-2.0, the same as Rattle. See [LICENSE](LICENSE) and [NOTICE](NOTICE): if you redistribute Couplet, keep the NOTICE.
