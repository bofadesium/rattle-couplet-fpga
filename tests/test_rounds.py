"""Feed build failures to the real verdict logic without crashing Bazel."""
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

    def test_duplicate_errors_from_library_and_tests_targets(self):
        # rattle_library builds both :name and :name.tests, so each failing lemma
        # and `found N errors` summary can appear twice in one build output.
        doubled = lambda text: errors(text, "couplet-vacuous") + "\n" + errors(text, "couplet-vacuous")
        entry = self.check(doubled, None, requires="P")
        self.assertEqual(entry["verdict"], "tight")
        self.assertEqual(entry["strategy"], "omega")

    def test_elided_type_in_parse_shape(self):
        # AnTT elides long computed types with `…[N bytes]…`, which can leave parens unbalanced.
        elided = "Lift {0, 𝓁} (Path Bool res_r (cond a (is_le (compare (suc x) y…[39 bytes]…(is_le (compare (suc x) z)) true))"
        self.assertEqual(c.parse_shape(elided), ("atom", elided))
        self.assertFalse(c.has_or(c.parse_shape(elided)))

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
