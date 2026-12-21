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

- Published 2026-12-20 (owner approved) at https://github.com/notrabbits/rattle-couplet, from this repo, made with `git subtree split
  --prefix=rattle/playground/couplet -b couplet-public`, then authors rewritten to the GitHub noreply
  address and the owner's name scrubbed. README, LICENSE (Apache-2.0) and NOTICE added. To publish,
  only with the owner's yes: `gh repo create notrabbits/rattle-couplet --public --source
  . --push`. After later changes here, redo the split and rewrite.

- 0.5.1 and the adder dogfood: `playground/adder` (full adder and 4-bit ripple-carry adder over
  `bool`, specs `bit`, `nibble`, `sum4`). Log in `reports/DOGFOOD.md`. `searched_counterexamples` now
  tries struct results that differ in one field when the struct has a bool.

- 0.6.0: proof attempts. `load_attempts`/`attempt_lemma`/`log_attempt`; round 3b builds the attempts of
  still-undecided functions (`run_all`, label "attempt"), and the final build keeps an accepted one.
  `COUPLET_ATTEMPTS` and `COUPLET_ATTEMPT_LOG` override the paths (used for tests). Tested: banned word
  and bad import refused before building, a 4th attempt ignored, a wrong counterexample refused by AnTT.
  `run_all` now treats an error outside every lemma (a bad import) as a broken round.

## How to run and test
From Couplet's folder in a Rattle checkout: `tests/run.sh` (every case and example against
`tests/expected.txt`, then the CLI tests; about 1.5 min). One crate: `./couplet check examples/bigger_weak`.
Each crate takes about 5-15 s here. Per-round logs and lemma files: `work/<crate>/couplet-*.{log,antt}`.

## Next
- Resume (2026-12-20, launch pass): branch `launch-ready` is squashed into one commit on top of `no-body`,
  not merged, not pushed. Next: the owner reviews it and the public-check list, then merges the stack.
- Resume (2026-12-20): Couplet 0.6.0 is done and committed in the Rattle checkout (branch main, never
  pushed there). This repo, the public copy, holds the same files and is 3 commits ahead of
  GitHub (adder write-up, 0.5.1, 0.6.0 + this note); push them only with the owner's OK: `git push` from this repo.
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
  tightened, then ONE-LINER, rechecked by hand.
- Launch pass (branch `launch-ready`), owner's order: (1) one-line errors, done; (2) install and first run in
  one command from a fresh clone, tested from scratch; (3) count reach blockers (no code); (4) outputs to `work/`; (5) README, examples, one test command,
  public-check list. All five done on the branch; owner reviews.
  Reach today is 26 of 339 (CHANGELOG 0.5.0/0.6.0); the launch list said 13 of 154, which is older.
- Errors (step 1): `find_crate` tries a path from the current folder, Couplet's folder, then `rattle/`, and a
  wrong path, a folder that isn't a crate, a crate outside Rattle, no Rattle checkout and no `bazel` each
  stop with one line. A crate that doesn't build shows DRAFT with the `bazel build` command to run. Tested
  in a dev copy at `rattle/playground/couplet_dev` (not committed), with crates in its `errtests/`.
- Install (step 2): one command from the top of a Rattle checkout clones Couplet and checks
  `cases/bigger_weak` and `cases/bigger_fixed`. Tested from scratch in a clean shell (`env -i`, a terminal
  via `script`) by cloning this branch into `rattle/playground/couplet_fresh` (not committed): colored
  table, COUPLET and ONE-LINER, 10 s; CLI tests 16/16 and the 19 cases unchanged in that clone. Open: a
  run leaves untracked witness files in `evidence/` and reports in `reports/` (6 for the first run, 61
  after all cases), so a stranger's `git status` isn't clean. Owner to decide whether to ignore them.
- Reach count for step 3 (Dec 20, scan of the 339): 26 `&self` and 11 `&mut self` methods. Adding `&self`
  would make only 1 more checkable (zlib inflate `table::Step::number`), so 26 → 27 of 339. The other 25:
  14 return a type Couplet can't read, 11 have a `self` that isn't a plain struct of numbers or bools.
  Bigger blockers: unit results 35 (mostly `&mut`, contract on `x.new`), floats 40 (f32 21, Floats 15,
  f64 4), `&[u8]` parameters 21, Option 10, Result 9, Vec 9. Owner: skip `&self` before launch.
- Step 3 count (no code): of the 21 functions whose first blocker is a `&[u8]` parameter, 15 pass every
  other check (zlib `bytes` load/match functions, `adler32`, `Bits::refill`/`fill`, `stored_size`,
  `write_output`, two `first_zero`); 5 also take a `&mut [u8]`, 1 a `Kernels`. Of the 35 with no result
  (ensures, not generic), 20 have a `&mut`; 1 passes every other check (`by_hand/borrows:clear`); 10 are
  `&mut self` of a struct Couplet can't read, 7 point at slices, Vec or Walker, 15 have no `&mut` at all.
  "Pass every other check" means Couplet could read the function, not that it would reach a verdict.
- Outputs (step 4): every run now writes only under `work/` (evidence, reports, attempts.log), so a run
  never overwrites a tracked file. Fresh clone, first command, CLI tests and every case: `git status` clean.
- Launch items (step 5): `examples/bigger_weak` and `examples/bigger_fixed`; `tests/run.sh` checks the 23
  verdicts in `tests/expected.txt`, then the CLI tests, and fails if a verdict changes (passed in the dev
  copy, ~1.5 min; a flipped expectation made it fail with exit 1). README rewritten in the owner's voice;
  its reach table comes from `scan.py` plus a breakdown run on Dec 20 (165 = 35 no result + 40 floats +
  28 Option/Result/Vec + 62 other; 61 = 60 parameters + 1 `&mut self`).
- Public-check list (list only, nothing changed; owner decides each):
  1. Done Dec 20: the personal line is out of CLAUDE.md (the name Peter stays, as the voice).
  2. NOTICE says "Copyright 2026 NotAngel".
  3. Done Dec 20: the "first to prove uniqueness" line is out of HANDOFF.
  4. Done Dec 20: HANDOFF paths are relative (this repo, the Rattle checkout).
  5. HANDOFF notes Claude Gold's cap and Codex's limit (tool details, not about Couplet).
  6. Local branches: 3 old backups, 8 `backup-public-check/*`, plus merged `roadmap`, `setup`, `voice`.
     The pre-push hook refuses every `backup-*` branch.
  7. `work/research/` holds notes and a Codex log; ignored, not committed.
  8. Tracked `reports/playground_couplet_cases_bigger_weak.json` says verdict "changed" (an old test
     ledger entry leaked into it); runs no longer touch it.
  9. Tracked `reports/` and `evidence/` have no home-folder paths (`git grep`, Dec 20).
  10. README related-work lines (rattle-mutate both, rattle-audit, Guarantee Lab, rattle-witness, DafnyCert)
     are from search summaries and the repos' own words; not run here.
  11. `.claude/settings.json` is tracked (only the attribution-off block).

## Decisions
- Repo rules live in `CLAUDE.md`: branch per change, squash for review, owner merges and pushes. No Co-Authored-By lines.
- Commit author stays `notrabbits` (owner's call, Dec 20).
- License stays Apache-2.0 (owner's call, Dec 20; an older catch-up said MIT).
- Voice and attribution rules live in `CLAUDE.md`. `.claude/settings.json` keeps Claude attribution off.
- Co-Authored-By lines were removed from the unpushed commits (new IDs). Old copies: branches `backup-before-trailers-main` and `backup-before-trailers-setup`.
- `.git/hooks/pre-push` (local, untracked) lists commits and files and asks y/n; with no terminal it refuses.
  It also refuses any `backup-*` branch and any commit with a file in `work/` (tested Dec 20 in a scratch clone).
- Dec 20, owner's yes: the 11 unpushed commits were rewritten (new IDs) so no commit holds the CLAUDE.md
  personal line, the "first to prove uniqueness" line or a home-folder path. Old copies: `backup-public-check/<branch>`.
- Dec 20, owner's yes: Co-Authored-By lines stripped from all 25 commits, including the 14 already on GitHub
  (messages, files, authors and dates otherwise unchanged; new IDs). Old copies: `backup-before-coauthor/*`.
  GitHub still has the old 14 until the owner force-pushes `main` (see Waiting).
- Contracts are read from Rattle's own `f-ensures`/`f-requires` (module `Rattle.CRATE.contracts`), not
  re-parsed from source: a parsing slip makes a proof fail, never pass.
- Only top-level pub functions on u8..u64 are checked; others show as DRAFT with the reason.
- The count line uses commas, not the spec's "·", per the owner's UI rule.

## Waiting on the owner
- Review the squashed `launch-ready` commit; merge ai-contracts, couplet-skill, no-body, launch-ready in order.
- Each public-check item above.
- Run 3: contracts from property-style descriptions ("the result is even and at most x").
- Reach after launch: `&[u8]` would make 15 readable, `&self` 1.
- Push, owner only (history was rewritten, so it replaces GitHub's): `git switch main`, then
  `git merge --ff-only launch-ready`, then `git push --force-with-lease origin main`. The hook asks y/n.
- Delete the backup branches once happy (3 old ones, `backup-public-check/*`, `backup-before-coauthor/*`).
- OK to push `main` of this repo to github.com/notrabbits/rattle-couplet (merged Dec 20, not pushed).
- Whether to download any community Rattle library (`notes/libraries.md`); nothing downloaded.
- Any external model API for proof attempts (none used; attempts so far are hand-written).
