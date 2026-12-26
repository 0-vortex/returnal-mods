"""Tests for check_mods_switch.py, on temporary folders: python3 -I tools/test_check_mods_switch.py -v"""

import importlib.util
import pathlib
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True  # loading the checker leaves no __pycache__ in the repository
HERE = pathlib.Path(__file__).resolve().parent
MASTER = b"-- the module\nreturn {}\n"


def load_checker():
    spec = importlib.util.spec_from_file_location("check_mods_switch", HERE / "check_mods_switch.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class CheckTests(unittest.TestCase):
    def setUp(self):
        self.checker = load_checker()
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.repo = pathlib.Path(folder.name)
        self.write("common/mods_switch.lua", MASTER)

    def write(self, path, data):
        target = self.repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)

    def mod(self, main, copy=None):
        self.write("Mod/Scripts/main.lua", main.encode())
        if copy is not None:
            self.write("Mod/Scripts/mods_switch.lua", copy)

    def test_copy_with_check_first_is_ok(self):
        self.mod("-- a mod\n\n" + self.checker.GATE + "\nlocal A = 1\n", MASTER)
        self.assertEqual(self.checker.check(self.repo), (0, ["ok Mod"]))

    def test_different_copy(self):
        self.mod(self.checker.GATE + "\n", MASTER.replace(b"{}", b"{]"))  # one byte differs
        code, lines = self.checker.check(self.repo)
        self.assertEqual(code, 1)
        self.assertIn("DIFF Mod", lines)

    def test_check_not_first(self):
        self.mod("local A = 1\n" + self.checker.GATE + "\n", MASTER)
        code, lines = self.checker.check(self.repo)
        self.assertEqual(code, 1)
        self.assertIn("NO CHECK FIRST Mod", lines)

    def test_check_without_copy(self):
        self.mod(self.checker.GATE + "\n")
        code, lines = self.checker.check(self.repo)
        self.assertEqual(code, 1)
        self.assertIn("NO COPY Mod", lines)

    def test_neither_is_not_yet(self):
        self.mod("local A = 1\n")
        self.assertEqual(self.checker.check(self.repo), (0, ["not yet Mod"]))

    def test_missing_master(self):
        (self.repo / "common/mods_switch.lua").unlink()
        self.mod(self.checker.GATE + "\n", MASTER)
        self.assertEqual(self.checker.check(self.repo)[0], 2)

    def test_crlf_main(self):
        self.mod("-- a mod\r\n\r\n" + self.checker.GATE + "\r\nlocal A = 1\r\n", MASTER)
        self.assertEqual(self.checker.check(self.repo), (0, ["ok Mod"]))

    def core(self, copy=None, master=MASTER):
        self.mod(self.checker.GATE + "\n", MASTER)
        if master is not None:
            self.write("common/mods_core.lua", master)
        if copy is not None:
            self.write("Mod/Scripts/mods_core.lua", copy)
        return self.checker.check(self.repo)

    def test_core_copy_ok(self):
        code, lines = self.core(MASTER)
        self.assertEqual(code, 0)
        self.assertIn("core ok Mod", lines)

    def test_core_copy_diff(self):
        code, lines = self.core(MASTER.replace(b"{}", b"{]"))  # one byte differs
        self.assertEqual(code, 1)
        self.assertIn("core DIFF Mod", lines)

    def test_core_copy_without_master(self):
        code, lines = self.core(MASTER, master=None)
        self.assertEqual(code, 1)
        self.assertIn("core NO MASTER Mod", lines)

    def test_no_core_copy_adds_nothing(self):
        _, lines = self.core()
        self.assertEqual([line for line in lines if line.startswith("core")], [])

    def test_core_loaded_without_copy(self):
        self.mod(self.checker.GATE + '\nlocal M = require("mods_core").Mod("Mod", "1.0")\n', MASTER)
        self.write("common/mods_core.lua", MASTER)
        code, lines = self.checker.check(self.repo)
        self.assertEqual(code, 1)
        self.assertIn("core NO COPY Mod", lines)

    def test_core_named_only_in_a_comment_adds_nothing(self):
        self.mod(self.checker.GATE + '\n-- local M = require("mods_core").Mod("Mod", "1.0")\n', MASTER)
        self.write("common/mods_core.lua", MASTER)
        self.assertEqual(self.checker.check(self.repo), (0, ["ok Mod"]))


if __name__ == "__main__":
    unittest.main()
