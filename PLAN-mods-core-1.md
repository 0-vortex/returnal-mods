# mods_core, part 1: the core, the checker, BiomeSwitchMod retired, PlayerAI moved

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The shared foundation module exists and is checked, BiomeSwitchMod is retired, and the first mod, PlayerAI, runs on it in game.

**Architecture:**
- `common/mods_core.lua` is the master copy, the way `common/mods_switch.lua` is. Each mod that moves carries an unchanged copy in `Scripts/`.
- A mod creates one object with `require("mods_core").Mod(...)`. It registers its hooks, watchers and timers through features that are off until switched on, and its keys and commands at load.
- The core's logic checks run in game inside SpeedrunKit's `srk_selftest`, which carries a copy for that purpose only.

**Tech Stack:** Lua 5.4 on UE4SS 4.0.0; Python 3's standard library, run as `python3 -I`, for the checker and its tests.

**Spec:** `DESIGN-mods-core.md` (approved by the user, 26 Dec 2026). This plan covers its order's step 1 and step 2, and BiomeSwitchMod's retirement. Steps 3 to 6 get their own plans once this one has passed in game, because the design gates each step on the one before it. The checker's key and command clash test also waits for a later part: today it would fail on TowerCoop's F3, F7 and F8 until TowerCoop moves.

## Global Constraints

- **File names:** `common/mods_core.lua`, and copies at `<Mod>/Scripts/mods_core.lua`, byte-identical to the master.
- **Don't touch `mods_switch` or the check line.** `common/mods_switch.lua`, every copy of it, and the check line that starts each main.lua stay exactly as they are.
- **The start line format:** `[<Tag>] <Version> loaded: on: <features or "none">; <n> hooks, <n> watchers, <n> keys, <n> commands, <n> timers`.
- **The challenge answers:** exactly the two SpeedrunKit reads today (`SpeedrunKit/Scripts/main.lua` 492–514):
  - `StaticFindObject("/Script/Returnal.Default__TouristGameplayStatics"):IsChallengeMode(WorldContext)`;
  - `FindFirstOf("SocialChallengeManager"):IsChallengeModeActive()`.

  Each gives true, false, or nil when it can't be asked. The latch is a hook on `/Script/Returnal.SocialChallengeManager:StartChallenge`.
- **Challenge rule:** "no challenge" only when both answers are `false` and no challenge was started this session. Anything else counts as a challenge.
- **Nothing but Python runs here.** No Lua, Docker or other third-party executable runs here (the user's rule); only Python's standard library, as `python3 -I`.
  - Lua is checked, with the scripts kept in the main checkout's `.claude/tmp/`, by `sh .claude/tmp/2026-12-23-speedrunkit-seeds/check.sh FILES` and `python3 -I .claude/tmp/2026-12-25-tower-seeds/count-locals.py FILE`.
  - Lua checks run in game in `srk_selftest` (Task 5, by the user).
- **Lua's 200-locals limit:** SpeedrunKit's main.lua stays under it (peak 195 today), and adds no top-level local.
- **Other sessions' work:** don't edit TowerCoop (its own session moves it).
- **The game folder:** a write needs the game closed (the `ps` check of earlier plans gives 0), a backup first, and the user's word.
- **Commits and pushes:** no attribution lines in commit messages; a push needs the user's OK each time. Committed files name no secrets, no ids of other working sessions and no paths on this Mac.

## Review Focus

1. **A feature switched on and off repeatedly** keeps one hook and one timer, never more. Covered in Task 1, "core: on, off and on again".
2. **A UE4SS without `UnregisterHook`, or one that fails,** leaves the hook in place and doing nothing while off, with no error. Covered in Task 1, "core: without UnregisterHook a hook stays and does nothing while off".
3. **One unreadable challenge answer** counts as a challenge. Covered in Task 1, the challenge checks.
4. **A command whose handler errors** is logged and still returns to UE4SS. Covered in Task 1, "core: a failing command is caught".
5. **PlayerAI set to `0` in mods.txt** prints only the off line, because the check line runs before the core is loaded. Checked in game in Task 5.

---

### Task 1: common/mods_core.lua and its checks

**Files:**
- Create: `common/mods_core.lua`, and `SpeedrunKit/Scripts/mods_core.lua` (a copy, made with `cp`).
- Modify:
  - `SpeedrunKit/Scripts/srk_tests.lua`: line 13 gains a 12th parameter `ModsCore` after `Switch` (the name `Core` is taken by srk_core), plus an `if ModsCore then … end` block before the final `return`.
  - `SpeedrunKit/Scripts/main.lua`: `SelfTest` passes it.
  - `tools/lua/srk-tests.lua`: passes `require("mods_core")` as the 12th argument.
  - `SpeedrunKit/Scripts/srk_core.lua`: `VERSION` becomes "0.11.1".
  - `SpeedrunKit/README.md`: a 0.11.1 status line saying it carries mods_core for its self-test, and that nothing else changes.
  - `tools/lua/srk-page-sim.lua`: its version strings.

**Interfaces:** produces (`common/mods_core.lua` returns `Core`):
- `Core.ScoredFrom(Mode, Active, Started) -> boolean`, pure. It returns false only when `Mode == false`, `Active == false` and `Started` isn't true; otherwise true.
- `Core.Mod(Tag, Version, Options) -> M`:
  - `Options.changesGame = true` registers the latch hook at load.
  - `Options.env`, for tests, is a table of UE4SS functions used instead of the globals: RegisterHook, UnregisterHook, NotifyOnNewObject, RegisterKeyBind, RegisterConsoleCommandHandler, ExecuteInGameThreadWithDelay, ExecuteWithDelay, ExecuteInGameThread, StaticFindObject, FindFirstOf, FindAllOf, print.
  - The core reads each function from env or the globals when it needs it, so a missing one is a nil it handles.
- **`M.Out(Ar, Text)`** writes `[<Tag>] <Text>`.
- **`M.Valid(O)` and `M.Name(O)`.**
- **`M.Player() -> Controller|nil, Pawn|nil`:** UEHelpers' player controller (pcall) if valid, else the first valid local `PlayerController`, cached while valid.
- **`M.Scored(WorldContext) -> boolean`:** the two answers, with `WorldContext` defaulting to `M.Player()`'s controller, and the latch, through `ScoredFrom`.
- **`M.Later(Ms, Fn)`:** once, on the game thread; an error is logged once and not raised.
- **`M.Each(Ms, Fn) -> Stop`:** repeats until `Stop()` or until `Fn` returns true.
- **`M.Feature(Name, On) -> F`:**
  - `F:Hook(Path, Pre, Post) -> F`, `F:Watch(Class, Fn) -> F` and `F:Each(Ms, Fn) -> F` declare what the feature needs.
  - A hook, watcher or timer declared on a feature that is already on is registered at once.
  - `F:Set(On)`:
    - a hook is registered on, and removed off through `UnregisterHook(Path, PreId, PostId)`; with no `UnregisterHook`, or a failing one, it stays registered and its wrappers do nothing while off;
    - a watcher is registered the first time it turns on, and its wrapper does nothing while off;
    - a timer starts on, and stops off.
- **`M.Command(Name, Fn)`:** registers at load. The handler calls `Fn(Ar, Words)` in pcall, logs a failure, and returns true.
- **`M.Key(Key, Fn)`:** registers at load, with `Fn` in pcall.
- **`M.Counts() -> { hooks, watchers, keys, commands, timers }`:** what is registered now.
- **`M.Started()`:** the start line.
- **`M.Status(Ar, Lines)`:** prints each line, and logs one warning when there are more than 8.

- [ ] **Step 1: Write the core's checks** in srk_tests.lua's `if ModsCore then` block, with the file's `Check`:

```lua
        local C = ModsCore
        Check("core: no challenge only when both answers say no", C.ScoredFrom(false, false, false) == false)
        Check("core: either answer saying yes is a challenge", C.ScoredFrom(true, false, false) and C.ScoredFrom(false, true, false))
        Check("core: an unreadable answer counts as a challenge", C.ScoredFrom(nil, false, false) and C.ScoredFrom(false, nil, false) and C.ScoredFrom(nil, nil, false))
        Check("core: a challenge started this session counts", C.ScoredFrom(false, false, true) == true)
        local Calls = {}
        local function Rec(Name) return function(...) Calls[#Calls + 1] = { Name, ... } return #Calls, #Calls + 1000 end end
        local function Count(Name) local N = 0 for _, Call in ipairs(Calls) do if Call[1] == Name then N = N + 1 end end return N end
        local Env = { RegisterHook = Rec("RegisterHook"), UnregisterHook = Rec("UnregisterHook"), NotifyOnNewObject = Rec("NotifyOnNewObject"),
            RegisterKeyBind = Rec("RegisterKeyBind"), RegisterConsoleCommandHandler = Rec("RegisterConsoleCommandHandler"),
            ExecuteInGameThreadWithDelay = Rec("Delay"), ExecuteWithDelay = Rec("Delay"), ExecuteInGameThread = function(F) F() end,
            print = function() end }
        local M = C.Mod("Test", "1.0", { env = Env })
        local F = M.Feature("f", false):Hook("/Script/A.B:C", function() end):Watch("Thing_C", function() end)
        Check("core: a feature that is off registers nothing", Count("RegisterHook") == 0 and Count("NotifyOnNewObject") == 0 and M.Counts().hooks == 0)
        F:Set(true)
        Check("core: turning it on registers its hook and watcher", Count("RegisterHook") == 1 and Count("NotifyOnNewObject") == 1 and M.Counts().hooks == 1)
        F:Set(false)
        Check("core: turning it off removes the hook", Count("UnregisterHook") == 1 and M.Counts().hooks == 0 and M.Counts().watchers == 1)
        F:Set(true)
        Check("core: on, off and on again", Count("RegisterHook") == 2 and Count("NotifyOnNewObject") == 1 and M.Counts().hooks == 1)
        local Ran = 0
        local Env2 = { RegisterHook = Rec("RegisterHook2"), print = function() end }
        local M2 = C.Mod("Test2", "1.0", { env = Env2 })
        local F2 = M2.Feature("g", true):Hook("/Script/A.B:D", function() Ran = Ran + 1 end)
        F2:Set(true) F2:Set(false)
        local Pre = nil
        for _, Call in ipairs(Calls) do if Call[1] == "RegisterHook2" then Pre = Call[3] end end
        if Pre then pcall(Pre) end
        Check("core: without UnregisterHook a hook stays and does nothing while off", Pre ~= nil and Ran == 0 and M2.Counts().hooks == 1)
        M.Command("test_cmd", function() error("boom") end)
        local Handler = nil
        for _, Call in ipairs(Calls) do if Call[1] == "RegisterConsoleCommandHandler" then Handler = Call[3] end end
        local Ok, Returned = pcall(Handler, "test_cmd", {}, nil)
        Check("core: a failing command is caught", Ok and Returned == true and M.Counts().commands == 1)
        local M3 = C.Mod("Test3", "1.0", { env = { ExecuteInGameThreadWithDelay = function(_, Fn) Fn() end, print = function() end } })
        local Ok2 = pcall(M3.Later, 0, function() error("late") end)
        Check("core: a failing delayed function is caught", Ok2)
        local T = M.Feature("t", false):Each(100, function() end)
        T:Set(true)
        Check("core: a timer runs only while its feature is on", M.Counts().timers == 1)
        T:Set(false)
        Check("core: and stops when it turns off", M.Counts().timers == 0)
```

- [ ] **Step 2:** Run `check.sh SpeedrunKit/Scripts/srk_tests.lua`. Expected: `OK, 1 balanced`. The block is skipped until Step 5 passes `ModsCore`.
- [ ] **Step 3: Implement `common/mods_core.lua`** as in Interfaces. Port the two challenge answers from SpeedrunKit's main.lua 492–514, unchanged in what they call. Its header says to copy it unchanged into a mod's Scripts folder and change it only in `common/`.
- [ ] **Step 4:** Run `check.sh common/mods_core.lua`. Expected: `OK, 1 balanced`. Then read each check of Step 1 against the code, and record in the report that it would pass as written.
- [ ] **Step 5: Wire it into SpeedrunKit:**
  - copy the module: `cp common/mods_core.lua SpeedrunKit/Scripts/mods_core.lua`;
  - in `SelfTest`, `local OkCore, ModsCore = pcall(Load, "mods_core")`, passed as `OkCore and ModsCore or nil`;
  - `tools/lua/srk-tests.lua`: the 12th argument;
  - version 0.11.1: srk_core.lua, the README status line, and the page sim's 12 version strings.
- [ ] **Step 6: Run the checks:**
  - `check.sh SpeedrunKit/Scripts/main.lua SpeedrunKit/Scripts/srk_tests.lua SpeedrunKit/Scripts/mods_core.lua`. Expected: `OK, 3 balanced`, and `main.lua used above their declaration: none`.
  - `count-locals.py SpeedrunKit/Scripts/main.lua`. Expected: a peak of 195 or less.
- [ ] **Step 7: Commit:** `feat: mods_core, the shared foundation module, and its checks in SpeedrunKit 0.11.1's self-test`.

### Task 2: the checker checks mods_core copies

**Files:** modify `tools/check_mods_switch.py` and `tools/test_check_mods_switch.py`.

**Interfaces:**
- Consumes the checker's `check(repo) -> (code, lines)`.
- Produces one more line per mod that has `Scripts/mods_core.lua`:
  - `core ok <Mod>`, when it equals `common/mods_core.lua` byte for byte;
  - `core DIFF <Mod>` otherwise;
  - `core NO MASTER <Mod>` when `common/mods_core.lua` is missing.

  `DIFF` or `NO MASTER` makes the exit code 1. Mods without a copy print nothing more.

- [ ] **Step 1: Write the failing tests** in the existing style:
  - `test_core_copy_ok` expects code 0 and `core ok Mod` among the lines;
  - `test_core_copy_diff` expects code 1 and `core DIFF Mod`;
  - `test_core_copy_without_master` expects code 1 and `core NO MASTER Mod`;
  - `test_no_core_copy_adds_nothing` expects no line starting with `core`.
- [ ] **Step 2:** Run `python3 -I tools/test_check_mods_switch.py -v`. Expected: the 4 new tests fail, the 7 old ones pass.
- [ ] **Step 3: Implement** the check in `check()`.
- [ ] **Step 4:** Run `python3 -I tools/test_check_mods_switch.py -v`. Expected: `Ran 11 tests`, `OK`. Then run `python3 -I tools/check_mods_switch.py`. Expected: `core ok SpeedrunKit` and exit 0.
- [ ] **Step 5: Commit:** `feat: the checker checks mods_core copies too`.

### Task 3: BiomeSwitchMod retired

**Files:**
- Delete: `BiomeSwitchMod/`.
- Modify:
  - `README.md` line 19: the BiomeSwitchMod sentence says it was retired on 26 Dec 2026 and can be found in the repository's history before that date;
  - `LayoutCheck/Scripts/main.lua` lines 9–10 and `LayoutCheck/README.md`, where they name BiomeSwitchMod: say it is retired, and drop advice about keeping it off.

  The two DESIGN files and PLAN-mods-settings.md stay as written: they are records.

- [ ] **Step 1:** Run `git rm -r -q BiomeSwitchMod`, then make the README and LayoutCheck edits.
- [ ] **Step 2: Run the checks:**
  - `python3 -I tools/check_mods_switch.py`. Expected: no BiomeSwitchMod line, and exit 0.
  - `git grep -n BiomeSwitchMod -- . ':!DESIGN-*' ':!PLAN-*'`. Expected: only the retirement sentences.
- [ ] **Step 3: Commit:** `chore: BiomeSwitchMod retired; LayoutCheck and TheiaFight replaced it`.

### Task 4: PlayerAI 0.2.0 on the core

**Files:**
- Create: `PlayerAI/Scripts/mods_core.lua`, a copy.
- Modify: `PlayerAI/Scripts/main.lua` and `PlayerAI/README.md`.

**Interfaces:** consumes `Core.Mod`, `M.Out`, `M.Valid`, `M.Scored`, `M.Command`, `M.Started` and `M.Status` from Task 1.

- [ ] **Step 1: Copy:** `cp common/mods_core.lua PlayerAI/Scripts/mods_core.lua`.
- [ ] **Step 2: Rewrite PlayerAI's main.lua onto the core,** with the check line still its first statement:
  - **The core object:** `local M = require("mods_core").Mod("PlayerAI", "0.2.0", { changesGame = true })`.
  - **Helpers:** its `Out` and `Valid` become `M.Out` and `M.Valid`.
  - **Commands:** `playerai` and `playerai_info` are registered with `M.Command`.
  - **The challenge check:** `playerai on`, and `playerai` when it would switch the bot on, first call `M.Scored()`. On true, they refuse with one line, `refused: a daily challenge may be on`, and change nothing. Switching off is always allowed.
  - **Info:** `playerai_info` prints through `M.Status`.
  - **The start line:** `M.Started()` ends the file, in place of its load line.
  - **Unchanged:** what the commands set and read.
- [ ] **Step 3: The README:**
  - version 0.2.0, with a changelog line: on the shared core, and refuses to switch the bot on in a daily challenge;
  - the start line it prints;
  - the "Use" section's load line.
- [ ] **Step 4: Run the checks:**
  - `check.sh PlayerAI/Scripts/main.lua`. Expected: `OK, 1 balanced`; the known false positive for the check line's `Switch` may remain.
  - `python3 -I tools/check_mods_switch.py`. Expected: `ok PlayerAI`, `core ok PlayerAI`, exit 0.
- [ ] **Step 5: Commit:** `feat(PlayerAI): 0.2.0 on mods_core; refuses to switch the bot on in a daily challenge`.

### Task 5: push, install, in-game check

- [ ] **Step 1: Run everything:**
  - `python3 -I tools/test_check_mods_switch.py`. Expected: OK.
  - `python3 -I tools/check_mods_switch.py`. Expected: exit 0.
  - `check.sh` on every changed Lua file. Expected: balanced.
- [ ] **Step 2: Push:** ask the user for the OK. Then merge `origin/main`, check that `git merge-base --is-ancestor origin/main HEAD`, and `git push origin HEAD:refs/heads/main`. Before pushing, check that no commit adds a secret, an id of another working session or a path on this Mac.
- [ ] **Step 3: Install, at the user's word with the game closed:**
  - back up `mods.txt` and the folders being replaced;
  - mirror SpeedrunKit 0.11.1 and PlayerAI 0.2.0 whole from the pushed commit;
  - remove the installed `BiomeSwitchMod` folder and its mods.txt line;
  - set `PlayerAI : 1` for the check, if the user agrees;
  - verify with `diff -rq -x .DS_Store`.
- [ ] **Step 4: Check in game.** The user starts the game, types `srk_selftest`, then `playerai_info`. Read `UE4SS.log`. Expected:
  - `[PlayerAI] 0.2.0 loaded: on: none; 1 hooks, 0 watchers, 0 keys, 2 commands, 0 timers`, at the game's first tick, a few seconds after the mods start (the hook is the challenge latch);
  - `srk_selftest` reports 0 failed, with the `core:` checks counted;
  - no Lua error;
  - `playerai_info` prints the tweakable in at most 8 lines.

  If the user agrees (the bot plays for real, so on a backed-up save or a separate save folder, with Steam offline), they also type `playerai on` and then `playerai off` in a biome room. The log then shows UE4SS unregistering the bot's `StartChallenge` hook by its ids, which confirms `UnregisterHook` in game.

  Afterwards, set `PlayerAI` back to `0` at the user's word. Call it working only once the user confirms it in game.
