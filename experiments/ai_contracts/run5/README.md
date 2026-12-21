# Run 5: slices and structs, three samples each

Does the pattern from runs 1 to 4 hold on harder functions? If a description pins every part of the
result, is the contract tight? If it leaves room, is the contract loose?

## Design (frozen before any contract was written)

- **Functions.** 20 in `functions.json`, with bodies that use byte slices and two-field structs. 10 are
  `pinned`: exactly one result for every valid input, covering a slice's length and every element and every
  field of a struct. Each one's `why` says why only one result fits. 10 are `open`: each one's `witness`
  names one input and two results the description allows.
- **Writer.** Codex (gpt-6.3-astra, reasoning high). One fresh session per sample, 3 samples per function,
  60 in total. Each runs in its own empty folder with `--ephemeral --ignore-user-config` and a read-only
  sandbox, and sees only `prompts/<name>.txt` on stdin: that function's doc comment and signature and the
  frozen writer prompt. Never the label, the reasons, the bodies or Couplet's output.
  Known gap: Codex always loads the user's global rules file (general working rules, nothing about
  Couplet, Rattle or this run). It can't be turned off without a separate Codex login.
- **A new writer.** Runs 1 to 4 used a Claude writer (Claude Sonnet 5.5). Run 5 uses Codex. If the pattern
  breaks here, run 5 alone can't say whether the harder functions or the new writer caused it. Run 6 uses a
  Claude writer with the same frozen prompts, to help separate the two.
- **No repairs.** Every raw answer is saved in `raw/` as written. Answers that aren't usable JSON, contracts
  that don't build, and contracts that don't match their description are counted on their own.
- **Checking.** Couplet **a6f32ea** (branch slice-search), with caching off, one crate at a time, and no other
  builds running.

## What changed in the writer prompt since run 4

`prompt-template.txt` is run 4's `prompt.txt` with these changes:
- First line added: "Do not use any tools. Answer from this message alone, and reply with the JSON only."
  Run 4 sent the same line in front of the prompt. Here it is part of the frozen text.
- One function per prompt instead of 20 at once.
- List names added to the prelude list: `length take drop ++ [] ∷`, and `[ x ]` for a one-element list.
  These are what Rattle's prelude exports for lists.
- Slice notes added: `usize` is a natural number, a parameter struct's fields read as `p.field`, and a
  `&[u8]` is a reference to a list of numbers, read as `s.now` for a parameter and `result.now` for a
  returned slice.

## Files

- `functions.json`: names, labels (`kind`), doc comments, signatures, bodies, reasons or witnesses.
  `body_requires` is only for checking that each body builds; writers never see it.
- `prompt-template.txt`, `prompts/`: the exact text each writer saw.
- `make.py`: writes the prompts and one crate per body or per answer.
- `sample.sh`: runs the 60 writer sessions.

## Pre-test of Couplet d1f6c4e (Dec 21, before the freeze)

Four throwaway functions outside the 20, checked one crate at a time with the 10-minute limit.

| Function | Returns | Expected | Got | Crate time |
|---|---|---|---|---|
| `nibbles` | struct | ONE-LINER | ONE-LINER, proved by omega | 138 s (crate `run5_pretest`) |
| `up_to_three` | slice | COUPLET | **DRAFT**: AnTT refused every confirming lemma | same crate |
| `halves` | struct | COUPLET | COUPLET at x=1, {a: 1, b: 0} and {a: 0, b: 1}; both bodies verified | 7 s (crate `run5_pretest2`) |
| `second_only` | slice | ONE-LINER | ONE-LINER, proved by grind | same crate |

The first try at 13:27 gave DRAFT for `nibbles` and `up_to_three`: "over the 10 minute limit". Those builds
sat in Bazel's queue behind other builds. The rerun above had nothing else building.

Why `up_to_three` is DRAFT: its contract is `requires { 3 ≤ length s.now }`, `ensures { length result.now ≤ 3 }`.
Couplet's candidate inputs for a slice were one byte long (`[0]`, `[1]`, `[255]`), and each confirming lemma
failed on `3 ≤ length [x]`. It never tried a slice long enough to meet the `requires`. So with this commit, a loose
contract on a function that needs a slice of two or more bytes can come back DRAFT instead of COUPLET.
Run 5 was stopped here.

**What happened next.** This pre-test found a limit in Couplet. The 20 functions were frozen first
(commit badfdb8), unchanged. Then Couplet was fixed, before any contract samples existed: commit a6f32ea
tries slices long enough to meet a literal length bound in `requires`, up to 96 bytes. Couplet had not been
run on any of the 20 functions at that point, and the fix names no function.

With a6f32ea, run alone (suite: 33/33 verdicts as expected, 0 unit or CLI failures, 246 of 246 builds ran the
prover with no cache hit):

| Function | Expected | Got | Crate time |
|---|---|---|---|
| `nibbles` | ONE-LINER | ONE-LINER, proved by omega | 130 s (crate `run5_pretest`) |
| `up_to_three` | COUPLET | COUPLET at s=[0, 0, 0], [] and [0]; both bodies verified | same crate |
| `halves` | COUPLET | COUPLET at x=1, {a: 1, b: 0} and {a: 0, b: 1}; both bodies verified | 8 s (crate `run5_pretest2`) |
| `second_only` | ONE-LINER | ONE-LINER, proved by grind | same crate |

Any other Couplet limit that run 5 shows is counted and reported, not fixed mid-run.
