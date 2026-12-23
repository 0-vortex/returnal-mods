# SpeedrunKit 0.3.0: the on-screen overlay, implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** an on-screen overlay of sixteen lines, drawn by the game's own text widget, that F6 cycles through none, minimal and extended, with a run timer that survives a relaunch.

**Architecture:**
- A pure module, `srk_overlay.lua`, does the work that needs no game:
  - the mode cycle, the time format, the fingerprint and the tier levels;
  - composing the lines from a snapshot table of values;
  - the timer's saved state, and the overlay settings.
- `main.lua` does the rest:
  - it records every biome load, roll, death and fresh cycle with light hooks;
  - it reads the values into the snapshot on a timer;
  - it puts the text into one `WBP_BorderHeadingText_C` widget on the viewport.

**Tech Stack:** UE4SS 4.0.0 Lua (Lua 5.4).

**Spec:** [`DESIGN-0.3.0.md`](DESIGN-0.3.0.md); its facts are in [`RESEARCH.md`](RESEARCH.md), "On-screen overlay", and in RE-101 to RE-104.

## Global Constraints

- Everything in 0.2.0's plan still holds:
  - UE4SS 4.0.0 Lua, and reflected names only;
  - no Lua runtime and no third-party installs, so the Lua checks run in game through `srk_selftest`;
  - locally, every Lua file passes `.claude/tmp/2026-12-23-speedrunkit-seeds/luacheck.sh` and the declaration-order scan;
  - commit only `SpeedrunKit/`, with no attribution lines;
  - nothing goes into the game or save folders without the user's go-ahead, never while the game runs, and only after a backup.
- **Every profile put in `Saved_SRKTest`** gets the user's QGMLWY keys (the main session's `qgmlwy-keys.ts --use-custom`, run with node's type stripping and `.claude/tmp/2026-12-23-speedrunkit-seeds/hooks.mjs`) and the folder's windowed-fullscreen lines.
- **The game names** (RE-101 to RE-104):
  - widget class `/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C`, with `SetText`, `SetFontSize`, `SetFontFamily`, `SetShadowOffset` and `SetShadowColorAndOpacity`;
  - `/Script/UMG.Default__WidgetBlueprintLibrary:Create(World, Class, Owner)`;
  - on the widget: `AddToViewport`, `SetPositionInViewport`, `SetAlignmentInViewport`, `SetVisibility(3)` and `RemoveFromParent`;
  - the font `/Game/UI/Fonts/SourceCodePro-SemiBold_Font.SourceCodePro-SemiBold_Font`;
  - `/Script/Returnal.Default__TouristHUD:HUDShowOverlayNotification(WorldContext, Message, Duration)`;
  - on the pawn: `HealthComponent:GetHealth()`, `GetMaxHealth()`, `Inventory:GetMoney()`, `ProficiencyComponent:GetLevel()` and `GetMaxLevel()`;
  - on `TouristGameplayStatics`: `GetGameplayTime`, `GetPlayerDeathCount(WorldContext, 0)` and `GetLocalPlayerRoomIndex`;
  - `TouristHelperLibrary:GetRoomNameByIndex`;
  - the hooks `/Script/Returnal.TouristHUD:BiomeStateChanged(Biome, NewBiomeState)`, `/Script/Returnal.TouristHUD:GameplayStarted` and `/Script/Returnal.TouristPlayerState:MulticastRecordLastCharacterDeath`.
- **UE4SS** (its 4.0.0 `Types.lua`): `FText(Text)`, `Key.F6`, `RegisterKeyBind(Key, Callback)` and `ExecuteWithDelay(ms, Callback)`.
- **The only file SpeedrunKit writes** is `Mods/SpeedrunKit/state/timer.lua`, and only at a fresh cycle and at each split.
- **Minimal** shows lines 1, 2, 4 and 12; **extended** shows all sixteen. The settings default to key `"F6"`, start `"none"`, corner `"top-left"`, size 14 and refresh 250 ms.

## Review Focus

1. **The widget vanishes** at a biome load, a restart or a resume, when the viewport is cleared. The next refresh must make one new widget, never two at once, and must not error on the stale one. Pinned in Task 3, step 3, and checked in Task 4 (T4).
2. **No player:** the title, menus, cinematics, the house sequences. Every pawn read shows `-`, the loop goes on, and nothing is logged on every tick. Pinned in Task 1's checks (an empty snapshot) and Task 3, step 2 (every read in `pcall`), and checked in Task 4.
3. **A stale or broken `state/timer.lua`:** missing, cut short, not Lua, or from another cycle. The timer shows `-` until a fresh cycle, never an error and never a wrong time. Pinned in Task 1's timer checks.
4. **F6 pressed in a menu, with the console open, or during a load.** The mode changes and the widget follows when it can, and the game's input is never taken (`HitTestInvisible`). Checked in Task 4 (T1, T5).
5. **Wrong settings,** such as `refresh_ms = 0`, `size = "big"` or an unknown key. Each is clamped or defaulted, with a warning in `srk_status`, and never a 0 ms loop. Pinned in Task 1's settings checks.

---

### Task 1: `srk_overlay.lua`, pure

**Files:**
- Create: `SpeedrunKit/Scripts/srk_overlay.lua`
- Modify: `SpeedrunKit/Scripts/srk_tests.lua`: an `overlay` block, and the signature `function(Core, Print, Sets, Seeds, Layouts, Overlay)`.

**Interfaces:**
- Produces `Overlay`, with no UE4SS call:
  - `Overlay.MODES = { "none", "minimal", "extended" }`; `Overlay.NextMode(Mode) -> string`. An unknown mode goes to `"none"`.
  - `Overlay.FormatTime(Seconds) -> string`: `HH:MM:SS.t`, tenths cut, not rounded. Hours are not capped at 24. `nil` or a negative number gives `"-"`.
  - `Overlay.Fingerprint(Text) -> string`: FNV-1a, 32 bits, as 8 lowercase hex digits.
  - `Overlay.Levels(Level, Max) -> { next = 5 | 15 | 25 | nil, improved = { a, b }, shop = c }`. Every level is capped at `Max`.
  - `Overlay.Compose(Mode, Snap) -> string`: the lines joined with `"\n"`. `"none"` gives `""`.
  - `Overlay.SaveTimer(Timer) -> string` and `Overlay.LoadTimer(Text) -> Timer | nil`.
    - `Timer` is `{ start = <unix seconds, fractional>, splits = { { biome = <name>, at = <seconds since start> }, ... } }`.
    - `LoadTimer` runs the text with `load(Text, "timer", "t", {})`, and gives nil for anything else.
  - `Overlay.Settings(Raw) -> Settings, Warnings`: key, start, corner, size and refresh_ms.
    - `size` is clamped to 8–48, and `refresh_ms` to 100–2000.
    - The key stays a string; `main.lua` checks it against UE4SS's `Key` table.
- **The lines** (`Snap` fields → text; a missing field shows `-`):

  | # | Text |
  |---|---|
  | 1 | `SpeedrunKit <version> · <set> · <fingerprint, first 6>` |
  | 2 | `<state>`: `rules on`, `rules off`, `left to the game (daily challenge)`, or `left to the game (Tower)` |
  | 3 | `warnings <n>` |
  | 4 | `layout <layout>`, for example `layout Overgrown Ruins 000000000000/x2x/1011824799 (forced)` |
  | 5 | two lines, `next act 1: <name> <seed or random>, …` for the first three biomes and `next act 2: …` for the last three |
  | 6 | `loaded in <loadTime with one decimal> s` |
  | 7 | `weapon <weapon>` |
  | 8 | `last roll <lastRoll>` |
  | 9 | `level <L> (next tier at <next>) · improved <a>-<b> · shop <c>`, and `(all tiers)` once `next` is nil |
  | 10 | `integrity <hp>/<maxHp> · obolites <obolites>` |
  | 11 | `room <roomIndex> <roomName>` |
  | 12 | `run <FormatTime(rta)> · <split.biome> <FormatTime(split.at)>` |
  | 13 | `cycle <FormatTime(cycleTime)>` |
  | 14 | `fps <fps, whole>` |
  | 15 | `deaths <deathsSession> (profile <deathsProfile>) · cycles <cycles> · loads <loads> · rolls <rollsApplied>` |
  | 16 | `hooks <the registered ones, space-separated> · problems <problems>` |

  Minimal is lines 1, 2, 4 and 12; extended is all of them, in order.

- [ ] **Step 1: Write the failing checks** in an `overlay` block, run when `Overlay` is given:

  ```lua
  Check("overlay: modes", Overlay.NextMode("none") == "minimal" and Overlay.NextMode("minimal") == "extended"
      and Overlay.NextMode("extended") == "none" and Overlay.NextMode("x") == "none")
  Check("overlay: times", Overlay.FormatTime(0) == "00:00:00.0" and Overlay.FormatTime(59.95) == "00:00:59.9"
      and Overlay.FormatTime(3600) == "01:00:00.0" and Overlay.FormatTime(90000) == "25:00:00.0"
      and Overlay.FormatTime(nil) == "-" and Overlay.FormatTime(-1) == "-")
  Check("overlay: fingerprint", Overlay.Fingerprint("") == "811c9dc5" and Overlay.Fingerprint("a") == "e40c292c"
      and Overlay.Fingerprint("foobar") == "bf9cf968")
  local L = Overlay.Levels(4, 30)
  Check("overlay: levels at 4", L.next == 5 and L.improved[1] == 5 and L.improved[2] == 6 and L.shop == 7)
  Check("overlay: levels at the edges", Overlay.Levels(5, 30).next == 15 and Overlay.Levels(14, 30).next == 15
      and Overlay.Levels(15, 30).next == 25 and Overlay.Levels(25, 30).next == nil
      and Overlay.Levels(29, 30).improved[2] == 30 and Overlay.Levels(29, 30).shop == 30)
  local Full = { version = "0.3.0", set = "glitchless", fingerprint = "3fa9c1d2", state = "rules on",
      layout = "Overgrown Ruins 000000000000/x2x/1011824799 (forced)", rta = 754.25,
      split = { biome = "Crimson Wastes", at = 662.1 } }
  Check("overlay: minimal", Overlay.Compose("minimal", Full) == "SpeedrunKit 0.3.0 · glitchless · 3fa9c1\nrules on\n"
      .. "layout Overgrown Ruins 000000000000/x2x/1011824799 (forced)\nrun 00:12:34.2 · Crimson Wastes 00:11:02.1")
  Check("overlay: minimal, nothing known", Overlay.Compose("minimal", {}) == "SpeedrunKit - · - · -\n-\nlayout -\nrun - · - -")
  Check("overlay: none", Overlay.Compose("none", Full) == "")
  local Ext = Overlay.Compose("extended", Full)
  local Count = select(2, Ext:gsub("\n", "\n")) + 1
  Check("overlay: extended has seventeen lines", Count == 17, Count) -- line 5 is two lines
  Check("overlay: extended keeps the order", Ext:find("^SpeedrunKit") ~= nil and Ext:find("\nhooks ", 1, true) ~= nil)
  -- the timer's state
  local T = { start = 1766500000.25, splits = { { biome = "Crimson Wastes", at = 662.1 } } }
  local Back = Overlay.LoadTimer(Overlay.SaveTimer(T))
  Check("overlay: timer round trip", Back ~= nil and Back.start == T.start and Back.splits[1].biome == "Crimson Wastes"
      and Back.splits[1].at == 662.1)
  Check("overlay: timer, broken files", Overlay.LoadTimer("") == nil and Overlay.LoadTimer("return 5") == nil
      and Overlay.LoadTimer("return {") == nil and Overlay.LoadTimer("os.exit()") == nil)
  -- settings
  local S, W = Overlay.Settings({ refresh_ms = 0, size = "big", corner = "middle", start = "loud" })
  Check("overlay: settings clamped", S.refresh_ms == 100 and S.size == 14 and S.corner == "top-left"
      and S.start == "none" and S.key == "F6" and #W == 4, #W)
  S, W = Overlay.Settings(nil)
  Check("overlay: settings default", S.refresh_ms == 250 and S.size == 14 and #W == 0)
  ```

- [ ] **Step 2: Structure check** of `srk_tests.lua`. Expected: `OK`. The checks run in game in Task 4.
- [ ] **Step 3: Implement `Scripts/srk_overlay.lua`.**
  - FNV-1a 32: start at `0x811c9dc5`; for each byte, xor it in, multiply by `0x01000193`, and keep `& 0xffffffff`.
  - `LoadTimer` checks the shape: `start` is a number, and `splits` is a list of `{ biome = string, at = number }`.
- [ ] **Step 4: Structure check and declaration-order scan** of both files. Expected: `OK`, and none.
- [ ] **Step 5: Commit**: `feat(SpeedrunKit): srk_overlay composes the overlay's lines, the timer's state and its settings`.

### Task 2: Records of every load, roll, death and cycle, and the run timer

**Files:**
- Modify: `SpeedrunKit/Scripts/main.lua`:
  - `AfterRoll` (line 899);
  - the `OnBiomeChanged` registration in `RegisterLayoutHooks` (line 948);
  - new hooks, next to it;
  - a new "Overlay records" section above `Prepare`.
- Create: `SpeedrunKit/state/README.txt`. It holds the folder in the zip, and says what `timer.lua` is.

**Interfaces:**
- Consumes `Overlay.SaveTimer` and `LoadTimer` (Task 1), and 0.2.0's `Seeds.BiomeOfId` and `LayoutStatus`.
- Produces `Ov = { lastLoad, loadTime, lastRoll, deathsSession, cycles, loads, timer, enteredAt, hooks = {} }`, read by Task 3. Its pieces:
  - `Ov.lastLoad` is the line-4 text: the biome name, then the status's folder, variant and seed, then the source. The source is 0.2.0's watch outcome when the watch decided that load, else `the game's own`.
  - `Ov.loadTime` is in seconds.
  - `Ov.lastRoll` is the line-8 text, ending `(rules)`, `(the game's own)` or `(left alone: …)`.
  - `Ov.timer` is the loaded or new `Timer`.
  - `WallNow() -> seconds`: `KismetMathLibrary` `UtcNow`, then `ToUnixTimestamp` plus `GetMillisecond / 1000`, falling back to `os.time()`. The CDO is `/Script/Engine.Default__KismetMathLibrary`.

- [ ] **Step 1: Write the checks first.** In the `overlay` block, a check that `Overlay.LoadTimer(Overlay.SaveTimer({ start = 1, splits = {} })).start == 1`. Everything else here is glue, checked in game (Task 4).
- [ ] **Step 2: Implement:**
  - **`AfterRoll`** describes every roll into `Ov.lastRoll` before its `if not Pending` return, with the tag. It still logs only the rolls the rules applied.
  - **The `OnBiomeChanged` callback** also calls `OverlayOnBiomeChanged(Id)`, whatever `Layout.norm` is:
    - it stamps `Ov.enteredAt[Id] = WallNow()`;
    - for one of the six biomes, it adds a split to `Ov.timer` and writes the file. A fresh cycle's first biome is entered before `GameplayStarted` resets the timer, so it leaves no split.
  - **Three new hooks,** each in `pcall` and registered like the layout hook:
    - `BiomeStateChanged`: on state 2 (Running), it sets `Ov.lastLoad`, sets `Ov.loadTime` (now minus `enteredAt`), and adds 1 to `Ov.loads`;
    - `GameplayStarted`: if `GetGameplayTime < 1`, it adds 1 to `Ov.cycles`, starts a new timer at `WallNow()` with no splits, and writes the file;
    - `MulticastRecordLastCharacterDeath`: it adds 1 to `Ov.deathsSession`.
  - **The file:** `state/timer.lua` under `ModFolder()`, written with `io.open(Path, "w")` and read once at start-up into `Ov.timer`. Without `io` it logs once, and the timer runs only from the next fresh cycle.
- [ ] **Step 3: Structure check and declaration-order scan** of `main.lua`. Expected: `OK`, and none.
- [ ] **Step 4: Commit**: `feat(SpeedrunKit): records of every load, roll, death and fresh cycle, and a run timer that survives a relaunch`.

### Task 3: The widget, the loop, the key, and the README

**Files:**
- Modify: `SpeedrunKit/Scripts/main.lua`:
  - a new "Overlay" section;
  - `Status`, which gains a line on the overlay's mode, its widget and its hooks;
  - start-up, which reads the settings and registers the key.
- Modify: `SpeedrunKit/settings.lua` (the `overlay` table, commented), `SpeedrunKit/Scripts/srk_core.lua` (`VERSION = "0.3.0"`), `SpeedrunKit/Scripts/main.lua` (`SelfTest` passes `Overlay`), and `SpeedrunKit/README.md` (an "Overlay" section).

**Interfaces:**
- Consumes `Ov` (Task 2) and `Overlay.Compose`, `NextMode` and `Settings` (Task 1).
- Produces:
  - the mode cycle on the configured key;
  - `srk_status`'s `overlay: <mode>, widget <made | not yet>, hooks …` line;
  - `srk_overlay [none|minimal|extended]`, a console twin of the key.

- [ ] **Step 1: Settings and snapshot.**
  - Read `overlay` from `settings.lua` through `Overlay.Settings`. Check the key against UE4SS's `Key` table, falling back to `F6` with a warning.
  - **`Snapshot(Slow) -> Snap`** fills the table's fields, each read in its own `pcall`:
    - the pawn is `UEHelpers.GetPlayerController().Pawn`;
    - line 1's fingerprint hashes the file at `RulesPath`, read with `io.open`, on a set switch. Without `io`, it hashes `SetName` and `Core.VERSION`.
  - The slow fields (5, 7, 16) are read every fourth refresh and cached in between.
  - FPS: the frames between two refreshes, from `/Script/Engine.Default__KismetSystemLibrary:GetFrameCount()`, divided by the wall time between them. If that call isn't there, `1 / GameplayStatics:GetWorldDeltaSeconds(World)`.
- [ ] **Step 2: The widget.** `EnsureWidget()`:
  - it returns the widget if it is still valid;
  - otherwise it calls `RemoveFromParent` on the stale one (in `pcall`), then makes one new widget, with the class found by `StaticFindObject` only;
  - it gives up for this tick when the class or the player controller is missing;
  - it places the widget by the corner, from `WidgetLayoutLibrary:GetViewportSize(World)`, 16 px in from the edges;
  - it makes the widget `SetVisibility(3)`, HitTestInvisible, so it takes no input;
  - it sets the font, `SetFontFamily` with the Source Code Pro font if `StaticFindObject` finds it (else the widget's own) and `SetFontSize(S.size)`, and a shadow: `SetShadowOffset({ X = 1, Y = 1 })`, `SetShadowColorAndOpacity({ R = 0, G = 0, B = 0, A = 0.8 })`.
- [ ] **Step 3: The loop.** `RefreshOverlay(Mine, Tick)`:
  - it runs `ExecuteWithDelay(refresh_ms)` → `ExecuteInGameThread` only while the mode isn't none;
  - it builds the text with `Overlay.Compose(Mode, Snapshot(Tick % 4 == 0))`;
  - it calls `SetText(FText(Text))` only when the text changed;
  - a new mode bumps `Mine`, which ends the old loop.
- [ ] **Step 3b: Line breaks.** If the first in-game run shows only the first line, the fallback is one widget per line, stacked at the font size plus 4 px. Write it then: it is the spec's fallback, not now.
- [ ] **Step 4: The key.**
  - `RegisterKeyBind(Key[S.key], function() ExecuteInGameThread(CycleOverlay) end)`.
  - `CycleOverlay` sets the next mode, shows `HUDShowOverlayNotification(Controller, FText("SpeedrunKit overlay: " .. Mode), 1.5)`, and either starts the loop or removes the widget.
  - `srk_overlay` does the same with a named mode.
- [ ] **Step 5: README.**
  - An "Overlay" section: F6, the two modes, the sixteen lines, the settings, `state/timer.lua`, and that the timer is SpeedrunKit's own, not official.
  - The official fingerprints of `rules/glitched.lua` and `rules/glitchless.lua`, the first six hex digits of FNV-1a over each file's bytes, computed locally with a few lines of Python so a moderator can compare line 1.
  - Change "It writes no files" to "It writes one file, `state/timer.lua`, the run timer's state".
- [ ] **Step 6: Structure check and declaration-order scan** of every Lua file. Expected: `OK`, and none.
- [ ] **Step 7: Commit**: `feat(SpeedrunKit): the on-screen overlay, F6 cycling none, minimal and extended`.

### Task 4: Review, then install and test in game with the user

- [ ] **Step 1: A fresh reviewer** on the whole branch, with this plan's Review Focus. Fix the Critical and Important findings in one pass, and ledger the rest.
- [ ] **Step 2: Ask for the go-ahead with the exact list:**
  - back up the installed copy and `Saved_SRKTest/SaveGames`;
  - install from the branch, without `tools/`, `RESEARCH.md`, the designs or the plans, and with `rules = "glitchless"`;
  - a fresh baseline profile with the QGMLWY keys and the fullscreen lines (Global Constraints).
- [ ] **Step 3: The user's session.**
  - Start-up and `srk_selftest`: 0 failed.
  - T1: F6 cycles none, minimal, extended, none, with the notice each time.
  - T2: minimal shows lines 1, 2, 4 and 12, and extended shows all sixteen.
  - T3: the values move: integrity on damage, the room through a door, the timers and FPS.
  - T4: the overlay is still there after a biome change, a death, and a suspend-quit-relaunch. The run timer has gone on by the closed time, and the cycle time hasn't.
  - T5: no input is taken: aim, shoot, menus.
  - T6: the game feels the same with the overlay on as off.
- [ ] **Step 4: Read `UE4SS.log` and `state/timer.lua`.** Record the results in `RESEARCH.md` and `DESIGN-0.3.0.md`'s "To settle". Tell the RE session what held: the widget route, the pause behaviour, and whether Currency is Obolites.
- [ ] **Step 5: Release, on the user's OK:**
  - the zip;
  - the Nexus description, summary and changelog, as for 0.2.0;
  - the merge and the push, each when the user says so.
