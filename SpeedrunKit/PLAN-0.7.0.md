# SpeedrunKit 0.7.0: trait levels by weapon level, implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `trait_level = 0` gives every trait and alt-fire the level speedrun.com's table gives for the weapon's level, and the set `tower` uses it.

**Architecture:** `srk_core.lua` holds the table and turns 0 into a flag, so 0 never reaches the game. `main.lua` sets the game's own switch for the player's proficiency before a roll, corrects it from a hook that runs inside the roll, and checks the result after it. Everything else of 0.6.0 stays: which rolls the rules apply to, and putting the switches back.

**Tech Stack:** UE4SS 4.0.0 Lua (Lua 5.4).

**Spec:** [`DESIGN-0.7.0.md`](DESIGN-0.7.0.md); its facts are RE-064, RE-068 and RE-P031.

## Global Constraints

- Base: 0.6.0, `5e1def0`. Version string `0.7.0`.
- `main.lua` has 191 top-level locals and Lua allows 200: this change adds one, the table `Levels`.
- `rules/default.lua`, `rules/glitched.lua` and `rules/glitchless.lua` stay byte for byte the same.
- The value 0 is never passed to `SetTweakableValueInt`.
- Hook callbacks return nothing, and no code here calls `GetSettings` itself: UE4SS would take a value on its shared hook stack for the function's result.
- Nothing goes into the game folder without the user's go-ahead. No attribution lines in commits.
- Test runs, from `.claude/tmp/2026-12-24-trait-levels/` of the main checkout (tshark's Lua 5.4):
  - `run-tests.sh`: `srk_tests` with the five shipped sets;
  - `roll-test.sh`: the real `main.lua` against a stand-in that rolls as `FindTraits` was read;
  - `nemesis-test.sh`: the 0.5.2 session's wiring test, as a regression check.

## Review Focus

1. **A bonus that crosses a gate** (Improved at proficiency 8 or 9, shop at 7 or 17): the level of the weapon as it comes, not of the player. Task 3.
2. **The hook inside the roll missing or silent:** ordinary pickups are still right, and the wrong ones are reported. Task 3.
3. **No callback after a roll:** the switch still goes back to -1 at the next tick. Task 3.
4. **`trait_level` written as `"0"`, `false`, `0.5` or `4`:** a warning and the game's own levels, never a forced one. Task 2.
5. **A weapon that comes with no traits** (the blade, or a profile without alt-fires): not reported as a wrong level. Task 3.

---

### Task 1: 0.6.0's failing self-test

**Files:** Modify `SpeedrunKit/Scripts/srk_tests.lua` (the `AllText` of "overlay: extended, every line").

0.6.0 ships with one failing check: the extended overlay gained the line `kills -`, and this test's expected text didn't.

- [ ] **Step 1:** `run-tests.sh` shows `296 passed, 1 failed`, the failure being `overlay: extended, every line`.
- [ ] **Step 2:** Add the line `kills -` to `AllText`, after `cycle 00:12:34.2 | fps 60`.
- [ ] **Step 3:** `run-tests.sh` shows `297 passed, 0 failed`.
- [ ] **Step 4:** Commit: `test(SpeedrunKit): the extended overlay's expected text has the kills line`.

### Task 2: the table and the setting

**Files:** Modify `SpeedrunKit/Scripts/srk_core.lua` (`Core.Switches`; a new function before it). Test `SpeedrunKit/Scripts/srk_tests.lua` ("The game's switches").

**Interfaces:**
- Produces: `Core.TraitLevelFor(WeaponLevel) -> 1 | 2 | 3 | nil` (nil when it isn't a number).
- Produces: `Core.Switches(Rules)` returns one more field, `level_by_weapon` (boolean). With `trait_level = 0` it is true and `force_trait_level` stays -1.

- [ ] **Step 1: Write the failing tests**

```lua
local function LevelAt(L) return Core.TraitLevelFor(L) end
Check("trait level: 1 below weapon level 10", LevelAt(0) == 1 and LevelAt(5) == 1 and LevelAt(9) == 1)
Check("trait level: 2 from 10", LevelAt(10) == 2 and LevelAt(15) == 2 and LevelAt(19) == 2)
Check("trait level: 3 from 20", LevelAt(20) == 3 and LevelAt(25) == 3 and LevelAt(45) == 3)
Check("trait level: no weapon level", LevelAt(nil) == nil and LevelAt("10") == nil)
S, W = Core.Switches({ trait_level = 0 })
Check("trait_level 0: by weapon level, and 0 is not the switch's value", S.level_by_weapon == true
    and S.force_trait_level == -1 and #W == 0, W[1])
for _, Bad in ipairs({ "0", false, 0.5, 4 }) do
    S, W = Core.Switches({ trait_level = Bad })
    Check("trait_level " .. tostring(Bad) .. ": refused", S.level_by_weapon == false and S.force_trait_level == -1 and #W == 1)
end
-- and in the two checks there are now: level_by_weapon is false for {} and for trait_level = 2
```

- [ ] **Step 2:** `run-tests.sh` fails on `TraitLevelFor`.
- [ ] **Step 3:** Implement both. The warning's text: `trait_level must be -1 (the game's rules), 0 (by the weapon's level) or 1 to 3, not %s; -1 is used`.
- [ ] **Step 4:** `run-tests.sh`: 0 failed.
- [ ] **Step 5:** Commit: `feat(SpeedrunKit): trait_level = 0 in the rules, the level by weapon level`.

### Task 3: the roll

**Files:** Modify `SpeedrunKit/Scripts/main.lua` (Rolls section, `RegisterRollHook`, `Status`). Test: `roll-test.lua` and `roll-test.sh` in the scratch folder.

**Interfaces:**
- Consumes: `Core.TraitLevelFor`, `State.switches.level_by_weapon`.
- Produces: the local table `Levels = { HOOK, wanted, hooked, rolls, ran, changed, wrong }` with `Levels.Before(Player) -> level or -1`, `Levels.During()`, `Levels.Check(Mine, Weapon)`, `Levels.Register()` and `Levels.Line() -> string`. In this mode `Pending` gains `weapon` and `level` (what the switch holds).
- `Prepare` sets `Levels.wanted` and registers the hook when the set in use has `trait_level = 0`; `ClientRestart` tries again if the game's class was missing. Other sets get no hook.
- `BeforeRoll(Weapon, Player)`: `Player` is the hook's second parameter, still to be read with `:get()`.

- [ ] **Step 1: Write the stand-in and the failing checks.** The stand-in is the game as read: the weapon level from the player's proficiency, then Improved +1 or +2, or shop +3, capped at the maximum; `GetSettings` before the draws; one alt-fire and one trait for each tier reached (5, 15, 25); a drawn level capped by gate and profile; `force_trait_level` read at each trait; `TraitsRuntime` with the names of RE-073. Checks:
  - for every proficiency from 0 to 45, ordinary, Improved (+1 and +2) and shop: every level is the table's for the weapon's own level, and with `disable_locked_traits = true` the number of tier traits is 1, 2, 3 or 4 by the table, on a profile with nothing unlocked and on a full one;
  - 0 never reaches `SetTweakableValueInt`, and after each roll the switch is -1;
  - without the hook inside the roll: ordinary pickups right, an Improved one at proficiency 9 is reported (`differ`) and counted, and `srk_status` says the hook is not in;
  - without the callback after the roll: -1 at the next tick;
  - a weapon with no traits: nothing reported;
  - `trait_level` -1, 1, 2, 3, and a set without it: as in 0.6.0, and the callback inside the roll writes nothing;
  - the set `tower` in the Tower offline: by level; in the Tower online, in the main game, in a daily challenge: the switch stays -1;
  - `srk_use` from the by-level set to `glitchless`: the next roll is the game's own levels;
  - `default`, `glitched`, `glitchless` and `trait_level = 1` register no hook inside the roll; the by-level set registers one, once.
- [ ] **Step 2:** `roll-test.sh` fails on the levels.
- [ ] **Step 3:** Implement. Log line for a difference: `trait levels: N of M differ from level L, the table's for weapon level W (trait_level = 0)`; it also adds one to `Rolls.failed`. `srk_status`: the switch's line says `rolls get the level for the weapon's level (trait_level = 0: 1 below weapon level 10, 2 below 20, then 3)`, and `Levels.Line()` follows the rolls' line when the mode is on or was used.
- [ ] **Step 4:** `roll-test.sh`, `run-tests.sh` and `nemesis-test.sh`: 0 failed.
- [ ] **Step 5:** Commit: `feat(SpeedrunKit): roll traits at the level for the weapon's level`.

### Task 4: the set `tower`, the docs and the version

**Files:** Modify `SpeedrunKit/rules/tower.lua`, `SpeedrunKit/rules/template.lua`, `SpeedrunKit/README.md`, `SpeedrunKit/RESEARCH.md` (row R53), `SpeedrunKit/Scripts/srk_core.lua` (`Core.VERSION`), the header of `SpeedrunKit/Scripts/main.lua`. Test `SpeedrunKit/Scripts/srk_tests.lua` ("The set tower").

- [ ] **Step 1: Write the failing test**

```lua
local TS, TW = Core.Switches(Sets.tower)
Check("tower set: levels by weapon level, nothing locked", TS.level_by_weapon == true and TS.force_trait_level == -1
    and TS.disable_locked_traits == true and TS.one_kill_level_up == false and #TW == 0, TW[1])
```

- [ ] **Step 2:** `run-tests.sh` fails on it.
- [ ] **Step 3:** Add `disable_locked_traits = true` and `trait_level = 0` to `tower.lua`, each with a comment a runner can copy and understand; its picks, `disabled_altfires` and Tower part stay as they are. Say 0 in `template.lua` and the README, with what is not seen in game yet.
- [ ] **Step 4:** `run-tests.sh`, `roll-test.sh`, `nemesis-test.sh`: 0 failed. `git diff 5e1def0 -- SpeedrunKit/rules/default.lua SpeedrunKit/rules/glitched.lua SpeedrunKit/rules/glitchless.lua` prints nothing.
- [ ] **Step 5:** Commit: `feat(SpeedrunKit): 0.7.0, the set tower rolls at fixed trait levels`.

### Then

A fresh reviewer reads the whole branch against the design. The in-game check is the design's "To check it", after the user's go-ahead to install.
