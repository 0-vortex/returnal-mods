# AtropianBlade plan 1: the pure core and the probe, implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a first build of AtropianBlade that changes nothing by itself: its pure logic with a self-test, and a probe that logs how a swing runs and tries, one command at a time, each game call the design rests on. The user runs it once, as the design's check 1.

**Architecture:**
- `ab_core.lua` holds the logic that needs no game: the settings, the numbers behind the levels, the angles and patterns, and the repair rule. `ab_tests.lua` holds its checks, run in game by `blade test`.
- `main.lua` is the frame: it loads the modules, finds the player's objects, guards the Tower and the daily challenge, and owns the `blade` console command.
- `ab_probe.lua` is the probe: hooks that only log, and `blade probe …` commands that each make one write or one call.

**Tech Stack:** UE4SS 4.0.0 Lua (Lua 5.4).

**Spec:** [`DESIGN.md`](DESIGN.md). Its facts are RE-149 to RE-160 in returnal-save-editor's `research/reverse-engineering/README.md`, all read in code and untested.

**Why this plan stops at the probe.** Which game calls work from UE4SS decides how the upgrades are built: hooks or a timer, the ability or the blade's own start call, the exact shape of each argument. So the upgrades get their plans after check 1 ("After check 1", at the end).

## Global Constraints

- **UE4SS 4.0.0 Lua, reflected names only.** Its API is in `.claude/tmp/2026-12-23-speedrunkit-seeds/ue4ss-Types-4.0.0.lua`:
  - `RegisterHook(Path, Before, After)`, whose callbacks get `RemoteUnrealParam`s (read with `:get()`);
  - `RegisterConsoleCommandHandler(Name, function(FullCommand, Parameters, Ar) … return true end)`;
  - `StaticFindObject`, `FindFirstOf`, `ExecuteInGameThread(F, EGameThreadMethod.EngineTick)`, `LoopInGameThreadWithDelay(Ms, F)`, `CancelDelayedAction(Handle)`;
  - `UStruct:ForEachFunction`, `UStruct:ForEachProperty`, `Property:GetFName()`, `Property:GetClass():GetFName()`;
  - `FName(Text)` and `FText(Text)`.
- **No Lua runtime here, and no third-party installs.** A task's local check is `.claude/tmp/2026-12-24-atropian-blade/check.sh FILE…` (Task 1 makes it): balanced structure, then no top-level local used above its declaration. The checks of `ab_tests.lua` run in game, in check 1.
- **The probe changes nothing by itself.** A hook only logs. A write or a call to the game happens only inside a `blade probe …` command the user typed, or inside a state such a command switched on.
- **Nothing in the Tower or a daily challenge.** Every probe command refuses there, and every switched-on state does nothing there: Tower biomes 13 and 14; `TouristGameplayStatics:IsChallengeMode`; `SocialChallengeManager:IsChallengeModeActive`; and the rest of the session after `SocialChallengeManager:StartChallenge` (RE-076). An answer that can't be read counts as "in a challenge".
- **Never write a shared asset:** no attack asset (`UMeleeAttack`), no animation asset (RE-153). The probe writes only the blade actor, the player's own components, the character's and the controller's rotation, and the rate of a playing animation.
- **Never read a value of an unknown type.** Reading a property UE4SS can't convert can crash the game past `pcall` (the design's UE4SS cautions). Read only numbers, booleans, names, vectors, rotators and objects, by names this plan gives. The lister prints names and types, never values.
- **Every game call sits in `pcall`,** and logs a line that starts `about to` before it runs, so a crash leaves its cause as the last line of `UE4SS.log`.
- **Hooks are registered in `pcall`,** one by one, at start-up and again at each `PlayerController:ClientRestart` until they are in: the game's classes may not exist when UE4SS starts mods (as in SpeedrunKit and TheiaFight).
- **Log lines** start with `[AtropianBlade]`. Console answers go to the command's output device and to the log, as SpeedrunKit's `Out(Ar, Message)` does.
- **Commit only `AtropianBlade/`,** with no attribution lines. Nothing is pushed.
- **Nothing goes into the game or save folders** in this plan. The install for check 1 needs the user's go-ahead, with the game closed, after a backup, and agreed with the SpeedrunKit session (`local_fcfeffc4-ad40-4e6d-9886-00062c158cff`), since only one session changes game files at a time.
- **The game's names** (the finding that gives each):
  - the player's blade: `PlayerCharacter.CurrentMeleeWeapon`, class `BP_SubWeapon_PlasmaBlade_Simple_C`, native `/Script/Returnal.MeleeWeaponBase` (RE-149);
  - on the blade: `CoolDown`, `CoolDownRemaining`, `MaxAirAttacksPerFlight`, `bUseTimeDilations`, `bInterruptByComboButton`, `MaxElevationForGroundTargets`, `MaxHeightDifferenceForAirTargets`, and the attack sets `AttackSetIdle`, `AttackSetMoving`, `AttackSetAir` plus the adrenaline ones, each with `TargetingMaxAngleHorizontal` (RE-152, RE-153, RE-158, RE-160, RE-161);
  - the blade's functions: `MulticastStartMelee`, `MulticastDoMeleeAttack`, `MulticastEndMelee`, `OnNotifyBeginReceived`, `OnNotifyEndReceived`, `OnMontageBlendingOut`; the notify names `MeleeDamageWindow` and `MeleeAllowExit` (RE-149 and the answers note's A1 and A7);
  - the ability: class `/Game/Gameplay/Abilities/GA_Melee.GA_Melee_C`, native `/Script/Returnal.GameplayAbility_Melee` with `MeleeEnded` and `MeleeCooldownEnded` (RE-149);
  - the ability system: `PlayerCharacter.AbilitySystemComponent`, with `TryActivateAbilityByClass(Class, bAllowRemoteActivation)`, `GetAbilityByClass(Class, bUseInstance)`, `IsAbilityActive(Class)`; on the ability object `K2_CancelAbility()` (RE-153, RE-158);
  - health: `TouristCharacter.HealthComponent`, with `GetHealth()`, `GetMaxHealth()`, `Heal(Amount, bForce, bAllowRevive, HealType)`, `ModifyHealth(Modification)`, and the hook `/Script/Returnal.HealthComponent:MulticastDamageTaken(DamagedActor, DamageEvent, NewHealth)` (RE-103, RE-154);
  - items: `TouristCharacter.MetaModifierOwnerComponent:SpawnMetaModifier(Name)`, `PlayerCharacter.Inventory:HasArtefact(Name)` (RE-155, RE-157);
  - enemies: the one `EnemyManager` actor, `GetNearbyEnemies(Pos, MaxDist, ExcludedEnemy, bIgnoreInvulnerableEnemies)`, and on an enemy `EnemyType` (RE-158);
  - aiming: `PlayerCharacter.MovementInputWorldSpace` (RE-152); the engine's `K2_SetActorRotation(NewRotation, bTeleportPhysics)`, `K2_GetActorRotation()`, `K2_GetActorLocation()`, `Controller:GetControlRotation()` and `SetControlRotation(NewRotation)`;
  - animation: the character's `Mesh:GetAnimInstance()`, with `GetCurrentActiveMontage()`, `Montage_GetPosition(Montage)`, `Montage_SetPlayRate(Montage, NewPlayRate)`;
  - the cycle start: `/Script/Returnal.TouristHUD:GameplayStarted`, and `TouristGameplayStatics:GetGameplayTime(WorldContext)` (RE-102, RE-104);
  - the notice: `/Script/Returnal.Default__TouristHUD:HUDShowOverlayNotification(WorldContext, Message, Duration)` (RE-101).

## Review Focus

1. **No player or no blade:** the title, a menu, a cutscene, a new save before the sword room. Every probe command answers `no blade: are you in a cycle, with the sword?` and does nothing, and no hook raises an error. Pinned in Task 3 (the finders return nil) and in Tasks 5 and 6 (each command's first line).
2. **A hook that can't be registered, or never fires.** The probe goes on with the others, and `blade probe` shows for each hook whether it is in, its error if not, and how often it fired. Pinned in Task 4.
3. **A crash from a read or an argument UE4SS can't handle.** The lister prints names and types only, and every call logs `about to …` first. Pinned in Tasks 4 to 6.
4. **The Tower or a daily challenge,** entered while a probe state is on (repair, speed, a chain). The state does nothing there and is switched off. Pinned in Task 3 (`Game.Allowed`) and in Tasks 5 and 6.
5. **Wrong settings,** such as `speed = 9`, `levels = { speed = "fast" }`, `patterns = {}`, `repair = { hold_at = 2 }` or an unknown key. Each gets its default with a warning, and the mod still loads. Pinned in Task 1's checks.

---

## Files

| File | Holds |
|---|---|
| `AtropianBlade/enabled.txt` | empty; makes UE4SS start the mod |
| `AtropianBlade/settings.lua` | the design's settings table |
| `AtropianBlade/Scripts/ab_core.lua` | the pure logic. No UE4SS call |
| `AtropianBlade/Scripts/ab_tests.lua` | the pure checks, `function(Core, Print) -> passed, failed` |
| `AtropianBlade/Scripts/main.lua` | the frame: loading, finders, the guard, the `blade` command |
| `AtropianBlade/Scripts/ab_probe.lua` | the probe: logging hooks, the lister, the probe commands |
| `AtropianBlade/README.md` | what the probe build is, and the user's steps for check 1 |

`ab_probe.lua` is not in the design's module split. The probe gets a file of its own so that later builds can keep it as a diagnostic or drop it, without touching `main.lua`.

---

### Task 1: The local checks, and `ab_core.lua`'s settings

**Files:**
- Create: `.claude/tmp/2026-12-24-atropian-blade/check.sh`, with `structure.awk`, `luacheck.sh` and `declscan.py` beside it (git-ignored scratch)
- Create: `AtropianBlade/Scripts/ab_core.lua`
- Create: `AtropianBlade/Scripts/ab_tests.lua`

**Interfaces:**
- Produces `Core`, the table `ab_core.lua` returns:
  - `Core.VERSION = "0.1.0-probe"`.
  - `Core.ITEMS`: in-game name → the modifier's code name (RE-150, RE-155):

    | Name | Code name |
    |---|---|
    | Blade Balancer | `BP_ColArt_StrongSlash` |
    | Emergency Melee | `BP_ColNART_LowHealth_MeleeCooldown` |
    | Melee Response | `BP_ColNART_MeleeKill_DefUp` |
    | Execution Bolts | `BP_ColNART_MeleeKill_Bolt` |
    | Execution Blast | `BP_ColNART_Explosive_MeleeKill` |
    | Execution Rush | `BP_ColNART_MeleeKillSpeedUp` |
    | Execution Coolant | `BP_ColNART_Charger_MeleeKill` |
    | Adrenaline Fury | `BP_ColNART_Reflex_FuryMode` |

  - `Core.KIT`: the first seven names, in that order.
  - `Core.SCALED`: setting key → `{ modifier, field, game, min, max }` (RE-150, RE-154, RE-159):

    | Key | modifier | field | game | min–max |
    |---|---|---|---|---|
    | `emergency_melee_cooldown` | `LowHealthMeleeCD` | `MeleeCooldownMultiplier` | 0.4 | 0–10 |
    | `melee_response_damage` | `MeleeDMGUp` | `MeleeDamageMultiplier` | 2 | 0–100 |
    | `adrenaline_fury_cooldown` | `BP_ColNART_Reflex_FuryMode` | `MeleeCooldownMultiplier` | 0.5 | 0–10 |
    | `adrenaline_fury_damage` | `BP_ColNART_Reflex_FuryMode` | `MeleeDamageMultiplier` | 2 | 0–100 |

  - `Core.Settings(Raw) -> Settings, Warnings`. `Raw` is what `settings.lua` returned, or nil. `Settings` always has every key below; `Warnings` is a list of strings, one per value replaced or dropped, each naming its key.

    | Key | Accepted | Default |
    |---|---|---|
    | `enabled`, `hold`, `hit_stop` | boolean | true |
    | `speed`, `rate`, `cleave` | whole number 0–4 | 0 |
    | `camera` | `"locked"` or `"free"` | `"locked"` |
    | `levels.speed` | five numbers, each 1–10 | `{ 1, 1.5, 2, 3, 4 }` |
    | `levels.cooldown` | five numbers, each 0–10 | `{ 1.0, 0.5, 0.25, 0.1, 0 }` |
    | `air_swings` | whole number 1–999 | 99 |
    | `patterns` | three lists, each of 1–16 numbers from −360 to 360, the first 0 | `{ 0, -15, 15 }`, `{ 0, -15, 15, -30, 30 }`, `{ 0, 45, 90, 135, 180, 225, 270, 315 }` |
    | `chain.swings` | whole number 1–50 | 12 |
    | `chain.range` | number 300–10000 | 2000 |
    | `kit.at_cycle_start` | boolean | true |
    | `kit.items` | a list of names in `Core.ITEMS`; an unknown name is dropped | `Core.KIT` |
    | `items.<key>` | for a key of `Core.SCALED`, a number within its min–max; anything else is dropped | absent |
    | `repair.on` | boolean | false |
    | `repair.hold_at` | number above 0 and at most 1.0 | 0.99 |
    | `melee_key` | string | `"auto"` |
    | `keys.toggle`, `keys.cleave` | string | `"F4"`, `"F3"` |

    - A missing key gets its default with no warning. A wrong value gets its default with one warning.
    - `levels.speed` or `levels.cooldown` of the wrong shape is replaced whole, with one warning.
    - `patterns` that isn't a list of exactly three lists is replaced whole, with one warning. Otherwise each wrong list is replaced by that level's default, with one warning each.
    - `levels`, `chain`, `kit`, `items`, `repair` or `keys` that isn't a table gets its defaults, with one warning.
    - An unknown top-level key gives one warning.
    - A `Raw` that is neither nil nor a table gives the defaults and one warning.
  - `Core.Values(Settings) -> { speed, cooldown, clearCooldown, airSwings, hitStop }`: what the levels ask the mod to apply.
    - `speed`: `levels.speed[speed + 1]`, or nil at level 0.
    - `cooldown`: `levels.cooldown[rate + 1]`, or nil at rate 0. When that number is 0, `cooldown` is nil and `clearCooldown` is true.
    - `airSwings`: `air_swings`, or nil at rate 0.
    - `hitStop`: `hit_stop`.
    - With `enabled` false: every field nil, `clearCooldown` false, `hitStop` true.
  - `Core.StatusLines(Settings, Warnings) -> string[]`, numbers printed with `%g`:
    1. `AtropianBlade <VERSION>: on` or `: off`
    2. `speed <n>: x<factor>`, or `speed 0: the game's`
    3. `rate <n>: cooldown <c> s, swings per jump <a>`; with no cooldown `rate <n>: no cooldown, swings per jump <a>`; at 0 `rate 0: the game's`
    4. `cleave 0: off`; levels 1–3 `cleave <n>: <k> swings at <d1>, <d2>, …`; level 4 `cleave 4: chain of up to <swings> swings within <range>`
    5. `hold on|off, hit-stop on|off, camera locked|free`
    6. `kit at cycle start: <names, comma-separated>`, or `kit on command only: <names>`
    7. `scaled items: none`, or `scaled items: <key> <value>, …` with the keys in alphabetical order
    8. `auto-repair on|off (holds <hold_at>)`
    9. `warnings: <count>`, then each warning as a line of its own
  - `Core.Words(FullCommand, Parameters) -> string[]`: the lower-cased words after the command's name. It uses `Parameters` when that is a non-empty list, else splits `FullCommand` on spaces and drops the first word.

- [ ] **Step 1: Make the local checks.** Copy `structure.awk` (from `/Users/vortex/WebstormProjectsPersonal/returnal-mods/.claude/tmp/2026-12-22-speedrunkit/review/`), and `luacheck.sh` and `declscan.py` (from `…/.claude/tmp/2026-12-23-speedrunkit-seeds/`) into `.claude/tmp/2026-12-24-atropian-blade/`. Write `check.sh` there: it runs `luacheck.sh "$@"` and then `python3 -I declscan.py "$@"`, both from its own folder, and `luacheck.sh` reads `structure.awk` from that folder.

  Run: `.claude/tmp/2026-12-24-atropian-blade/check.sh SpeedrunKit/Scripts/srk_core.lua`
  Expected: a line ending `OK, 1 balanced`, then `srk_core.lua used above their declaration: none`.

- [ ] **Step 2: Write the failing checks** in `ab_tests.lua`:

  ```lua
  -- Checks of ab_core.lua. No UE4SS call. In game: blade test.
  return function(Core, Print)
      local Passed, Failed = 0, 0
      local function Check(Name, Ok, Detail)
          if Ok then Passed = Passed + 1
          else Failed = Failed + 1; Print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or "")) end
      end
      local function Eq(A, B)
          if type(A) ~= "table" or type(B) ~= "table" or #A ~= #B then return false end
          for i = 1, #A do if A[i] ~= B[i] then return false end end
          return true
      end
      local function Near(A, B) return type(A) == "number" and math.abs(A - B) < 1e-9 end
      local function Has(Warnings, Needle)
          for _, W in ipairs(Warnings) do if W:find(Needle, 1, true) then return true end end
          return false
      end

      -- settings
      local S, W = Core.Settings(nil)
      Check("settings: defaults", S.enabled == true and S.speed == 0 and S.rate == 0 and S.cleave == 0
          and S.hold == true and S.hit_stop == true and S.camera == "locked" and S.air_swings == 99
          and S.chain.swings == 12 and S.chain.range == 2000 and S.kit.at_cycle_start == true
          and Eq(S.kit.items, Core.KIT) and #Core.KIT == 7 and next(S.items) == nil and S.repair.on == false
          and S.repair.hold_at == 0.99 and S.melee_key == "auto" and S.keys.toggle == "F4"
          and S.keys.cleave == "F3" and #W == 0, #W)
      Check("settings: default numbers", Eq(S.levels.speed, { 1, 1.5, 2, 3, 4 })
          and Eq(S.levels.cooldown, { 1.0, 0.5, 0.25, 0.1, 0 }) and Eq(S.patterns[1], { 0, -15, 15 })
          and Eq(S.patterns[2], { 0, -15, 15, -30, 30 }) and Eq(S.patterns[3], { 0, 45, 90, 135, 180, 225, 270, 315 }))
      S, W = Core.Settings({ speed = 9, rate = "fast", cleave = 2.5, hold = "yes", camera = "side",
          levels = { speed = "fast", cooldown = { 1, 0.5 } }, air_swings = 0, patterns = {},
          chain = { swings = 0, range = 50 }, repair = { on = "y", hold_at = 2 }, bogus = 1 })
      Check("settings: wrong values get their defaults", S.speed == 0 and S.rate == 0 and S.cleave == 0
          and S.hold == true and S.camera == "locked" and Eq(S.levels.speed, { 1, 1.5, 2, 3, 4 })
          and Eq(S.levels.cooldown, { 1.0, 0.5, 0.25, 0.1, 0 }) and S.air_swings == 99 and #S.patterns == 3
          and S.chain.swings == 12 and S.chain.range == 2000 and S.repair.on == false and S.repair.hold_at == 0.99)
      Check("settings: one warning for each wrong value", #W == 14 and Has(W, "speed") and Has(W, "bogus"), #W)
      S, W = Core.Settings({ enabled = false, speed = 4, rate = 4, cleave = 3, hold = false, hit_stop = false,
          camera = "free", levels = { speed = { 1, 2, 3, 5, 10 }, cooldown = { 1, 0.4, 0.2, 0.05, 0 } },
          air_swings = 3, patterns = { { 0, -20, 20 }, { 0, 90, 180, 270 }, { 0 } },
          chain = { swings = 20, range = 3000 },
          kit = { at_cycle_start = false, items = { "Emergency Melee", "Adrenaline Fury", "Sword Of Doom" } },
          items = { emergency_melee_cooldown = 0.1, melee_response_damage = 4, made_up = 1 },
          repair = { on = true, hold_at = 0.5 }, melee_key = "N", keys = { toggle = "F1", cleave = "F3" } })
      Check("settings: valid values are kept", S.enabled == false and S.speed == 4 and S.rate == 4 and S.cleave == 3
          and S.hold == false and S.hit_stop == false and S.camera == "free" and Eq(S.levels.speed, { 1, 2, 3, 5, 10 })
          and Eq(S.levels.cooldown, { 1, 0.4, 0.2, 0.05, 0 }) and S.air_swings == 3 and Eq(S.patterns[2], { 0, 90, 180, 270 })
          and Eq(S.patterns[3], { 0 }) and S.chain.swings == 20 and S.chain.range == 3000
          and S.kit.at_cycle_start == false and Eq(S.kit.items, { "Emergency Melee", "Adrenaline Fury" })
          and S.items.emergency_melee_cooldown == 0.1 and S.items.melee_response_damage == 4 and S.items.made_up == nil
          and S.repair.on == true and S.repair.hold_at == 0.5 and S.melee_key == "N" and S.keys.toggle == "F1")
      Check("settings: an unknown item and an unknown scale are dropped", #W == 2 and Has(W, "Sword Of Doom")
          and Has(W, "made_up"), #W)
      S, W = Core.Settings("text")
      Check("settings: not a table", S.speed == 0 and #W == 1, #W)
      S, W = Core.Settings({ patterns = { { 5, 10 }, { 0, 15 }, { 0 } }, items = { emergency_melee_cooldown = 11 } })
      Check("settings: a pattern must start at 0, a scale must be in range", Eq(S.patterns[1], { 0, -15, 15 })
          and S.items.emergency_melee_cooldown == nil and #W == 2, #W)

      -- the numbers behind the levels
      local V = Core.Values((Core.Settings(nil)))
      Check("values: level 0 asks for nothing", V.speed == nil and V.cooldown == nil and V.clearCooldown == false
          and V.airSwings == nil and V.hitStop == true)
      V = Core.Values((Core.Settings({ speed = 2, rate = 2, hit_stop = false })))
      Check("values: level 2", V.speed == 2 and V.cooldown == 0.25 and V.clearCooldown == false and V.airSwings == 99
          and V.hitStop == false)
      V = Core.Values((Core.Settings({ speed = 4, rate = 4 })))
      Check("values: level 4 has no cooldown", V.speed == 4 and V.cooldown == nil and V.clearCooldown == true
          and V.airSwings == 99)
      V = Core.Values((Core.Settings({ enabled = false, speed = 4, rate = 4, hit_stop = false })))
      Check("values: off asks for nothing", V.speed == nil and V.cooldown == nil and V.clearCooldown == false
          and V.airSwings == nil and V.hitStop == true)

      -- the status
      local L = Core.StatusLines(Core.Settings({ speed = 2, rate = 1, cleave = 1,
          items = { emergency_melee_cooldown = 0.1 } }))
      Check("status: lines", #L == 9 and L[1] == "AtropianBlade " .. Core.VERSION .. ": on" and L[2] == "speed 2: x2"
          and L[3] == "rate 1: cooldown 0.5 s, swings per jump 99" and L[4] == "cleave 1: 3 swings at 0, -15, 15"
          and L[5] == "hold on, hit-stop on, camera locked"
          and L[6] == "kit at cycle start: Blade Balancer, Emergency Melee, Melee Response, Execution Bolts, "
              .. "Execution Blast, Execution Rush, Execution Coolant"
          and L[7] == "scaled items: emergency_melee_cooldown 0.1" and L[8] == "auto-repair off (holds 0.99)"
          and L[9] == "warnings: 0", table.concat(L, " | "))
      L = Core.StatusLines(Core.Settings({ enabled = false, speed = 7, rate = 4, cleave = 4, hold = false,
          hit_stop = false, camera = "free", kit = { at_cycle_start = false }, repair = { on = true } }))
      Check("status: off, a warning, no cooldown and the chain", #L == 10
          and L[1] == "AtropianBlade " .. Core.VERSION .. ": off" and L[2] == "speed 0: the game's"
          and L[3] == "rate 4: no cooldown, swings per jump 99"
          and L[4] == "cleave 4: chain of up to 12 swings within 2000" and L[5] == "hold off, hit-stop off, camera free"
          and L[6]:find("^kit on command only: Blade Balancer, ") ~= nil and L[7] == "scaled items: none"
          and L[8] == "auto-repair on (holds 0.99)" and L[9] == "warnings: 1" and L[10]:find("speed", 1, true) ~= nil,
          table.concat(L, " | "))

      -- the command's words
      Check("words", Eq(Core.Words("blade Probe SPEED 2", nil), { "probe", "speed", "2" })
          and Eq(Core.Words("blade", {}), {}) and Eq(Core.Words("blade x", { "Kit" }), { "kit" })
          and Eq(Core.Words(nil, nil), {}))

      return Passed, Failed
  end
  ```

- [ ] **Step 3: Structure check** of `ab_tests.lua`.

  Run: `.claude/tmp/2026-12-24-atropian-blade/check.sh AtropianBlade/Scripts/ab_tests.lua`
  Expected: `OK, 1 balanced` and `none`. The checks themselves run in game, in check 1.

- [ ] **Step 4: Implement `Scripts/ab_core.lua`** with the interface above. It returns `Core`, and every `Core.Settings` call returns fresh tables, never a default table itself.

- [ ] **Step 5: Structure check and declaration-order scan** of both files.

  Run: `.claude/tmp/2026-12-24-atropian-blade/check.sh AtropianBlade/Scripts/ab_core.lua AtropianBlade/Scripts/ab_tests.lua`
  Expected: `OK, 2 balanced`, and `none` for each file.

- [ ] **Step 6: Commit**

  ```bash
  git add AtropianBlade/Scripts/ab_core.lua AtropianBlade/Scripts/ab_tests.lua
  git commit -m "feat(AtropianBlade): ab_core reads the settings and the numbers behind the levels"
  ```

### Task 2: Angles, patterns and the repair rule

**Files:**
- Modify: `AtropianBlade/Scripts/ab_core.lua`
- Modify: `AtropianBlade/Scripts/ab_tests.lua` (new checks before `return Passed, Failed`)

**Interfaces:**
- Consumes: `Core.Settings` from Task 1.
- Produces, on `Core`:
  - `Core.Wrap(Degrees) -> number`, into the range above −180 and up to 180.
  - `Core.AngleDiff(A, B) -> number`, 0 to 180.
  - `Core.YawTo(FromX, FromY, ToX, ToY) -> number`: the yaw in degrees from one point to another, `atan2(dy, dx)`, as Unreal counts it (0 along +X, plus towards +Y). 0 when the points coincide.
  - `Core.Direction(BaseYaw, Offset) -> number`: `Wrap(BaseYaw + Offset)`. A minus offset is to the left.
  - `Core.Slice(Directions, Index) -> number`: half the smallest angle between `Directions[Index]` and any other entry; 180 for a list of one.
  - `Core.Pattern(Settings) -> Pattern`:
    - cleave 0: `{ kind = "none" }`;
    - cleave 1–3: `{ kind = "fan", directions = <that level's list>, slices = <Slice for each> }`;
    - cleave 4: `{ kind = "chain", swings = chain.swings, range = chain.range, slice = 10 }`.
  - `Core.Repair(Health, HoldAt) -> number`: how much to heal. `HoldAt − max(Health, 0)` when `Health` is a number under `HoldAt`, else 0.

- [ ] **Step 1: Write the failing checks:**

  ```lua
  -- angles
  Check("angles: wrap", Core.Wrap(0) == 0 and Core.Wrap(180) == 180 and Core.Wrap(-180) == 180
      and Core.Wrap(190) == -170 and Core.Wrap(-190) == 170 and Core.Wrap(540) == 180 and Core.Wrap(720) == 0)
  Check("angles: difference", Core.AngleDiff(10, 350) == 20 and Core.AngleDiff(-170, 170) == 20
      and Core.AngleDiff(0, 180) == 180 and Core.AngleDiff(90, 90) == 0)
  Check("angles: yaw to a point", Near(Core.YawTo(0, 0, 100, 0), 0) and Near(Core.YawTo(0, 0, 0, 100), 90)
      and Near(Core.YawTo(0, 0, -100, 0), 180) and Near(Core.YawTo(0, 0, 0, -100), -90)
      and Core.YawTo(5, 5, 5, 5) == 0)
  Check("angles: direction", Core.Direction(170, 15) == -175 and Core.Direction(-170, -15) == 175
      and Core.Direction(0, -15) == -15)

  -- patterns
  local P = Core.Pattern((Core.Settings(nil)))
  Check("pattern: off at level 0", P.kind == "none")
  P = Core.Pattern((Core.Settings({ cleave = 1 })))
  Check("pattern: the fan of 3", P.kind == "fan" and Eq(P.directions, { 0, -15, 15 }) and Eq(P.slices, { 7.5, 7.5, 7.5 }))
  P = Core.Pattern((Core.Settings({ cleave = 2 })))
  Check("pattern: the fan of 5", Eq(P.directions, { 0, -15, 15, -30, 30 })
      and Eq(P.slices, { 7.5, 7.5, 7.5, 7.5, 7.5 }))
  P = Core.Pattern((Core.Settings({ cleave = 3 })))
  Check("pattern: the whirl", P.kind == "fan" and #P.directions == 8
      and Eq(P.slices, { 22.5, 22.5, 22.5, 22.5, 22.5, 22.5, 22.5, 22.5 }))
  P = Core.Pattern((Core.Settings({ cleave = 4 })))
  Check("pattern: the chain", P.kind == "chain" and P.swings == 12 and P.range == 2000 and P.slice == 10)
  Check("pattern: slices of an uneven list", Core.Slice({ 0, 10, 90 }, 1) == 5 and Core.Slice({ 0, 10, 90 }, 3) == 40
      and Core.Slice({ 0 }, 1) == 180 and Core.Slice({ 0, 350 }, 1) == 5)

  -- the repair rule
  Check("repair: under, at, above, at 0, below 0, unknown", Near(Core.Repair(0.5, 0.99), 0.49)
      and Core.Repair(0.99, 0.99) == 0 and Core.Repair(2, 0.99) == 0 and Near(Core.Repair(0, 0.99), 0.99)
      and Near(Core.Repair(-1, 0.99), 0.99) and Core.Repair(nil, 0.99) == 0)
  ```

- [ ] **Step 2: Structure check** of `ab_tests.lua`. Expected: `OK, 1 balanced` and `none`.
- [ ] **Step 3: Implement** the seven functions in `ab_core.lua`.
- [ ] **Step 4: Structure check and declaration-order scan** of both files. Expected: `OK, 2 balanced`, and `none` for each.
- [ ] **Step 5: Commit**

  ```bash
  git add AtropianBlade/Scripts/ab_core.lua AtropianBlade/Scripts/ab_tests.lua
  git commit -m "feat(AtropianBlade): ab_core has the angles, the patterns and the repair rule"
  ```

### Task 3: The frame: `main.lua`, `settings.lua`, `enabled.txt`

**Files:**
- Create: `AtropianBlade/enabled.txt` (empty)
- Create: `AtropianBlade/settings.lua`: the design's "Settings" block, as it is
- Create: `AtropianBlade/Scripts/main.lua`

**Interfaces:**
- Consumes: `Core.Settings`, `Core.StatusLines`, `Core.Words`, `Core.VERSION`; `ab_tests.lua`'s `function(Core, Print)`.
- Produces `Game`, the table `main.lua` hands to the probe in Task 4 with `Load("ab_probe")(Game, Core)`:

  | Field | Gives |
  |---|---|
  | `Game.Out(Ar, Message)` | a line to `UE4SS.log`, and to the console when `Ar` is an output device |
  | `Game.Valid(Object)` | true for a live UObject |
  | `Game.Controller()` | the player controller, kept and looked up again when it is gone; nil without one |
  | `Game.Player()` | the controller's `Pawn`; nil without one |
  | `Game.Blade()` | the player's `CurrentMeleeWeapon`; nil without one |
  | `Game.Abilities()` | the player's `AbilitySystemComponent`, or nil |
  | `Game.Health()` | the player's `HealthComponent`, or nil |
  | `Game.MeleeClass()` | `StaticFindObject("/Game/Gameplay/Abilities/GA_Melee.GA_Melee_C")`, or nil |
  | `Game.Allowed()` | `true`, or `false, Reason`, by the Tower and daily-challenge constraint |
  | `Game.Time()` | seconds as a number: `GetRealTimeSeconds(World)` on `/Script/Engine.Default__GameplayStatics`, or `os.clock()` when that can't be read |
  | `Game.AtTick(F)` | runs `F` on the game thread at the next engine tick |
  | `Game.Settings`, `Game.Warnings` | what `Core.Settings` returned for `settings.lua` |

- The console command `blade`, with `Core.Words` for its arguments:

  | Typed | Does |
  |---|---|
  | `blade` | prints `Core.StatusLines(Game.Settings, Game.Warnings)`, then `Game.Allowed()`'s answer as `allowed: yes` or `allowed: no (<reason>)`, then whether a blade is found |
  | `blade test` | runs `ab_tests.lua` and prints its `FAIL` lines, then `self-test: <p> passed, <f> failed` |
  | `blade reload` | reads `settings.lua` again and prints the status |
  | `blade probe …` | hands the remaining words to the probe (Task 4); until then it prints `the probe is not loaded` |
  | anything else | prints `blade: status. blade test, blade reload, blade probe` |

- [ ] **Step 1: Write `main.lua`.** Follow `SpeedrunKit/Scripts/main.lua` for the parts that are already seen working in game, and keep their shape:
  - `Out`, `Valid`, `ModFolder`, `Load` and `LoadTable`, with the folder name `AtropianBlade`;
  - `InChallenge`, `ChallengeActive`, `BiomeManager` and `CurrentBiome`;
  - the kept player controller;
  - `AtTick`;
  - the `ClientRestart` hook that retries registrations.

  `Game.Allowed()` returns, in this order:
  1. `false, "a daily challenge was started this session"`, once the `SocialChallengeManager:StartChallenge` hook has fired;
  2. `false, "a daily challenge is on, or it could not be checked"`, unless `IsChallengeMode` and `IsChallengeModeActive` both answer false;
  3. `false, "the biome could not be read"`, when the biome is nil;
  4. `false, "the Tower"`, for biomes 13 and 14;
  5. `true`.

  At load it prints `[AtropianBlade] <VERSION> loaded: type blade in the console`, and each settings warning.

- [ ] **Step 2: Review Focus 1 and 4, by reading.** Every finder returns nil, without an error, when its parent is nil or invalid. `Game.Allowed()` can't return true when a check failed to run.

- [ ] **Step 3: Structure check and declaration-order scan.**

  Run: `.claude/tmp/2026-12-24-atropian-blade/check.sh AtropianBlade/Scripts/main.lua AtropianBlade/settings.lua`
  Expected: `OK, 2 balanced`, and `none` for each.

- [ ] **Step 4: Commit**

  ```bash
  git add AtropianBlade/enabled.txt AtropianBlade/settings.lua AtropianBlade/Scripts/main.lua
  git commit -m "feat(AtropianBlade): the frame, with the blade command, the self-test and the Tower and challenge guard"
  ```

### Task 4: The probe's log: hooks, the lister and its status

**Files:**
- Create: `AtropianBlade/Scripts/ab_probe.lua`
- Modify: `AtropianBlade/Scripts/main.lua`: load the probe after `Game` is complete; call `Probe.RegisterHooks()` at start-up on the game thread and from the `ClientRestart` hook; route `blade probe …` to `Probe.Command(Ar, Words)`

**Interfaces:**
- Consumes: `Game` (Task 3), `Core`.
- Produces `Probe`, returned by `ab_probe.lua`'s `function(Game, Core)`:
  - `Probe.RegisterHooks()`: registers each hook below that isn't in yet, each in its own `pcall`. Safe to call again. Each is `RegisterHook(Path, Before, After)` with an empty `Before`: the line is logged and the handlers run in `After`, when the game's own function has done its work.
  - `Probe.hooks[Key] = { path, ok, err, fired }`.
  - `Probe.On(Key, Handler)`: adds a handler that runs after the log line of that hook, only for the player's own object. Tasks 5 and 6 use it. The handler gets the arguments the hook read:
    - `notify_begin` and `notify_end`: `Handler(Name)`, the notify's name as a string;
    - `damage`: `Handler(Actor, NewHealth)`;
    - every other hook: `Handler()`.
  - `Probe.Command(Ar, Words)`: `Words[1]` is the sub-command. This task gives it `names`, and the status for an empty list. An unknown word prints the list of sub-commands.
  - `Probe.state`: the switched-on states, all off at load (Tasks 5 and 6 fill it).
- **The hooks.** Each one counts in `fired` and, for the player's own blade, ability or health component, logs one line:

  | Key | Path | Arguments read | Line |
  |---|---|---|---|
  | `start` | `/Script/Returnal.MeleeWeaponBase:MulticastStartMelee` | none | `event start <stamp>` |
  | `attack` | `/Script/Returnal.MeleeWeaponBase:MulticastDoMeleeAttack` | none | `event attack <stamp>` |
  | `end_multicast` | `/Script/Returnal.MeleeWeaponBase:MulticastEndMelee` | none | `event end_multicast <stamp>` |
  | `notify_begin` | `/Script/Returnal.MeleeWeaponBase:OnNotifyBeginReceived` | the first, a name | `event notify_begin <name> <stamp>` |
  | `notify_end` | `/Script/Returnal.MeleeWeaponBase:OnNotifyEndReceived` | the first, a name | `event notify_end <name> <stamp>` |
  | `montage_out` | `/Script/Returnal.MeleeWeaponBase:OnMontageBlendingOut` | none | `event montage_out <stamp>` |
  | `ended` | `/Script/Returnal.GameplayAbility_Melee:MeleeEnded` | none | `event ended <stamp>` |
  | `cooldown_ended` | `/Script/Returnal.GameplayAbility_Melee:MeleeCooldownEnded` | none | `event cooldown_ended <stamp>` |
  | `damage` | `/Script/Returnal.HealthComponent:MulticastDamageTaken` | the first, an actor, and the third, a number | `event damage new=<health> <stamp>` |
  | `cycle` | `/Script/Returnal.TouristHUD:GameplayStarted` | none | `event cycle time=<GetGameplayTime>` |
  | `setup` | `/Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer` | none | `event setup <the weapon's class name>` |

  - `<stamp>` is `t=<Game.Time(), 3 decimals> cd=<the blade's CoolDownRemaining> pos=<Montage_GetPosition of the current montage, or -> yaw=<the character's yaw>`. A part that can't be read prints `-`.
  - The second argument of the two notify hooks and of `damage` is a struct. It is never read.
  - "The player's own" is decided by comparing `GetAddress()` of the hook's object with the blade's, or the health component's. For the two ability hooks the object's class name must start with `GA_Melee`.
- **`blade probe names`** writes to `UE4SS.log` only, then prints the line count to the console:
  - for the class of each of these objects, and each of its parent classes while that class's path starts with `/Game/` or `/Script/Returnal.`: one line per function, `fn <Class>:<Function>(<param name>: <type>, …)`, and one line per property, `prop <Class>.<Property>: <type>`;
  - the objects: the blade, the live melee ability, the health component, the ability system component, the player character, its `Inventory`, its `MetaModifierOwnerComponent`, and the enemy manager (`FindFirstOf("EnemyManager")`). One that isn't found gets a line saying so;
  - a type is the property's own class name, such as `FloatProperty` or `StructProperty`;
  - no property value is read.
- **`blade probe`** (the status) prints:
  - `Game.Allowed()`'s answer;
  - one line per hook: `<key>: in, fired <n>` or `<key>: not in (<error>)`;
  - the blade's `CoolDown`, `CoolDownRemaining`, `MaxAirAttacksPerFlight`, `bUseTimeDilations`, `bInterruptByComboButton` and `MaxElevationForGroundTargets`;
  - `GetHealth()` and `GetMaxHealth()`;
  - `IsAbilityActive` for the melee class;
  - each state in `Probe.state` that is on.

- [ ] **Step 1: Write `ab_probe.lua`** with the interface above, and wire it into `main.lua`.
- [ ] **Step 2: Review Focus 2 and 3, by reading.**
  - A failed registration sets `ok = false` and `err`, and the next hook is still tried.
  - A handler error is caught, counted and logged once per hook, not on every call.
  - `names` calls only `ForEachFunction`, `ForEachProperty`, `GetFName`, `GetClass` and `GetSuperStruct`.
  - Each read in `<stamp>` is in its own `pcall`.
- [ ] **Step 3: Structure check and declaration-order scan** of `ab_probe.lua` and `main.lua`. Expected: `OK, 2 balanced`, and `none` for each.
- [ ] **Step 4: Commit**

  ```bash
  git add AtropianBlade/Scripts/ab_probe.lua AtropianBlade/Scripts/main.lua
  git commit -m "feat(AtropianBlade): the probe logs a swing's events, the hits taken and the blade's names"
  ```

### Task 5: The probe's swing commands

**Files:**
- Modify: `AtropianBlade/Scripts/ab_probe.lua`

**Interfaces:**
- Consumes: `Probe.On`, `Probe.state`, `Game`.
- Produces these `blade probe …` sub-commands. Each one starts by answering `not allowed: <reason>` when `Game.Allowed()` is false, and `no blade: are you in a cycle, with the sword?` when there is no blade. Each logs `about to <the call>` before a call, and the result after it.

  | Typed | Does | Design question it answers |
  |---|---|---|
  | `cooldown <seconds>` | keeps the blade's `CoolDown` the first time, then writes the number | does the base cooldown set the rate? |
  | `air <n>` | keeps and writes `MaxAirAttacksPerFlight` | is it the only air limit? |
  | `hitstop on\|off` | keeps and writes `bUseTimeDilations` | does the blade's switch remove the freeze? |
  | `interrupt on\|off` | keeps and writes `bInterruptByComboButton` | the fallback for the hold: with the cooldown at 0, does a second press after the exit point start the next swing (RE-161)? |
  | `speed <factor>` | sets `state.speed`. While it isn't 1: at each `notify_begin` named `MeleeDamageWindow`, `Montage_SetPlayRate(the current montage, factor)` on the character's animation instance | do the notify times shrink? |
  | `swing` | `TryActivateAbilityByClass(MeleeClass, true)` on the ability system, and prints what it returned | is a swing started this way complete? |
  | `chain <n> [now]` | sets `state.chain = { left = n, now = <true with the word now> }`. While `left` is above 0: at each `notify_end` named `MeleeDamageWindow`, it cuts and restarts (below) and takes 1 off `left` | does cancel-then-start work, and how many swings a second does it give? |
  | `reset` | writes every kept value back to the blade it was kept from, if that blade is still valid; sets `state.speed = 1`; clears `state.chain` | |

- **Cut and restart**, in this order, each step logged with `Game.Time()`:
  1. `GetAbilityByClass(MeleeClass, true)` on the ability system. If the result isn't valid, or its class name doesn't start with `GA_Melee`, or its name starts with `Default__`, stop the chain and say so. The class's default object must never be cancelled (RE-158).
  2. `K2_CancelAbility()` on that object.
  3. Write the blade's `CoolDownRemaining = 0`.
  4. `TryActivateAbilityByClass(MeleeClass, true)`.
  5. Log `chain: swing <k> of <n>, cut ok=<…>, start returned <…>`, and at the last swing `chain: <n> swings in <seconds> s, <rate> a second`.
- **When the four steps run.** By default the notify handler only schedules them, through `Game.AtTick`, so nothing is cancelled or started from inside the game's own notify call. With `now` all four run inside the handler. Check 1 tries the scheduled form first.
- **Kept values** are stored per blade (by `GetAddress()`), so a new blade is never given another blade's numbers.
- `state.speed` goes back to 1 and `state.chain` is cleared when `Game.Allowed()` turns false, and at each `ClientRestart`.

- [ ] **Step 1: Implement** the eight sub-commands and the two `Probe.On` handlers.
- [ ] **Step 2: Review Focus 1, 3 and 4, by reading.**
  - Each sub-command's first two lines are the allowed test and the blade test.
  - The two handlers test `Game.Allowed()` on every call and switch their state off when it is false.
  - No attack asset or animation asset is written: `Montage_SetPlayRate` is called on the animation instance, and `AnimPlayRate` appears nowhere.
- [ ] **Step 3: Structure check and declaration-order scan** of `ab_probe.lua`. Expected: `OK, 1 balanced` and `none`.
- [ ] **Step 4: Commit**

  ```bash
  git add AtropianBlade/Scripts/ab_probe.lua
  git commit -m "feat(AtropianBlade): the probe writes the blade's values, starts a swing and chains cut swings"
  ```

### Task 6: The probe's other commands: repair, aiming, items, enemies, cautions

**Files:**
- Modify: `AtropianBlade/Scripts/ab_probe.lua`

**Interfaces:**
- Consumes: `Probe.On`, `Probe.state`, `Game`, `Core.Repair`, `Core.Direction`, `Core.ITEMS`.
- Produces these `blade probe …` sub-commands, with the same two opening tests and the same `about to` lines as Task 5:

  | Typed | Does | Design question it answers |
  |---|---|---|
  | `repair on\|off` | sets `state.repair`. While on: at each `damage` event for the player's health component, `Heal(Core.Repair(GetHealth(), 0.99), false, false, 0)`, up to three times while `GetHealth()` is under 0.99, and logs integrity before and after | does a repair inside the event stop a killing hit? |
  | `low` | when `GetHealth()` is above 0.99: `ModifyHealth(0.99 − GetHealth())` | the quick way into the low band |
  | `turn <degrees> [angle]` | reads the character's yaw; calls `K2_SetActorRotation` with `Core.Direction(yaw, degrees)` and the same pitch and roll; when `MovementInputWorldSpace` isn't zero, points it the same way at the same length; keeps and writes `TargetingMaxAngleHorizontal = angle` (10 when not given) on every blade property whose name starts with `AttackSet`; then starts a swing as `swing` does. The angles are written back at the next `ended` event, or by `reset` | does a swing follow the character's turn and the narrowed angle? |
  | `view <degrees>` | `GetControlRotation()`, then `SetControlRotation` with the yaw turned by the degrees | does Returnal's camera follow at once? |
  | `give <words of an item's name>` | finds the one name in `Core.ITEMS` that contains the words, case ignored; makes the name with `FName(code, EFindName.FNAME_Add)`; prints `HasArtefact(name)`; then `SpawnMetaModifier(name)`; then `HasArtefact` again | does the direct give work, with an `FName` built from a Lua string? |
  | `enemies [range]` | `GetNearbyEnemies(the player's location, range or 2000, nil, false)` on `FindFirstOf("EnemyManager")`; prints the count, and per enemy its class name, distance and `EnemyType` | is the chain's query usable from Lua? |
  | `key` | for 3 seconds, every 100 ms: `IsInputKeyDown({ KeyName = FName(<melee_key>) })` on the controller, logged when it changes. With `melee_key = "auto"` it says to set a key name in `settings.lua` first | can the mod tell that melee is held? |
  | `notice` | logs `about to pass an FText`, then `HUDShowOverlayNotification(Controller, FText("AtropianBlade probe"), 2)` on `/Script/Returnal.Default__TouristHUD` | do an `FText` argument and the notice work? |

- `give` with no match, or with more than one, prints the names and gives nothing.
- `state.repair` is cleared when `Game.Allowed()` turns false, and at each `ClientRestart`. `reset` (Task 5) also clears it and writes the kept attack-set angles back.

- [ ] **Step 1: Implement** the eight sub-commands and the `damage` handler.
- [ ] **Step 2: Review Focus 1, 3 and 4, by reading.**
  - The `damage` handler does nothing unless `state.repair` is on, the hook's actor is the player, and `Game.Allowed()` is true.
  - `turn` reads `MovementInputWorldSpace` only as a vector (`X`, `Y`, `Z`), and reads no other struct.
  - `enemies` reads from each enemy only its class name, its location and `EnemyType`.
- [ ] **Step 3: Structure check and declaration-order scan** of `ab_probe.lua`. Expected: `OK, 1 balanced` and `none`.
- [ ] **Step 4: Commit**

  ```bash
  git add AtropianBlade/Scripts/ab_probe.lua
  git commit -m "feat(AtropianBlade): the probe repairs inside a hit, turns a swing, gives an item and lists enemies"
  ```

### Task 7: The README and the hand-over for check 1

**Files:**
- Create: `AtropianBlade/README.md`
- Modify: the repo's `README.md`: no change in this plan. The mods table gets its row when the mod does something for a player.

**Interfaces:**
- Consumes: every `blade` command of Tasks 3 to 6.

- [ ] **Step 1: Write `AtropianBlade/README.md`** in the repo's style (see `TheiaFight/README.md`), with these parts:
  - **What this build is:** version `0.1.0-probe`, a test build that changes nothing by itself. A link to `DESIGN.md`.
  - **Status:** built, not run in game.
  - **Install:** as the other mods, into `Returnal/Binaries/Win64/ue4ss/Mods/`, after a save backup, with Steam offline.
  - **Check 1, the user's steps,** each with what to type and what to look for. It is the design's "Check 1" in this order:
    1. At the title: wait for `[AtropianBlade] 0.1.0-probe loaded` in `UE4SS.log`. In the console: `blade test` (expect `0 failed`), `blade`.
    2. In a cycle with the sword: `blade probe names`, `blade probe`.
    3. Swing three times at an enemy and three times at nothing. Hold melee for two seconds.
    4. `blade probe repair on`, then let an enemy hit you until a hit would have killed. Then `blade probe repair off`.
    5. `blade probe chain 6`, then one melee press at an enemy. Then `blade probe chain 6 now` and one press.
    6. `blade probe speed 2`, two swings; `blade probe hitstop off`, two swings at an enemy; `blade probe cooldown 0.25`, four swings. Then `blade probe cooldown 0` and `blade probe interrupt on`, and press melee as fast as you can for three seconds; then `blade probe interrupt off`.
    7. `blade probe turn 90` with an enemy ahead; `blade probe view 90`.
    8. `blade probe give emergency melee`; `blade probe enemies`; `blade probe key` while pressing melee (set `melee_key` first).
    9. Last, because it is the likeliest to crash: `blade probe notice`.
    10. `blade probe reset`, then quit.
  - **What to send back:** `UE4SS.log`, and the five things seen on screen that the design's check 1 lists.
  - **Not in the Tower or a daily challenge:** the probe refuses there.
- [ ] **Step 2: Check the whole mod once more.**

  Run: `.claude/tmp/2026-12-24-atropian-blade/check.sh AtropianBlade/Scripts/*.lua AtropianBlade/settings.lua`
  Expected: `OK, 5 balanced`, and `none` for each file.

  Run: `grep -n -E "AnimPlayRate|RateScale|HitStop" AtropianBlade/Scripts/*.lua`
  Expected: no output. The probe writes no attack asset and no animation asset.
- [ ] **Step 3: Commit**

  ```bash
  git add AtropianBlade/README.md
  git commit -m "docs(AtropianBlade): the probe build's README and the steps of check 1"
  ```
- [ ] **Step 4: Stop and hand over.** Tell the user the probe is built and not run. Ask for their go-ahead to install it for check 1, and say what the install needs: the game closed, a save backup, a test profile that has the sword, and a word with the SpeedrunKit session first. Install nothing before they answer.

---

## After check 1

The log and the user's five answers decide how each of these is built. Each gets its own plan then.

| Plan | Builds | What check 1 decides for it |
|---|---|---|
| 2 | Swing speed, rate, hold, the hit-stop switch, F4 and the levels' commands | hooks or the timer; whether cancel-then-start works, or the blade's own interrupt switch has to stand in for it; the real times of the hit window; the key read |
| 3 | The kit, the scaled items and the auto-repair | whether the repair inside the damage event stops a killing hit; whether the direct give works; whether a notice can be shown |
| 4 | The fans and the whirl, with both camera modes | whether a swing follows the character's turn and the narrowed angle; whether the camera follows the view |
| 5 | The chain | whether the enemy query works from Lua |

A call that fails in check 1 moves its upgrade to the fallback the design names for it, before that plan is written.

Two pieces of the design's pure logic are left for those plans, because their shape follows from check 1: the driver's transition function (plan 2) and the chain's order (plan 5). Each comes with its checks in `ab_tests.lua`.
