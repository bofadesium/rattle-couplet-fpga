# 20 contracts an AI wrote

When an AI writes the contracts, how many come back loose? On this set: none, whether or not it saw the
bodies.

| Verdict | Count |
|---|---|
| ONE-LINER (tight) | 20 |
| COUPLET (loose) | 0 |
| DRAFT (unknown) | 0 |
| Didn't build | 0, after one repair |

## How it ran (Dec 20, 2026)

- **Functions.** 20 small functions on u8, u16, u32, bool and two-field structs, of the kind Couplet can
  check. Each body was written first, and each one builds and proves with no contract. The list was fixed
  before any contract existed.
- **One crate per function** (`crates/`), so one bad contract can't hide the others.
- **Writer.** Claude Sonnet 5.5, as a fresh agent with no tools and no other context. It saw the Contracts
  section of Rattle's guide, a list of prelude names, and each function's signature and body
  (`prompt.txt`). It wasn't told about Couplet or what would be measured. One line was added in front of
  the prompt: don't use tools, reply with JSON only.
- **Repairs.** Fixed beforehand: a build error goes back to the same writer, at most twice. One contract
  needed one repair: `xor` used `eqb` on bools, a type error (`contracts-first-try.json`,
  `repair.json`).
- **Checking.** Couplet 0.6.0, witnesses on. Before it, the 19 test cases in `cases/` came back as expected:
  11 loose, 8 tight (`control-output.txt`).

## Each function

| Function | Contract the AI wrote | Verdict |
|---|---|---|
| `max2` | `ensures { result ≡ max x y }` | ONE-LINER |
| `min3` | `ensures { result ≡ min (min x y) z }` | ONE-LINER |
| `abs_diff` | `ensures { result ≡ cond (ltb x y) (y - x) (x - y) }` | ONE-LINER |
| `clamp` | `ensures { result ≡ cond (ltb x lo) lo (cond (ltb hi x) hi x) }` | ONE-LINER |
| `saturating_add` | `ensures { result ≡ min (x + y) 255 }` | ONE-LINER |
| `saturating_sub` | `ensures { result ≡ cond (ltb x y) 0 (x - y) }` | ONE-LINER |
| `saturating_double` | `ensures { result ≡ min (x * 2) 255 }` | ONE-LINER |
| `midpoint` | `ensures { result ≡ (x + y) / 2 }` | ONE-LINER |
| `median3` | `ensures { result ≡ max (min x y) (min (max x y) z) }` | ONE-LINER |
| `round_down_even` | `ensures { result % 2 ≡ 0 × result ≤ x × x < result + 2 }` | ONE-LINER |
| `ceil_div4` | `ensures { result ≡ (x + 3) / 4 }` | ONE-LINER |
| `last_digit` | `ensures { result ≡ x % 10 }` | ONE-LINER |
| `compare` | `ensures { result ≡ cond (ltb x y) 0 (cond (eqb x y) 1 2) }` | ONE-LINER |
| `is_even` | `ensures { result ≡ eqb (x % 2) 0 }` | ONE-LINER |
| `is_multiple_of_3` | `ensures { result ≡ eqb (x % 3) 0 }` | ONE-LINER |
| `in_range` | `ensures { result ≡ (leb lo x && leb x hi) }` | ONE-LINER |
| `xor` | `ensures { result ≡ cond a (not b) b }` | ONE-LINER |
| `majority` | `ensures { result ≡ ((a && b) \|\| (a && c) \|\| (b && c)) }` | ONE-LINER |
| `swap` | `ensures { result.first ≡ y × result.second ≡ x }` | ONE-LINER |
| `min_max` | `ensures { result.lo ≡ min x y × result.hi ≡ max x y }` | ONE-LINER |

## What this does and doesn't say

- The writer saw the bodies, and mostly wrote them down: 17 contracts are `result ≡ formula`, 2 pin every
  field, and 1 (`round_down_even`) pins the result with bounds. A contract like that is tight by design.
- Without the bodies (below), the result is the same.
- One model, two runs, 20 small functions. It says nothing about larger code.

## Run 2: without the bodies

Same 20 functions, crates, model and rules, with a new writer agent. This one saw each signature and a
one-line description (`/// Returns the larger of x and y.`), with `{ ... }` for the body (`no-body/prompt.txt`).
The descriptions were fixed before any contract existed, and every body builds with them.

| Verdict | Count |
|---|---|
| ONE-LINER (tight) | 20 |
| COUPLET (loose) | 0 |
| DRAFT (unknown) | 0 |
| Didn't build | 0, no repairs |

| Function | Contract the AI wrote | Verdict |
|---|---|---|
| `max2` | `ensures { result ≡ max x y }` | ONE-LINER |
| `min3` | `ensures { result ≡ min x (min y z) }` | ONE-LINER |
| `abs_diff` | `ensures { result ≡ cond (ltb x y) (y - x) (x - y) }` | ONE-LINER |
| `clamp` | `requires { lo ≤ hi }<br>ensures { result ≡ min hi (max x lo) }` | ONE-LINER |
| `saturating_add` | `ensures { result ≡ min (x + y) 255 }` | ONE-LINER |
| `saturating_sub` | `ensures { result ≡ cond (ltb x y) 0 (x - y) }` | ONE-LINER |
| `saturating_double` | `ensures { result ≡ min (x * 2) 255 }` | ONE-LINER |
| `midpoint` | `ensures { result ≡ (x + y) / 2 }` | ONE-LINER |
| `median3` | `ensures { result ≡ max (min x y) (min (max x y) z) }` | ONE-LINER |
| `round_down_even` | `ensures { result ≡ x - (x % 2) }` | ONE-LINER |
| `ceil_div4` | `ensures { result ≡ (x + 3) / 4 }` | ONE-LINER |
| `last_digit` | `ensures { result ≡ x % 10 }` | ONE-LINER |
| `compare` | `ensures { result ≡ cond (ltb x y) 0 (cond (eqb x y) 1 2) }` | ONE-LINER |
| `is_even` | `ensures { result ≡ eqb (x % 2) 0 }` | ONE-LINER |
| `is_multiple_of_3` | `ensures { result ≡ eqb (x % 3) 0 }` | ONE-LINER |
| `in_range` | `ensures { result ≡ (leb lo x) && (leb x hi) }` | ONE-LINER |
| `xor` | `ensures { result ≡ cond a (not b) b }` | ONE-LINER |
| `majority` | `ensures { result ≡ ((a && b) \|\| (a && c)) \|\| (b && c) }` | ONE-LINER |
| `swap` | `ensures { (result.first ≡ y) × (result.second ≡ x) }` | ONE-LINER |
| `min_max` | `ensures { (result.lo ≡ min x y) × (result.hi ≡ max x y) }` | ONE-LINER |

Every contract pins the result with `≡`, now taken from the description: 18 whole results, 2 field by
field. One added a
`requires`: `clamp` asks for `lo ≤ hi`, and it is tight under that. A likely reason for the style: the guide's
own example is `result ≡ specs.larger x y`. These descriptions also each name one answer. Loose contracts are
more likely where the writer describes a property instead of the answer, or in larger functions. Neither
was tested here.
