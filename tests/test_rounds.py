"""Feed build failures to the real verdict logic without crashing Bazel."""
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import couplet as c


def errors(text, prefix, total=None):
    lines = [i for i, line in enumerate(text.splitlines(), 1) if line.startswith(prefix)]
    assert lines
    blocks = "".join(f"error: refused\n --> Couplet.antt:{i}:1\n" for i in lines)
    return blocks + f"found {total or len(lines)} errors"


class Rounds(unittest.TestCase):
    def check(self, *rounds, requires="Unit"):
        self.builds = []

        def build(copy, target, timeout):
            text = (copy / "proofs/Couplet.antt").read_text()
            self.builds.append(text)
            if len(self.builds) == 1:
                output = errors(text, "couplet-probe")
                refusal = f"computed as far as they go, the two types are `⊥` (expected) and `{requires}` (found)"
                return False, output.replace("refused", refusal), 0
            response = rounds[len(self.builds) - 2]
            if callable(response):
                response = response(text)
            return response is None, response or "", 0

        with tempfile.TemporaryDirectory() as folder, patch.object(c, "WORK", Path(folder)):
            with patch.object(c, "bazel_build", build):
                report = c.check_crate(c.HERE / "cases/bigger_fixed", witness=False, log=lambda _: None)
        return report["functions"][0]

    def test_draft(self):
        refused = lambda text: errors(text, "couplet-unique")
        missing_count = lambda text: refused(text).split("found")[0]
        for output, reason in [("crash", "build"), (missing_count, "build"), ("TIMEOUT", "timeout"),
                               (refused, "undecided")]:
            with self.subTest(output=output):
                entry = self.check(output, None)
                self.assertEqual(entry["verdict"], "unknown")
                self.assertEqual(entry["reason"], reason)
                self.assertIn(reason, c.detail_of(entry))

    def test_truncated_errors_retry_earlier_lemmas(self):
        last = lambda text: errors(text, "couplet-unique", total=2)
        first = lambda text: errors(text, "couplet-vacuous")
        entry = self.check(last, first, None, requires="P")
        self.assertIn("couplet-vacuous", self.builds[2])
        self.assertNotIn("couplet-unique", self.builds[2])
        self.assertEqual(entry["reason"], "undecided")

    def test_final_failure(self):
        entry = self.check(None, "crash")
        self.assertEqual(entry["reason"], "build")
        self.assertNotIn("strategy", entry)

    def test_refused_body_blocks_loose_even_with_hidden_witnesses(self):
        def refusal(text):
            return errors(text, "couplet-unique").replace("refused", "at `res_r` = 1, `res_s` = 0")

        with patch.object(c, "build_witness", return_value={"1": "accepted", "0": "refused"}) as build:
            entry = self.check(refusal, None, None)
        build.assert_called_once()
        self.assertEqual(entry["verdict"], "unknown")
        self.assertEqual(entry["reason"], "build")
        self.assertNotIn("witness", entry)

    def test_failed_proposal_build_cannot_rule_out_a_pair(self):
        fn, = c.read_functions("pub fn pick(x: u8) -> u8 ensures { x ≤ result } { x }")
        entry = {"verdict": "loose", "counterexample": {"inputs": {"x": 0}, "r": 0, "s": 1}}
        trial = lambda *_: ({}, None)
        final = lambda *_: (False, "build failed", [], [])
        answer = c.check_proposal("pick", fn, "result ≡ x", entry, "Unit", "Lift", trial, final)
        self.assertEqual(answer["case"], "unknown")
        self.assertEqual(answer["uniqueness"], "unknown")
        self.assertNotIn("survivor", answer)

    def test_parser(self):
        source = """/* /* nested */ pub fn hidden() {} */
        pub fn first() -> u8 ensures { true } { let s = "//{"; let c = '}'; 0 }
        pub fn last() -> (u8, u8) ensures { true } { (1, 1) }"""
        first, last = c.read_functions(source)
        self.assertEqual(source[first.body_open], "{")
        self.assertIn("(u8, u8)", last.skip)

    def test_private_functions_and_methods_are_opt_in(self):
        source = """pub fn outer() { fn nested() {} }
        fn helper() {}
        pub(crate) fn local() {}
        impl T { fn inner(self) {} pub fn visible(self) {} }"""
        self.assertEqual([f.name for f in c.read_functions(source)], ["outer", "T::visible"])
        self.assertEqual([f.name for f in c.read_functions(source, private=True)],
                         ["outer", "helper", "local", "T::inner", "T::visible"])

    def test_batch(self):
        mixed = [{"functions": [{"verdict": "unknown"}, {"verdict": "loose"}]}]
        self.assertEqual(c.exit_code(mixed), 2)
        self.assertEqual(c.exit_code(mixed, no_fail=True), 0)
        self.assertEqual(c.exit_code([{"skipped": "time", "functions": []}], no_fail=True), 2)


class Strategies(unittest.TestCase):
    def test_level_and_leibniz(self):
        fn, = c.read_functions("pub fn id<level l>(x: u8) -> u8 ensures { true } { x }")
        self.assertEqual(c.ens_name(fn), "id-ensures {𝓁, 𝓁}")
        equality = "Lift {𝓁} ((P : ℕ → Type 0) → P in_x → P res_r)"
        proof = c.unique_leibniz(fn, equality, "Unit")
        for h in ["hr", "hs"]:
            self.assertIn(f"{h}.lower (λ v. in_x ≡ v)", proof)

    def test_attempts(self):
        fn, = c.read_functions("pub fn id(x: u8) -> u8 ensures { true } { x }")
        crate = c.HERE / "cases/bigger_fixed"
        with tempfile.TemporaryDirectory() as folder, patch.object(c, "ATTEMPTS", Path(folder)):
            path = Path(folder) / str(c.module_path(crate)).replace("/", "_").replace("-", "_") / "id.toml"
            path.parent.mkdir()
            path.write_text('''[[attempt]]
body = "sorry"
[[attempt]]
imports = ["extra declaration"]
body = "bad"
[[attempt]]
body = "omega (hr, hs)"
[[attempt]]
body = "over the limit"
''')
            banned, bad_import, allowed = c.load_attempts(crate, fn)
        self.assertTrue(banned["refused_before_build"])
        self.assertTrue(bad_import["refused_before_build"])
        self.assertIsNone(allowed["refused_before_build"])
        text, example = c.attempt_lemma(fn, allowed, 3, "Unit", "")
        self.assertIn("res_r ≡ res_s", text)
        self.assertTrue(text.endswith("omega (hr, hs)"))
        self.assertIsNone(example)

    def test_script_settings(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(c, "HERE", Path(folder)):
            config = Path(folder) / "couplet.toml"
            with patch.object(Path, "cwd", return_value=Path(folder) / "other"):
                config.write_text("plain = true")
                self.assertTrue(c.load_settings(False)["plain"])
                for text in ["[", "plain = 0", 'colors = "blue"']:
                    config.write_text(text)
                    with self.assertRaisesRegex(c.CoupletError, "couplet.toml"):
                        c.load_settings(False)

    def test_attempt_filter(self):
        for text in ["SoRrY", "ADMIT", "aXiOm", "Trust_me", "proved=FALSE", "?", "{! term !}", "ok\nextra = bad"]:
            for key in ["body", "unfolding", "imports"]:
                value = ["from M use " + text] if key == "imports" else text
                self.assertTrue(c.refused_attempt({key: value}), (key, text))
        self.assertIsNone(c.refused_attempt({"body": "grind (hr, hs)", "imports": ["from M use lemma"]}))


class Slices(unittest.TestCase):
    def test_lengths_follow_each_parameter_up_to_the_limit(self):
        fn, = c.read_functions("pub fn pick(x: &[u8], y: &[u8]) -> bool { true }")
        req = "Lift {0, 𝓁} (Path ℕ (length in_x.now) 5 × 96 ≤ length in_y.now)"
        pairs = c.searched_counterexamples(fn, req=req)
        self.assertLessEqual(len(pairs), 27)
        self.assertEqual(pairs[0]["inputs"], {"x": [0] * 5, "y": [0] * 96})
        self.assertTrue(any(len(set(p["inputs"]["y"])) > 1 for p in pairs))
        self.assertTrue(all(len(s) <= 96 for s in c.slice_samples("x", "97 ≤ length in_x.now")))

    def test_witness_retries_only_this_functions_return_goals(self):
        fn, = c.read_functions("fn run(x: &[u8]) -> usize { 0 }", private=True)
        output = """from Rattle.demo.crate.needs use run-returns-clause-equal-goal
        from Rattle.demo.crate.needs use other-returns-goal
        from Rattle.demo.crate.needs use run-loop-preserved-goal"""
        proof = c.witness_proof(output, "demo", fn)
        self.assertIn("unfolding replicate", proof)
        self.assertIn("run-returns-clause-equal known = grind_qf", proof)
        self.assertNotIn("other", proof)
        self.assertNotIn("loop", proof)

    def test_byte_inputs(self):
        fn, = c.read_functions("pub fn size(x: & [ u8 ]) -> usize ensures { true } { 0 }")
        self.assertIsNone(fn.skip)
        for value in [[256], [-1], [True], ["0"], 1]:
            attempt = {"kind": "counterexample", "inputs": {"x": value}}
            self.assertTrue(c.refused_attempt(attempt, fn))
        self.assertTrue(c.valid_bytes([0, 255]))
        self.assertTrue(c.valid_bytes([]))

    def test_slice_lengths_vary_before_offsets(self):
        source = "pub fn count(s: &[u8], a: usize, b: usize) -> usize ensures { true } { 0 }"
        fn, = c.read_functions(source)
        samples = c.candidate_inputs(fn)
        self.assertIn({"s": [0] * 32, "a": 0, "b": 0}, samples)
        self.assertLessEqual(len(samples), 27)

    def test_stop_before_most(self):
        fn, = c.read_functions("pub fn count(s: &[u8], a: usize, b: usize, most: usize) -> usize {}")
        samples = c.searched_counterexamples(fn)
        self.assertLessEqual(len(samples), 27)
        first = next(c for c in samples if len(c["inputs"]["s"]) >= c["inputs"]["most"] + 32)
        self.assertEqual(first["inputs"], {"s": [0] * 96, "a": 0, "b": 0, "most": 64})
        self.assertLess(max(first["r"], first["s"]), first["inputs"]["most"])


class Keep(unittest.TestCase):
    def test_text_checks(self):
        for ok in ["min result most", "result + 1", "result * 2", "result - 1",
                   "length (take result s.now)", "drop result s.now", "min (result) (most)"]:
            self.assertIsNone(c.keep_text_error(ok), ok)
        bad_cases = [
            ("", "empty"),
            ("   ", "empty"),
            (123, "text"),
            ("result\n+ 1", "one line"),
            ("result\r+ 1", "one line"),
            ("result + sorry", "sorry"),
            ("result + SoRrY", "SoRrY"),
            ("result + axiom", "axiom"),
            ("result + ?", "?"),
            ("result + {! !}", "{!"),
            ("result -- comment", "--"),
            ("result ≡ most", "value"),
            ("result ≢ 0", "value"),
            ("result ≤ most", "value"),
            ("result < most", "value"),
            ("result ≥ 0", "value"),
            ("result > 0", "value"),
            ("result × 0", "value"),
            ("result ⊎ 0", "value"),
            ("result → 0", "value"),
            ("result; extra", "disallowed"),
            ("result { }", "disallowed"),
            ("(min result most", "unbalanced"),
            ("min result most)", "unbalanced"),
            (")result(", "unbalanced"),
            ("0", "result"),
            ("most", "result"),
            ("result_x", "result"),
            ("my_result", "result"),
            ("result-1", "result"),
        ]
        for text, needle in bad_cases:
            err = c.keep_text_error(text)
            self.assertIsNotNone(err, text)
            self.assertIn(needle, err, (text, err))

    def test_param_clashes(self):
        clash_min, = c.read_functions("pub fn f(min: u8, x: u8) -> u8 ensures { true } { x }")
        self.assertIn("min", c.keep_param_error(clash_min, "min result x"))
        self.assertIsNone(c.keep_param_error(clash_min, "result + x"))
        clash_res, = c.read_functions("pub fn f(result: u8) -> u8 ensures { true } { result }")
        self.assertIn("result", c.keep_param_error(clash_res, "result + 1"))
        slice_len, = c.read_functions("pub fn f(s: &[u8], length: usize) -> usize ensures { true } { 0 }")
        self.assertIn("length", c.keep_param_error(slice_len, "length + result"))
        self.assertIsNone(c.keep_param_error(slice_len, "result + 1"))
        num_len, = c.read_functions("pub fn f(length: u8) -> u8 ensures { true } { 0 }")
        self.assertIsNone(c.keep_param_error(num_len, "result + length"))

    def test_take_hints(self):
        ens = "Lift {0, 𝓁} record {equal : Path (List ℕ) (take res_r (drop in_a in_s.now)) (take res_r (drop in_b in_s.now))}"
        self.assertEqual(c.take_hints(ens), [
            "get_or-take res_s (drop in_a in_s.now) res_r 0",
            "get_or-take res_r (drop in_a in_s.now) res_s 0",
            "get_or-take res_s (drop in_b in_s.now) res_r 0",
            "get_or-take res_r (drop in_b in_s.now) res_s 0",
        ])
        self.assertEqual(c.take_hints("Lift {0, 𝓁} (res_r ≤ in_most)"), [])
        fn, = c.read_functions(
            "pub fn m(s: &[u8], a: usize, b: usize) -> usize "
            "ensures { take result (drop a s.now) ≡ take result (drop b s.now) } { 0 }"
        )
        truncated = "Lift {0, 𝓁} record {equal : Path (List ℕ) (take res_r (drop in_a …[40 bytes]…now))}"
        self.assertEqual(c.take_hints(truncated, fn), [
            "get_or-take res_s (drop in_a in_s.now) res_r 0",
            "get_or-take res_r (drop in_a in_s.now) res_s 0",
            "get_or-take res_s (drop in_b in_s.now) res_r 0",
            "get_or-take res_r (drop in_b in_s.now) res_s 0",
        ])
        bad_fn, = c.read_functions(
            "pub fn m(s: &[u8]) -> usize ensures { take result (sorry s.now) ≡ take result (s.now) } { 0 }"
        )
        self.assertEqual(c.take_hints(truncated, bad_fn), [
            "get_or-take res_s (in_s.now) res_r 0",
            "get_or-take res_r (in_s.now) res_s 0",
        ])

    def test_varies_samples_include_most_and_input_values(self):
        fn, = c.read_functions("pub fn match_about(s: &[u8], a: usize, b: usize, most: usize) -> usize ensures { true } { 0 }")
        samples = c.varies_samples(fn, "Lift {0, 𝓁} Unit")
        self.assertLessEqual(len(samples), 27)
        self.assertTrue(any(at["most"] > 0 and r == 0 and s == 1 for at, r, s in samples))
        self.assertTrue(any(at["most"] == 64 and s == 64 for at, r, s in samples))

    def test_check_keep_refuses_bad_text_without_building(self):
        fn, = c.read_functions("pub fn bigger(x: u8, y: u8) -> u8 ensures { true } { x }")
        called = []
        run_all = lambda *_: called.append("run_all") or ({}, None)
        run = lambda *_: called.append("run") or (True, "", [], [])
        res = c.check_keep("bigger_weak", fn, "0", "Unit", "", run_all, run, Path("/nonexistent"))
        self.assertFalse(res["ok"])
        self.assertIn("result", res["why"])
        self.assertEqual(called, [])

    def test_check_keep_requires_final_build(self):
        fn, = c.read_functions("pub fn bigger(x: u8, y: u8) -> u8 ensures { true } { x }")
        seen = []

        def run_all(lemmas, label):
            seen.append((label, lemmas.text))
            return {}, None

        def run(lemmas, label):
            seen.append((label, lemmas.text))
            return False, "build failed", [], []

        res = c.check_keep("bigger_weak", fn, "result", "Unit", "Lift {0, 𝓁} Unit",
                           run_all, run, Path("/nonexistent"))
        self.assertFalse(res["ok"])
        self.assertIn("final build", res["why"])
        self.assertNotIn("get_or-take", seen[1][1])
        self.assertIn("couplet-kept in_x in_y res_r ≡ couplet-kept in_x in_y res_s", seen[1][1])

    def test_apply_ledger_with_keep(self):
        def report(checks=None):
            r = {"crate": "c", "functions": [{"function": "f", "verdict": "loose", "hash": "full-000000000000abcd",
                                              "counterexample": {"inputs": {"x": 0}, "r": 0, "s": 1}}]}
            if checks is not None:
                r["_keep_checks"] = checks
            return r

        # Same hash with keep and no passing proof stays COUPLET.
        ledger = {"c:f": {"hash": "full-000000000000abcd", "reason": "ok", "keep": "min result x"}}
        r = report()
        c.apply_ledger(r, ledger)
        self.assertEqual(r["functions"][0]["verdict"], "loose")
        self.assertIn("kept part wasn't proved", c.detail_of(r["functions"][0]))

        # Same hash with keep and passing proof becomes FREE VERSE and shows keep.
        r = report({"c:f": {"ok": True, "keep": "min result x"}})
        c.apply_ledger(r, ledger)
        self.assertEqual(r["functions"][0]["verdict"], "accepted")
        self.assertEqual(r["functions"][0]["keep"], "min result x")
        self.assertIn("keeps min result x", c.detail_of(r["functions"][0]))

        # Different hash with keep becomes REVISED without needing a proof.
        r = report()
        c.apply_ledger(r, {"c:f": {"hash": "full-0000000000009999", "reason": "ok", "keep": "min result x"}})
        self.assertEqual(r["functions"][0]["verdict"], "changed")

        # Same hash without keep still becomes FREE VERSE.
        r = report()
        c.apply_ledger(r, {"c:f": {"hash": "full-000000000000abcd", "reason": "ok"}})
        self.assertEqual(r["functions"][0]["verdict"], "accepted")
        self.assertNotIn("keep", r["functions"][0])


class FullContract(unittest.TestCase):
    def test_full_contract_text(self):
        good_single = "error: this hole needs `Unit {𝓁} × Lift {0, 𝓁} (in_x ≤ res_r)`\n --> Couplet.antt:1:1\n"
        self.assertEqual(c.full_contract_text(good_single), ("Unit {𝓁} × Lift {0, 𝓁} (in_x ≤ res_r)", None))

        good_multi = (
            "error: this hole needs `  Lift {0, 𝓁} (in_x ≤ 10)\n"
            " --> Couplet.antt:12:10\n"
            "  |\n"
            "12 | couplet-full-f = simp (e) ?\n"
            "  |                        ^\n"
            "  × Lift {0, 𝓁} (in_x ≤ res_r)`\n"
            "  this_target : ThisTarget\n"
        )
        text, err = c.full_contract_text(good_multi)
        self.assertIsNone(err)
        self.assertIn("in_x ≤ 10", text)
        self.assertIn("in_x ≤ res_r", text)

        # A contract line starting with `|` after the 4-line snippet must be kept, never dropped.
        with_pipe_line = (
            "error: this hole needs `  Lift {0, 𝓁} (in_x ≤ 10)\n"
            " --> Couplet.antt:12:10\n"
            "  |\n"
            "12 | couplet-full-f = simp (e) ?\n"
            "  |                        ^\n"
            "  | alt\n"
            "  × Lift {0, 𝓁} (in_x ≤ res_r)`\n"
        )
        text, err = c.full_contract_text(with_pipe_line)
        self.assertIsNone(err)
        self.assertIn("| alt", text)

        # Missing the snippet's pointer line means a `|` line must be refused, never skipped.
        missing_pointer = (
            "error: this hole needs `  Lift {0, 𝓁} (in_x ≤ 10)\n"
            " --> Couplet.antt:12:10\n"
            "  |\n"
            "12 | couplet-full-f = simp (e) ?\n"
            "  | alt\n"
            "  × Lift {0, 𝓁} (in_x ≤ res_r)`\n"
        )
        got, err = c.full_contract_text(missing_pointer)
        self.assertIsNone(got)
        self.assertTrue(err and "\n" not in err)

        bad_cases = [
            None,
            "",
            "error: type mismatch `Unit`",
            "error: this hole needs `Unit\nUnit`",
            "error: this hole needs `Unit",
            "error: this hole needs `Unit` extra",
            "error: this hole needs `   `",
            "error: this hole needs `Unit\n --> Couplet.antt:1:1\nUnit`",
            "error: this hole needs `Unit\n --> Couplet.antt:1:1\n  |\n1 | x\n  | ^\nUnit",
        ]
        for marker in ("…", "cut:", "(unfolded", "couplet_old_", "-as-written"):
            bad_cases.append(f"error: this hole needs `Lift {marker} x`\n --> Couplet.antt:1:1\n")
        for block in bad_cases:
            with self.subTest(block=block):
                got, err = c.full_contract_text(block)
                self.assertIsNone(got)
                self.assertTrue(err and "\n" not in err)

        cut_marks = [
            ("…[cut: the first 4096 of 20000 bytes are shown; `antt report` has all of it]", "over 16384 bytes"),
            ("…[cut: the first 4096 of more than 65536 bytes are shown; `antt report` has the first 65536]", "over 65536 bytes"),
            ("…[cut: the text would exceed the display's cap]", "display cap"),
            ("[cut: the text would exceed the display's cap]", "display cap"),
            ("…[not reached]", "not reached"),
        ]
        for mark, want in cut_marks:
            single = f"error: this hole needs `Lift {{0, 𝓁}} x {mark}`\n --> Couplet.antt:1:1\n"
            wrapped = (
                "error: this hole needs `  Lift {0, 𝓁} (in_x ≤ 10)\n"
                " --> Couplet.antt:12:10\n"
                "  |\n"
                "12 | couplet-full-f = simp (e) ?\n"
                "  |                        ^\n"
                f"  × Lift {{0, 𝓁}} x {mark}`\n"
            )
            for block in (single, wrapped):
                with self.subTest(mark=mark, wrapped=(block is wrapped)):
                    got, err = c.full_contract_text(block)
                    self.assertIsNone(got)
                    self.assertIn("AnTT cut it", err)
                    self.assertIn(want, err)
                    self.assertNotIn("\n", err)

        # Backticks inside a wrapped mark must not be read as closing the contract.
        wrapped_backtick = (
            "error: this hole needs `  Lift {0, 𝓁} (in_x ≤ 10)\n"
            " --> Couplet.antt:12:10\n"
            "  |\n"
            "12 | couplet-full-f = simp (e) ?\n"
            "  |                        ^\n"
            "  …[cut: the first 4096 of 20000 bytes are shown; `antt report`\n"
            "  has all of it]`\n"
        )
        got, err = c.full_contract_text(wrapped_backtick)
        self.assertIsNone(got)
        self.assertIn("over 16384 bytes", err)

        # Single-line slice hole error with trailing `computes no further` note.
        slice_single = (
            "error: this hole needs `Lift {0, 𝓁} (3 ≤ length couplet_in_0.now) × "
            "Lift {0, 𝓁} (length couplet_res.now ≤ 3)  (`length couplet_in_0.now` "
            "computes no further: `length` matches on `couplet_in_0.now`; "
            "`length couplet_res.now` computes no further: `length` matches on `couplet_res.now`)`\n"
            " --> Couplet.antt:1:1\n"
        )
        self.assertEqual(
            c.full_contract_text(slice_single),
            ("Lift {0, 𝓁} (3 ≤ length couplet_in_0.now) × Lift {0, 𝓁} (length couplet_res.now ≤ 3)", None),
        )

        # Wrapped keep_match form with the note on the last line.
        slice_wrapped = (
            "error: this hole needs `  Lift {0, 𝓁} record {a : couplet_in_1 ≤ length couplet_in_0.now}\n"
            " --> Couplet.antt:15:10\n"
            "  |\n"
            "15 | couplet-full-match_about = simp (e) ?\n"
            "  |                                     ^\n"
            "        × Lift {0, 𝓁} record {few : couplet_res ≤ couplet_in_3 + 32}\n"
            "        (`length couplet_in_0.now` computes no further: `length` matches on `couplet_in_0.now`)`\n"
        )
        text, err = c.full_contract_text(slice_wrapped)
        self.assertIsNone(err)
        self.assertIn("few : couplet_res ≤ couplet_in_3 + 32", text)
        self.assertNotIn("computes no further", text)
        self.assertNotIn("`", text)

        # A stray backtick in the contract must be refused (alone or alongside a note).
        for stray in (
            "error: this hole needs `Lift {0, 𝓁} (`bad`)`\n --> Couplet.antt:1:1\n",
            "error: this hole needs `Lift {0, 𝓁} `bad`  (`length couplet_in_0.now` computes no further: `length`)`\n --> Couplet.antt:1:1\n",
        ):
            with self.subTest(stray=stray):
                got, err = c.full_contract_text(stray)
                self.assertIsNone(got)
                self.assertTrue(err and "\n" not in err)

        # A wrapped line ending in a backtick inside the note must be refused, not cut short.
        note_wrap_backtick = (
            "error: this hole needs `  Lift {0, 𝓁} (3 ≤ length couplet_in_0.now)\n"
            " --> Couplet.antt:15:10\n"
            "  |\n"
            "15 | couplet-full-f = simp (e) ?\n"
            "  |                           ^\n"
            "        (`length couplet_in_0.now` computes no further: `length`\n"
            "        matches on `couplet_in_0.now`)`\n"
        )
        got, err = c.full_contract_text(note_wrap_backtick)
        self.assertIsNone(got)
        self.assertTrue(err and "\n" not in err)

        # A cut mark together with a note must be refused as cut.
        for cut_with_note in (
            "error: this hole needs `Lift {0, 𝓁} x …[cut: the text would exceed the display's cap]  (`length couplet_in_0.now` computes no further: `length`)`\n --> Couplet.antt:1:1\n",
            "error: this hole needs `  Lift {0, 𝓁} (3 ≤ length couplet_in_0.now)\n"
            " --> Couplet.antt:15:10\n"
            "  |\n"
            "15 | couplet-full-f = simp (e) ?\n"
            "  |                           ^\n"
            "        × Lift …[cut: the first 4096 of 20000 bytes are shown; `antt report` has all of it]\n"
            "        (`length couplet_in_0.now` computes no further: `length`)`\n",
        ):
            with self.subTest(cut_with_note=cut_with_note):
                got, err = c.full_contract_text(cut_with_note)
                self.assertIsNone(got)
                self.assertIn("AnTT cut it", err)
                self.assertNotIn("\n", err)

    def test_apply_ledger_old_and_missing_hashes(self):
        full = "full-0123456789abcdef"
        def make_report(current_hash=full, hash_error=None):
            entry = {"function": "f", "verdict": "loose", "hash": current_hash,
                     "counterexample": {"inputs": {"x": 0}, "r": 0, "s": 1}}
            if hash_error is not None:
                entry["hash_error"] = hash_error
            return {"crate": "c", "functions": [entry]}

        for stored in ({"hash": "0123456789abcdef", "reason": "ok"},
                       {"reason": "ok"},
                       {"hash": 123, "reason": "ok"},
                       {"hash": None, "reason": "ok"},
                       {"hash": "0123456789abcdef", "reason": "ok", "keep": "result"}):
            with self.subTest(stored=stored):
                r = make_report()
                c.apply_ledger(r, {"c:f": stored})
                e = r["functions"][0]
                self.assertEqual(e["verdict"], "changed")
                self.assertIn("before Couplet hashed the full contract", e["why"])
                self.assertIn("couplet accept f --reason", e["why"])
                self.assertNotIn("keep", e)
                self.assertNotIn("keep_error", e)

        r = make_report(current_hash=None, hash_error="full contract text contains …")
        c.apply_ledger(r, {"c:f": {"hash": full, "reason": "ok"}})
        e = r["functions"][0]
        self.assertEqual(e["verdict"], "changed")
        self.assertIn("full contract text contains …", e["why"])

        r = make_report(current_hash=None, hash_error="full contract text contains …")
        c.apply_ledger(r, {})
        self.assertEqual(r["functions"][0]["verdict"], "loose")

    def test_accept_refuses_hash_error_and_old_last_run(self):
        with tempfile.TemporaryDirectory() as folder:
            last = Path(folder) / "last_run.json"
            ledger = Path(folder) / "ledger.json"
            original = '{"c:f": {"hash": "full-1111111111111111", "reason": "keep"}}\n'
            ledger.write_text(original)
            with patch.object(c, "LAST_RUN", last), patch.object(c, "LEDGER", ledger):
                last.write_text(json.dumps([{"crate": "c", "functions": [
                    {"function": "f", "verdict": "loose", "hash": None,
                     "hash_error": "AnTT cut it: it is over 16384 bytes"}
                ]}]))
                for keep in (None, "result"):
                    with self.assertRaises(c.CoupletError) as ctx:
                        c.accept("f", "because", keep=keep)
                    msg = str(ctx.exception)
                    self.assertEqual(msg, "couldn't read the full contract for c:f (AnTT cut it: it is over 16384 bytes)")
                    self.assertNotIn("couplet:", msg)
                    self.assertNotIn("\n", msg)
                    self.assertEqual(ledger.read_text(), original)

                last.write_text(json.dumps([{"crate": "c", "functions": [
                    {"function": "f", "verdict": "loose", "hash": "0123456789abcdef"}
                ]}]))
                with self.assertRaisesRegex(c.CoupletError, "run `couplet check` first") as ctx:
                    c.accept("f", "because")
                self.assertNotIn("\n", str(ctx.exception))
                self.assertEqual(ledger.read_text(), original)

    def test_check_crate_full_contract_paths(self):
        def run_case(ens_probe, full_reply, ledger=None):
            builds = []

            def build(copy, target, timeout):
                text = (copy / "proofs/Couplet.antt").read_text()
                builds.append(text)
                if len(builds) == 1:
                    blocks = []
                    for i, line in enumerate(text.splitlines(), 1):
                        if line.startswith("couplet-probe-req"):
                            blocks.append("error: computed as far as they go, the two types are `⊥` (expected) and `Unit` (found)\n"
                                          f" --> Couplet.antt:{i}:1\n")
                        elif line.startswith("couplet-probe-ens"):
                            if ens_probe is None:
                                blocks.append(f"error: refused\n --> Couplet.antt:{i}:1\n")
                            else:
                                blocks.append("error: computed as far as they go, the two types are `⊥` (expected) and "
                                              f"`{ens_probe}` (found)\n --> Couplet.antt:{i}:1\n")
                    return False, "".join(blocks) + f"found {len(blocks)} errors", 0
                if "couplet-unique-" in text:
                    return False, errors(text, "couplet-unique").replace("refused", "at `res_r` = 1, `res_s` = 0"), 0
                if "couplet-confirm" in text:
                    return True, "", 0
                if "couplet-full-" in text:
                    return full_reply(text)
                return True, "", 0

            with tempfile.TemporaryDirectory() as folder, patch.object(c, "WORK", Path(folder)):
                with patch.object(c, "bazel_build", build), patch.object(c, "build_witness", return_value={"1": "accepted", "0": "accepted"}):
                    with patch.object(c, "check_keep") as keep_mock:
                        report = c.check_crate(c.HERE / "cases/bigger_weak", witness=False, log=lambda _: None, ledger=ledger)
            return report["functions"][0], builds, keep_mock

        entry, builds, _ = run_case("Lift {0, 𝓁} (in_x ≤ res_r)", lambda _: (True, "", 0))
        self.assertFalse(any("couplet-full-" in b for b in builds))
        self.assertTrue(entry["hash"].startswith("full-") and len(entry["hash"]) == 21)

        def good_full(text):
            line = next(i for i, l in enumerate(text.splitlines(), 1) if l.startswith("couplet-full-"))
            return False, f"error: this hole needs `Unit × Lift {{0, 𝓁}} (couplet_in_0 ≤ couplet_res)`\n --> Couplet.antt:{line}:1\nfound 1 error", 0

        entry, builds, _ = run_case("Lift {0, 𝓁} …[10 bytes]…", good_full)
        self.assertTrue(any("couplet-full-" in b for b in builds))
        self.assertEqual(entry["contract"], "Unit × Lift {0, 𝓁} (couplet_in_0 ≤ couplet_res)")
        self.assertTrue(entry["hash"].startswith("full-") and len(entry["hash"]) == 21)
        self.assertNotIn("hash_error", entry)

        for label, bad_full in (
            ("timeout", lambda _: (False, "TIMEOUT after 1 s\n", 0)),
            ("broken", lambda _: (False, "crash", 0)),
            ("bad_text", lambda text: (False, f"error: this hole needs `cut: x`\n --> Couplet.antt:{next(i for i, l in enumerate(text.splitlines(), 1) if l.startswith('couplet-full-'))}:1\nfound 1 error", 0)),
        ):
            with self.subTest(label=label):
                crate_key = f"{c.module_path(c.HERE / 'cases/bigger_weak')}:bigger"
                entry, _, keep_mock = run_case(None, bad_full, ledger={crate_key: {"hash": "full-0000000000000000", "keep": "result"}})
                self.assertEqual(entry["verdict"], "loose")
                self.assertIsNone(entry["hash"])
                self.assertEqual(entry["contract"], "requires: Unit\nensures: None")
                self.assertTrue(entry["hash_error"] and "\n" not in entry["hash_error"])
                keep_mock.assert_not_called()
