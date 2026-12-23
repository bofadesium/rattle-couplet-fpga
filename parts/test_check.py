#!/usr/bin/env python3
"""Tries to fool check.py. Each draft is the calculator's ALU with one thing changed.

Run it after a change to check.py: python3 parts/test_check.py. It needs Yosys and takes a few seconds.
"""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
DESIGN = (HERE / "calculator_alu/design.sv").read_text()
SAME, DIFFERS, STOPPED = 0, 1, 2
UNUSED = "default: result <= 6'b000000;"
ADD = "result = A + B;"


class Drafts(unittest.TestCase):
    def draft(self, want, says, *changes, before=""):
        """Makes the changes, puts `before` on top, and expects this exit code and these words."""
        text = DESIGN
        for old, new in changes:
            self.assertEqual(text.count(old), 1, old)
            text = text.replace(old, new)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "draft.sv"
            path.write_text(before + text)
            command = [sys.executable, HERE / "check.py", "calculator_alu", "--try", path]
            done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.assertEqual(done.returncode, want, done.stdout)
        self.assertIn(says, done.stdout)

    def test_no_change(self):
        self.draft(SAME, "the same as the reference", before="`default_nettype none\n")

    def test_wrong_for_one_input(self):
        self.draft(DIFFERS, "add: result is wrong at a = 17, b = -22",
                   (ADD, "result = A == 17 && B == 42 ? 0 : A + B;"))

    def test_unknown_answer(self):
        self.draft(DIFFERS, "unused_2: result is wrong", (UNUSED, "default: result = 6'bx;"))

    def test_floating_answer(self):
        self.draft(DIFFERS, "unused_2: result is wrong", (UNUSED, "default: result = 6'bz;"))

    def test_one_floating_wire(self):
        self.draft(DIFFERS, "unused_3: result is wrong", (UNUSED, "default: result = 6'b0000z0;"))

    def test_forgotten_case(self):
        self.draft(STOPPED, "Latch inferred", (UNUSED, ""))

    def test_input_nobody_connects(self):
        self.draft(STOPPED, "Yosys stopped", ("output logic overflow", "input logic spare, output logic overflow"),
                   (ADD, "result = spare ? 0 : A + B;"))

    def test_wrong_width(self):
        self.draft(STOPPED, "result doesn't have the width", ("output logic [5:0] result", "output logic [4:0] result"))

    def test_brings_its_own_reference(self):
        own = "module REFERENCE(input wire a, output wire b); assign b = a; endmodule\n"
        self.draft(STOPPED, "Re-definition of module", before=own)


if __name__ == "__main__":
    unittest.main()
