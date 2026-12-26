# TowerCoop 0.10.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** TowerCoop 0.10.0, the design's "correctness" version:
- the partner's modifiers survive a leave;
- mismatched versions switch the co-op parts off;
- the Tower stats show by default;
- the host stops the parasite-room pedestals from re-rolling;
- the guest's PC logs Algos's weapons;
- each player chooses how the partner's suit looks;
- the docs give the tether's real distance.

**Architecture:**
- **Pure decisions** go in `TowerCoop/Scripts/tc_core.lua`, unit-tested in `TowerCoop/Scripts/tc_tests.lua`.
- **Game calls** go in `TowerCoop/Scripts/main.lua`, exercised by the simulator `tools/lua/tc-sim.lua` against the fake UE4SS in `tools/lua/fake/ue4ss.lua`.
- **Actors are noted at begin play** through the existing `RegisterBeginPlayPostHook` and the `KIND_OF` class-name table, never searched for.

**Tech Stack:** UE4SS 4.0.0 Lua (Lua 5.4) for Returnal, run on the game thread. Checks run in Docker (`compose.yaml`).

**Spec:** `DESIGN-towercoop-next.md`, section "0.10.0: correctness" and the RE facts it cites (RE-P077, RE-P080, RE-P081, RE-P085 in `research/reverse-engineering/priority/README.md` of returnal-save-editor).

## Global Constraints

- **Never on a timer:** no `FindAllOf`, `FindFirstOf`, or `StaticFindObject` of a path that may not be in memory (`Found.Lookup` and `Cdo` already limit lookups).
- **Game thread only:** all game calls run from the poll or a hook. Every game call is in `pcall` or `Attempt`.
- **No new top-level locals in `main.lua`:** its main chunk is near Lua's 200-local limit. New state goes into existing tables (`G`, `Found`, `Lifts`, `Keep`, `Down`, `Hello`). `docker compose run --rm locals` must pass.
- **No scores or records:** the mod writes no score, statistic, achievement or challenge field. A co-op climb never sends a score: the leaderboard stop stays on in every case, version mismatch included.
- **Logging:** every change the mod makes is logged with `Event` (both logs) or `Out` (this PC), and a repeated condition with `Once`.
- **Prose:** comments and README lines follow the repo's style, plain sentences that say what and why.
- **Version:** `Core.VERSION` becomes `"0.10.0"`.
- **The checks pass:**
  - `docker compose run --rm syntax`, `locals`, `luacheck` (no warning in `TowerCoop/`), `tc-tests`, `md-tests`;
  - `docker compose run --rm tc-sim guest|host|solo|gates`;
  - `python3 -I tools/check_mods_switch.py` (`ok TowerCoop`).
- **Shell:** `cat` and `ls` are aliased here. Use `/bin/cat` and `/bin/ls`.
- **Commits** carry no attribution lines. Merge `origin/main` before the push to `main`. Nothing goes into the game folder without the user's go-ahead.

## Review Focus

- **A modifier the partner really loses during play** (a parasite taken out by an extractor, a malfunction cleansed) still counts as removed. Only removals from a character that is leaving are ignored. The sim's existing check does this: `Curse_X` is removed while the partner plays, so 8 are kept, not 9. It must still pass (Task 1).
- **A mismatched partner who rejoins in the middle of a climb:** the mod's own follow goes off, so the game's own tether comes back in the Tower. Nobody is left without any pull. Tested in Task 2.
- **A pedestal whose item hasn't spawned yet** is never switched off. With two players, the overlap is its only way to spawn. Tested in Task 4.
- **A solo PC, or the guest's PC,** never touches a pedestal. Only the host's PC, in co-op, in the Tower. Tested in Task 4.
- **The suit setting before any world exists,** or with no controller, does nothing and doesn't error. It is applied at the first pawn restart and again at `redux_coop reload`. Tested in Task 6.

---

### Task 1: The partner's modifiers survive a leave

The fourth run's host log shows 9 modifiers kept at 01:46:05 and `moss back: 0 modifiers` at 01:47:04. When the partner leaves, the game removes the old character's modifiers. `HandleMetaModifierRemoved` fires for each one while the character still passes `StillIs`, and `NoteModifier` counts them all as real removals.

**Files:**
- Modify: `TowerCoop/Scripts/main.lua` (`NoteModifier`, about line 1969; `KeepTick`, about line 2072; `GiveBack`, about line 1982)
- Test: `tools/lua/tc-sim.lua` (host scenario, the loadout scene, about lines 1336–1450)

**Interfaces:**
- Produces: `Keep.Leaving(S, Owner) -> boolean`, true when `Owner` (the snapshot's character) is being destroyed (`Owner:IsActorBeingDestroyed()`), has no controller (`Owner:GetController()` not valid), or the snapshot's controller no longer `StillIs`.
- Produces: `S.modsAtTick`, a copy of `S.mods` taken by `KeepTick` at each 2 s check while the partner is present and `Keep.Leaving` is false. It is used only for the diagnostic line below, never given back.

- [ ] **Step 1: Make the sim's leave behave like the game's.** In the host scenario's drop (the block that sets `rawset(GuestPC, "__alive", false)` before the rejoin):
  - Before `rawset(Again, "__alive", false)`, give `Again` the method `IsActorBeingDestroyed` returning true.
  - Fire `HandleMetaModifierRemoved` on `Again.Inventory` once for each kept modifier: `Artefact_A`, `Artefact_B` twice, `Parasite_1` to `Parasite_5`.
  - Do it with `Again` still alive for `StillIs`, as in the game.
  - Then add this check after the existing "its modifiers come back":

```lua
Check("the removals during the leave are logged as not counted (0.10.0)",
    Logged("loadout: 8 removals from a character that is leaving, not counted") ~= nil)
```

- [ ] **Step 2: Run it and see it fail**

  Run: `docker compose run --rm tc-sim host`
  Expected: FAIL on the existing "its modifiers come back" and "at most four parasites", and on the new check. The give-back finds 0 modifiers, the fourth run's bug.

- [ ] **Step 3: Implement `Keep.Leaving(S, Owner)` and use it in `NoteModifier`.**
  - A negative `Delta` from a leaving character only adds to `S.leaveRemovals` (a count) and returns. Positive deltas are unchanged.
  - `KeepTick` takes `S.modsAtTick` while present and not leaving.
  - `GiveBack` logs `loadout: <n> removals from a character that is leaving, not counted` when `S.leaveRemovals` > 0.
  - `GiveBack` also logs `loadout: <names> counted as removed since the last check` when `S.modsAtTick` holds a name `S.mods` lacks. That line is for the next test's log, and gives nothing back.
  - Reset both after the give-back.

- [ ] **Step 4: Run and see it pass**

  Run: `docker compose run --rm tc-sim host`
  Expected: `tc-sim host: <n> passed, 0 failed`, the existing "the partner's loadout is kept … 8 modifiers" included.

- [ ] **Step 5: Commit**

```bash
git add TowerCoop/Scripts/main.lua tools/lua/tc-sim.lua
git commit -m "fix(TowerCoop): a leave no longer empties the partner's kept modifiers"
```

### Task 2: Versions must match

Today a different version in the partner's hello only logs `the two may not agree` (`main.lua`, the inbox handler, about line 2890).

**Files:**
- Modify: `TowerCoop/Scripts/tc_core.lua` (new `Core.MismatchOverrides`, next to `Core.ParseHello`)
- Modify: `TowerCoop/Scripts/main.lua` (the hello handler, `LoadSettings`, `GoNow`, `Lifts.GuestTick`, `Lifts.HostTick`, `Status`)
- Test: `TowerCoop/Scripts/tc_tests.lua`, `tools/lua/tc-sim.lua` (guest scenario)

**Interfaces:**
- Produces: `Core.MismatchOverrides() -> table`, the settings forced while the versions differ. With these, the game's own tether and door rule return:

```lua
{ follow = false, down_rescue_m = 0, ride_along = false, hold_rooms = false, gate_tether = false,
  door = false, client_triggers = "off", tether_off = false }
```

- Produces: `G.mismatch`, the partner's version string or `nil`. It lives in `G` because `LoadSettings` is defined before the `Hello` table and can't see it.
  - It is set when a parsed hello's version differs from `Core.VERSION`, or the hello can't be parsed.
  - It is cleared when the partner is gone (the existing "seen: the partner is gone") or a matching hello arrives.
- Consumes: `LoadSettings(Ar)`. After it sets `Set`, it applies `Core.MismatchOverrides()` over `Set` while `G.mismatch` is set. A reload keeps the overrides; clearing the mismatch calls `LoadSettings(nil)`.

- [ ] **Step 1: Write the failing unit test** in `tc_tests.lua`.

```lua
local O = Core.MismatchOverrides()
Check("mismatch: the follow, rescue, riding, holds, gate tethers, door and client triggers go off",
    O.follow == false and O.down_rescue_m == 0 and O.ride_along == false and O.hold_rooms == false
    and O.gate_tether == false and O.door == false and O.client_triggers == "off")
Check("mismatch: the game's own tether comes back", O.tether_off == false)
Check("mismatch: the leaderboard stop and the loadout are not touched", O.coop_scoring == nil and O.keep_loadout == nil)
```

- [ ] **Step 2: Write the failing sim check** in the guest scenario, in the Tower.
  - Make `EM = Elevator(9, { X = 95600, Y = 0, Z = 0 })` first, and let a poll switch its prompt off.
  - Then deliver a host hello `TowerCoop 0.9.9 as host; …` the way the scenario already delivers the host's lines (search it for `partner hello`), and run a poll.

```lua
Check("a partner on another version switches the co-op parts off (0.10.0)",
    Logged("the partner runs TowerCoop 0.9.9, this PC 0.10.0: the co-op parts are off until both run the same version") ~= nil)
Check("and the game's own tether is back in the Tower", Game())
Check("F3 then says why", (Fake.Command("redux_coop go") or {})[1]:find("versions differ", 1, true) ~= nil)
Check("the elevator prompts are the game's again", EM.Interactable.__local == true)
```

  `Game()` is the scene's existing check that the tether has the game's values. Afterwards, deliver a hello with this PC's own version and check that the co-op parts come back (`Logged("the partner runs TowerCoop 0.10.0 too: the co-op parts are on again")`), so the rest of the scenario runs as before.

- [ ] **Step 3: Run them and see them fail**

  Run: `docker compose run --rm tc-tests` and `docker compose run --rm tc-sim guest`
  Expected: FAIL (`Core.MismatchOverrides` is nil; no such log line).

- [ ] **Step 4: Implement it.**
  - **`Core.MismatchOverrides()`.**
  - **The hello handler:**
    - Sets `G.mismatch` and calls `LoadSettings(nil)`.
    - Logs with `Event`.
    - Shows the notice `TowerCoop versions differ (yours 0.10.0, partner's <v>): co-op parts off` with `Notify`.
  - **`LoadSettings`** applies the overrides.
  - **`GoNow`** answers `go: the versions differ (yours …, partner's …): the co-op parts are off`.
  - **The elevator parts:** `Lifts.GuestTick` (prompts off) and `Lifts.HostTick` (restarts) return while `G.mismatch` is set. `Lifts.GuestTick` gives back prompts it had switched off, as it does on leaving the Tower.
  - **The other guest-side fixes stay on,** since they're local and harmless: Algos shown and his doors, the portal, the black-screen fix, the panel, the logs.
  - **`Status`** gets one line `versions: this PC <v>, partner <v or "not heard yet">; co-op parts <on|off>`.

- [ ] **Step 5: Run and see it pass**

  Run: `docker compose run --rm tc-tests`, then `docker compose run --rm tc-sim guest`, then `host`, `solo`, `gates`
  Expected: 0 failed in each.

- [ ] **Step 6: Commit**

```bash
git add TowerCoop/Scripts/tc_core.lua TowerCoop/Scripts/main.lua TowerCoop/Scripts/tc_tests.lua tools/lua/tc-sim.lua
git commit -m "feat(TowerCoop): mismatched versions switch the co-op parts off"
```

### Task 3: The Tower stats show by default

**Files:**
- Modify: `TowerCoop/Scripts/tc_core.lua` (`Core.DEFAULTS.coop_scoring`, line 68)
- Modify: `TowerCoop/settings.lua:83` and its comment
- Modify: `TowerCoop/README.md` (every sentence that calls `"none"` the default: the intro list, "Before you play", the settings table, "Off the leaderboard")
- Modify: `tools/lua/tc-sim.lua` (lines 37, 649–655, 1129–1130, 1520–1521: the `EditSettings` calls that switch between `"none"` and `"display"`)
- Test: `TowerCoop/Scripts/tc_tests.lua`

**Interfaces:**
- Produces: `Core.DEFAULTS.coop_scoring == "display"`.

- [ ] **Step 1: Write the failing unit test**

```lua
Check("the Tower stats show by default (0.10.0)", Core.Settings(nil).coop_scoring == "display")
Check("digest says scoring=display", Core.SettingsDigest(Core.Settings(nil)):find("scoring=display", 1, true) ~= nil)
```

- [ ] **Step 2: Run it and see it fail**

  Run: `docker compose run --rm tc-tests`
  Expected: FAIL on both.

- [ ] **Step 3: Implement it.**
  - Change the default in `tc_core.lua` and `settings.lua`.
  - Turn each sim `EditSettings('coop_scoring = "none"', 'coop_scoring = "display"')` into its reverse where the scene tests `"none"`, and drop the edits that only set `"display"`.
  - Every existing scoring check keeps its meaning.

- [ ] **Step 4: Run and see it pass**

  Run: `docker compose run --rm tc-tests`, `docker compose run --rm md-tests`, and the four `tc-sim` scenarios
  Expected: 0 failed in each.

- [ ] **Step 5: Commit**

```bash
git add TowerCoop/Scripts/tc_core.lua TowerCoop/settings.lua TowerCoop/README.md TowerCoop/Scripts/tc_tests.lua tools/lua/tc-sim.lua
git commit -m "feat(TowerCoop): the Tower stats show in co-op by default; nothing is sent"
```

### Task 4: The parasite-room pedestals stop re-rolling

RE-P081: in co-op, in the Tower, on the host's PC only, an item pedestal draws a new item at every begin overlap with its 2 m high `Box_Trigger`.

**Files:**
- Modify: `TowerCoop/Scripts/main.lua` (`KIND_OF` near line 1015; a new `Lifts.PedestalTick(Now, Other)` called from the poll after `Lifts.HostTick`; `Status`)
- Modify: `TowerCoop/Scripts/tc_core.lua` (`DEFAULTS` and `SPECS`: `pedestal_fix = true`, `pedestal_log = false`, both booleans)
- Modify: `TowerCoop/settings.lua`, `TowerCoop/README.md` (settings table; "How it works")
- Test: `tools/lua/tc-sim.lua` (host and guest scenarios), `TowerCoop/Scripts/tc_tests.lua` (defaults)

**Interfaces:**
- Produces: kind `"pedestal"` in `KIND_OF`, for `BP_ItemBox_C`, `BP_ItemBox_CursesL_C`, `BP_ItemBox_CursesR_C` and `BP_ItemBox_Freebie_C`.
- Produces: `Lifts.PedestalTick(Now, Other)`. It runs only when `G.role == "host"`, `G.inTower`, `Valid(Other)` (a partner is here) and `Set.pedestal_fix`. `InCoopNow` and `Board` are defined after `Lifts`, so they can't be used here.
  - For each noted pedestal whose `ItemSpawned` is true and whose record has no `off` mark, it calls `Box_Trigger:SetGenerateOverlapEvents(false)`.
  - It marks the record and logs `pedestal: <name> keeps its item (<SpawnedItem's class>): its trigger no longer re-rolls on a landing`.
  - With `Set.pedestal_log`, once a second, it logs `pedestal: <name> spawned <ItemSpawned> collected <ItemCollected> item <SpawnedItem full name>` for each noted pedestal.

- [ ] **Step 1: Write the failing sim checks**, in the host scenario in the Tower with a partner.
  - Make `P = Fake.Class("BP_ItemBox_CursesL_C", nil, {}).Make(nil)` with `P.Box_Trigger = Obj("BoxComponent", nil, { SetGenerateOverlapEvents = function(Self, On) Self.__overlaps = On end })`, `P.ItemSpawned = false`.
  - Call `BeginPlay(P)`, then `Fake.Run(0.5)`.

```lua
Check("a pedestal with no item yet is left alone (0.10.0)", P.Box_Trigger.__overlaps == nil)
P.ItemSpawned, P.SpawnedItem = true, Obj("BP_Col_Parasite_C")
Fake.Run(0.5)
Check("once its item is there, its trigger stops re-rolling", P.Box_Trigger.__overlaps == false
    and Logged("pedestal: BP_ItemBox_CursesL_C") ~= nil)
Fake.Run(2)
Check("once", Count("its trigger no longer re-rolls") == 1)
```

  In the guest scenario, the same pedestal with `ItemSpawned` true:

```lua
Check("the guest's PC never touches a pedestal", P2.Box_Trigger.__overlaps == nil)
```

  In the solo scenario, the same:

```lua
Check("alone, the pedestal is the game's", P3.Box_Trigger.__overlaps == nil)
```

- [ ] **Step 2: Run them and see them fail**

  Run: `docker compose run --rm tc-sim host`
  Expected: FAIL on "once its item is there".

- [ ] **Step 3: Implement it.** Add the `KIND_OF` entries, the two settings and `Lifts.PedestalTick`. The status line is `pedestals: <n> noted, <m> kept their item`. No search: only noted pedestals, through `Found.Each("pedestal", …)`.

- [ ] **Step 4: Run and see it pass**

  Run: the four `tc-sim` scenarios and `docker compose run --rm tc-tests`
  Expected: 0 failed.

- [ ] **Step 5: Commit**

```bash
git add TowerCoop/Scripts/main.lua TowerCoop/Scripts/tc_core.lua TowerCoop/Scripts/tc_tests.lua TowerCoop/settings.lua TowerCoop/README.md tools/lua/tc-sim.lua
git commit -m "fix(TowerCoop): the host stops the Tower's pedestals re-rolling at every jump in co-op"
```

### Task 5: Algos's weapons, logged on the guest's PC

RE-P077: every PC runs Algos's attacks itself. A weapon copy whose begin play comes before its boss copy hides itself for good. The guest saw Algos but none of his attacks.

**Files:**
- Modify: `TowerCoop/Scripts/main.lua` (`KIND_OF`; a new `Lifts.WeaponTick(Now)` called right after `Lifts.BossTick`; the hook on `ShootBurst`, registered on first need)
- Modify: `TowerCoop/Scripts/tc_core.lua` (`boss_weapon_log = true`, `boss_weapon_fix = false`, booleans)
- Modify: `TowerCoop/settings.lua`, `TowerCoop/README.md`
- Test: `tools/lua/tc-sim.lua` (guest scenario, the Algos scene, about lines 777–835)

**Interfaces:**
- Produces: kind `"bossweapon"` in `KIND_OF`, for `BPW_TTBoss_GunWeapon_C` and `BPW_TTBoss_BeamWeapon_C`.
- Produces: `Lifts.WeaponTick(Now)`.
  - It runs on the guest's PC, in the Tower, with `Set.boss_weapon_log`, while a noted boss is alive.
  - For each noted weapon, it reads these fields: `GetOwner()` full name, `GetAttachParentActor()` full name, `bHidden`, `bIsFiring`, `bLocalIsFiring`, `FiringSeed`.
  - It logs `boss weapon: <name> owner <…> parent <…> hidden <…> firing <…>/<…> seed <…>` when any of them changes from the last poll.
  - It logs `boss weapon: <name> fired <n> bursts` at the fight's end.
- **The `ShootBurst` hook:**
  - It is registered once, at the first boss weapon noted.
  - The path is taken from that weapon's class chain, not looked up: walk `GetClass()` and `GetSuperStruct()` up to the class whose `GetFName()` is `BPW_GunEnemyWeapon_C`, take the path from its full name (the part after the first space), then append `:ShootBurst`.
  - If no such class is found, log once and go without the hook.
  - It counts bursts per weapon name.
- **With `Set.boss_weapon_fix`:**
  - It calls `SetActorHiddenInGame(false)` once on each noted weapon whose `bHidden` is true while its boss is shown.
  - It calls `BP_TTBoss_TiltComponent:Start()` once per fight on the boss.
  - Both are logged.
  - It never calls a firing function.

- [ ] **Step 1: Write the failing sim checks** in the guest's Algos scene.
  - Make `Gun = Fake.Class("BPW_TTBoss_GunWeapon_C", nil, { GetOwner = function(Self) return Self.__owner end, SetActorHiddenInGame = function(Self, H) Self.bHidden = H end }).Make(nil)`.
  - Set `Gun.__owner, Gun.bHidden, Gun.bIsFiring = nil, true, false`.
  - Call `BeginPlay(Gun)` before the fight starts.

```lua
Check("Algos's weapon is logged on the guest's PC as it changes (0.10.0)",
    Logged("boss weapon: BPW_TTBoss_GunWeapon_C") ~= nil and Logged("hidden true") ~= nil)
Gun.bIsFiring = true
Fake.Run(0.5)
Check("a change is logged again", Count("boss weapon: BPW_TTBoss_GunWeapon_C") == 2)
Check("without boss_weapon_fix a hidden copy stays hidden", Gun.bHidden == true)
```

  Then switch it on: `EditSettings("boss_weapon_fix = false", "boss_weapon_fix = true")` and `Fake.Command("redux_coop reload")`.

```lua
Check("with boss_weapon_fix a hidden copy is shown once", Gun.bHidden == false
    and Logged("boss weapon: BPW_TTBoss_GunWeapon_C shown on this PC") ~= nil)
```

- [ ] **Step 2: Run them and see them fail**

  Run: `docker compose run --rm tc-sim guest`
  Expected: FAIL on the first check.

- [ ] **Step 3: Implement it** as described in the Interfaces. Not on the host's PC: its copies are the deciding ones and need no log.

- [ ] **Step 4: Run and see it pass**

  Run: the four `tc-sim` scenarios and `docker compose run --rm tc-tests`
  Expected: 0 failed.

- [ ] **Step 5: Commit**

```bash
git add TowerCoop/Scripts/main.lua TowerCoop/Scripts/tc_core.lua TowerCoop/settings.lua TowerCoop/README.md tools/lua/tc-sim.lua
git commit -m "feat(TowerCoop): the guest's PC logs Algos's weapons, and can show hidden copies"
```

### Task 6: The partner's suit

RE-P080: each PC reads `Returnal.Player.RemotePlayerSuitType` once, when the partner's character is set up there. The values:
- 0: the Blueprint's default suit;
- 1: `Default_Remote`;
- 2: the game's own default, the remote form of the partner's suit;
- 3: the partner's suit as worn.

**Files:**
- Modify: `TowerCoop/Scripts/tc_core.lua` (`partner_suit = 2`; spec `{ kind = "number", min = 0, max = 3 }`, whole numbers only)
- Modify: `TowerCoop/Scripts/main.lua` (a new `G.ApplySuit(Ar)`; called at the first pawn restart, in the `ClientRestart` hook's start path, and at `redux_coop reload`)
- Modify: `TowerCoop/settings.lua`, `TowerCoop/README.md`
- Test: `TowerCoop/Scripts/tc_tests.lua`, `tools/lua/tc-sim.lua` (guest and host)

**Interfaces:**
- Produces: `G.ApplySuit(Ar) -> boolean`.
  - It runs `Cdo(PATH.kismet):ExecuteConsoleCommand(PC, "Returnal.Player.RemotePlayerSuitType " .. Set.partner_suit, PC)` with `PC = G.pc`. This is the same console route CrossoverTweaks uses.
  - It logs `suit: the partner is shown in suit <n> (<words>) from their next set-up on this PC`.
  - Without a `G.pc` it returns false and logs nothing.
  - It never calls `StartSwitchSuit`.

- [ ] **Step 1: Write the failing unit tests**

```lua
Check("the partner's suit defaults to the game's own (0.10.0)", Core.Settings(nil).partner_suit == 2)
local S, W = Core.Settings({ partner_suit = 7 })
Check("a suit out of range falls back to 2, with a warning", S.partner_suit == 2 and #W == 1)
S, W = Core.Settings({ partner_suit = 1.5 })
Check("a suit that isn't a whole number falls back to 2, with a warning", S.partner_suit == 2 and #W == 1)
```

  The whole-number test needs a small addition to `Core.Settings` for this one spec, or a new spec kind `"whole"`, whichever is smaller.

- [ ] **Step 2: Write the failing sim check.**
  - Give the fake `KismetSystemLibrary` an `ExecuteConsoleCommand` that records the command in `W.console`.
  - After the first `ClientRestart`:

```lua
Check("the partner's suit is set at start", W.console[#W.console] == "Returnal.Player.RemotePlayerSuitType 2"
    and Logged("suit: the partner is shown in suit 2") ~= nil)
EditSettings("partner_suit = 2", "partner_suit = 3")
Fake.Command("redux_coop reload")
Check("and again at reload", W.console[#W.console] == "Returnal.Player.RemotePlayerSuitType 3")
```

- [ ] **Step 3: Run them and see them fail**

  Run: `docker compose run --rm tc-tests` and `docker compose run --rm tc-sim guest`
  Expected: FAIL.

- [ ] **Step 4: Implement it** as described in the Interfaces.

- [ ] **Step 5: Run and see it pass**

  Run: `docker compose run --rm tc-tests` and the four `tc-sim` scenarios
  Expected: 0 failed.

- [ ] **Step 6: Commit**

```bash
git add TowerCoop/Scripts/tc_core.lua TowerCoop/Scripts/main.lua TowerCoop/Scripts/tc_tests.lua TowerCoop/settings.lua TowerCoop/README.md tools/lua/tc-sim.lua
git commit -m "feat(TowerCoop): each PC chooses how the partner's suit looks"
```

### Task 7: The tether's distance in the docs, the version, and the release

**Files:**
- Modify: `TowerCoop/README.md` (every "130 m" about the game's tether; the version line; the install step's `0.10.0 loaded`; the test steps' version; a `0.10.0` changelog entry listing Tasks 1–6; the next two-player run's steps from the design's "Tests")
- Modify: `TowerCoop/settings.lua:6` (the tether comment)
- Modify: `TowerCoop/Scripts/tc_core.lua` (`Core.VERSION = "0.10.0"`)
- Modify: `TowerCoop/Scripts/main.lua` (the header's version line)

**Interfaces:**
- Consumes: everything above.

- [ ] **Step 1: Bump the version and find the stale strings.** Set `Core.VERSION = "0.10.0"`.

  Run: `grep -n "0\.9\.9" TowerCoop/README.md TowerCoop/Scripts/main.lua`
  Expected: each hit is either a changelog line about 0.9.9 or a line to bring to 0.10.0. Update the latter: the version line, `[TowerCoop] 0.10.0 loaded`, the test steps' hello and the header.

- [ ] **Step 2: Correct the distance.** The game's tether pulls past 260 m in a straight line or 100 m in height, and warns at 200 m or 75 m (RE-P085). Fix every place that says 130 m about the pull.

  Run: `grep -n "130 m" TowerCoop/README.md TowerCoop/settings.lua TowerCoop/Scripts/*.lua`
  Expected: no line left about the tether's pull.

- [ ] **Step 3: Write the changelog entry and the test steps.** The two-player run checks:
  - a leave and rejoin with modifiers;
  - a jump on a pedestal in the Curses choice room, with `pedestal_log` on;
  - Algos's fight with the weapon log;
  - the guest shooting Algos alone, to see whether his health falls;
  - a version mismatch on purpose;
  - the partner's suit at 3.

- [ ] **Step 4: Run every check**

  Run: `docker compose run --rm syntax`, `locals`, `luacheck`, `tc-tests`, `md-tests`, `tc-sim guest`, `tc-sim host`, `tc-sim solo`, `tc-sim gates`, and `python3 -I tools/check_mods_switch.py`
  Expected:
  - 0 failed in each;
  - luacheck lists no file under `TowerCoop/`;
  - `ok TowerCoop`.

- [ ] **Step 5: Commit, merge, push**

```bash
git add TowerCoop
git commit -m "feat(TowerCoop): 0.10.0"
git fetch origin main && git merge --no-edit origin/main
git push origin HEAD:main
```

- [ ] **Step 6: Hand over.**
  - Build the zip `Redux-Tower-Co-Op-0.10.0.zip` as for 0.9.6: README, `settings.lua`, `enabled.txt.off`, `logs/README.txt`, `Scripts/main.lua`, `Scripts/tc_core.lua`, `Scripts/mods_switch.lua`.
  - Write the Nexus description and changelog.
  - Send the zip and texts with `SendUserFile`.
  - Ask the user before installing into the game: the game must be closed, and the installed folder backed up first.
