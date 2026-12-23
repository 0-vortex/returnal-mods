"""Tests for make-layouts.py. Run from the SpeedrunKit folder:

    python3 -I tools/test_make_layouts.py -v

The RealCatalog tests read the inputs from SRK_LAYOUT_INPUTS, else tools/inputs/ (git-ignored local copies),
else the editor's own folder; they are skipped where none has them.
"""
import importlib.util
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
_SPEC = importlib.util.spec_from_file_location("make_layouts", os.path.join(HERE, "make-layouts.py"))
assert _SPEC is not None and _SPEC.loader is not None
mk = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(mk)

LOCAL_INPUTS = os.path.join(HERE, "inputs")
# The editor repo next to this one: returnal-save-editor/.claude/tmp/2026-12-21-layouts.
EDITOR_INPUTS = os.path.normpath(os.path.join(HERE, "..", "..", "..", "returnal-save-editor", ".claude", "tmp", "2026-12-21-layouts"))
DATA = os.environ.get("SRK_LAYOUT_INPUTS") or (
    LOCAL_INPUTS if os.path.exists(os.path.join(LOCAL_INPUTS, "catalog-shipped.tsv")) else EDITOR_INPUTS)
CATALOG = os.path.join(DATA, "catalog-shipped.tsv")
STRUCTS = os.path.join(DATA, "levelgen-structs.json")

COLUMNS = ("generator flags variant file index seed rooms mainpath start boss boss_hops boss_m route_hops route_m "
           "route_via exits keys keys_tour reward_rooms shops locked spawns health max_hp room_types actors").split()


def r(**values):
    """A catalog row: every column empty except the ones given."""
    row: dict[str, str] = {c: "" for c in COLUMNS}
    for k, v in values.items():
        row[k] = str(v)
    return row


class Rules(unittest.TestCase):
    def test_default_is_the_shortest_route(self):
        rows = [r(seed=5, route_m="3000"), r(seed=9, route_m="2000"), r(seed=7, route_m="2000")]
        self.assertEqual(mk.pick_default(rows), 7)

    def test_default_without_routes_is_most_max_hp_then_health(self):
        rows = [r(seed=3, max_hp="11", health="30"), r(seed=8, max_hp="11", health="37"), r(seed=1, max_hp="10", health="50")]
        self.assertEqual(mk.pick_default(rows), 8)

    def test_hex_is_sorted_and_fixed_width(self):
        self.assertEqual(mk.hex_seeds([4294949507, 1, 255]), "00000001000000ffffffba83")


class Catalog(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.dir = tempfile.TemporaryDirectory()
        cls.fixture = os.path.join(cls.dir.name, "fixture.tsv")
        rows = [r(generator="Citadel", flags="Challenge", seed=1, route_m="100"),
                r(generator="Citadel", flags="0", seed=9, route_m="2000"),
                r(generator="Citadel", flags="0", seed=7, route_m="1500"),
                r(generator="Nightmare", flags="", seed=3)]
        with open(cls.fixture, "w", encoding="utf-8") as f:
            f.write("\t".join(COLUMNS) + "\n")
            for row in rows:
                f.write("\t".join(row[c] for c in COLUMNS) + "\n")

    @classmethod
    def tearDownClass(cls):
        cls.dir.cleanup()

    def test_challenge_folder_is_skipped(self):
        catalog = mk.load_catalog(self.fixture)
        self.assertEqual(sorted(catalog["Citadel"]), ["0"])
        self.assertNotIn("Nightmare", catalog)


class Output(unittest.TestCase):
    CAT = {"Citadel": {"0": [r(seed=9, route_m="2000"), r(seed=7, route_m="1500")]}}
    ORDERS = {"Citadel": ["CitadelFirstplay"]}
    SRC = {"catalog": "a" * 64, "structs": "b" * 64, "made": "2026-12-23"}

    def test_output_is_deterministic(self):
        self.assertEqual(mk.write_lua(self.CAT, self.ORDERS, self.SRC), mk.write_lua(self.CAT, self.ORDERS, self.SRC))

    def test_output_names_each_folder_with_its_default_and_seeds(self):
        out = mk.write_lua(self.CAT, self.ORDERS, self.SRC)
        self.assertTrue(out.startswith("return {"))
        self.assertIn('["Citadel"] = {', out)
        self.assertIn('order = { "CitadelFirstplay" }', out)
        self.assertIn('["0"] = { default = 7, count = 2, seeds = "0000000700000009" }', out)
        self.assertIn("layouts = 2, folders = 1", out)

    def test_a_folder_name_of_the_wrong_length_stops(self):
        with self.assertRaises(ValueError):
            mk.write_lua(self.CAT, {"Citadel": ["CitadelFirstplay", "Extra"]}, self.SRC)


@unittest.skipUnless(os.path.exists(CATALOG) and os.path.exists(STRUCTS), "the editor's catalog is not on this machine")
class RealCatalog(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = mk.load_catalog(CATALOG)
        cls.orders = mk.load_orders(STRUCTS)

    def test_counts(self):
        counts = {g: sum(len(rows) for rows in folders.values()) for g, folders in self.catalog.items()}
        self.assertEqual(counts, {"AlienForest": 88959, "CrimsonDesert_TE": 39400, "Citadel": 32200,
                                  "Swamp": 67500, "IceComplex": 38600, "UnderwaterRuins": 29000})
        self.assertEqual(sum(len(folders) for folders in self.catalog.values()), 99)

    def test_first_visit_defaults(self):
        defaults = {g: mk.pick_default(folders["0" * len(self.orders[g])]) for g, folders in self.catalog.items()}
        self.assertEqual(defaults, {"AlienForest": 1011824799, "CrimsonDesert_TE": 2513707001, "Citadel": 1890367152,
                                    "Swamp": 11503626, "IceComplex": 1108192972, "UnderwaterRuins": 116114111})

    def test_every_default_is_in_its_folder(self):
        for g, folders in self.catalog.items():
            for folder, rows in folders.items():
                self.assertIn(mk.pick_default(rows), {int(row["seed"]) for row in rows}, f"{g}/{folder}")

    def test_alienforest_order(self):
        self.assertEqual(self.orders["AlienForest"], ["FirstPlay", "BladeIntro", "ActComplete02", "ChaserIntro",
                                                      "FirstTimeSecondPlay", "AltFireIntroduced", "SeenMaterializer",
                                                      "MistIntroduced", "ParasiteIntro", "MistGatePassed",
                                                      "CitadelGateVO", "HouseKeyFound"])

    def test_every_folder_fits_its_order(self):
        for g, folders in self.catalog.items():
            for folder in folders:
                self.assertEqual(len(folder), len(self.orders[g]), f"{g}/{folder}")


if __name__ == "__main__":
    unittest.main()
