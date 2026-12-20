# Changelog

One line per release: what Couplet can now check, and what it found.

- 0.1.0: unsigned-integer functions (u8 to u64); found 4 weak test contracts loose and, in real code,
  `tests/programs/by_hand/clauses::small` (`result < 5`) loose; 7 real contracts tight.
- 0.2.0: bool and usize results and parameters (bool via a grind strategy, counterexamples by trying true
  and false at sample inputs); found `is_even` and `in_range` weak contracts loose; reach 8 → 10 of 154,
  adding zlib's `compress_bound` (tight) and `equal_bytes` (DRAFT: its contract is beyond omega).
