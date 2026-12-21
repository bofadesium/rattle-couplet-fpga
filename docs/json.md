# JSON and exit codes

Run `./couplet check --json examples/bigger_weak`. Progress goes to stderr.
The report goes to stdout, even when a verdict makes the command fail.

| Exit | When |
| --- | --- |
| 2 | A command error, a skipped crate, DRAFT or WRITER'S BLOCK |
| 1 | COUPLET or REVISED |
| 0 | Only ONE-LINER or FREE VERSE, or no public functions |

The highest code wins. REVISED means the old acceptance no longer covers the loose contract.
`--no-fail` gives every verdict exit 0. A skipped crate or command error still exits 2.
A command error can stop the run before it writes JSON.

## Schema 1

`schema_version` is the number 1. `version` is Couplet's version string.
`crates` is an array. Each crate has a path in `crate` and a `functions` array.
A skipped crate has `skipped` with a reason and an empty array. A crate error uses `error`.
A checked crate includes its Bazel `target` and elapsed `seconds`. Look for `final_build`
(`passed` or `FAILED`) when Couplet reached the final build, or `log` for a failed probe.

Each function has a `function` path, a plain `verdict` and a display `name`, even with `--plain`.

| verdict | name | Details |
| --- | --- | --- |
| `tight` | ONE-LINER | `strategy` names the uniqueness proof. |
| `loose` | COUPLET | `strategy` and `counterexample` show how two results pass. |
| `accepted` | FREE VERSE | Same as loose, plus the reason in `why`. |
| `changed` | REVISED | Same as loose, plus the change in `why`. |
| `unknown` | DRAFT | `why` explains the `reason` code below. |
| `impossible` | WRITER'S BLOCK | `strategy` and `why`, with an input in `example` unless no input is allowed. |

DRAFT has one of four reasons. `unsupported` means Couplet can't read or check this signature
or contract. `build` means a build failed or didn't give a usable answer. `timeout` means a build
ran out of time. `undecided` means the checks ran without settling the question.

A `counterexample` has an `inputs` object and two results, `r` and `s`. Numbers are integers,
booleans are the strings `"true"` and `"false"`, and structs are objects keyed by field.
A byte slice is an array of integers from 0 to 255.
When requested, `witness` maps each printed result to `accepted` or `refused` for the patched body.
The confirming lemma is required even with `--no-witness`.

A function can also have the computed `contract`, its `hash`, notes on `strategies` tried and an
`existence` note. Use `verdict` for the decision. Ignore fields you don't recognize.

`work/last_run.json` holds the array of crates. Each file under `work/reports/` holds one
checked crate. Both use the same entries as stdout.
