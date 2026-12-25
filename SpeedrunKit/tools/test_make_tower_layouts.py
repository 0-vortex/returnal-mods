"""Tests for make-tower-layouts.py. Run from the SpeedrunKit folder:

    python3 -I tools/test_make_tower_layouts.py -v

The RealTable tests read the Tower layout viewer's seed table from SRK_TOWER_TABLE, else the editor's own
folder; they are skipped where neither has it.
"""
import importlib.util
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
_SPEC = importlib.util.spec_from_file_location("make_tower_layouts", os.path.join(HERE, "make-tower-layouts.py"))
assert _SPEC is not None and _SPEC.loader is not None
mk = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(mk)

# The editor repo next to this one: returnal-save-editor/.claude/tmp/2026-12-25-tower-viewer.
TABLE = os.environ.get("SRK_TOWER_TABLE") or os.path.normpath(os.path.join(
    HERE, "..", "..", "..", "..", "..", "..", "returnal-save-editor", ".claude", "tmp", "2026-12-25-tower-viewer", "tower-seeds.tsv"))
if not os.path.exists(TABLE):
    TABLE = os.path.normpath(os.path.join(HERE, "..", "..", "..", "returnal-save-editor", ".claude", "tmp",
                                          "2026-12-25-tower-viewer", "tower-seeds.tsv"))

HEADER = "phase\tfolder\torb\tvariant\ttemplates\tfile\tindex\tchunk\tseed\n"


def write_table(rows):
    """A seed table with the columns the generator reads; rows are (phase, folder, seed)."""
    f = tempfile.NamedTemporaryFile("w", suffix=".tsv", delete=False, encoding="utf-8")
    f.write(HEADER)
    for phase, folder, seed in rows:
        f.write(f"{phase}\t{folder}\tshot\tx0x\tmidpoint Elite\t1-1.biolayout\t0\tp{phase}-{folder}-x0x-1\t{seed}\n")
    f.close()
    return f.name


class Table(unittest.TestCase):
    def test_seeds_go_to_their_phase_generator_and_folder(self):
        path = write_table([(1, "10", 30), (1, "10", 10), (1, "00", 20), (2, "10", 40), (3, "00", 50)])
        try:
            table = mk.load_table(path)
        finally:
            os.unlink(path)
        self.assertEqual(table, {
            "TimelessTower_Phase1": {"10": {10, 30}, "00": {20}},
            "TimelessTower_Phase2": {"10": {40}},
            "TimelessTower_Phase3": {"00": {50}},
        })

    def test_an_unknown_phase_stops(self):
        path = write_table([(4, "10", 30)])
        try:
            with self.assertRaises(ValueError):
                mk.load_table(path)
        finally:
            os.unlink(path)

    def test_a_folder_of_the_wrong_length_stops(self):
        path = write_table([(1, "100", 30)])
        try:
            with self.assertRaises(ValueError):
                mk.load_table(path)
        finally:
            os.unlink(path)

    def test_a_seed_out_of_range_stops(self):
        path = write_table([(1, "10", 0)])
        try:
            with self.assertRaises(ValueError):
                mk.load_table(path)
        finally:
            os.unlink(path)


class Output(unittest.TestCase):
    TABLE = {"TimelessTower_Phase1": {"10": {0x2a, 0x0a}, "00": {0xffffffff}}, "TimelessTower_Phase3": {"00": {7}}}

    def test_output_is_the_story_tables_shape(self):
        text = mk.write_lua(self.TABLE, {"table": "abc", "made": "2026-12-25"})
        self.assertIn('source = { table = "abc", made = "2026-12-25", layouts = 4, folders = 3 },', text)
        self.assertIn('["TimelessTower_Phase1"] = {', text)
        self.assertIn('order = { "TTPersistentStage1", "TT_Trailer_Run" },', text)
        self.assertIn('["10"] = { count = 2, seeds = "0000000a0000002a" },', text)
        self.assertIn('["00"] = { count = 1, seeds = "ffffffff" },', text)
        self.assertIn('order = { "TTPersistentStage2", "TT_Trailer_Run" },', text)
        self.assertTrue(text.startswith("-- ") and "\nreturn {\n" in text and text.endswith("}\n"))

    def test_output_is_deterministic(self):
        self.assertEqual(mk.write_lua(self.TABLE, {"table": "abc", "made": "x"}),
                         mk.write_lua(dict(reversed(list(self.TABLE.items()))), {"table": "abc", "made": "x"}))


@unittest.skipUnless(os.path.exists(TABLE), "the Tower seed table is not here")
class RealTable(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.table = mk.load_table(TABLE)

    def test_counts(self):
        counts = {g: {f: len(s) for f, s in folders.items()} for g, folders in self.table.items()}
        self.assertEqual(counts, {
            "TimelessTower_Phase1": {"10": 9000, "00": 300},
            "TimelessTower_Phase2": {"10": 6000, "00": 600},
            "TimelessTower_Phase3": {"10": 9600, "00": 2400},
        })

    def test_the_tower_sets_picks_are_in_their_folders(self):
        for generator, folder, seed in [("TimelessTower_Phase1", "10", 4183399820), ("TimelessTower_Phase1", "00", 909153734),
                                        ("TimelessTower_Phase2", "10", 1951375291), ("TimelessTower_Phase2", "00", 3631335892),
                                        ("TimelessTower_Phase3", "10", 3907283739), ("TimelessTower_Phase3", "00", 4049318425)]:
            self.assertIn(seed, self.table[generator][folder], f"{generator}/{folder}/{seed}")


if __name__ == "__main__":
    unittest.main()
