# Our mods: switched off in mods.txt, set in mods-settings.lua

Design, 26 Dec 2026, for every mod in this repository, not for one mod alone.

## Why

- The user tests one mod at a time, and the other mods' hooks run on the game thread beside it. Today each mod is switched on by an `enabled.txt` in its own folder. Sessions rename it to `enabled.txt.off` by hand before a test, and the next whole-folder install puts it back.
- A player installs a mod by copying its folder into `Mods`. That copy is the statement that they want it on, so they should never need to edit `mods.txt`.
- Each mod folder stays exactly as shipped, the same as its Nexus archive, on every machine, so folders can be moved around freely. What one machine wants, which mods run and with which settings, lives outside the mod folders.

## Goals

- A copied folder runs with its shipped defaults, with nothing else to edit or create.
- A line `<Mod> : 0` in `Mods/mods.txt` switches that mod off from the next start. It then registers nothing at all: no hooks, object notifications, key binds, console commands, delays or loops.
- One file, `Mods/mods-settings.lua` (the user's name for it), sets any of our mods' settings over the mod's shipped `settings.lua`, for example SpeedrunKit's rules set: `default`, `glitched`, `glitchless` or `tower`.
- Installs, ours and players', copy the whole folder, `enabled.txt` included, and never touch `mods.txt` or `mods-settings.lua`.

## Non-goals

- Switching a mod while the game runs: a restart is fine (the user, 26 Dec).
- Changing UE4SS or its own files, such as `UE4SS-settings.ini`.
- Moving saved runtime state out of a mod's folder, such as SpeedrunKit's `state/`. A fresh copy of the folder then still starts clean.

## Anti-goals

- A player has to edit `mods.txt` or create a file to get a mod running.
- A mod that is switched off still registers anything on the game thread.
- A mistake in `mods-settings.lua` keeps a mod from starting, or crashes the game.
- A mod writes `mods.txt` or `mods-settings.lua`.

## Facts this rests on

UE4SS 4.0.0 (#30afe5ff) is installed. Its start-up code, `start_mods` in `UE4SSProgram.cpp`, was read from UE4SS's source on 26 Dec, and its log lines match the installed game's log:

- A folder in `Mods` is a Lua mod only if it holds `Scripts`. The mod's name is the folder's name.
- Pass 1 reads `Mods/mods.txt` top to bottom. It starts each listed mod whose value begins with `1`, and for any other value it only logs "Mod '<name>' disabled in mods.txt."
- Pass 2 then starts every mod whose folder holds `enabled.txt` and that isn't started yet, logging "Mod '<name>' has enabled.txt, starting mod." It never reads `mods.txt`, so a `0` there does not stop a mod that has `enabled.txt`.
- A mod with neither a `1` line nor `enabled.txt` is not started.
- How UE4SS reads a `mods.txt` line: a line that contains `;` anywhere is skipped, and so is a line of 4 characters or fewer. Spaces are removed. The name is what comes before the first `:`, and the value what comes after the last `:`. The mod is on when the value begins with `1`. A UTF-8 byte-order mark is allowed.

Each mod runs in its own Lua state, and a player copies one folder, so a mod can't rely on code outside its own folder.

## Approaches

- **`enabled.txt` as the switch, renamed to `.off`:** today's way. Every install turns the mod back on, and each test means editing installs. Rejected.
- **No `enabled.txt` on our machine, `mods.txt` as the switch, `enabled.txt` only in the Nexus zips:** our folders would differ from the archives. Rejected by the user.
- **Switching in game,** with UE4SS's hot reload or an off command in every mod: not needed, since a restart is fine.
- **Settings in `UE4SS-settings.ini`:** it is UE4SS's own file, and reinstalling or updating UE4SS replaces it. Rejected.
- **Chosen:** folders stay as shipped, `enabled.txt` included. Each mod reads `mods.txt` as it starts and stays idle on a `0`. Settings go in `Mods/mods-settings.lua`.

## Design

### Off in mods.txt

- The first statement of each mod's `main.lua`, before anything else is required, registered or scheduled, is the check. It finds the mod's folder from the script's own path and reads `mods.txt` in that folder's parent, by UE4SS's rules above. If a line names the mod (its folder name, matched exactly) and no line names it with a value beginning with `1`, it prints one line, `[<Mod>] off in mods.txt: nothing registered`, and `main.lua` returns.
- With no `mods.txt`, no line for the mod, or a file that can't be read, the mod runs.
- UE4SS's log still says "disabled in mods.txt" and then "has enabled.txt, starting mod" for that mod; the mod's own line follows.

### Mods/mods-settings.lua

- It sits beside `mods.txt`. It is optional: nobody ships it, and no mod writes it.
- It is Lua, loaded as text with an empty environment, so it can't call anything. Each mod's settings sit under the mod's folder name, with the names the mod's own `settings.lua` uses. Both of these forms work:

  ```lua
  SpeedrunKit = { rules = "glitched" }
  TowerCoop = { tether_off = false }
  ```

  ```lua
  return {
      SpeedrunKit = { rules = "glitched" },
  }
  ```

- A mod reads only its own section. Each key there replaces the shipped value. Where both values are tables with named keys, they merge key by key, so `SpeedrunKit = { overlay = { key = "F7" } }` changes only that key. A list replaces the shipped list whole.
- With no file or no section, the mod uses its shipped settings. If the file doesn't load, or the section isn't a table, the mod logs one warning line and uses its shipped settings.
- Each mod checks the values the way it checks its own `settings.lua` today.

### Installs

- An install copies the whole folder as shipped, `enabled.txt` included. The renames to `enabled.txt.off` and the exclusions of `enabled.txt` stop.
- An install never writes `mods.txt` or `mods-settings.lua`. A session writes them only when the user asks, with the game closed and a backup, as for any write in the game folder.
- On the user's machine, `mods.txt` and `mods-settings.lua` hold the user's test setup. A session reads both before a test, to see what another session set up.

### Shared code

- One module does both jobs. Its master copy is `common/mods_switch.lua` at the repository's root, and each mod carries an identical copy as `Scripts/mods_switch.lua`. A check in `tools/` compares the copies byte for byte.
- `require("mods_switch").Off()` returns true when `mods.txt` switches this mod off, after printing the line above.
- `require("mods_switch").Settings(Shipped)` returns the settings in effect and a list of warnings.
- This session writes the module and the copy check first, as a change of their own. They reach GitHub main, a push that needs the user's OK, before any other mod takes a copy. Other sessions copy the module from main and never change their copy; a change goes into the master copy first, then into every copy.

### SpeedrunKit (this session's mod)

- The check comes first in `main.lua`. `settings.lua` stays the shipped defaults, and the `SpeedrunKit` section of `mods-settings.lua` goes over it.
- The Settings page's saved choices (`state/page.lua`) still go over both, unless the `SpeedrunKit` section changed after the page's last change. That is today's rule for a hand-edited `settings.lua`, moved to `mods-settings.lua`.
- `srk_status` says which file each setting came from.
- The README and the Nexus texts say: switch it off with `SpeedrunKit : 0` in `mods.txt`, and pick a rules set in `mods-settings.lua`, not in `settings.lua`.

### The other mods

- Each mod's own session adds the check, and reads its section of `mods-settings.lua` if the mod has a `settings.lua` (AtropianBlade, CrossoverTweaks, DMJKey and TowerCoop; SpeedrunKit here). The tower-coop session does TowerCoop, and the walkto-mod session WalkTo, which is on its own branch; the copy check covers it once it reaches main. PlayerAI, built by the reverse-engineering session in returnal-save-editor, moved into this repository on 26 Dec (the user), with the check already in (0.1.1).
- AtropianBlade, DMJKey, TheiaFight, CutRooms, LayoutCheck, CrossoverTweaks and BiomeSwitchMod have no session working on them now, so this session adds the check to all seven (the user, 26 Dec). The three with a `settings.lua` (AtropianBlade, CrossoverTweaks and DMJKey) also read their section of `mods-settings.lua`. Each gets a README line and a new version.
- MegaDebug's session (community-mods) was archived on 26 Dec, so this session adds the check to MegaDebug too (the user, 26 Dec).
- BiomeSwitchMod and CrossoverTweaks keep shipping `enabled.txt.off`, so they stay off when copied in: BiomeSwitchMod is a research build that clashes with LayoutCheck and TheiaFight, and CrossoverTweaks has never run in game. TowerCoop also ships it, and that stays its session's call. Their READMEs stop telling people to rename `enabled.txt`, and give the `mods.txt` lines instead.
- Until a mod has the check, renaming its installed `enabled.txt` stays the only way to keep it off.

## Left to the builder

- The module's code, and the language of the copy check (Python's standard library, run with `python3 -I`; no other executables).
- How each mod words its log lines and validates its values.
- The exact wording of the READMEs and the Nexus texts.
