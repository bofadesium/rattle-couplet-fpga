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

## How to run and test
From `rattle/playground/couplet`: `./couplet check --no-witness $(ls -d cases/*_weak cases/*_fixed | sed 's|^|playground/couplet/|')`
Each crate takes about 5-15 s here. Per-round logs and lemma files: `work/<crate>/couplet-*.{log,antt}`.

## Next
- Milestone 3 to 7.

## Decisions
- Contracts are read from Rattle's own `f-ensures`/`f-requires` (module `Rattle.CRATE.contracts`), not
  re-parsed from source: a parsing slip makes a proof fail, never pass.
- Only top-level pub functions on u8..u64 are checked; others show as DRAFT with the reason.
- The count line uses commas, not the spec's "·", per the owner's UI rule.

## Waiting on the owner
- Nothing yet.
