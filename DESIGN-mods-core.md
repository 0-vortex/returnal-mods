# Our mods' shared foundation: mods_core

Design, 26 Dec 2026, for every mod in this repository. It builds on DESIGN-mods-settings.md (the mods.txt check and mods-settings.lua), which stays as it is.

## Why

- Most of our mods are experiments, and we can't tell which will last. Each should start on a foundation strong enough that the ones that work never need rewriting (the user, 26 Dec).
- **What worked:** small, targeted fixes with clear value, such as the Nemesis platform bug and the buggy biome 1 lockdown removed. Also one log line per event, such as the layout seed line, which let the work move fast.
- **What failed:** extras that cost speed or function.
  - SpeedrunKit registers 15 hooks, 2 object watchers and a 250 ms loop at every start, whatever the rules set. The loop runs even with the overlay off, although its own comment says nothing runs then.
  - TowerCoop from 0.9 hooks every actor's BeginPlay from load, in or out of the Tower, and polls every 250 ms after the first restart.
  - Tests check status and log text, and catch nothing.
  - `srk_status` prints 35 to 55 lines, most of them settings.
- **What repeats:** about 20 helpers exist in several versions. The player controller is found four different ways. The daily-challenge check exists in three variants, one of which lets an unreadable answer through, and is missing from seven mods that change the game.
- **Clashes:** F3, F7 and F8 are each bound by two of our mods, and two mods register the same three `biome_*` commands.

The inventory these facts come from (12 mods, main c2c0c09, with file and line for each) was made on 26 Dec; nothing was run.

## Goals

1. **Nothing runs on the game thread unless a feature that is on needs it.** A feature's hooks, object watchers and timers are registered when the feature turns on, not at load. A hook is removed when its feature turns off; if UE4SS can't remove it, it does nothing while the feature is off, as a watcher does. Keys and console commands are each mod's entry points, so they are registered at load.
2. **One start line per mod says what it registered:** `[<Mod>] <version> loaded: on: <features>; <n> hooks, <n> watchers, <n> keys, <n> commands, <n> timers`.
3. **Diagnostics are one log line per event that matters.** A status command prints the live state in at most 8 lines, and never prints the settings.
4. **A mod ships doing only its core job.** Everything else is switched on in `Mods/mods-settings.lua`, or by the mod's own key or command.
5. **No mod changes the game while a daily challenge may be on,** through one shared check that fails closed. It says "no challenge" only when both of the game's answers can be read and both say no, and no challenge was started this session. The Tower's online leaderboard stays the rule of each mod that acts in the Tower, as SpeedrunKit's Tower part runs offline only today.
6. **What the mods keep re-inventing lives in one module,** `common/mods_core.lua`, copied unchanged into each mod's Scripts folder and checked like `mods_switch.lua`.
7. **Tests only for logic whose wrong answer changes the game.** Tests of status, log or overlay text are removed.
8. **No two of our mods ship the same default key or console command.**
9. **Every mod on GitHub moves onto it** (the user, 26 Dec): eleven, since BiomeSwitchMod is retired. They move one mod per step. Each step is a new version of that mod, checked in game before the next.

## Non-goals

- Changing `mods_switch.lua`, its check line or mods-settings.lua: they shipped and passed in game on 26 Dec.
- New features in any mod.
- Changing what a feature does while it is on: SpeedrunKit's rolls, layouts and fingerprints, TowerCoop's co-op and the rest stay the same, except where a goal above requires a change.

## Anti-goals

- A mod, or a feature that is off, still costs work every frame or every few hundred milliseconds.
- The foundation grows into a framework: helpers that no two mods need, options nobody uses.
- A mod changes the game in a daily challenge because the check couldn't read the game's answer.
- A move breaks something that works today. Each step changes one mod and is checked in game before the next.

## Facts this rests on

- UE4SS 4.0.0 with Lua 5.4. Each mod runs in its own Lua state, and a player installs one folder, so shared code travels as checked copies.
- UE4SS's Lua API removes a hook with `UnregisterHook(Path, PreId, PostId)`, using the ids `RegisterHook` returns. PlayerAI is the first of our mods to use it (switching the bot off removes the bot's hook), so it must be confirmed in game there; the 26 Dec game log already shows UE4SS 4.0.0 removing a ClientRestart hook of its ConsoleEnablerMod by its two ids. There is no way to remove an object watcher (`NotifyOnNewObject`), a key bind or a console command once registered.
- `ExecuteWithDelay` runs its function off the game thread. `ExecuteInGameThreadWithDelay` and `ExecuteInGameThread` run on it. `LoopAsync` stops when its function returns true.
- The game answers "is a daily challenge on?" in two ways: the challenge manager's `IsChallengeModeActive()`, and `IsChallengeMode(world)` from the game's statics class. SpeedrunKit and AtropianBlade ask both and also remember a challenge started this session, through a hook on `SocialChallengeManager:StartChallenge`.
- No Lua runs on the user's machine. Lua is checked statically, in the Docker harness in `tools/lua` by whoever can run it, and in game.

## Approaches

- **A second module beside mods_switch (chosen by the user, 26 Dec):** `mods_core.lua`, copied and checked the same way. Mods move one at a time, smallest first.
- **One merged module:** rejected, because it changes the shipped check line in all 12 mods.
- **Template first,** rebuilding each mod into a skeleton: rejected, because it is the most rewriting.

## Design

### mods_core

A sketch; the names and argument order are the builder's to refine.

- **`local M = require("mods_core").Mod(Tag, Version)`:** once, near the top of main.lua, after the check line. The mod finds its own folder and name the way `mods_switch` does.
- **Output:** `M.Out(Ar, Text)` writes one line, `[<Tag>] <Text>`, to the log, and to the console when `Ar` is given.
- **Objects:**
  - `M.Valid(O)` and `M.Name(O)`, the full name or `"?"`.
  - `M.Player()` returns the local player controller and its pawn, or nil. There is one way to find them: UE4SS's `UEHelpers.GetPlayerController()`, then the first local `PlayerController`. The result is cached while valid.
- **The challenge check:** `M.Scored()` returns false only when both of the game's answers can be read and both say no, and no challenge was started this session. Anything else, including one unreadable answer, returns true. A mod that changes the game calls it before acting, and refuses with one line. The `StartChallenge` hook that remembers a challenge is registered at load, for mods that declare they change the game. This is stricter than SpeedrunKit's roll hook today, which refuses only on a yes.
- **The game thread:**
  - `M.Later(Ms, Fn)` runs `Fn` once on the game thread after `Ms` milliseconds.
  - `M.Each(Ms, Fn)` repeats it until stopped, or until `Fn` returns true, and returns a stop function.
  - An error in `Fn` is logged once per place and never raised.
- **Features:**
  - `local F = M.Feature(Name, On)` declares a feature, where `On` comes from the mod's settings.
  - `F:Hook(Path, Pre, Post)`, `F:Watch(Class, Fn)` and `F:Each(Ms, Fn)` declare what it needs. Nothing is registered until the feature is on.
  - `F:Set(On)` turns it on or off while the game runs. Hooks are registered or removed, and timers started or stopped. Watchers are registered the first time it turns on, and do nothing while it is off.
- **Commands and keys:**
  - `M.Command(Name, Fn)` registers a console command at load, with one shape: `Fn(Ar, Words)`, called inside pcall, a failure logged.
  - `M.Key(Key, Fn)` likewise.
- **Start line:** `M.Started()` prints goal 2's line.
- **Status:** a status command prints state only. If a status passes more than 8 lines, the core logs a warning, so growth is seen.
- **Settings** stay with `mods_switch`; mods_core doesn't duplicate them.
- **Scope:** plain Lua and UE4SS calls, and no game knowledge beyond the player and the scoring check.

### The checker

`tools/check_mods_switch.py` also checks every `Scripts/mods_core.lua` against `common/mods_core.lua`. It lists each mod's default keys and console commands, and fails when two mods ship the same one.

### Mod by mod

On by default is the mod's core job; the rest is off until switched on.

| Mod | On by default | Off by default | Also changes |
|---|---|---|---|
| SpeedrunKit | The rules set's features, each registering only what the active set uses: rolls, layouts, lockdowns, room versions, the Tower part (only offline). The run's record (timer, splits, kills, deaths), as the README promises, so a mid-run F6 shows the right numbers. The Settings page: its watcher fires only when the game builds its Settings menu, and its loop runs only while the page is open. Everything the overlay shows today in each mode, popups included | Practice, until `srk_proficiency` (as today) | `srk_status` at most 8 lines; the 250 ms loop only while the overlay draws something that changes; a set without layouts, lockdown rules or a Tower part adds no hook or watcher for them; status and text tests removed, logic tests kept |
| TowerCoop | Co-op in the Tower | Everything outside the Tower or without a partner | The every-actor BeginPlay hook removed; the 250 ms poll only during a co-op climb; default keys moved off F3, F7 and F8. Moved by its own session (see Who) |
| MegaDebug | The menu (F2) and the `md_` commands | The enemy sweep, until a toggle that needs it is on (as today) | Helpers onto the core; the scoring check fails closed |
| AtropianBlade | The move (`enabled = true`) | The probe (as today) | Helpers onto the core |
| DMJKey | Nothing until `dmj on` (as today) | — | Helpers onto the core |
| WalkTo | Its commands | Its 33 ms timer, except during a walk (as today) | Helpers onto the core |
| CutRooms, TheiaFight | Their keys and commands | Their death hooks, until a cut map or the arena is entered (today they start at the first restart) | The scoring check added |
| LayoutCheck | Its commands | — | The scoring check added to `biome_enter` |
| PlayerAI | Its commands | The feature `bot`, on while the bot is on: one hook, on a daily challenge's start, which switches the bot off | The scoring check added (the bot plays for real) |
| CrossoverTweaks | Its engine variables | — | Helpers onto the core; no challenge check, since engine variables change performance, not play |
| BiomeSwitchMod | Retired (the user, 26 Dec) | | Removed from the repository and kept in its history. LayoutCheck and TheiaFight replaced it, and it duplicates LayoutCheck's three `biome_*` commands. Its installed folder in the game is removed at the user's word |

### Order

1. mods_core and the checker, with BiomeSwitchMod retired. The core's logic checks run in the Docker harness, on the fake UE4SS in `tools/lua/fake`, and in game through SpeedrunKit's `srk_selftest`.
2. PlayerAI, the smallest. Its one feature, `bot`, has one hook while the bot is on, so this step proves the core's load, start line, challenge check and commands, and a feature's hook registered and removed.
3. LayoutCheck, CrossoverTweaks, TheiaFight and CutRooms. TheiaFight's and CutRooms' death hooks, registered on entering the arena or a map and removed on leaving, confirm `UnregisterHook` in game.
4. WalkTo, DMJKey, AtropianBlade and MegaDebug.
5. TowerCoop.
6. SpeedrunKit.

After each step, the start line and the features' on and off are checked in `UE4SS.log`.

### Who

- This work moves ten mods: all but TowerCoop. WalkTo's own session is no longer active.
- TowerCoop's own session moves TowerCoop, after its branch reaches main. That branch is 15 commits ahead of main on 26 Dec, so moving TowerCoop from main would redo or overwrite that work.
- ReduxUI, a new mod on the UI lab session's branch, is outside the twelve until it reaches main. Its session gets this design, so it can start on the foundation.

### Tests

- **Kept or added:** logic that decides game behaviour, for example mods.txt parsing, merging, picks, seeds, the scoring check's fail-closed answer, and feature registration bookkeeping on the fake UE4SS.
- **Removed:** checks of status, log or overlay text.

## Left to the builder

- The API's names and argument order.
- How the core counts registrations and reports them.
- How the 8-line warning is done.
- How the checker finds keys and commands.
- The wording of start lines and status lines.

## Answered by the user

- Every mod on GitHub moves (26 Dec).
- A second module beside mods_switch (26 Dec).
- BiomeSwitchMod is retired (26 Dec).
