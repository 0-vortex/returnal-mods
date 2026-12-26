# Mods switched off in mods.txt and set in mods-settings.lua: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Any of our mods can be switched off with a `0` in `Mods/mods.txt` and set from `Mods/mods-settings.lua`, while every mod folder stays exactly as shipped.

**Architecture:** One Lua module reads `mods.txt` the way UE4SS does, and merges the mod's section of `mods-settings.lua` over the mod's shipped `settings.lua`. Its master copy is `common/mods_switch.lua`, and each mod carries a byte-identical copy in `Scripts/`. Each mod's `main.lua` runs the check as its first statement. A Python checker keeps the copies identical and the check first.

**Tech Stack:** Lua 5.4 on UE4SS 4.0.0; Python 3's standard library, run as `python3 -I`, for the checker and its tests.

**Spec:** `DESIGN-mods-settings.md` (approved by the user, 26 Dec 2026).

## Global Constraints

- **File names:** `Mods/mods.txt`, `Mods/mods-settings.lua`, `common/mods_switch.lua`, `<Mod>/Scripts/mods_switch.lua`.
- **The off line,** printed by a mod that `mods.txt` switches off: `[<Mod>] off in mods.txt: nothing registered`.
- **The check line** (`GATE`), the first statement of every adopted mod's `main.lua`, exactly:
  `do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end`
- **How UE4SS reads `mods.txt`** (its `start_mods`, read 26 Dec), which the module must match:
  - A UTF-8 byte-order mark is allowed.
  - A line containing `;` anywhere is skipped, and so is a line of 4 characters or fewer (counted before spaces are removed, after a trailing `\r` is dropped).
  - Spaces are removed. The name is the text before the first `:`, and the value the text after the last `:`.
  - On means the value begins with `1`. A mod is started if any of its lines is on.
- **Mods never write `mods.txt` or `mods-settings.lua`.**
- **Nothing but Python runs here.** No Lua, Docker or other third-party executable runs here (the user's rule); only Python's standard library, as `python3 -I`.
  - Lua is checked, with the scripts kept in the main checkout's `.claude/tmp/`, by `sh .claude/tmp/2026-12-23-speedrunkit-seeds/check.sh FILES` (balanced blocks, names used before their declaration) and `python3 -I .claude/tmp/2026-12-25-tower-seeds/count-locals.py FILE`.
  - Lua tests run in game with `srk_selftest` (Task 5, by the user), and in the Docker harness by whoever runs it.
- **Lua's 200-locals limit:** SpeedrunKit's `main.lua` stays under it (194 top-level locals today). New functions there are table fields, and the check's locals live inside its `do` block.
- **Other sessions' mods:** don't edit `TowerCoop/`, WalkTo (the walkto-mod branch) or PlayerAI (outside this repository). MegaDebug is this plan's since 26 Dec: its session is archived, and the user said to add it.
- **The game folder** stays read-only unless the user says so. A write needs the game closed (`ps -axo args= | grep -c -i -E 'Returnal-Win64-Shipping\.exe|[\\/]Returnal\.exe'` gives 0), a backup first, and no test of another session set up there.
- **Commits and pushes:**
  - A push needs the user's explicit OK each time.
  - Commit messages carry no attribution lines (no co-authored-by or generated-with lines).
- **The ledger:** besides the plan's own ledger, every action gets a line in `.superpowers/sdd/PLAN-0.3.0/progress.md`.

## Review Focus

1. **A `mods.txt` saved by Notepad,** with CRLF line ends, a byte-order mark and no spaces, gets UE4SS's answer. Task 1, "switch: spaces, CRLF and a BOM".
2. **A note after a value,** as in `SpeedrunKit : 0 ; testing`, makes UE4SS skip the whole line, so the mod runs. Task 1, "switch: a line with ; is skipped".
3. **A renamed folder** (`SpeedrunKit-main`, lower-case `scripts`) is named by its folder. Task 1, "switch: a renamed folder".
4. **A `mods-settings.lua` that doesn't load,** or that tries to call something, gives one warning, and the mod runs with its shipped settings. Task 1, the Parse checks; Tasks 2 and 4 log the warning.
5. **A `mods-settings.lua` edit after a Settings-page change** wins, and a page change after the edit wins. Task 2, the `SectionText` and `Effective` checks.

---

### Task 1: The shared module and the copy check

**Files:**
- Create: `common/mods_switch.lua`, `tools/check_mods_switch.py`, `tools/test_check_mods_switch.py`
- Modify: `SpeedrunKit/Scripts/srk_tests.lua`: line 13's parameters gain `Switch` after `EpochText`, and an `if Switch then … end` block goes just before the final `return Passed, Failed`.
- Modify: `README.md` (the repository's)

**Interfaces:**
- Produces (`common/mods_switch.lua` returns the table `Switch`):
  - **`Switch.FolderOf(Source) -> ModFolder, ModName, ModsFolder, Sep`**
    - It takes a path such as `@S:\…\Mods\SpeedrunKit\Scripts\main.lua`, with or without the leading `@`.
    - `ModFolder` is the part before `[/\\][Ss]cripts[/\\]<file>`, and `ModName` is its last part. `ModsFolder` is `ModFolder`'s parent.
    - `Sep` is `\` if `Source` contains one, else `/`. All four are nil when `Source` doesn't match.
  - **`Switch.State(Text, Name) -> true | false | nil`:** UE4SS's rules. `true` when a line for `Name` is on; `false` when lines name it and none is on; `nil` when none names it, or `Text` is nil.
  - **`Switch.Off() -> boolean`**
    - The caller's path comes from `debug.getinfo(2, "S").source`, or else from the first `package.path` entry ending in `[Ss]cripts[/\\]?.lua`.
    - It reads `ModsFolder .. Sep .. "mods.txt"` with `io.open(…, "rb")`.
    - When `State` is `false`, it prints the off line plus `"\n"` and returns true. In every other case it returns false, including when nothing can be found or read.
  - **`Switch.Parse(Text) -> Table | nil, Err`**
    - It runs `Text` with `load(Text, "=mods-settings.lua", "t", Env)`, where `Env` is a new empty table, so the file can't call anything.
    - It returns the table the chunk returns, or else `Env`.
    - On a load or run error it returns nil and the error.
  - **`Switch.Merge(Shipped, Section) -> value`**
    - It always returns a new value and never changes `Shipped`. With a nil `Section`, the result is a deep copy of `Shipped`.
    - When `Section` is a table with named keys and `Shipped` is a table, it deep-copies `Shipped` and merges each of `Section`'s keys in, recursing into tables.
    - Any other `Section`, such as a list (keys exactly `1..#T`, not empty), a string, a number or a boolean, gives a deep copy of `Section`. An empty table counts as named keys.
  - **`Switch.Settings(Shipped) -> Settings, Warnings, Section`**
    - It reads `mods-settings.lua` beside `mods.txt`, finding the caller's mod as `Off` does.
    - With no file, it returns a copy of `Shipped`, `{}` and nil.
    - If `Parse` fails, it returns a copy, `{ "mods-settings.lua: " .. Err }` and nil.
    - If the mod's section is neither nil nor a table, it returns a copy, `{ "mods-settings.lua: " .. ModName .. " must be a table" }` and nil.
    - Otherwise it returns `Merge(Shipped, Section)`, `{}` and `Section`.
  - **The checker,** `python3 -I tools/check_mods_switch.py [REPO]`, has a `GATE` constant (the check line above) and the functions `check(repo: pathlib.Path) -> tuple[int, list[str]]` and `main(argv: list[str]) -> int`.
    - It looks at each folder directly under `REPO` that has `Scripts/main.lua`.
    - It reports `ok <Mod>` for a copy equal to `common/mods_switch.lua` whose `main.lua`'s first statement is `GATE`. The first statement is the first line that is neither blank nor a `--` line once `\r` and indentation are dropped.
    - It reports `DIFF <Mod>` for a copy that differs, `NO CHECK FIRST <Mod>` when the copy is there but `GATE` is not first, `NO COPY <Mod>` when `GATE` is first but there is no copy, and `not yet <Mod>` when there is neither.
    - The exit code is 2 when `common/mods_switch.lua` is missing, 1 when any line is `DIFF`, `NO CHECK FIRST` or `NO COPY`, and 0 otherwise.

- [ ] **Step 1: Write the checker's failing tests** in `tools/test_check_mods_switch.py`. They are `unittest` tests on temporary folders, and they load the checker with `importlib.util.spec_from_file_location` from its path beside the test.
  - `test_copy_with_check_first_is_ok`: the master copy, plus a mod whose copy is equal and whose `main.lua` is `"-- a mod\n\n" + GATE + "\nlocal A = 1\n"`. Expect `(0, ["ok Mod"])`.
  - `test_different_copy`: one byte differs. Expect code 1, with `"DIFF Mod"` among the lines.
  - `test_check_not_first`: `main.lua` is `"local A = 1\n" + GATE + "\n"`. Expect code 1 and `"NO CHECK FIRST Mod"`.
  - `test_check_without_copy`: Expect code 1 and `"NO COPY Mod"`.
  - `test_neither_is_not_yet`: Expect `(0, ["not yet Mod"])`.
  - `test_missing_master`: Expect code 2.
  - `test_crlf_main`: `main.lua` with `\r\n` line ends and `GATE` first. Expect `ok Mod`.
- [ ] **Step 2:** Run `python3 -I tools/test_check_mods_switch.py -v`. Expected: 7 errors, because `tools/check_mods_switch.py` doesn't exist yet.
- [ ] **Step 3: Implement `tools/check_mods_switch.py`** as in Interfaces. It prints one line per mod, sorted by name, then exits with the code.
- [ ] **Step 4:** Run `python3 -I tools/test_check_mods_switch.py -v`. Expected: `Ran 7 tests`, `OK`.
- [ ] **Step 5: Write the module's checks** in `SpeedrunKit/Scripts/srk_tests.lua`, inside `if Switch then … end`, with the file's `Check`:

```lua
        local S = Switch
        Check("switch: a 0 line is off", S.State("SpeedrunKit : 0\n", "SpeedrunKit") == false)
        Check("switch: a 1 line is on", S.State("SpeedrunKit : 1\n", "SpeedrunKit") == true)
        Check("switch: no line", S.State("TowerCoop : 0\n", "SpeedrunKit") == nil and S.State(nil, "SpeedrunKit") == nil)
        local Notepad = "\239\187\191SpeedrunKit:0\r\nTowerCoop : 1\r\n"
        Check("switch: spaces, CRLF and a BOM", S.State(Notepad, "SpeedrunKit") == false and S.State(Notepad, "TowerCoop") == true)
        Check("switch: a line with ; is skipped", S.State("SpeedrunKit : 0 ; testing\n", "SpeedrunKit") == nil
            and S.State("; SpeedrunKit : 0\n", "SpeedrunKit") == nil)
        Check("switch: 4 characters or fewer is skipped", S.State("AB:0\n", "AB") == nil and S.State("AB : 0\n", "AB") == false)
        Check("switch: names match exactly", S.State("speedrunkit : 0\n", "SpeedrunKit") == nil)
        Check("switch: any 1 line wins", S.State("SpeedrunKit : 0\nSpeedrunKit : 1\n", "SpeedrunKit") == true
            and S.State("SpeedrunKit : 1\nSpeedrunKit : 0\n", "SpeedrunKit") == true)
        Check("switch: an empty value is off", S.State("SpeedrunKit :\n", "SpeedrunKit") == false)
        local Folder, Name, Mods, Sep = S.FolderOf("@S:\\Returnal\\ue4ss\\Mods\\SpeedrunKit\\Scripts\\main.lua")
        Check("switch: a Windows path", Folder == "S:\\Returnal\\ue4ss\\Mods\\SpeedrunKit" and Name == "SpeedrunKit"
            and Mods == "S:\\Returnal\\ue4ss\\Mods" and Sep == "\\", Folder)
        Folder, Name, Mods, Sep = S.FolderOf("/home/x/Mods/SpeedrunKit-main/scripts/mods_switch.lua")
        Check("switch: a renamed folder", Name == "SpeedrunKit-main" and Mods == "/home/x/Mods" and Sep == "/", Name)
        Check("switch: no path", S.FolderOf("=[C]") == nil and S.FolderOf(nil) == nil)
        local T = S.Parse('SpeedrunKit = { rules = "glitched" }\nTowerCoop = { tether_off = false }\n')
        Check("switch: settings as lines", T and T.SpeedrunKit.rules == "glitched" and T.TowerCoop.tether_off == false)
        T = S.Parse('return { SpeedrunKit = { rules = "tower" } }')
        Check("switch: settings as a returned table", T and T.SpeedrunKit.rules == "tower")
        local Bad, Err = S.Parse("SpeedrunKit = {")
        Check("switch: a syntax error", Bad == nil and type(Err) == "string")
        Bad, Err = S.Parse("os.exit()")
        Check("switch: the file can't call anything", Bad == nil and type(Err) == "string")
        local Shipped = { rules = "default", overlay = { key = "F6", size = 12 }, list = { 1, 2, 3 } }
        local M = S.Merge(Shipped, { rules = "glitched", overlay = { key = "F7" }, list = { 4 } })
        Check("switch: a key replaces the shipped value", M.rules == "glitched")
        Check("switch: tables merge key by key", M.overlay.key == "F7" and M.overlay.size == 12)
        Check("switch: a list replaces the shipped list", #M.list == 1 and M.list[1] == 4)
        Check("switch: the shipped table is unchanged", Shipped.rules == "default" and Shipped.overlay.key == "F6" and #Shipped.list == 3)
        local C = S.Merge(Shipped, nil)
        Check("switch: no section copies the shipped settings", C ~= Shipped and C.overlay ~= Shipped.overlay and C.overlay.size == 12)
        local L = S.Merge({ { "a", 1 }, { "b", 2 } }, { { "c", 3 } })
        Check("switch: a list section replaces a list file", #L == 1 and L[1][1] == "c")
```

- [ ] **Step 6:** Run `check.sh SpeedrunKit/Scripts/srk_tests.lua`. Expected: `OK, 1 balanced`. These checks run once Task 2 passes `Switch`; until then they are skipped.
- [ ] **Step 7: Implement `common/mods_switch.lua`** as in Interfaces. It uses only plain Lua, `io`, `debug` and `print`, and no UE4SS call. Its header comment gives `GATE`, UE4SS's `mods.txt` rules and "Copy this file unchanged into a mod's Scripts folder; change it only here".
- [ ] **Step 8:** Run `check.sh common/mods_switch.lua`. Expected: `OK, 1 balanced`.
- [ ] **Step 9:** Run `python3 -I tools/check_mods_switch.py; echo "exit $?"`. Expected: `not yet` for each of the 10 mods, then `exit 0`.
- [ ] **Step 10: Write the repository README's new section,** "On and off, and settings". It covers:
  - copying a folder in is the install;
  - `<Mod> : 0` in `Mods/mods.txt` switches a mod off;
  - the `mods-settings.lua` forms, with the SpeedrunKit example;
  - `GATE`, and `python3 -I tools/check_mods_switch.py` for anyone changing a mod.
- [ ] **Step 11: Commit:**
  `git add common tools/check_mods_switch.py tools/test_check_mods_switch.py SpeedrunKit/Scripts/srk_tests.lua README.md && git commit -m "feat: mods_switch, mods.txt and mods-settings.lua for our mods, and its copy check"`

### Task 2: SpeedrunKit 0.11.0 uses it

**Files:**
- Create: `SpeedrunKit/Scripts/mods_switch.lua`, a copy made with `cp common/mods_switch.lua SpeedrunKit/Scripts/`.
- Modify `SpeedrunKit/Scripts/main.lua`:
  - `GATE` goes before line 38.
  - The three settings reads (lines 264–283, 2371–2375 and 3823–3844) use `Actions.Settings`.
  - `SelfTest` (line 3721) passes `Switch`.
  - `Status` (line 3628) prints the settings line.
- Modify `SpeedrunKit/Scripts/srk_ui.lua`: add `UI.SectionText`, and reword the comments of `UI.Effective` (line 453) and `UI.PageText`.
- Modify: `SpeedrunKit/Scripts/srk_ui_tests.lua`, `SpeedrunKit/Scripts/srk_core.lua` (`VERSION`), `SpeedrunKit/settings.lua` (its header comment), `SpeedrunKit/README.md`, `tools/lua/srk-tests.lua` and `tools/lua/srk-page-sim.lua`.

**Interfaces:**
- Consumes: Task 1's `Switch.Settings`, and `GATE`.
- Produces:
  - **`Actions.Settings() -> Settings, Err, SettingsPath, SectionText, Warnings, Section`**
    - `Settings` is `settings.lua` with the `SpeedrunKit` section of `mods-settings.lua` merged over it. `Err` and `SettingsPath` mean what they mean for `LoadTable` today.
    - `SectionText` is `UI.SectionText(Section)`, and it replaces `FileText(SettingsPath)` in every `UI.Effective` call and in the fingerprint the page saves (line 3844).
  - **`UI.SectionText(Section) -> string`:** `""` for nil, otherwise the existing `Inline(Section)`, which sorts keys and so is canonical.

- [ ] **Step 1: Write the failing checks** in `srk_ui_tests.lua`, with its `Check`:

```lua
    Check("the section's text", UI.SectionText(nil) == ""
        and UI.SectionText({ rules = "glitched" }) ~= UI.SectionText({ rules = "tower" })
        and UI.SectionText({ rules = "glitched", overlay = { key = "F7", size = 12 } })
            == UI.SectionText({ overlay = { size = 12, key = "F7" }, rules = "glitched" }))
    local Seen = UI.SectionText({ rules = "glitched" })
    local Chosen = { rules = "tower", settings = Overlay.RulesFingerprint(Seen) }
    local E4, Applies4 = UI.Effective({ rules = "glitched" }, Seen, Chosen)
    Check("the page over the section it saw", Applies4 and E4.rules == "tower", E4.rules)
    local E5, Applies5 = UI.Effective({ rules = "glitchless" }, UI.SectionText({ rules = "glitchless" }), Chosen)
    Check("a section changed after the page wins", not Applies5 and E5.rules == "glitchless", E5.rules)
```

- [ ] **Step 2:** Run `check.sh SpeedrunKit/Scripts/srk_ui_tests.lua`. Expected: `OK, 1 balanced`. In game, the first check errors until `UI.SectionText` exists.
- [ ] **Step 3: Implement** `UI.SectionText`, and then `Actions.Settings`:
  - **`Actions.Settings`:** `LoadTable("settings.lua")`, then `Load("mods_switch").Settings(Shipped)`, called directly rather than through `pcall`, then `UI.SectionText(Section)`.
  - **The three reads:** they use it, and the start-up read logs each warning with `Out(nil, …)`.
  - **Line 276's message** becomes "mods-settings.lua's SpeedrunKit section was changed after the Settings page's last change, so it is used".
  - **Line 283's message** names the `rules` setting, not `settings.lua`.
  - **`GATE` before line 38.**
  - **`SelfTest`** passes `(pcall(Load, "mods_switch"))`'s module as `Switch`, or nil when it fails.
  - **`Status`** prints, after its rules-set line, `settings: from settings.lua`, then `, mods-settings.lua (<keys>)` when a section is used, then `, the Settings page (<keys>)` when the page's choices are in effect. Keys are sorted and comma-separated.
- [ ] **Step 4: Copy the module:** `cp common/mods_switch.lua SpeedrunKit/Scripts/mods_switch.lua`. In `tools/lua/srk-tests.lua`, pass `require("mods_switch")` as srk_tests' 11th argument.
- [ ] **Step 5: Version 0.11.0:**
  - `Core.VERSION = "0.11.0"`.
  - `SpeedrunKit 0.10.0` becomes `SpeedrunKit 0.11.0` in `tools/lua/srk-page-sim.lua` (12 places).
  - The `settings.lua` header says these are the shipped settings, and that yours go in `Mods/mods-settings.lua`, as in `SpeedrunKit = { rules = "glitched" }`.
  - The README picks a rules set in `mods-settings.lua`, switches the mod off with `SpeedrunKit : 0` in `mods.txt`, and adds "Status of 0.11.0". The Nexus texts follow from it at the 0.11.0 release, outside this plan.
- [ ] **Step 6: Run the checks:**
  - `check.sh SpeedrunKit/Scripts/main.lua SpeedrunKit/Scripts/srk_ui.lua SpeedrunKit/Scripts/srk_ui_tests.lua SpeedrunKit/Scripts/mods_switch.lua`. Expected: `OK, 4 balanced` and `main.lua used above their declaration: none`.
  - `count-locals.py SpeedrunKit/Scripts/main.lua`. Expected: a peak below 200.
  - `python3 -I tools/check_mods_switch.py`. Expected: `ok SpeedrunKit`.
- [ ] **Step 7: Commit:** `feat(SpeedrunKit): 0.11.0, off in mods.txt and set in mods-settings.lua`.

### Task 3: TheiaFight, CutRooms, LayoutCheck, BiomeSwitchMod and MegaDebug get the check

**Files:** for each mod, create `<Mod>/Scripts/mods_switch.lua` as a copy, and modify `<Mod>/Scripts/main.lua` and `<Mod>/README.md`. `GATE` goes before `local UEHelpers = require("UEHelpers")`: line 20 in TheiaFight, 25 in CutRooms, 16 in LayoutCheck and 25 in BiomeSwitchMod. In MegaDebug it goes before line 117, `local TAG = "[MegaDebug]"`.

**Interfaces:** Consumes `GATE` and the module copy. Produces nothing new.

- [ ] **Step 1:** Run `python3 -I tools/check_mods_switch.py`. Expected: `not yet` for all five.
- [ ] **Step 2: Copy and check:** copy the module into each mod, and put `GATE` first in each `main.lua`.
- [ ] **Step 3: The READMEs:**
  - **Each:** "To switch it off without removing it, add `<Mod> : 0` to `Mods/mods.txt`", plus a dated changelog line.
  - **LayoutCheck:** 1.0.0 becomes 1.1.0, both its `VERSION` and its README's line 3.
  - **MegaDebug:** 0.7.0 becomes 0.8.0 in its `VERSION`, with a dated changelog line in its README.
  - **TheiaFight:** 0.1.0 becomes 0.2.0.
  - **CutRooms and BiomeSwitchMod:** they state no version today, so they get the dated line only.
  - **BiomeSwitchMod:** its README now says `BiomeSwitchMod : 1` in `mods.txt` turns it on, and `LayoutCheck : 0` and `TheiaFight : 0` replace the renames in its step 2.
- [ ] **Step 4: Run the checks:**
  - `check.sh` on the five `main.lua` files. Expected: `OK, 5 balanced`, and `used above their declaration: none` for each.
  - `python3 -I tools/check_mods_switch.py`. Expected: `ok` for all five, exit 0.
- [ ] **Step 5: Commit:** `feat: TheiaFight, CutRooms, LayoutCheck, BiomeSwitchMod and MegaDebug can be switched off in mods.txt`.

### Task 4: AtropianBlade, DMJKey and CrossoverTweaks get the check and their settings

**Files:** for each mod, create `<Mod>/Scripts/mods_switch.lua` as a copy, and modify `<Mod>/Scripts/main.lua`, `<Mod>/settings.lua` (its header comment) and `<Mod>/README.md`. `GATE` goes before line 20 in AtropianBlade, 51 in DMJKey and 29 in CrossoverTweaks.

**Interfaces:**
- Consumes: `Switch.Settings(Shipped) -> Settings, Warnings, Section`.
- Produces nothing new.

- [ ] **Step 1:** Run `python3 -I tools/check_mods_switch.py`. Expected: `not yet` for all three.
- [ ] **Step 2: Copy and check:** copy the module into each mod, and put `GATE` first in each `main.lua`.
- [ ] **Step 3: Merge the settings:**
  - **Where:** each mod's own `settings.lua` reads (find them with `grep -n 'settings.lua' <Mod>/Scripts/main.lua`) pass the loaded table through `require("mods_switch").Settings(Shipped)`. That covers AtropianBlade's `LoadTable` use, DMJKey's around line 150 and CrossoverTweaks's at line 121.
  - **Reloads:** the reload commands, `blade reload` and `crossover_tweaks on`, take the same path.
  - **Warnings:** each warning is logged with the mod's `TAG`.
  - **CrossoverTweaks:** its settings are a list, so its section replaces the list whole, and its README says so.
- [ ] **Step 4: Headers, READMEs and versions:**
  - **Headers:** each `settings.lua` header says yours go in `Mods/mods-settings.lua` under `<Mod> = { … }`.
  - **READMEs:** they give the `mods.txt` and `mods-settings.lua` lines. The CrossoverTweaks README stops telling people to rename `enabled.txt.off`, and says `CrossoverTweaks : 1` in `mods.txt` turns it on. It still ships switched off.
  - **Versions:** AtropianBlade 0.2.1 becomes 0.3.0, DMJKey 0.1.0 becomes 0.2.0, and CrossoverTweaks 0.1.0 becomes 0.2.0, in each `VERSION` and README.
- [ ] **Step 5: Run the checks:**
  - `check.sh` on the three `main.lua` files. Expected: `OK, 3 balanced`, and `used above their declaration: none` for each.
  - `python3 -I tools/check_mods_switch.py`. Expected: `ok` for the nine adopted mods and `not yet TowerCoop`, exit 0.
- [ ] **Step 6: Commit:** `feat: AtropianBlade, DMJKey and CrossoverTweaks can be switched off in mods.txt and set in mods-settings.lua`.

### Task 5: Push, tell the other sessions, install, check in game

**Files:**
- Create: `mods-switch-and-settings.md` in the shared notes folder.
- Modify: `speedrunkit-handover.md` in the same folder.

- [ ] **Step 1: Run everything:**
  - `python3 -I tools/test_check_mods_switch.py`. Expected: `OK`.
  - `python3 -I tools/check_mods_switch.py`. Expected: exit 0.
  - `check.sh` on every Lua file this plan changed. Expected: all balanced, nothing used above its declaration.
- [ ] **Step 2: Push:** ask the user for the OK to push. On a yes, fetch, merge `origin/main` (resolve, keeping both sides), check that `git merge-base --is-ancestor origin/main HEAD`, then `git push origin HEAD:refs/heads/main`.
- [ ] **Step 3: Notes for the other sessions:** write `mods-switch-and-settings.md`. It covers:
  - the install rule: copy the whole folder, `enabled.txt` included; never touch `mods.txt` or `mods-settings.lua`; read both before a test;
  - `GATE`;
  - copying `common/mods_switch.lua` from main unchanged;
  - running the checker;
  - who does which mod.

  Add the install rule to `speedrunkit-handover.md`.
- [ ] **Step 4: Tell the sessions:** one `SendMessage` each, with the main commit and their mods:
  - the TowerCoop session: TowerCoop;
  - the WalkTo session: WalkTo;
  - the reverse-engineering session: PlayerAI, which lives outside this repository.
- [ ] **Step 5: Install:**
  - **Ask the user:**
    - which of our mods should be on at the next start;
    - whether to put `SpeedrunKit = { rules = "glitched" }` in `Mods/mods-settings.lua` for the check.
  - **Then, with the game closed:**
    - back up `mods.txt` and each installed mod folder;
    - mirror SpeedrunKit and the eight from the pushed commit (`git archive`, then `rsync -a --delete --exclude .DS_Store` of the whole folder, `enabled.txt` included);
    - write the `<Mod> : 0` lines and the settings line the user chose;
    - verify with `diff -rq -x .DS_Store`.
  - **Tell the user** that PlayerAI and WalkTo stay on until their sessions add the check.
- [ ] **Step 6: Check in game:** the user starts the game and types `srk_selftest`. Then read `UE4SS.log`. Expected:
  - **Each mod set to `0` that has the check:** `Mod '<Mod>' disabled in mods.txt.`, then `Mod '<Mod>' has enabled.txt, starting mod.`, then `[<Mod>] off in mods.txt: nothing registered`, and no other line from that mod.
  - **SpeedrunKit:** `srk_selftest` reports 0 failed, the `switch:` checks counted. If the settings line was written, SpeedrunKit starts with the rules set glitched, and `srk_status` shows `settings: from settings.lua, mods-settings.lua (rules)`.
  - Report what the log shows. Call it working only once the user confirms it in game.
