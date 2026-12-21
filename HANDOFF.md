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

- 0.2.0: bool and usize. Strategy 3, `grind`, only for functions with a bool (omega can't do Bool).
  Bool counterexamples: true vs false at sample inputs, each confirmed by a checked lemma. Copies build
  with `--check_visibility=false` (zlib's deps are visible only to its folder). A probe AnTT never
  answers now means "the copy doesn't build". `tests/test_cli.sh` tests --plain, --json, NO_COLOR,
  couplet.toml, accept, FREE VERSE and REVISED (12 pass). `scan.py` prints the reach table.
- Seen once, not reproduced: one case in the first full run after the visibility flag change came out
  DRAFT; three reruns gave the expected verdicts. Watch for it.

- 0.3.0: plain structs (fields u8..u64, usize, bool; no generics, ghosts or model). Uniqueness is
  every field equal; literals are `record { f = v }`; witnesses return `Name { f: v }`. Cases sort2 and
  halve: weak COUPLET, fixed ONE-LINER. No reach gain on real crates.

- 0.4.0: level generics. `fn.levels`/`level_generic`/`logic_level` in `read_one`; the context is
  `Trivial {_}` and contract names get `{level, 𝓁…}`. Strategy 4, `unique_leibniz`: an ensures
  `Lift (… (P : T → Type 0) → P E → P res_r)` gives `E ≡ res_r` via `hr.lower (λ v. E ≡ v) (λ i. E)`,
  then omega (grind for bool). Reach 13 of 154: 11 ONE-LINER, 1 COUPLET, 1 DRAFT (`equal_bytes`).
  Type generics stay DRAFT (their contract takes the type and trait members; u8 lacks those traits).

- 0.5.0: submodule files and methods. `module_files` lists the files a `mod x;` line declares;
  `read_crate` reads each, names functions `tables::length_symbol`. `read_methods` reads `impl T { }`
  (not trait impls); a by-value `self` becomes a parameter of type T. `f.cname` is Rattle's contract
  name: `tables-length_symbol`, `bits-impl-Bits-skip`. Submodule structs are `bits-Bits` in AnTT
  (`STRUCT_NAMES`). `run_all` rebuilds the lemmas past AnTT's 100-error print limit. `accept` takes
  names with `::`. Case `cases/modules_weak` (submodule, method, level generic: all COUPLET, witnesses
  accepted). Reach 26 of 339: 23 ONE-LINER, 1 COUPLET, 2 DRAFT. Not read: inline `mod x { }`, `&self`.
  Known gap: the probe round still reads one build, so a crate with over 50 checkable functions would
  lose probes past the 100-error limit and come out DRAFT (no wrong verdict).

- Published 2026-12-20 (owner approved) at https://github.com/notrabbits/rattle-couplet, from `~/Projects/rattle-couplet`, made with `git subtree split
  --prefix=rattle/playground/couplet -b couplet-public`, then authors rewritten to the GitHub noreply
  address and the owner's name scrubbed. README, LICENSE (Apache-2.0) and NOTICE added. To publish,
  only with the owner's yes: `gh repo create notrabbits/rattle-couplet --public --source
  ~/Projects/rattle-couplet --push`. After later changes here, redo the split and rewrite.

- 0.5.1 and the adder dogfood: `playground/adder` (full adder and 4-bit ripple-carry adder over
  `bool`, specs `bit`, `nibble`, `sum4`). Log in `reports/DOGFOOD.md`. `searched_counterexamples` now
  tries struct results that differ in one field when the struct has a bool.

- 0.6.0: proof attempts. `load_attempts`/`attempt_lemma`/`log_attempt`; round 3b builds the attempts of
  still-undecided functions (`run_all`, label "attempt"), and the final build keeps an accepted one.
  `COUPLET_ATTEMPTS` and `COUPLET_ATTEMPT_LOG` override the paths (used for tests). Tested: banned word
  and bad import refused before building, a 4th attempt ignored, a wrong counterexample refused by AnTT.
  `run_all` now treats an error outside every lemma (a bad import) as a broken round.

## How to run and test
From `rattle/playground/couplet`: `./couplet check --no-witness $(ls -d cases/*_weak cases/*_fixed | sed 's|^|playground/couplet/|')`
Each crate takes about 5-15 s here. Per-round logs and lemma files: `work/<crate>/couplet-*.{log,antt}`.

## Next
- Resume (2026-12-20): Couplet 0.6.0 is done and committed in the Rattle checkout (branch main, never
  pushed there). The public copy `~/Projects/rattle-couplet` holds the same files and is 3 commits ahead of
  GitHub (adder write-up, 0.5.1, 0.6.0 + this note); push them only with the owner's OK: `cd ~/Projects/rattle-couplet && git push`.
- To sync later changes into the public copy: `git format-patch -o DIR LAST..HEAD -- rattle/playground/couplet`
  in the Rattle repo, set `From:` to the noreply address, then `git am -p4 DIR/*.patch` in the public copy,
  then `diff -rq` the two folders (exclude .git, work, __pycache__, couplet.ledger.json).
- Ideas, none started: `&self` methods, a table-unfolding strategy for `tables::distance_symbol`, attempt
  tests in `tests/test_cli.sh`, putting the adder crate in the public repo.

- Push (owner, Dec 20): people are noticing Couplet; make it the go-to spec-strength tool for Rattle.
  Competitor scan (Dec 20, local notes in `work/research/`, not committed): the closest is DafnyCert
  (arXiv 2611.15548), the same uniqueness question for Dafny with certificates both ways. Rattle tools
  nearby, all credited in the README: rattle-mutate, rattle-audit, Guarantee Lab, rattle-witness,
  rattle-scan. Candidate next steps: widen reach
  (`&self`, type generics), measure the loose rate on AI-written Rattle contracts, ship each verdict as a
  file AnTT can recheck, a CI step.

- AI-written contracts (Dec 20, `experiments/ai_contracts/`): Sonnet 5.5 wrote contracts for 20 small
  functions, seeing each body. 20 ONE-LINER, 0 COUPLET, 0 DRAFT, one repair (xor). Run 2, from signature and a
  one-line description only (`no-body/`): 20 ONE-LINER again, no repairs. Next idea: descriptions that state
  a property, not the answer, or larger functions. The crates were built in the Rattle checkout at `rattle/playground/ai_contracts`
  and `ai_contracts_nobody` (not committed there). The two copies now differ: the public repo has today's README, HANDOFF, CLAUDE.md,
  `experiments/` and `.claude/`; the Rattle checkout copy doesn't. Sync by copying files, not with `git am`.
- Claude Gold is at its $90 cap until Jan 1; Codex is out until Dec 21 12:49 AM.
- Claude Code skill (Dec 20, `skills/couplet/SKILL.md`): after any `ensures` change, run `couplet check
  --json`; show and tighten a COUPLET; never call a DRAFT tight. Tested by a fresh Sonnet agent on a copy of
  `cases/bigger_weak` (in the Rattle checkout at `playground/skill_test/`, not committed): COUPLET, then
  tightened, then ONE-LINER, rechecked by hand. A crate path relative to Couplet's folder crashes Couplet
  with FileNotFoundError instead of a clear message; not fixed.

## Decisions
- Repo rules live in `CLAUDE.md`: branch per change, squash for review, owner merges and pushes. No Co-Authored-By lines.
- Commit author stays `notrabbits` (owner's call, Dec 20).
- License stays Apache-2.0 (owner's call, Dec 20; an older catch-up said MIT).
- Voice and attribution rules live in `CLAUDE.md`. `.claude/settings.json` keeps Claude attribution off.
- Co-Authored-By lines were removed from the unpushed commits (new IDs). Old copies: branches `backup-before-trailers-main` and `backup-before-trailers-setup`.
- `.git/hooks/pre-push` (local, untracked) lists commits and files and asks y/n; with no terminal it refuses.
- Contracts are read from Rattle's own `f-ensures`/`f-requires` (module `Rattle.CRATE.contracts`), not
  re-parsed from source: a parsing slip makes a proof fail, never pass.
- Only top-level pub functions on u8..u64 are checked; others show as DRAFT with the reason.
- The count line uses commas, not the spec's "·", per the owner's UI rule.

## Waiting on the owner
- Delete the two backup branches once happy.
- OK to push `main` of `~/Projects/rattle-couplet` to github.com/notrabbits/rattle-couplet (merged Dec 20, not pushed).
- Whether to download any community Rattle library (`notes/libraries.md`); nothing downloaded.
- Any external model API for proof attempts (none used; attempts so far are hand-written).
