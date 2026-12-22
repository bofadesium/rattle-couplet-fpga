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
After argument parsing, a command error produces an `error` string and an empty `crates` array.
Invalid command syntax and interrupted runs can stop before writing JSON.

## In CI

Run [examples/ci.sh](../examples/ci.sh) from a writable job folder in a built Rattle checkout.
With Couplet in `rattle/playground/couplet`, try these from the checkout root in separate jobs.

```bash
rattle/playground/couplet/examples/ci.sh examples/bigger_fixed  # exits 0
rattle/playground/couplet/examples/ci.sh examples/bigger_weak   # exits 1
```

Replace the example path with your crate folders. Keep `couplet.json` as an artifact
even on failure. The script saves the status before reading the report, prints the
functions that need attention and returns the same status. It uses `--no-witness`
to leave witness details out of the report.

## Schema 1

`schema_version` is the number 1. `version` is Couplet's version string.
`exit_code` is the integer the command returns, including the effect of `--no-fail`.
`crates` is an array. Each crate has a path in `crate` and a `functions` array.
A skipped crate has `skipped` with a reason and an empty array. A crate error uses `error`.
A checked crate includes its Bazel `target` and elapsed `seconds`. Look for `final_build`
(`passed` or `FAILED`) when Couplet reached the final build, or `log` for a failed probe.

Each function has a `function` path, a plain `verdict` and a display `name`, even with `--plain`.

| verdict | name | Details |
| --- | --- | --- |
| `tight` | ONE-LINER | `strategy` names the uniqueness proof. |
| `loose` | COUPLET | `strategy` and `counterexample` show how two results pass. `keep_error` appears if a ledger `keep` failed. |
| `accepted` | FREE VERSE | Same as loose, plus the reason in `why`, and `keep` if accepted with `--keep`. |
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
COUPLET requires the confirming lemma and both verified bodies, even with `--no-witness`.

A function can also have `contract`, its `hash`, `hash_error`, notes on `strategies` tried and an
`existence` note. `contract` is the full unfolded contract when Couplet could read it whole, or what
the probe printed when it couldn't. `hash` is `full-` followed by 16 hex digits of SHA-256 over the
full contract, or `null` if it couldn't be read (`hash_error` gives one line on why).
Use `verdict` for the decision. Ignore fields you don't recognize.

`work/last_run.json` holds the array of crates. Each file under `work/reports/` holds one
checked crate. Both use the same entries as stdout.

## Stronger contracts

`strengthen CRATE FUNCTION --ensures EXPR --json` checks one function. The function
entry describes the original contract, before any ledger entry. The crate's `proposal`
contains the added `ensures`, the original pair's fate in `case` (`excluded`, `remains`
or `unknown`), and `uniqueness` (`proved`, `refuted` or `unknown`). A `survivor` is
a result AnTT checked at that input against both the old and new conditions.
The command leaves the ledger and `work/last_run.json` alone.

| Exit | What AnTT checked |
| --- | --- |
| 0 | At most one answer for every allowed input, plus a surviving answer at the old input. |
| 1 | Both original answers still pass. |
| 2 | Anything else, including just ruling out the old pair, or a command error. |

The extra clause applies to the contract alone. Exit 0 gives no guarantee that the
implementation meets it, or that an answer exists at every other input.
