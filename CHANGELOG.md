# Changelog

One line per release: what Couplet can now check, and what it found.

- 0.1.0: unsigned-integer functions (u8 to u64); found 4 weak test contracts loose and, in real code,
  `tests/programs/by_hand/clauses::small` (`result < 5`) loose; 7 real contracts tight.
- 0.2.0: bool and usize results and parameters (bool via a grind strategy, counterexamples by trying true
  and false at sample inputs); found `is_even` and `in_range` weak contracts loose; reach 8 → 10 of 154,
  adding zlib's `compress_bound` (tight) and `equal_bytes` (DRAFT: its contract is beyond omega).
- 0.3.0: plain structs whose fields are unsigned integers or bools (uniqueness = every field equal);
  found `sort2` and `halve` weak contracts loose; reach unchanged at 10 of 154, since no real checked
  crate returns such a struct from a top-level function.
- 0.4.0: functions generic over a level (`<level l>`), checked for every level; a new strategy reads an
  ensures of the form "res has every property E has" (a Leibniz equality) as res = E. Found 3 more real
  contracts tight (`levels/hidden::down`, `inherits::same`, `block::keep`); reach 10 → 13 of 154.
  Not covered: functions generic over a type (29). They stay DRAFT. Checking them at u8 would add none
  today: most are bounded by traits u8 doesn't implement, and the few where u8 meets the bound (e.g.
  `feeding/sinks::last`, `T: Feed`) or there is no bound take references, closures or futures, which
  Couplet can't check at any type.
- 0.5.0: functions in submodule files (`tables::length_symbol`) and by-value `self` methods of plain
  structs (`Bits::skip`). Found 12 more real contracts tight (7 zlib table functions, zlib `Bits::skip`
  and `Bits::byte`, `counter::count_from_zero`, ray tracer `thrown` and `link`) and
  `tables::distance_symbol` DRAFT (spec predicate beyond omega); reach 13 → 26, now out of 339 since
  submodule and method functions count. Inline `mod x { }` blocks: 21 functions, none qualifies, not
  read. `&self` methods aren't supported. Fixed: AnTT prints at most 100 errors, and lemmas past that
  were taken as proved in the check round (the final build caught it); they are now built again.
- 0.5.1: counterexamples for results that are structs with bool fields (results differing in one field,
  each confirmed by a lemma). Found in the adder dogfood (`reports/DOGFOOD.md`): both loose first
  contracts (full adder, 4-bit adder) COUPLET, both tightened ones ONE-LINER.
- 0.6.0: proof attempts for DRAFT (`attempts/`, at most 3 per function, every one logged in
  `reports/attempts.log`, counted only if the final build passes). Found zlib `equal_bytes` loose: at
  a=0, b=256 both 0 and 1 pass, confirmed by AnTT and by two bodies Rattle verified. `tables::distance_symbol`
  stays DRAFT after 3 refused attempts. Real results: 23 ONE-LINER, 2 COUPLET, 1 DRAFT.
