# HANDOFF: Couplet

Couplet checks whether a Rattle function's `ensures` allows two different results for one input.
Code: `couplet.py` (run as `./couplet`). It works on copies under `work/` (gitignored) and never edits a crate.

## Done
- Milestone 1: `./couplet check <crate>...` probes each contract's computed form, then tries the
  uniqueness lemma by omega, and by splitting each ⊎ with omega per case. A counterexample counts only
  after a separate lemma (checked by AnTT) shows both results meet the contract. A final build keeps only
  the winning proofs and must pass. Cases in `cases/`: weak = COUPLET, fixed = ONE-LINER for bigger,
  min, clamp, abs_diff. Both strategies prove all four fixed cases on their own.

- Milestone 2: existence and vacuous checks, both shown as WRITER'S BLOCK. `cases/impossible` (pred:
  ensures result < x, never returns at x=0) gives x=0; `cases/vacuous` (requires x < 0 on a u8) is caught.
  Existence is proved only by totality (a #[total] verified function returns a valid result for every
  allowed input); otherwise couplet tries to refute it at inputs 0, 1 and max of each parameter.

- Milestone 3 (ran early, before the reorder): for each COUPLET, two copies whose body differs only at
  the counterexample input both verify. Saved in `evidence/`. The real crate is never edited.
- Milestone 6: `reports/MILESTONE6.md`. 8 of 154 real functions are checkable; 7 ONE-LINER, 1 COUPLET
  (`tests/programs/by_hand/clauses::small`, `result < 5`). Each crate under 15 s.
- Time caps: 10 minutes per crate, and no new crate after 25 minutes of a run.
- Output: worst-first table, poetic names (`--plain` for plain), colors (couplet.toml, NO_COLOR, off when
  not a terminal), `--json`. Version 0.1.0.

## How to run and test
From `rattle/playground/couplet`: `./couplet check --no-witness $(ls -d cases/*_weak cases/*_fixed | sed 's|^|playground/couplet/|')`
Each crate takes about 5-15 s here. Per-round logs and lemma files: `work/<crate>/couplet-*.{log,antt}`.

## Next
- STOPPED here on the owner's order (M1, then M6, then show results). Waiting for the go-ahead.
- Left: M2 item 4 rework (existence from the contract alone, with a spec-only case), M4 ledger test,
  M5 output test (`--plain`, couplet.toml, NO_COLOR, `--json` are written but not yet tested), M7 README.

## Decisions
- Contracts are read from Rattle's own `f-ensures`/`f-requires` (module `Rattle.CRATE.contracts`), not
  re-parsed from source: a parsing slip makes a proof fail, never pass.
- Only top-level pub functions on u8..u64 are checked; others show as DRAFT with the reason.
- The count line uses commas, not the spec's "·", per the owner's UI rule.

## Waiting on the owner
- Go-ahead after the milestone 6 results.
- README note: a non-total function can build with a contract no result meets (cases/impossible), so
  "a function that builds always passes existence" holds only for #[total] functions.
- Related work: only DafnyCert was found online; Guarantee Lab, rattle-audit, rattle-mutate and
  rattle-witness were not. Where do they come from?
