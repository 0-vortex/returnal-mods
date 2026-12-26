"""Checks each mod's copy of common/mods_switch.lua, and that its main.lua runs the check first.

    python3 -I tools/check_mods_switch.py [REPO]

One line per folder of REPO (this repository when not given) that has Scripts/main.lua:
    ok <Mod>              the copy equals the master and GATE is main.lua's first statement
    DIFF <Mod>            the copy differs from the master
    NO CHECK FIRST <Mod>  the copy is there, but GATE is not the first statement
    NO COPY <Mod>         GATE is first, but there is no copy
    not yet <Mod>         neither
Exit code: 2 without the master, 1 on a DIFF, NO CHECK FIRST or NO COPY line, else 0.
"""

import pathlib
import sys

GATE = (
    'do local Ok, Switch = pcall(require, "mods_switch") if not Ok then '
    'print("mods_switch.lua could not be loaded, so mods.txt can\'t switch this mod off: " .. tostring(Switch) .. "\\n") '
    "elseif Switch.Off() then return end end"
)


def first_statement(data: bytes) -> bytes:
    """The first line that is neither blank nor a -- comment, without its indentation and line end."""
    for line in data.split(b"\n"):
        line = line.rstrip(b"\r").lstrip()
        if line and not line.startswith(b"--"):
            return line
    return b""


def check(repo: pathlib.Path) -> tuple[int, list[str]]:
    master_path = repo / "common" / "mods_switch.lua"
    if not master_path.is_file():
        return 2, [f"missing {master_path}"]
    master = master_path.read_bytes()
    code, lines = 0, []
    for folder in sorted(repo.iterdir(), key=lambda path: path.name):
        main_path = folder / "Scripts" / "main.lua"
        if not main_path.is_file():
            continue
        copy_path = folder / "Scripts" / "mods_switch.lua"
        has_copy = copy_path.is_file()
        gated = first_statement(main_path.read_bytes()) == GATE.encode()
        if has_copy and copy_path.read_bytes() != master:
            word, code = "DIFF", 1
        elif has_copy and not gated:
            word, code = "NO CHECK FIRST", 1
        elif gated and not has_copy:
            word, code = "NO COPY", 1
        else:
            word = "ok" if gated else "not yet"
        lines.append(f"{word} {folder.name}")
    return code, lines


def main(argv: list[str]) -> int:
    repo = pathlib.Path(argv[0]) if argv else pathlib.Path(__file__).resolve().parent.parent
    code, lines = check(repo)
    for line in lines:
        print(line)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
