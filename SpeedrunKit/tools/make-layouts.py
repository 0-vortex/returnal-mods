"""Writes Scripts/srk_layouts.lua, the layout table of SpeedrunKit's fixed layouts, from the
returnal-save-editor's decoded catalog of the game's shipped layout files.

    python3 -I tools/make-layouts.py --catalog catalog-shipped.tsv --structs levelgen-structs.json \
        --out Scripts/srk_layouts.lua

Both inputs come from returnal-save-editor/.claude/tmp/2026-12-21-layouts/, made by the editor's layout
tooling. Copies are kept in tools/inputs/, git-ignored: the catalog is 328 MB of the game's room data.
srk_layouts.lua records both inputs' SHA-256. The table holds, for the
story-state folders of biomes 1 to 6 (each generator's Challenge folder is left out), every
layout's seed and one default per folder, plus each biome's story flags in folder order.
See DESIGN-0.2.0.md.
"""
import argparse
import csv
import datetime
import hashlib
import json
import math
import sys

GENERATORS = ("AlienForest", "CrimsonDesert_TE", "Citadel", "Swamp", "IceComplex", "UnderwaterRuins")
CHALLENGE = "Challenge"
MAX_SEED = 0xFFFFFFFF


def _number(text):
    try:
        value = float(text)
    except (TypeError, ValueError):
        return None
    return value if math.isfinite(value) else None


def _count(text):
    value = _number(text)
    return int(value) if value is not None else 0


def load_catalog(path):
    """{generator: {folder: [row, ...]}} for the six generators, without Challenge folders."""
    catalog = {}
    with open(path, encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f, delimiter="\t"):
            generator, folder = row["generator"], row["flags"]
            if generator not in GENERATORS or folder == CHALLENGE:
                continue
            catalog.setdefault(generator, {}).setdefault(folder, []).append(row)
    return catalog


def load_orders(path):
    """{generator: [flag name, ...]}, in the reflected order of <Biome>LevelGenInfo."""
    with open(path, encoding="utf-8") as f:
        structs = json.load(f)["structs"]
    orders = {}
    for generator in GENERATORS:
        name = ("CrimsonDesert" if generator == "CrimsonDesert_TE" else generator) + "LevelGenInfo"
        orders[generator] = [prop["name"] for prop in structs[name]["props"]]
    return orders


def pick_default(rows):
    """The shortest route_m; without any, the most max_hp, then the most health. Ties: the lowest seed."""
    routed = [row for row in rows if _number(row["route_m"]) is not None]
    if routed:
        best = min(routed, key=lambda row: (_number(row["route_m"]), int(row["seed"])))
    else:
        best = min(rows, key=lambda row: (-_count(row["max_hp"]), -_count(row["health"]), int(row["seed"])))
    return int(best["seed"])


def hex_seeds(seeds):
    """The seeds as 8 lowercase hex digits each, ascending."""
    out = []
    for seed in sorted(set(int(s) for s in seeds)):
        if not 1 <= seed <= MAX_SEED:
            raise ValueError(f"seed out of range: {seed}")
        out.append(f"{seed:08x}")
    return "".join(out)


def write_lua(catalog, orders, source):
    """The Lua source of srk_layouts.lua. Deterministic for the same inputs."""
    layouts = sum(len(rows) for folders in catalog.values() for rows in folders.values())
    folder_count = sum(len(folders) for folders in catalog.values())
    lines = [
        "return {",
        '    source = {{ catalog = "{}", structs = "{}", made = "{}", layouts = {}, folders = {} }},'.format(
            source["catalog"], source["structs"], source["made"], layouts, folder_count),
        "    generators = {",
    ]
    for generator in sorted(catalog):
        order = orders[generator]
        lines.append(f'        ["{generator}"] = {{')
        lines.append("            order = { " + ", ".join(f'"{name}"' for name in order) + " },")
        lines.append("            folders = {")
        for folder in sorted(catalog[generator]):
            if len(folder) != len(order):
                raise ValueError(f"{generator}/{folder}: {len(folder)} digits, but {len(order)} flags")
            rows = catalog[generator][folder]
            seeds = [int(row["seed"]) for row in rows]
            lines.append(f'                ["{folder}"] = {{ default = {pick_default(rows)}, count = {len(set(seeds))}, '
                         f'seeds = "{hex_seeds(seeds)}" }},')
        lines.append("            },")
        lines.append("        },")
    lines.append("    },")
    lines.append("}")
    return "\n".join(lines) + "\n"


def _sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--catalog", required=True)
    parser.add_argument("--structs", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args(argv)
    catalog = load_catalog(args.catalog)
    orders = load_orders(args.structs)
    source = {"catalog": _sha256(args.catalog), "structs": _sha256(args.structs),
              "made": datetime.date.today().isoformat()}
    text = write_lua(catalog, orders, source)
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    for generator in GENERATORS:
        first = "0" * len(orders[generator])
        rows = catalog.get(generator, {}).get(first)
        print(f"{generator:17} {first:13} " + (str(pick_default(rows)) if rows else "no first-visit folder"))
    print(f"wrote {args.out}: {len(text.encode('utf-8'))} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
