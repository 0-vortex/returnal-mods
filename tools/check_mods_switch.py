"""Checks each mod's copy of common/mods_switch.lua, and that its main.lua runs the check first.
Also checks each mod's copy of common/mods_core.lua, when it has one.

    python3 -I tools/check_mods_switch.py [REPO]

One line per folder of REPO (this repository when not given) that has Scripts/main.lua:
    ok <Mod>              the copy equals the master and GATE is main.lua's first statement
    DIFF <Mod>            the copy differs from the master
    NO CHECK FIRST <Mod>  the copy is there, but GATE is not the first statement
    NO COPY <Mod>         GATE is first, but there is no copy
    not yet <Mod>         neither
and after it, for a mod that has Scripts/mods_core.lua or whose main.lua loads it:
    core ok <Mod>         the copy equals common/mods_core.lua
    core DIFF <Mod>       the copy differs from it
    core NO MASTER <Mod>  there is no common/mods_core.lua
    core NO COPY <Mod>    main.lua loads mods_core, but there is no copy
Exit code: 2 without the mods_switch master; 1 on a DIFF, NO CHECK FIRST, NO COPY, core DIFF,
core NO MASTER or core NO COPY line; else 0.
"""

import pathlib
import re
import sys

GATE = (
    'do local Ok, Switch = pcall(require, "mods_switch") if not Ok then '
    'print("mods_switch.lua could not be loaded, so mods.txt can\'t switch this mod off: " .. tostring(Switch) .. "\\n") '
    "elseif Switch.Off() then return end end"
)
# The module's name as a whole string, as require("mods_core") and pcall(require, "mods_core") give it.
CORE_NAME = re.compile(rb"""["']mods_core["']""")


def loads_core(data: bytes) -> bool:
    """Whether a main.lua names the module "mods_core" in its code, outside -- comments."""
    return any(CORE_NAME.search(line.split(b"--", 1)[0]) for line in data.split(b"\n"))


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
    core_path = repo / "common" / "mods_core.lua"
    core = core_path.read_bytes() if core_path.is_file() else None
    code, lines = 0, []
    for folder in sorted(repo.iterdir(), key=lambda path: path.name):
        main_path = folder / "Scripts" / "main.lua"
        if not main_path.is_file():
            continue
        copy_path = folder / "Scripts" / "mods_switch.lua"
        has_copy = copy_path.is_file()
        main = main_path.read_bytes()
        gated = first_statement(main) == GATE.encode()
        if has_copy and copy_path.read_bytes() != master:
            word, code = "DIFF", 1
        elif has_copy and not gated:
            word, code = "NO CHECK FIRST", 1
        elif gated and not has_copy:
            word, code = "NO COPY", 1
        else:
            word = "ok" if gated else "not yet"
        lines.append(f"{word} {folder.name}")
        core_copy_path = folder / "Scripts" / "mods_core.lua"
        if not core_copy_path.is_file():
            if loads_core(main):
                lines.append(f"core NO COPY {folder.name}")
                code = 1
            continue
        if core is None:
            word, code = "NO MASTER", 1
        elif core_copy_path.read_bytes() != core:
            word, code = "DIFF", 1
        else:
            word = "ok"
        lines.append(f"core {word} {folder.name}")
    return code, lines


def main(argv: list[str]) -> int:
    repo = pathlib.Path(argv[0]) if argv else pathlib.Path(__file__).resolve().parent.parent
    code, lines = check(repo)
    for line in lines:
        print(line)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
