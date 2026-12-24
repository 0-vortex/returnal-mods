# SpeedrunKit: research

SpeedrunKit is meant to be one mod with everything Returnal speedrunners need. Their first request: lower the chance of bad weapon traits, or make chosen weapons always spawn with chosen traits. This file says what the game allows, and which route needs the least change. Their next one, a predictable layout in biomes 1 to 6, is in the last part.

Every claim has a status:
- `hypothesis`: not checked.
- `read in code`: read in the game's code, its assets, the save files it wrote, or UE4SS's documentation, but not tried in play.
- `confirmed in game`: the user saw it in game.

`RE-…` ids point to [`research/reverse-engineering/README.md`](https://github.com/0-vortex/returnal-save-editor/blob/main/research/reverse-engineering/README.md) in returnal-save-editor. Trait names, type numbers and pools are in [`weapon-traits.md`](https://github.com/0-vortex/returnal-save-editor/blob/main/research/reverse-engineering/weapon-traits.md) there.

## Requirements (the user, 22 Dec 2026)

| | Question | Answer |
|---|---|---|
| R1 | Platforms | PC only |
| R2 | Must every runner in a race have the same rules? | No: each runner picks their own |
| R3 | Which save does a race start from? | A fresh save, a prepared full-unlock save, or both |
| R4 | Should a bad trait never appear, or appear less often? | Never, or a per-trait choice in the runner's rules (never or a rate), whichever the routes allow |
| R5 | Which traits are bad, for each weapon? | asked, waiting. The user knows them by in-game name and effect, not by internal name; in-game names asked of the reverse-engineering session. |
| R6 | Which weapon-and-trait combinations should be forceable? | asked, waiting (as R5) |
| R7 | The baseline rules (23 Dec) | Every weapon has at most 4 possible traits (one per tier), so nothing rolls unpredictably. *Replaced by R10.* |
| R8 | Locks and trait levels in the baseline (23 Dec) | Fixed (no locked traits, one level), but configurable; the level is configurable. *Replaced by R10; still a setting.* Later on 23 Dec the user asked for the traits leveled up: `glitched` and `glitchless` force level 3. |
| R9 | Alt-fires (23 Dec) | Configurable: one per weapon or a pool, with some alt-fires disabled everywhere. |
| R11 | Tier 1 in glitched and glitchless (23 Dec) | Every weapon's tier 1 is limited to its best trait.<br>- **Modified Sidearm SD-M8:** Snubnose Barrel.<br>- **Spitmaw Blaster:** Slug Shot.<br>- **Rotgland Lobber:** Trailing Rot.<br>- **Tachyomatic Carbine:** Critical Hit.<br>- **Hollowseeker:** Waves.<br>- **Pyroshell Caster:** Secondary Explosion.<br>- **Electropylon Driver:** Silphium Extractor.<br>- **Thermogenic Launcher:** Critical Rockets.<br>- **Coilspine Shredder:** Shattering Discs.<br>- **Dreadbound:** Fourth Shard.<br><br>The user corrected the session's proposal for the Sidearm and the Electropylon Driver, and kept the rest. |
| R12 | The Spitmaw Blaster's alt-fire (23 Dec, from a speedrunner) | Horizontal Barrage, in glitched and glitchless, for the first shotgun of a run. Every Spitmaw Blaster gets it, since a weapon rolls when its pickup appears and the first one can't be told apart. A weapon's own alt-fire rule now wins over `disabled_altfires`. |
| R10 | Rules sets (23 Dec) | **default:** nothing changed, every alt-fire enabled. **glitched:** Spitmaw Blaster tier 2 = Rapid Spitter. **glitchless:** Spitmaw Blaster tier 2 = Explosive Spit. **glitched and glitchless:** Shockstream, Trackerswarm, Horizontal Barrage, Shieldbreaker and Killsight disabled, and no locked traits (`disable_locked_traits = true`), so the Spitmaw pick appears on a fresh save too. |
| R13 | Predictable seeds (23 Dec) | A predictable seed for biomes 1 to 6: the ways to get one, backed by facts. **Only the rooms must repeat**, not what is in them (the user's answer). |
| R14 | Categories (23 Dec) | SpeedrunKit runs sit in a new "Modded" category, with glitched and glitchless variants like the other categories, at least at first. So layouts come in seed sets per variant, inside the `glitched` and `glitchless` rules sets, the same pattern as the weapon rules. The design is in [`DESIGN-0.2.0.md`](DESIGN-0.2.0.md). |
| R15 | On-screen overlay (23 Dec) | Everything we check in the console, on screen like a performance HUD: all sixteen proposed lines. F6 cycles none, minimal, extended. The result and its performance matter, not the method: the user assumed UE4SS's ImGui, but its GUI is a separate window and is open only to C++ mods (the UE4SS docs), so the overlay draws through the game's own UI; RE is asked which route works. **Minimal:** lines 1, 2, 4 and 12; **extended:** all sixteen (the user, 23 Dec). The run timer keeps counting across Suspend Cycle and a relaunch, the time the game was closed included, so SpeedrunKit writes its first file: the timer's state (the user, 23 Dec). The lines are listed under "On-screen overlay" below. |
| R16 | The tutorial (23 Dec, the user) | A new save's first play of Overgrown Ruins (story state `000000000000`) is the tutorial. Runners play it to the first brute and restart the cycle there, so the run's first real map is the next state, `100100000000` (FirstPlay and ChaserIntro set). The user's session that day shows it: the tutorial loaded `000000000000/x2x/1011824799` (forced), and each restart at the brute loaded `100100000000/x0x/3447476755`, the layout table's default and that state's shortest route (1,776 m, 13 rooms); it loaded fine. Nobody runs the tutorial, so it gets the default. The user then pointed out the boss key: the route must take the item in `AF_Reward_Sacrifice` and go back to `AF_Altar_BossKey_01` before the boss, and `AF_Flat_00` is a lockdown room. Measured that way with the editor's layout parser (hops and metres as the catalog counts them), `3447476755` is 4,481 m, 63rd of 74, through `AF_Flat_00` twice. The user then gave the rest of the way: `AF_Altar_00` first, to unlock the xeno device at `AF_Reward_opened`, and the sword in `AF_ExitDesert_00`, the portal room, before `AF_Altar_BossKey_01` opens, which doubles some legs. Measured with every stop, in the shortest order that keeps `AF_Altar_00` before `AF_Reward_opened`, `glitched` and `glitchless` take `4069623179`: 5,070 m over 41 rooms (`AF_Altar_00`, `AF_Reward_opened`, `AF_ExitDesert_00`, `AF_Reward_Sacrifice`, then the key altar and the boss), the shortest of the 74 layouts with the sacrifice room, not through `AF_Flat_00`. Next are `124342436` (5,088 m) and `3740704842` (5,142 m); the earlier picks come 4th (`2676921424`, 5,237 m, now through `AF_Flat_00`) and 9th (`3447476755`). 76 layouts have no `AF_Reward_Sacrifice`, and where their boss key's item comes from is not known: without it their best is `1583867972` at 4,987 m. The measure: `.claude/tmp/2026-12-23-speedrunkit-seeds/forest-tour.ts`. Then the user corrected the walk back: after the sword a run teleports (5 to 10 s), and runners like a short way to the sword with few fights and the boss near `AF_ExitDesert_00`. Overgrown Ruins' teleporters are in `AF_Reward_opened`, `AF_ShopHUB_00`, `AF_Reward_00`, both ForestConnectors, `AF_PreBoss_02`, `AF_Altar_BossKey_01` and a few reward rooms (`BP_Teleport_C` in the room contents), none in `AF_ExitDesert_00`. With a leg allowed to walk to a teleporter and jump to one already passed, a teleport weighed as 60 m (about 7.5 s at 8 m/s, an assumption), the best of the 52 layouts with the sacrifice room and no `AF_Flat_00` is `3273257192`: 4,167 m walked, 2 teleports, 3,121 m to the sword with 6 room fights. It stays first at 120 m a teleport and second at 0 m; `4069623179` falls to 12th to 25th. `glitched` and `glitchless` take it. The measure: `forest-tour2.ts`, and the layout viewer's routes for true biome 1 now use the same rule (returnal-save-editor, branch `layout-viewer`, 7a9050c). |
| R17 | Derelict Citadel's fast and slow towers (23 Dec, the user) | The central tower can be climbed fast with two sets of hooks at its beginning, which skip much of the spiral stairs; `3397508375` has them. In the room data the lower floor decides it: every first-visit layout has `CI_CentralTower_Floor_05` (6 `BP_ProtoHookShot_C` and 1 `BP_HookShotFloater_C`, fast: 103 layouts) or `CI_CentralTower_Floor_06` (1 and 1, slow: 97). That is a hypothesis for the user to check in the layout viewer. The shipped seed `1890367152` (Floor_06, slow) and `3397508375` (Floor_05, fast) have the identical route: the same layout file, 2,775 m and 14 rooms, the shortest of the 200. The route metres can't see the tower climb, since the tower's base, bottom and top share one origin, while its doors rise from 324 m to 513 m (about 190 m; 218 m to the pre-boss door). The layout viewer marks each tower fast or slow (branch `layout-viewer`, bd08e90). On the user's word, `glitched` and `glitchless` switch to `3397508375`. |
| R18 | The doors of biomes 4 to 6 (23 Dec, the user) | Echoing Ruins' boss (the red door) needs both keys, `SW_Altar_BiomeKey_01` and `_02`; Fractured Wastes' door needs its three keys (`IC_Key_Mainpath_00`); Abyssal Scar's boss room needs the Delphic Visor (`UR_EyeOfTruthPlatform_00`) and the key (`BP_ColKey_Boss_UR_C` in `UR_BossKey_Platforms_00`, among the visor's cubes, so the visor comes first), and I add its altar `UR_Altar_BossKey_00` as in Overgrown Ruins. The routes until then went straight to the boss (Echoing Ruins), toured the keys without teleports (Fractured Wastes) or took only the visor (Abyssal Scar). Measured with every stop and the teleporters as in R16 (`BP_Teleport_C` rooms: both Echoing Ruins key altars and its hub, the Fractured Wastes key rooms; none in Abyssal Scar), the best first visits are `1519535056` (2,609 m walked, 2 teleports; the old `11503626` is 130th of 300), `1262459115` (3,459 m, 3 teleports; the old `1108192972`, picked by max HP, is 158th of 200) and `2947551009` (7,073 m with the altar, 5,065 m without, first either way; the old `116114111` is 31st). `glitched` and `glitchless` take them. The measure: `.claude/tmp/2026-12-23-speedrunkit-seeds/biome-tours.ts`. |
| R19 | Who tests, and for whom (23 Dec, the user) | SpeedrunKit is for speedrunners, who test it: after an install, nothing waits on an in-game test by the user. Until 0.3.0 they played the published 0.2.0, with the layout viewer, which they found clear; they have played through half of the top 20 layouts by distance in biomes 1 to 3. The user confirmed that the 0.3.0 seeds work in game, and published 0.3.0 so the runners get `srk_biome` and the new seeds. Their rules for routes and rooms (R16 to R18, the lockdown rooms) come through this session. |
| R20 | Lockdowns (23 Dec, the user) | Whether a room locks you in is not fixed by a seed. In Overgrown Ruins every room with `BP_RoomSpawnerRoomClearRelay` (17 rooms: `AF_Flat_00`, both `AF_MainpathLarge` rooms, which sit before the portal, `AF_Well_00` and 13 `AF_Mainpath` rooms) is a lockdown, every time. The best routes after the tutorial each pass 7 of them. In Derelict Citadel the room next to the bridge activator has what the user calls a relay, but its lockdown comes from the two green towers; routes there have no other way. In the data no Citadel room has the relay spawner (all 17 are in Overgrown Ruins, by contents.tsv and the RE session's room-spawners.tsv); that room's spawner is `BP_RoomSpawner_CitadelMainpath`, the layout visualiser found. Asked of the RE session: whether a cleared room stays cleared on the way back, the green towers in the data, the other biomes' lockdowns, and the spawners with `bCombatRoom` false. |
| R21 | What locks a room (23 Dec, the RE session: RE-134 to RE-137, read in code, not tried in game) | Not the relay: a lockdown comes from a carrier in the room (an enemy modifier, a materializer and what it brings, or an arena wave tracker) and holds while the player is inside and a carrier is left. A cleared room stays cleared for the rest of the biome visit, so a route that passes a room twice can lock only once; a room crossed without clearing can still lock later. Per room (`lockdown-rooms.tsv` in the shared notes): Overgrown Ruins' `AF_Flat_00`, `AF_Well_00` and both `AF_MainpathLarge` rooms lock on every first visit; its 13 `AF_Mainpath` relay rooms draw a template, and the runners see them lock (the code reading alone doesn't show it). Derelict Citadel locks only in `CI_Climb_End_01` and `CI_Layered_End_00` (two lockdown modifiers: probably the user's green towers), `CI_CentralTower_Floor_01` (one) and `CI_Arena_04`; so `3397508375` (Floor_00) has no tower lockdown, and the old `1890367152` (Floor_01) had one. The other biomes draw per first visit (Crimson Wastes' `CD_Asc_Large_01` always); Abyssal Scar locks only in `UR_Arena_00`. On the six shipped routes (every first visit, drawn): Overgrown Ruins 1, 6; Crimson Wastes 1, 2; Derelict Citadel 0, 0; Echoing Ruins 0, 3; Fractured Wastes 0, 6; Abyssal Scar 0, 0. |
| R22 | Picks with lockdowns (23 Dec, the user: the viewer applies the same rule) | Score = metres walked + 60 m per teleport + 250 m per expected lockdown (about 30 s, an assumption). Each room of the route counts once (a cleared room stays cleared) at its chance of locking: 1 on every first visit or arena start, 1 for every Overgrown Ruins relay room (from play), else k/n, the share of its templates that carry a lockdown (rough: the game drops some templates first). Three picks change: Crimson Wastes `1061790627` (2,237 m, 1.1 lockdowns; `2513707001` 2,219 m, 1.8), Echoing Ruins `2570108076` (2,631 m, 1.0; `1519535056` 2,609 m, 1.5), Fractured Wastes `2261624291` (3,513 m, 4.5; `1262459115` 3,459 m, 5.0). Each new pick wins once a lockdown costs more than about 13 s, and stays best from 125 to 250 m a lockdown; at 500 m others edge ahead (`4286479522`, `4235169320`, `2382311412`). Overgrown Ruins (every top route has the same 7 lockdowns) and Abyssal Scar (none) keep theirs. The measure: `lockdown-rank.py`. |
| R23 | Overgrown Ruins' template rooms and Citadel's green towers (23 Dec, RE-138 and RE-139, read in code, not tried in game; the towers from the user) | The four fixed relay rooms (`AF_Flat_00`, `AF_Well_00`, both `AF_MainpathLarge`) lock from every door in every story state. The 13 template rooms (`AF_Mainpath_01` to `07`, `11`, `13`, `15` to `18`) lock only with the profile flag `SeenMaterializer`, which the shotgun in the materializer tutorial of `AF_Prologue_02` sets (the 7th digit of the story state, 0 in `100100000000`). With it: a room that isn't vast locks only from the third combat room of the cycle on, a vast one (`01`, `02`, `06`, `13`) two times in three; the later flags (AltFireIntroduced, MistGatePassed, BladeIntro) bring it to about one in two; 11 entry doors leave no place for a materializer (in `af-relay-rooms.tsv`, the shared notes); and each stay in the biome has only two usable cards for the non-vast rooms, so a third one spawns nothing. The runners' "every relay room locks" fits their play: the shotgun taken, past the second combat room. Citadel's green towers are two healer obelisks (`BP_EnemyModifier_CitadelLockdownException`) in the room before the bridge activation: killing both ends that lockdown even while the miniboss lives. The R22 ranking still counts every Overgrown Ruins relay room as certain. |
| R24 | The runners' glitched and glitchless (23 Dec, the user) | The default configs the speedrunners expect: locked traits and trait levels as in the game (`disable_locked_traits = false`, `trait_level = -1`; they wrote 0, and the user chose -1), Trackerswarm as the Spitmaw Blaster's alt-fire, Tendrilpod as the Electropylon Driver's, and no fixed layouts. The seeds stay in the files behind a new switch, `seeds.enabled`, shipped false (the user); a set without it keeps its seeds on. |
| R25 | Forced lockdowns only (23 Dec, the user) | The runners want an option that removes every random lockdown and keeps only the forced ones (in Overgrown Ruins: the materializer lockdown at the shotgun, and the big room before the portal). The user's idea is a technique like the forced layout seed that keeps `SeenMaterializer` unset; the user doubts the shotgun is what sets it, and sees the lockdown come with the red dog's materializer. Asked of the RE session: what writes and reads that flag and how to clear it; whether a console variable or tweakable turns lockdowns or random templates off; whether a hook can switch a lockdown off as it starts, telling random from forced; and whether the spawner's template deck can be edited for the instant of a spawn, as the trait table is for a roll. The user's order: a game switch backed by the game's own API first (the safest), then editing the template deck, then a hook that switches a lockdown off as a last resort; no profile flag is changed (SeenMaterializer is a profile flag, not a game hook). Open. |
| R26 | Correction to R23 (23 Dec, RE-140 and RE-141: the model matched 7 of 7 rooms of the game's own suspended cycles in their cards and enemies; none had a carrier, so the lock chances are still a reading) | `SeenMaterializer` is set only together with AltFireIntroduced and MistGatePassed, and its tutorial room comes after the small rooms, so R23's "from the third combat room on" doesn't happen. In RE's reading, only the four fixed rooms always lock. The 13 template rooms (small: `AF_Mainpath_03`, `04`, `05`, `07`, `11`, `15` to `18`; vast: `01`, `02`, `06`, `13`), per first visit: neither flag 0; BladeIntro only about 0.12; SeenMaterializer about 0.5; both 0 in the first two combat rooms, then about 0.5. Over a whole first stay: the small rooms 0, the three vast ones about 0.11, 0.29 and 0.26; late stays about 0.4 to 0.5. That contradicts the runners' "every relay room locks"; what their report covers is open. The user (23 Dec): that reading is not good reasoning about what the game actually does, and a ranking by probability, though not wrong in itself, is very difficult to do in practice given the context and outside factors. So the R22 ranking stays: by distance, with all 17 relay rooms counted as lockdowns, as the runners saw them. It is revisited only when in-game evidence and RE's answer on what sets SeenMaterializer give something real to rank by. |
| R27 | Forced lockdowns only: RE's answers (23 Dec, RE-142 and RE-143; read in code, nothing tried in game) | **A game switch:** no console variable or tweakable (`HMQ.BlockAllEnemySpawns` stops room spawns altogether), but three reflected fields: `UProgressManager.ManualLockdownDisableRequests` (above 0, no lockdown counts in any room; the cheat commands `SetManualRoomLockdownEnabled 0` and `1` and `ResetManualRoomLockdown` write it), `UProgressManager.RoomIndexWithLockDisabled` (one room's lockdown is ignored; the co-op revive writes it) and each room's `bCanBeLockedDown` (false refuses a lock). Every carrier asks the progress manager, and only its update closes doors, so the carriers and enemies are unchanged and only the doors stay open. The fields don't tell forced from random: that goes by room (lockdown-rooms.tsv) or by the carrier's class (arena wave tracker, the shotgun's intro materializer and Citadel's lockdown healers are forced; the fixed rooms share classes with the random ones). **Steering the draw:** in Overgrown Ruins the templates are code, not a table. Using cards up picks the template but can't strip a carrier, and changes later rooms' fights or leaves them empty. A hook before `AddCategorySpawn` could drop a carrier, with its enemies. The other biomes keep templates on each room's spawner (RE-115). **Undoing a lockdown:** `EnableLockdown` is never called, and `DisableLockdown` on a carrier is undone at its next update. `MulticastLockdownChanged(RoomIndex, bNewLock, Source)` passes through ProcessEvent on every change; the fields above are the cleaner undo. **SeenMaterializer:** one writer, the pickup of AF_Prologue_02's tutorial shotgun, whose handler also spawns `BP_ChaserMaterializer_Intro` (a lockdown; it materializes the large chaser after 6 s). Only Overgrown Ruins' spawner reads it, at each room's spawn; the other biomes' spawners read no flag. No option chosen yet; the ranking (R26) is unchanged. In game (24 Dec, the layout visualiser's R11): picking up that shotgun set SeenMaterializer and SecondRewardGranted on the user's profile, so the setter is confirmed; the lock chances of R26 are still a code reading, and the ranking stays. |
| R28 | The overlay's first look in game (23 Dec, the user's screenshot, the live profile, extended at size 14) | The lines came out centred, in a block from the left edge to past the middle of the screen, white with a thin shadow, over the game's own top-left HUD, and unreadable over a bright scene. Cause: the game's heading widget centres its text block (RE-101), and the longest lines ran to 104 characters (the layout's source, the next acts with their biome names). The FPS and timings at the top right are the game's own Performance HUD: `PerformanceHUDSettings=Full` in all three profiles' `GameUserSettings.ini`. SpeedrunKit runs no stat command (only the layout variable and `srk_spawn`'s `SpawnActor`), and neither do the UE4SS mods in use. Fix: left-justified, a black outline and a stronger shadow, lines shortened and wrapped at 60 characters, 15 lines instead of 17 in extended, size 12, and the middle of the left edge by default. Not seen in game yet. |
| R29 | The draw in Echoing Ruins, Crimson Wastes and Fractured Wastes (23 Dec, RE-144; read in code, untested) | One draw for the three (`BP_RoomSpawner_Climax` and its children). A spawner draws once, when the player enters its room or a neighbouring one. A template is out while one of its enemy types is not unlocked or has its card used; with none left the cards are freed and it tries once more, else nothing spawns; the rest are drawn evenly. Cards are enemy types, and the deck remembers two used cards at most. The carriers are the ShieldTurret (the healer obelisk) in all three, and the materializer entries of Swamp Hulk (Echoing Ruins) and Ice Floating Shape (Fractured Wastes). Crimson Wastes' first stay (DesertIntro unset) runs intro templates only, so no carrier. Derelict Citadel and Abyssal Scar have no template-drawn carrier. The chances per room are in RE's notes; they are not used for ranking (R26). For the forced-lockdowns option, these 42 rooms are the table's "by template" rows, and RE-143's approach is unchanged. |
| R30 | What else changes when a room's lockdown is off (23 Dec, RE-145; read in code and Blueprint bytecode, untested) | The doors stay open, with no barrier or prompt. There is no lockdown notice or sound, and the music's threat level follows the enemies alone. A turret needs range and sight to come up, and can go back down, where in a locked room it comes up at once. The rabbit hole (`BPC_RabbitHoleUser`, blocked in a locked room) works during the fight. The suspend reason `Lockdown` no longer holds back a resume point (`Combat`, `Dmg` and `Hazard` still do). In co-op, the partner outside isn't tethered in. Spawns, the room clear, rewards and the spawner relays are unchanged. RE prefers clearing the room's `bCanBeLockedDown`: no record is made, so nothing can lock later. With `RoomIndexWithLockDisabled` or the counter the carrier's record waits, and releasing the field while the carrier is active with the player in the room, or at a room entry, locks the room. So the design for option 2 clears `bCanBeLockedDown` on the random rooms, instead of following the player with `RoomIndexWithLockDisabled`. |
| R31 | The lockdown switches at room entry (24 Dec, RE-146; read in code, untested) | The progress manager's room change, called natively from the pawn's room update, runs in this order: the room's activation (its spawner), the room index, `OnPlayerRoomChanged(PlayerState, NewRoomIndex, OldRoomIndex)`, a reset of `RoomIndexWithLockDisabled` to -1 when the new room is that one, then the lockdown update. So the one-room exemption is undone whenever a player enters its room; it is for the co-op revive. `ManualLockdownDisableRequests` has no such reset; only the three cheat commands write it. A carrier asks for its lock only from its own tick, never inside the entry. The handlers of `OnPlayerRoomChanged` pass through ProcessEvent before the entry's lockdown update (`TouristHUD:PlayerRoomChanged`, `AudioManager:OnPlayerRoomChanged` and three more). A hook on one can therefore set the counter for the new room, and the same entry applies it. The progress manager is a default subobject of the game state, got by `TouristHelperLibrary:GetProgressManager(AnyWorldObject)`. Its room indices are those of `GetLocalPlayerRoomIndex` and `GetRoomNameByIndex`. The design for option 2 uses this: the counter is 1 while the player is in a random room and 0 elsewhere. RE checked the plan against the code. `TouristHUD:PlayerRoomChanged` is bound in the HUD's BeginPlay and fires on a resume and a respawn too. Writing the 0 at once on leaving a random room whose carrier is alive locks the room just left for an instant: its doors move and the music's lockdown flag flips, until the carrier's next tick finds no player there. Writing it a moment later avoids that, but a forced room entered straight after could then lock up to 0.69 s late. So SpeedrunKit writes the 0 at once when the new room is forced, and a moment later otherwise. Lockdowns run with authority, so in co-op only the host's switch counts. |
| R32 | Clearing a room's `bCanBeLockedDown` (24 Dec, RE-147; read in code and assets, untested) | The attributes are instanced per room level: a placed `BP_AngenRoomAttributes` with its own `Attributes0`. The default is true, and 83 of 497 rooms store false. Rooms stream one by one, more than once per stay, and a reload makes a new actor with the level's value, so a write has to be made again at each show. The moment is a post-hook on `MasterOverseer:OnRoomShown(StreamActor)` (`StreamActor.RoomIndex` is the room index), or a room entry. Finding the room's actor takes `FindAllOf("LevelGenRoomAttributeActor")` matched with `RoomOverseer:GetActorRoomIndex`, or `MasterOverseer:GetRoomIndexByLevel`; the room record's own reference isn't reflected. Nothing else writes or reads the flag (only `ActivateRoomLockdown`). Limits: clearing it doesn't open a room already locked, and a refused carrier stays refused until it reactivates. Kept as the fallback for option 2: it works per room and has no co-op limit, but it needs the room's actor found again at each show. |
| R33 | Forced lockdowns only, built (24 Dec; the user chose option 2, then "Build, off in both") | A rules setting, `random_lockdowns`: left out or true, the game's own lockdowns; false, only the ones that come every time. `glitched` and `glitchless` ship false. The room table, `Scripts/srk_lockdowns.lua`, is derived from the RE session's lockdown-rooms.tsv: its 55 "by template" rooms are random; its "every first visit" rooms, the five arenas and AF_Prologue_02 (the tutorial shotgun's materializer) are forced. A hook on `TouristHUD:PlayerRoomChanged` (the local player's entries) writes `ManualLockdownDisableRequests` through `TouristHelperLibrary:GetProgressManager`: 1 at once in a random room, 0 at once in a forced room, and 0 after 100 ms elsewhere, unless a newer entry came. A hook on `MulticastLockdownChanged` only counts locks. Left to the game with the rules off, in a daily challenge and in the Tower. `srk_lockdowns forced|all|off` switches it for testing, and `srk_status` reports it. Not tested in game. |
| R34 | The overlay's second look in game (24 Dec, the user, df775ed installed) | Better, but still a bit too big and badly placed; the user wants it on the right, where the game's Performance HUD was in the first screenshot (the right edge, a fifth of the way down, below the objective text). Now size 10 instead of 12, a 1-pixel outline, and a new default place, `upper-right`: the right edge at 0.2 of the screen's height, top-aligned. `upper-left` is its mirror. The log of that session: every hook registered, no errors, and at `srk_status` the lockdown switch had the room right (room 14 AF_Prologue_02, forced). Not seen in game yet. |
| R35 | The third look in game, and 0.4.0 (24 Dec, the user: "check logs; if all good let's publish 0.4.0") | The log: the overlay in extended mode at `upper-right`, size 10, left-justified true and outlined true; every hook registered; the lockdown switch read room 14 AF_Prologue_02 as forced, with no lock seen and no problem. The resumed cycle's weapons came with alt-fires the set turns off (a pistol pickup with Shockstream, the Spitmaw Blaster with Blast Shell): the README's limit on weapons restored from a suspended cycle. Released as 0.4.0: the runners' configs, `seeds.enabled`, forced lockdowns only, and the readable overlay. |
| R36 | The resumed cycle's odd alt-fires (24 Dec, RE-151; checked against the suspend saves and the day's UE4SS.log) | All three were saved weapons being restored, not rolls. On a resume the player spawns with a new default sidearm, which rolls (Proximity Mine), and then the suspend data gives back the saved weapon (the Spitmaw Blaster with Blast Shell and Slug Shot) and the room's saved pickup (the old sidearm, dropped when the shotgun was taken, with Shockstream). Each restore raises `MulticastSetupWeaponForPlayer`, and `FindTraits` leaves at once on the weapon's `TraitsFound`, so the table isn't read. The shotgun was rolled when its room first loaded in that cycle, before 23 Dec 02:10. In a run from a new save, the tutorial room loads while SeenMaterializer is unset, and its shotgun rolls through the table like any pickup, so the set applies. To tell a restore from a roll, read the weapon's `TraitsFound` before the call: true means no roll. |
| R37 | The log tells a restore from a roll (24 Dec, the user: "Do it") | Before each set-up call, SpeedrunKit reads the weapon's `TraitsFound`. True means the game won't roll it (RE-151), so the table is left alone, and the log says `set up with the traits it already had (no roll)` instead of `rolled with set`. srk_status counts those weapons, and the overlay's last roll stays as it was. A weapon without the flag, such as the melee blade, is handled as before. Not tested in game. |
| R38 | Overgrown Ruins' big rooms before the teleporter keep their doors open (24 Dec, the user, from the runners' clips) | The runners are happy with the mod but for one thing: in the runners' clips the same movement once went through the closing doors of the big room before the boss teleporter, and once met the closed room's invisible wall before the doors had moved. First read as "every Overgrown Ruins lockdown" (0.4.1, a zip only); the user then: in the seed layout there are three lockdowns, the shotgun's (stays), the one on the path to the key with the two healer obelisks (stays) and the big room before the boss and teleporter (goes). So 0.4.2 opens `AF_MainpathLarge_00` and `_01` only (their relay brings a Titanops; R20 puts both before the portal). Priority reversing (RE-P024): no door, reward or objective there needs the lock; a lock moves with its carrier, so the relay's Titanops could lock the next room it follows the player into, so after an opened room the switch stays at 1 in rooms of no class until a forced room, another biome or another cycle. The boss door (`AF_PreBoss_02`) is a key lock and the boss room has no lockdown. Not run yet. Fingerprints: glitched `97a012`, glitchless `1cdfd1`. |
| R39 | Seed lists draw one at random (24 Dec, the user, from the runners) | 0.4.2's Overgrown Ruins lockdowns worked as intended in game. Next: when a biome's seeds list gives one story state several seeds, SpeedrunKit draws one at random at each read of the rules (start-up, `srk_apply`, `srk_use`), and that one is the layout until the next read. `glitched` and `glitchless` test it with Derelict Citadel's first visit: its 103 fast-tower layouts (`CI_CentralTower_Floor_05`, the layout viewer's Tower column, R17), all in the layout table's first-visit folder `0`. Every other layout is left to the game (`others = "random"`), as with 0.4.2's seeds switched off; the single picks of 0.2.0 stay in the files, commented out. The log and `srk_status` name the drawn seed and the count. Not run in game yet. Fingerprints: glitched `d74165`, glitchless `5ae6ec`. |
| R40 | A rules file that doesn't load says so (24 Dec, the user: "add it") | Two runners' edits broke their file silently: one removed the seeds block and the traits went random; the other's `phase3.lua` left `weapons` open after Dreadbound and ended with `},`, a Lua syntax error, so its weapon picks never applied. 0.4.4 shows the load error on the overlay's line 2 (`rules error: phase3.lua:101: unexpected symbol near <eof>`, and whether an earlier set is still in use), once as the game's HUD notice at the next cycle start, and in `srk_status`, until a set loads. The runners' `phase3.lua`, its two braces fixed and the 0.4.3 seeds block (Derelict Citadel's fast towers) put in, goes to them in the test zip, not in the repo. Not run in game yet. |
| R41 | The runners test 0.4.4 (24 Dec, the user: "speedrunners tested, seems to work, we can publish new version on nexus") | The runners' test zip (0.4.4 with their `phase3.lua`) works for them, Derelict Citadel's fast-tower draw included. 0.4.4 goes to Nexus 110, built from the repo alone (no `phase3.lua`). |
| R42 | The developer keys (24 Dec, the community-mods session, then the user: "if we can't disable it, let's disable the frame time display and debug mouse aim") | UE4SS's CheatManagerEnablerMod gives the controller a cheat manager whose debug key switch is on from its constructor, so Space (also jump) toggles `stat fps` and `stat unit`, M a debug mouse aim, the digits a debug enemy type (RE-163). Runs don't need the enabler; only `srk_spawn` does. 0.4.5 writes `bDebugKeysEnabled = false` on the controller's cheat manager at each ClientRestart (and 2 s later if the enabler had not made it yet) and at each cycle start; `srk_spawn` refuses without a cheat manager. The README says to set `CheatManagerEnablerMod : 0` for runs. Not run in game yet. |
| R43 | SpeedrunKit for runs only (24 Dec, the user: "let's publish megadebug as a separate mod, and we focus speedrunkit on speedrunner user experience, they are getting confused from everything that is not speedrunning") | 0.5.0 drops `srk_spawn` (MegaDebug's `md_spawn` does it; it needed the cheat manager), `srk_level` (a test aid) and `srk_biome` (now MegaDebug's `md_biome`), and the README's developer test plan. SpeedrunKit no longer needs UE4SS's CheatManagerEnablerMod; it still switches the developer keys off if another mod keeps it on. The rules files' comments lost their `srk_level` line, so the fingerprints change. Not run in game yet. |
| R44 | The Electropylon Driver with no alt-fire (24 Dec, the runners' save, the user's four tests; RE-P025) | In `glitchless`, from a runner's save after the Nemesis fight: after the Act 1 ending, the pylon in its Echoing Ruins weapon room came with no alt-fire; after a suspend and resume it came with Tendrilpod. The profiles show why: none of the three Echoing Ruins saves before the resume had `AltFire_TentacleGun` in `InventoryData.WeaponTraits`, though they had the biome's story flags; the post-resume one did. The game unlocks a biome's alt-fires on its biome change only with the player's character present, and the Act 1 ending's restart (like a death's) destroys the character first (RE-P025). With Tendrilpod the set's only alt-fire for the pylon, the game's unlock filter left none. The user: only re-running the unlock fixes the bug; a warning for the rest. 0.5.1 calls the game state's `BPC_PlayerWeaponProgressManager:OnBiomeChanged(current biome)` after each ClientRestart (rules on, not the daily challenge or the Tower), and logs `no alt-fire:` for a ruled weapon that still comes without one. Not run in game yet. The analysis: `.claude/tmp/2026-12-24-pylon-altfire/analysis.md`. |
| R45 | The fix seen in game (24 Dec, the user: "done, read logs") | 0.5.1 with `glitchless`, a fresh `Saved_MDTest5` from the runner's baseline: the Act 1 ending, then the pylon room. `UE4SS.log`: the respawn's sidearm rolled at weapon level 15, then `rolled with set "glitchless": Electropylon Driver, weapon level 15 … alt-fire Tendrilpod 1; Silphium Extractor 1`; no `no alt-fire` line and no unlock failure. The save: `TentacleGun` at level 1 in `InventoryData.WeaponTraits` with no resume, and the pylon pickup's state holds trait 69. |
| R46 | Nemesis' platform that doesn't split (24 Dec, a speedrun.com moderator for Returnal to the user; the user: "Build it") | The report: at the start of phase 2 the platform should split in three, about 75% of the time it doesn't, and suspending the cycle fixes it. The cause, `read in code` here and checked in the reverse-engineering notes (RE-P032): in `CI_Boss_00` three holders (`BP_BigPlatform1_Floating`, `2_Floating` and `3_Floating`, class `BP_JudgeBoss_BigPlatform_C`) carry the floor, six pieces each. They hang from the locators `BP_BigPlatform1`, `2` and `3`, and `SEQ_JudgeBoss_BreakingPlatform2` moves locators 2 and 3, so it is the loss of holders 2 and 3 that stops the split. At BeginPlay each holder binds `OnAttachedPlatformDestroyed` to the `OnEndPlay` of its one floor piece tagged `BigPlatformBind`; that handler ignores the reason, waits 3 s and calls `K2_DestroyActor`, which detaches the floor and leaves it where it is. Hiding a level ends play for all its actors (`UWorld::RemoveFromWorld`, engine module `0x180ba1c30`). The wait goes on while the level is hidden, but not while the game is paused, and a wait that ends in a hidden level is dropped (`AActor::ProcessEvent`, `0x18037c400`). So a holder goes when its level is back in the world by the time its 3 s end. What hides the arena: `BP_JudgeBoss_CitadelBossBattleManager`, placed in `CI_PreBoss_00`, asks for it at its BeginPlay and drops it at its EndPlay, so it goes and comes with that room. That turning away and back is the usual trigger is a `hypothesis`. 0.5.2 hooks `/Script/Returnal.LevelGenRoomStreamingActor:OnLevelShown` and, in `CI_Boss_00`, calls the game's `/Script/HMQGame.HMQGameBlueprintLibrary:UnbindAllEvents(holder, piece)` for each holder and tagged piece. It does so at every show, since BeginPlay binds again; that bind is the only one a holder has on a piece. Hanging the floor back on later would not do: the boss uses the holders in phase 2 too (`MovePhase2Logic`, `OnRep_Phase2BossNearestPlatform`). No Blueprint of the boss and no native platform function destroys a floor piece, so no real use of the handler is lost. In game (24 Dec, a runner's four logs, 0.5.2 with `glitchless`): both hooks fire and no unbind failed. The platform split in all four fights (the runner, through the user), and `srk_status` typed in the arena 76 to 123 s after its last show found 3 of 3 holders each time: the fix is `confirmed in game`. About one fight in four splits anyway, so four in a row by luck are about 1 in 256. In three of the runs the log has the arena shown for 0.3 s, hidden, and back within 3 s (0.57, 1.18 and 2.09 s; one of them also had a gap of 3.25 s). That does not show the cause at work: the lines name the room and not the level, and each run had one more show than it has lines, so what went and came back may be another level of the arena (RE-P032). Not known: whether the holders do go without the fix (no run with `srk_off`), so the cause stays `read in code`; which level that was (the hooks' `LevelStreaming` argument says it, once it is logged); and co-op (the holders are not replicated, so each player's game has its own). Outside the game: `srk_tests`, and the real `main.lua` against a stand-in that plays the bug as read. The log has a line each time the arena is shown or hidden (`OnLevelHidden` of the same class). Left to try, with no fight: `srk_off`, turn away from the room before the arena and back a few times, and `srk_status`; fewer than 3 holders is the bug as read. |
| R47 | The Tower of Sisyphus, a start weapon and the set's rolls, offline only (24 Dec, the user: "speedrunners right now just want a certain weapon and loadout in there"; "Build it") | 0.6.0, from what is read and seen: the Tower's door strips the player with `RemoveGear`, which hands out the default weapons (RE-168); `PlayerCharacter.DefaultGun` holds the default gun (RE-165), and yakuzadeso's Custom Starting Weapons (Nexus 54) sets it on the player and on both class defaults; Tower weapons roll from the trait table like any other (RE-076); the game answers `TouristSocialManager:IsConnectedToServers` (RE-076), reached through the game instance's `GetSocialManager`; a restart's biome change comes before its new player exists (RE-P025); and our own logs show the starting sidearm rolling through the roll hook at a cycle start (`rolled with set "glitchless": Modified Sidearm SD-M8, weapon level 0`, 24 Dec). Since then (Priority reversing, 24 Dec, read in code): a Tower score is submitted when the run ends, with no connection check in the game, and a failed submit is not kept by the game; any scored run writes the profile's local Tower bests; a run without the play mode (no `BeginTimelessTower`, which only the start elevator of `TT_Bottom_00` calls) has no score, submit or best (RE-P029, RE-P026). Every player's weapons roll on the host (RE-P031). `OnEnemyKilled` counts only kills by the player's own hit (RE-P028). Not run in game yet. |
| R48 | The Tower set seen in game (24 Dec, the user: "done, read the log"; Steam offline, `srk_use tower`) | 0.6.0 (11e49cb). `UE4SS.log`: both door hooks registered (RemoveGear native, the door's `Interact` a script hook, registered again when its Blueprint was loaded anew); at the door, "start weapon Electropylon Driver put in: the player's class defaults, the player" and the game's answer offline; then `rolled with set "tower" in the Tower: Electropylon Driver, weapon level 0, owned by BP_PlayerCharacter_C: alt-fire Tendrilpod 1`; two restarts in biome 13 each rolled the same gun, with the class defaults and the player holding `BP_Player_PylonLauncher_WithTraits_C`; on entering Echoing Ruins the game's own gun was put back, and the next cycle had `BP_Player_Pistol_WithTraits_C`, with its rolls left to the game. A second door use worked the same. Every gun owned by `BP_PlayerCharacter_C` in our logs rolled an alt-fire only (levels 0 and 15), while a pickup at level 15 rolled an alt-fire and a tier-1 trait. The overlay was off, so its Tower texts were not seen. |
| R49 | The set `tower` takes the runners' Tower configuration (24 Dec, the user: "the speedrunners gave me their expected configuration for tower, based on version 0.4.4 of the mod ... our current "tower" config should conform to speedrunners phase3 lua") | Their file is the `phase3.lua` of the 0.4.4 runners' zip (with its two brace fixes): `rules/tower.lua` is that file with the Tower part added (`enabled`, `only = true`, `start_weapon` Electropylon Driver, which their file doesn't name) and the stale `srk_level` mention dropped. With `only = true` its `random_lockdowns` and seeds change nothing (main game left to the game; the Tower has neither). Self-tests check the sidearm's, Dreadbound's and the Spitmaw Blaster's picks. Not run in game yet. |
| R50 | The set `tower` made easy to copy (24 Dec, the user: "make the tower config optimal, the speedrunners copy paste not knowing stuff") | `rules/tower.lua` keeps only what changes something in the Tower: the Tower part, `disabled_altfires` and the 20 picks, the same as R49's. Gone: `disable_locked_traits = false` and `trait_level = -1` (the game's own values, the same as leaving them out), and `random_lockdowns` and `seeds` (nothing with `only = true`), with the dangling comment fragments and tabs. Its comments say how to use and copy it, that the start weapon comes with its alt-fire only, and which alt-fires need their biome first (RE-077: four need none, Shieldbreaker also needs the sword). Not run in game yet. |
| R51 | No start weapon in the set `tower` (24 Dec, the user: "if the runners didn't set a starting weapon that means they are good with the pistol") | `start_weapon = ""`: the Tower's door hands out the Modified Sidearm as in the game, so no default gun is swapped; the set's rolls still apply in the Tower, the sidearm's included (its alt-fire, Voidbeam; its tier picks on sidearms that drop). The swap stays for sets that name a start weapon (seen in game, R48). Not run in game with the sidearm yet. |
| R52 | Disgorgers in the set `tower` (24 Dec, the user: "speedrunners also want to restrict disgorgers to be only absolution and dire-beam"; "restricting/allowing potions ... in both story and tower ... each config ... a different array of potion ignores"; "Replace them"; glitched and glitchless: "Nothing for now") | 0.6.1's `disabled_consumables`, by in-game name (the 35 of the game's databank). Read in code by Priority reversing: the Disgorgers come only in the Tower, from altars (their own list of four, picked at the first overlap), key chests (TT_KeyChest_A) and Tower elites (TT_KeyChest_B) (RE-P033); every consumable reaches the world through five mechanisms, each with its own reflected point (RE-P034). Built: the altar's "Reward Item" rewritten as its room is shown; a chest's or an elite's left-out Disgorger replaced a tick after its begin play, through the player's own `LootSpawner:Server_SpawnManualLoot` (shared, no fly-out), the old one destroyed once the new one has appeared (RE-P033's details). Other consumables, when a set lists them, warn and still appear. After review: the replacement flies out like the old one from where it started, an altar's item stays (by `SpawnedItem` and by place), a pickup is handled once, and a set without a Tower part that is on gets a warning at load. Not run in game yet. |

What follows from the answers:
- **R1:** a UE4SS mod is acceptable for every runner.
- **R2:** the rules are per runner. "Reproducible" here means one runner's rules file gives the same result in every session and on every machine. Nobody needs identical drops.
- **R3:** the route must work from a fresh profile, which has no trait progress at all.

## How the game picks a weapon's traits

All `read in code` (RE-064 to RE-068). The tier count, unlock goals and stat-block sums also match saves the game wrote. No roll has been watched in game.

- **When:** every weapon rolls for itself when it is set up (`FindTraits` in `BP_PlayerWeaponWithTraits`), so chests, drops, shops and rewards all roll the same way.
  - The roll happens as soon as the pickup begins play, not when you collect it. Collecting it does not roll again. The path is `AWeaponCollectible::BeginPlay` → `ServerRelay.ServerTrySpawnWeaponObject` → `SpawnWeaponObjectForPlayer` → `SetupWeaponForPlayer`.
  - The source only changes the weapon level: `Improved` pickups add 1 or 2, `Shop` adds 3.
  - Nothing rolls before the profile has the flag `AltFireUnlocked`.
  - A weapon restored from a suspended cycle is rebuilt from the save, not rolled.
- **What a weapon gets:** one alt-fire, plus one trait per tier its weapon level reaches.
  - Tier 1 always, tier 2 from level 5, tier 3 from 15, tier 4 from 25.
  - The weapon level is the player's proficiency, plus the source's bonus.
- **The pools:** `GunTraitSpawnDataTable` has one row per weapon.
  - The 11 alt-fires: seven of them join only after their biome is entered.
  - Three tier-1 traits, and two traits for each of tiers 2 to 4.
  - Every entry has `Chance` 1, so each draw is uniform. An entry with `Chance` 0 cannot be drawn at all.
- **What the profile limits:** only traits the profile has unlocked can be drawn. The exception is one draw per weapon that may also produce a locked trait.
  - A locked trait comes at most one level above the profile's level, and does nothing until 15, 45 or 100 kills unlock it.
  - Levels are capped by the profile and by the weapon level (1 below 10, 2 below 20, 3 from 20). Within the cap, levels 1, 2 and 3 are drawn with weights 0.2, 0.3 and 0.5.
- **Where the profile keeps it:** the profile's inventory `WeaponTraits`, as `<weapon class>.<trait>` and `AltFire.<name>`.
  - `WeaponTraitsProgress` is only a display copy.
  - Its `None` entries are alt-fire progress.
- **Randomness:** every draw uses the C runtime's `rand()`, the same generator as the layout draw, seeded once per launch (RE-067).
  - A forced layout seed does not fix traits.
  - `-FixedSeed` is unlikely to, because real-time play changes how many draws come first (`hypothesis`).
  - So the same traits on every machine can only come from setting them, not from a seed.
- **The game's own switches** (RE-068). Each applies to every weapon:
  - `disable_locked_traits`: every pool entry becomes drawable whatever the profile says, and nothing comes out locked.
  - `force_trait_level`: every trait and alt-fire gets that level.
  - `one_kill_level_up`: a locked trait unlocks after one kill.
  - `override_stat_blocks`: fixed stat-block levels.

  A Lua mod can set them through `HMQTweakableBlueprintLibrary` (RE-061).
- **The developers' override** (RE-068): a weapon spawner component that, once added to the game state, gives the next weapon that sets itself up exactly the queued alt-fire and traits, with no roll.

**The pools** (`read in code`, from `GunTraitSpawnDataTable`; the game's internal names). The in-game names differ, and differ per weapon: the same value 21 is "Acid Clouds", "Payload Rounds", "Thermite Rockets" or "Shattering Discs" (RE-072). SpeedrunKit carries the in-game names and accepts them in the rules.

| Weapon | Tier 1 | Tier 2 | Tier 3 | Tier 4 |
|---|---|---|---|---|
| Pistol | HomingRocket, SnubNoseBarrel, Ricochet | BurstedShots, Piercing | PowerShot, Shrapnel | DamageOverTime, InstantReloadChance |
| BionicShotgun | HyperAccuracy, SlugShot, SnubNoseBarrel | RapidFire, Flak | PrecisionBonus, Stagger | Payload, Piercing |
| GooGun | BouncingProjectiles, PoisonTrail, GooDuration | ExplodingBullets, Ammo | Pestilence, ShieldingGoo | BulletPortal, Miasma |
| KineticRifle | Shield, CriticalHit, Ricochet | HighCaliber, WindUp | LifeLeech, Payload | HyperAccuracy, CombatAptitude |
| PinPointer | Piercing, Retarget, Waves | DamageOverTime, Shrapnel | BeamTurret, SecondaryBullets | Oscillator, Turret |
| ShellCaster | FireRate, DoubleExplosion, BouncingProjectiles | Shrapnel, AttachingProjectile | Ammo, GravityNegate | AuxiliaryProjectiles, SimmeringBomb |
| PylonLauncher | HealthDrop, MoneyDrop, BurstedShots | DamageBonus, FireRate | Ammo, MeleeBonus | MeleeSynergy, Shield |
| RocketLauncher | InstaObolites, ExtraProficiency, CriticalHit | Ammo, Shrapnel | SlugShot, FullAuto | Payload, EmpoweredSalvo |
| DiscLauncher | AdrenalineBonus, Payload, AltFireBonus | BurstedShots, Ammo | Shrapnel, Retarget | BulletDestroyer, ChargingBonus |
| CrystalGun | Ammo, OboliteCollection, Stagger | DamageMitigation, LargeBullets | ReturnDamage, Flak | DamageBonus, OboliteGenerator |

**Alt-fires:**
- Every weapon shares the same 11.
- Available from the start: Grenade, Lightning, HomingBarrage, HorizontalBlast.
- Available once their biome has been entered:
  - BreakShot and BeamGun: Crimson Wastes. BreakShot also needs the melee ability.
  - Sniper and VerticalBlast: Citadel.
  - TentacleGun: Echoing Ruins.
  - WaveGun: Abyssal Scar.
  - LandMine: Fractured Wastes.
- BugGun, CurvingShots and a deprecated CriticalShot exist in the data, but no weapon's pool has them.

**From UE4SS's own documentation** (`read in code`):
- v4.0.0 added a Lua data-table API (`FindRow`, `ForEachRow`) whose rows are references: "modifications directly affect the DataTable". It does not say whether edits to entries nested in a row's arrays work.
- A `RegisterHook` callback on a Blueprint function runs after the function. Only native (`/Script/…`) functions get a callback before. So a mod cannot step in just before `FindTraits`. It needs a native function, or no hook at all.

Sources: [UDataTable](https://docs.ue4ss.com/lua-api/classes/udatatable.html), [RegisterHook](https://docs.ue4ss.com/lua-api/global-functions/registerhook.html), [v4.0.0 release notes](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0), [v3.0.0 release notes](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v3.0.0).

**Refuted by the code:** my earlier idea that unlearning a bad trait plus `disable_locked_traits` would make it never appear. The switch makes unlearned traits drawable.

## Routes, least change first

| Route | Never or less often (R4) | Force a weapon's traits (R6) | Fresh save | Same on every machine | Status |
|---|---|---|---|---|---|
| **1. Save edit:** unlearn bad traits in the profile | Less often, and only as a locked trait that does nothing until unlocked. Not never. | Only the weapon carried in a suspended cycle (rebuilt, not rolled) | No | Yes: a file | `read in code` (RE-066); untested |
| **2. The game's switches** | No | Only the level (`force_trait_level`) | Yes | Yes | `read in code` (RE-068); untested |
| **3a. A Lua mod that edits the trait table in memory**, but only for the instant of each roll: `Chance` 0 means never, a lower `Chance` means rarer | Yes, per trait, within its tier | Yes: every other entry of each tier and the alt-fire at 0, plus `disable_locked_traits` and `force_trait_level` for unlearned traits and a fixed level. Both are set only during the roll. | Yes | The rules, yes. Drops stay random. | `hypothesis`: the Lua API exists (docs), and the hook is a native function (RE-074). The table is never left edited, because the daily challenge builds its loadout from it at moments of its own (RE-076). |
| **3b. A Lua mod that fills the developers' override** before the chosen weapon sets up | Possible only by doing the whole roll in Lua | Exact: the listed alt-fire and traits, no roll | Yes | Yes, fully | `hypothesis`. The hook: the native `/Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer`, which every set-up goes through, with `self` the weapon (`read in code`, RE-074); by the docs a callback runs before native functions. The spawner needs one `ClearTraits()` after it is added, or the first list is read one place off (RE-074). Untested. |
| **4. A pak** with the same `Chance` values | Yes | Like 3a | Yes | Yes | `hypothesis`. It redistributes game data, needs one pak per ruleset, and needs rebuilding after each game update. A fallback only. |

**Recommendation:**
- **Route 3a.** It is the smallest change that covers R3, R4 and R6. It is one mod with one native hook. It writes no file, keeps the game's roll as it is, and leaves the table as shipped between rolls.
- **Route 3b** comes later, if runners want exact traits without 3a's two global switches.
- **Route 1** is for anyone who will not mod. It cannot deliver "never".

## First prototype: SpeedrunKit 0.1.0 (built 23 Dec 2026, not tested in game)

[README.md](README.md) has its install steps, rules format, commands and tests (T0 to T3). It is route 3a.

It ships R10's rules sets as files in `rules/`:
- `default`, `glitched` and `glitchless`;
- `template`, which lists every weapon's options by in-game name, for runners' own sets.

`settings.lua` picks the set used from start-up, and `srk_use NAME` switches in game (R2: each runner picks).

Two consequences for `glitched` and `glitchless`, from the code (`read in code`):
- **Unlearned traits:** a Spitmaw Blaster tier-2 trait that the profile hasn't unlocked could only come as the weapon's one locked trait, so on a fresh profile that tier would often give nothing (RE-064, RE-074). Both sets therefore turn on `disable_locked_traits`, at the user's choice on 23 Dec.
  - It applies to every weapon: every pool entry can roll, and none comes locked.
  - Levels still follow the profile, at least 1 (RE-068).
- **Alt-fires:**
  - The biome filter on alt-fires reads no switch, so "no locked traits" leaves it in place (RE-077).
  - With five alt-fires off, a profile that has never entered another biome gets only Blast Shell. Each biome's first visit adds its own, and the unlock stays in the profile, so a well-travelled save has them all from the start.
  - Before the flag `AltFireIntroduced`, the game gives Trackerswarm itself, outside the table (RE-064 step 4).

How it works:
- **Edits only during a roll.** The daily challenge builds its loadout from the same table at moments of its own (RE-076): when the game connects to its servers, on a refresh, and when a challenge period begins. So the table is never left edited.
  - In the callback before the native `/Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer`, the mod writes the rules into that weapon's row and sets the three switches. Every roll runs inside that call, on the game thread (RE-074).
  - In the callback after it, the mod puts the game's own chances and the default switches back. If that callback never came, the same happens at the next tick.
- **Rolls it leaves alone, with the switches at their defaults:**
  - in the daily challenge: `TouristGameplayStatics.IsChallengeMode` or `SocialChallengeManager.IsChallengeModeActive` is true;
  - in the Tower: the current biome is 13 or 14;
  - every roll once `SocialChallengeManager.StartChallenge` has run in that game session (RE-076);
  - when either challenge check or the biome cannot be read.
- **The table:**
  - It uses the member names RE-073 read, and checks them against what the game reports.
  - `srk_status` checks that between rolls the table holds the game's own chances.
- **Mistakes in the rules:** keys are matched like names, and unknown keys, unknown names and empty pools are reported, not silently dropped.
- **What it writes:** nothing. No files, saves or flags.
- **`srk_off`:** the game's own rolls, for the tests and for comparing.

Review: one by reading, on 23 Dec 2026. Its three important findings are fixed:
- the getters were called without their default value;
- a typo in a key was silently ignored;
- a table reloaded at the same address could be skipped.

`srk_selftest` has 65 checks; from the command line, with the baseline, there are 107. The reviewer hand-traced the first 42 and I traced the rest. Nothing has run: there is no Lua runtime here.

**Open:**
- **The daily challenge:** the checks above are read in code (RE-076), not tested. Whether a challenge can even be listed with Steam offline is not read, so being offline is not the guard. Until the checks are seen working, the README says to type `srk_off` before a daily challenge.
- **In game:** whether the member names, the calls and the read-back behave as read. T1 and T2 will show, and until then everything above is `read in code` at best.

## Tested in game (the user's run, 23 Dec 2026, about 23:49 to 23:55)

The run used the main save (backed up in `returnal-save-editor/saves/before-speedrunkit-2026-12-23/`), with Steam offline and the mod as at b07763d. The evidence is the user's report and `UE4SS.log`.

| What | Result | Status |
|---|---|---|
| T0, `srk_selftest` | 65 passed, 0 failed | `confirmed in game` |
| The roll hook on `PlayerWeapon:MulticastSetupWeaponForPlayer`, and the `StartChallenge` hook | both registered at start-up | `confirmed in game` |
| Reading the trait table with RE-073's member names | all ten rows read, every chance 1, no warnings | `confirmed in game` |
| Listing the row struct's members (`GetRowStruct`) | it found nothing; the RE-073 names were used as they are | `confirmed in game` |
| The switch calls (`Get/SetTweakableValue*`, FName, default, out state) | reported false, -1 and false, with `OutState=0` (Success) | `confirmed in game` |
| The callbacks before and after a roll | each roll was logged after it finished, with its traits read from `TraitsRuntime` | `confirmed in game` |
| Melee weapons | pass through the same hook, and are left alone as "not in the trait table" | `confirmed in game` |
| The table between rolls | holds the game's own chances | `confirmed in game` |
| A rules set changing a roll (first run) | not seen. A Spitmaw Blaster at weapon level 0 rolled Wide Maw and Doombringer, which either set allows, and the log did not name the set. | superseded by the second run |

**Second run** (23 Dec 2026, 00:05 to 00:10, the mod as at a634359, same save):
- The set was switched from `default` to `glitched` with `srk_use glitched`, and the log says "rules set "glitched" ready … 0 warnings".
- `srk_status` showed the plan:
  - each weapon's tier-1 pick;
  - the Spitmaw Blaster's tier 2 limited to Rapid Spitter;
  - six alt-fires.
- It also showed `disable_locked_traits` "rolls get true; between rolls the game reports false", and the table holding the game's own chances between rolls.
- A Spitmaw Blaster then rolled under `glitched`: Slug Shot and Blast Shell (log line and the user's screenshot). Under `default`, a Spitmaw Blaster had rolled Wide Maw and Doombringer.
- The user confirmed in game that it worked.

| What | Result | Status |
|---|---|---|
| `srk_use NAME` | switched to `glitched` and loaded it with no warnings | `confirmed in game` |
| The switches during a roll | set for the roll, back to their defaults between rolls | `confirmed in game` |
| A rules set changing a roll | the Spitmaw Blaster's tier 1 and alt-fire followed `glitched`, and the table was put back | `confirmed in game` (the user, one roll) |

One roll is little evidence on its own: Slug Shot has 1 chance in 3 without the mod. Still to see:
- **More rolls:** more weapons' tier 1 under `glitched`;
- **Tier 2:** a Spitmaw Blaster of weapon level 5 or more, for its tier-2 pick;
- **`glitchless`;**
- **Challenge and Tower:** the daily-challenge and Tower checks.

The equipped Sidearm's Shockstream had been rolled at 00:05:54, under `default`, before the switch.

**Third run** (23 Dec 2026, 00:52 to 01:01, the mod as at f9e40ed with `glitchless` selected in the installed `settings.lua`):
- **The save:** the test slot `Saved_SRKTest` (launch option `-saveddirsuffix=SRKTest`) held the user's save from before the tests.
  - Its validity file lacks `bSuspendAndResumeDataValid`, so the game started a new cycle at Helios.
  - A resume does not clear that flag. The flag is cleared by quitting without suspending, a death, a restart, the Tower, or a failed integrity check (RE-078); this save had one of those.
  - The same holds for the earlier runs. The Sidearm rolled at the start of each, which a resume would not do, so the Spitmaw two rooms in was a random drop. (`confirmed in game`: the user saw a new cycle start; the flag was read in the file.)
- **The Sidearm:** under `glitchless` it rolled Proximity Mine, then Doombringer. Neither is one of the five disabled alt-fires.
- **Spawned Spitmaws:** three were spawned with `SpawnActor /Game/Gameplay/Collectibles/Weapons/BP_ColWpn_BionicShotgun_WithTraits.BP_ColWpn_BionicShotgun_WithTraits_C`, which went through the same roll hook. All three rolled "alt-fire Horizontal Barrage 1; Slug Shot 1".
  - Without the mod, that alt-fire and that trait together have about 1 chance in 33.
  - Three in a row by chance is about 1 in 36,000.

| What | Result | Status |
|---|---|---|
| `glitchless`: the Spitmaw Blaster's tier 1 and its own alt-fire | Slug Shot and Horizontal Barrage, three rolls out of three | `confirmed in game` |
| A weapon's own alt-fire rule winning over `disabled_altfires` | Horizontal Barrage on the Spitmaw, while the list keeps it off the others | `confirmed in game` |
| `disabled_altfires` on another weapon | the Sidearm rolled only allowed alt-fires (two rolls) | `confirmed in game` (two rolls) |
| A weapon pickup from `SpawnActor` | rolls through the same hook as a dropped one | `confirmed in game` |
| A save whose suspend flag is cleared | starts a new cycle at Helios | `confirmed in game`; what clears the flag is RE-078, `read in code` |

**Still to see:**
- a tier-2 pick: `ModifyProficiency`, then spawn;
- the other weapons' tier-1 picks;
- the daily-challenge and Tower checks.

**Fourth run** (23 Dec 2026, 01:11 to 01:14, the mod as at 36d2084, `glitchless`):
- **Spitmaw Blasters:** five spawned ones rolled Horizontal Barrage and Slug Shot every time.
- **Tier 2 at weapon level 15:** the three spawned at that level rolled Explosive Spit in tier 2 every time.
- **Tier 3:** it varied (Critical Stagger, Backsplash), as it should, since the set leaves it alone.
- **The Sidearm:** it rolled Vertical Barrage, then Doombringer; neither is disabled.

So the tier-2 pick is `confirmed in game` (three rolls; 1 chance in 8 by luck).

`srk_spawn`'s own "spawned …" line is not in `UE4SS.log`, so the log does not show whether those pickups came from `srk_spawn` or from `SpawnActor` typed directly. The user reported the command as good.

## Predictable layouts for biomes 1 to 6 (research, 23 Dec 2026)

The user's next item (R13): a predictable seed for biomes 1 to 6, and the ways to get one, backed by facts. Only the rooms must repeat. Enemies, drops and the contents of chests and reward rooms may stay random. Nothing below is built.

### How a biome's layout is picked

All `read in code` (RE-001 to RE-006, RE-045 to RE-048) unless marked.
- Every biome load picks one of the shipped layouts (2,379 `.biolayout` files):
  - the story-state folder, spelled by the profile's story flags (RE-047);
  - the variant folder, from the profile's template decks (RE-048);
  - a file, with odds by its layout count (RE-002);
  - then a layout, drawn uniformly (RE-001).
- Every draw uses the C runtime's `rand()`, seeded once per launch from the performance counter (RE-003). So the same save gives a new layout each run (`confirmed in game`, RE-001).
- A layout's seed is its id. Layout 0's seed is the file id, and layout k's is entry k−1 of the file's seed table (RE-045).
- Three inputs replace the draw, checked in this order (RE-004):
  1. a resumed cycle's saved layout path and seed;
  2. the console variable `HMQ.LevelGenCacheForcedSeed`;
  3. `HMQ.ForceIdenticalLevelGen`.
- With a forced seed, the template decks are skipped and the whole story-state folder is searched for the file holding the seed (RE-005, `confirmed in game`).
- The variable is read at every biome load (RE-005), so a seed left set is searched for at the next biome too.
- **When:** entering a biome broadcasts `OnBiomeChanged` with the new biome. Then the generator is spawned, and its `BeginPlay` reads the forced seed (RE-079). The broadcast comes on every way in: doors, the boot menu, `-BootBiome`, restarts and resumes. `KickoffGeneration` first copies the profile's story flags into the level-gen parameters, then reads the forced seed and builds the folder from that copy (RE-081). So the flags that count are the profile's at that moment.
- **Where it searches:** `Content/LevelGen/<generator>/<digits>`. There is one digit per field of the biome's `<Biome>LevelGenInfo`, 1 when that flag is set (RE-081). In a daily challenge it searches the `Challenge` folder instead. No reflected function lists a folder's files.
- **A miss changes the profile** (RE-083, `read in code`, untested). With `HMQ.LevelGenFlagFallback` on, its default, a forced seed that isn't in the folder makes the game remove that biome's folder flags from the profile and search again.
  - In Overgrown Ruins that removes ten story flags (`BladeIntro` to `HouseKeyFound`) and sets `FirstPlay` and `ChaserIntro`. In the other biomes it removes the biome's flags.
  - If the second search misses too, the load never finishes.
  - With the fallback off, a miss only fails the load.
- In the daily challenge, the file and the layout come from the generator's own stream instead of `rand()` (RE-001, RE-002).

### What a forced seed fixes

| | Fixed? | Status |
|---|---|---|
| The rooms and how they connect | Yes | `confirmed in game` in all six biomes (RE-012 F2, F3) |
| Health and max-HP pickups | Yes: the layout file places them | `read in code` (the layout files; the editor's seed sheet) |
| A room's sublevel dressing, such as its hazards | No: drawn with `rand()` as the room loads (RE-082) | `read in code` |
| Enemies | No: the room's spawner choices and elite modifiers draw from `rand()` (RE-082) | `read in code` |
| The contents of reward rooms and chests, enemy drops, weapon drops | No: they aren't in the layout files, and no chest, reward or item Blueprint draws from a seeded stream (RE-082). The loot pick itself isn't read | `read in code` |
| Weapon traits | No: they draw from `rand()` (RE-067). SpeedrunKit's rules set their odds | `read in code`; the rules are `confirmed in game` |

### The ways, most useful first

| Route | All six biomes in one run | Needs | Status |
|---|---|---|---|
| **1. SpeedrunKit sets the forced seed for each biome** just before the biome loads. It sets 0 for every load it doesn't seed: a challenge, the Tower, or a folder it has no seed for. | Yes | the mod | The variable: `confirmed in game` for all six biomes (F2, F3). It also works mid-cycle: a seed set before the doors' own call `EnterBiome_Async` (LayoutCheck's `biome_enter`) loaded exactly that layout, with a normal start and suspend (layout-newgame D2). The mod's parts are `read in code`, untested:<br>- a hook on a handler of `OnBiomeChanged`, which comes on every way in, names the biome, and comes before the generator spawns (RE-079);<br>- the story-state folder, rebuilt from the profile's live flags at the generator's construction (RE-081), and a shipped table of the seeds in each folder;<br>- `HMQ.LevelGenFlagFallback 0` while a seed is forced, so a miss can't rewrite the profile (RE-083);<br>- setting both variables with `ExecuteConsoleCommand`, the same path the console takes (`hypothesis`). |
| **2. One `Engine.ini` line, no mod**: `[ConsoleVariables]` `HMQ.LevelGenCacheForcedSeed=<seed>` | No: one seed applies to every load while it is set, so one biome per launch | nothing | `confirmed in game` with `-BootBiome=<biome>`, one biome per launch (F2, F3). Only End Cycle is offered there, so the run is played in one go. Fits practice of one biome. **Hazard** (RE-083): if the line is still there at the next biome, after a death, or at the next launch, the seed is searched for in another folder, and the profile loses that biome's story flags. Quit before the next biome door, and remove the line before the next launch. |
| **3. The UE4SS console, by hand, before each biome door** | Yes, if typed every time | the console | At the title: `confirmed in game` (test C). Before a biome switch through `biome_enter`: `confirmed in game` (D2). Before a door you walk through: planned (layout-newgame's door test), not run. Error-prone in a race. It has route 2's hazard unless the seed goes back to 0 after each load and `HMQ.LevelGenFlagFallback 0` is set while one is forced (RE-083). |
| **4. Prepared saves**: a cycle suspended in a biome's start room, with that layout's `LayoutPath` and `LayoutSeed` | No: only the biome the cycle is suspended in | the editor | `confirmed in game` (RE-046; CF changed only those two fields). For practice saves. |
| **5. The exact-file path**: the mod gives the generator a layout path and seed, the way a resume does | Yes | the mod | **Out.** A resume hands its saved path and seed from the transition manager to the new generator. Neither side is a reflected property, so Lua can't reach it (RE-080, `read in code`). |
| **6. `-FixedSeed`** | Probably not | a launch option | `read in code`: it makes the start `srand(0)` and `SRandInit(0)`, and nothing reseeds `rand()` later (RE-003, RE-082). Every draw before a load moves the state, so a pick repeats only if the same number of `rand()` calls comes before it, which real-time play doesn't promise (`hypothesis`). Cheap to test: two launches, then compare `biome_cache`. |
| **7. `HMQ.ForceIdenticalLevelGen 1`** | Yes, one fixed layout per biome | an ini line | `read in code` (RE-081); untested. It searches the generator's whole folder, every story state and variant, and takes layout 0 of the last file listed. That is the same on every visit and profile, and on every machine if the listing order is the same (not checked). It ignores the story flags, so the rooms need not fit the story state, and there is no choice of layout. |
| **8. The daily challenge's seeded stream, used offline** | (not checked) | the mod | Rejected: it means faking challenge mode, and the project leaves challenges untouched. |

### Where the seeds come from

- The editor's [seed sheet](https://github.com/0-vortex/returnal-save-editor/blob/main/research/layout-newgame/seed-sheet.md) lists five layouts per biome for a fresh profile. It rates them by distance and rooms to the boss, reward rooms and health. The six seeds of F2 and F3 came from the same folders and all loaded; two of them are on the sheet.
- Seeds belong to a story-state folder (RE-047). A fresh profile's first-visit seeds fit a fresh-save run's first cycle. A full-unlock save (R3) has other flags, so other folders: the user's late-game profile draws Overgrown Ruins from `110111011111`. A cycle after a death may have other flags too. So a rules set needs its seeds per biome and folder. The editor's catalog of the shipped files (`catalog-shipped.tsv`) has them all.
- Seeds above 2^31 work: F2 loaded `2513707001`. The sheet lists only smaller ones.
- **A death changes the folder.** Each digit of a folder is one field of the biome's `<Biome>LevelGenInfo`, in reflected order, and is 1 when that flag is set (RE-047). Overgrown Ruins has twelve: `FirstPlay`, `BladeIntro`, `ActComplete02`, `ChaserIntro`, `FirstTimeSecondPlay`, `AltFireIntroduced`, `SeenMaterializer`, `MistIntroduced`, `ParasiteIntro`, `MistGatePassed`, `CitadelGateVO`, `HouseKeyFound` (`read in code`, the reflected structs).
  - Entering Crimson Wastes on a fresh profile wrote `FirstTimeSecondPlay`, `MistIntroduced` and `ParasiteIntro` (RE-012 F; `confirmed in game` in the profile it wrote).
  - So the cycle after a death there draws Overgrown Ruins from another folder than the first visit, and the first-visit seeds don't fit it (`read in code`).

### Proposal (not built)

**Route 1.** Route 5 is out (RE-080).
- Each rules set gets a `seeds` table: per biome, the seed for each story-state folder. `default` has none.
- A seed set covers every shipped folder of each biome. The first-visit folders get hand-picked seeds from the seed sheet. Every other folder gets one chosen from the editor's catalog. So a cycle after a death, and a full-unlock save, get fixed layouts too, and the same story state always gets the same layout.
- `OnBiomeChanged` names the next biome (a `RegisterHook` on `/Script/Returnal.TouristGameState:OnBiomeChanged`, RE-079). In a challenge, in the Tower, or with no seeds for that biome, the mod sets the seed to 0 there.
- At the generator's construction (`NotifyOnNewObject` on `/Script/Returnal.LevelGenBaseActor`), the latest moment a mod can catch, it rebuilds the biome's folder from the profile's live flags. They are `TouristGameplayStatics:GetSaveGame(WorldContext)` → `GameState.GameplayFlags`, in the property order of the row struct of `BiomeConfig.LevelGenInfoTable` (RE-081).
  - Not `TouristGameState:GetLevelGenParameters()`: that is a copy refreshed only at loads.
  - The game builds the folder a little later, when `KickoffGeneration` starts. A flag set in between would still change it, so the fallback setting below must keep a wrong guess from rewriting the profile.
- If the seed set has a seed for that folder, the mod sets `HMQ.LevelGenFlagFallback 0` and then the seed (RE-083). Otherwise it sets the seed to 0.
- After the load it sets the seed back to 0 and the fallback back to 1. It logs `LevelGenCache:GetLastLoadStatus()`, which names the folder used or the error.
- `srk_status` shows which seed each biome will get in the current story state.
- Untested from a mod: the hook, setting both variables with `ExecuteConsoleCommand`, and whether the rebuilt folder matches the game's. The first test runs on a copy of a profile, since a miss would change it (RE-083).

### Tested in game: SpeedrunKit 0.2.0 (the user's runs, 23 Dec 2026)

Both runs used `Saved_SRKTest`, the fresh baseline profile, and the `glitchless` set, with Steam offline. In the second run the profile also had the user's QGMLWY keys. Read in `UE4SS.log`, LayoutCheck's `biome_cache`, the suspend file and the profile.

| What | Result | Status |
|---|---|---|
| Start-up | `NotifyOnNewObject` and the `OnBiomeChanged` hook registered; the seeds read with 0 warnings; the title's `DummyAngenLevelGenActor` was left to the game | `confirmed in game` |
| `srk_selftest` | 184 passed, 0 failed, including 0.1.0's checks of the shipped sets, which ran for the first time | `confirmed in game` (run 1; the checks added after it are not run yet) |
| A fresh save's first visit | Overgrown Ruins loaded the forced `1011824799`: the suspended cycle's `LayoutPath` is `…/AlienForest_C/000000000000/x2x/2055692206-50.biolayout` with `LayoutSeed` 1011824799 | `confirmed in game` (run 2) |
| A biome switch (`biome_enter BC_CrimsonDesert`, the doors' own call) | `layout Crimson Wastes: 000/xx0/2513707001 (forced)`, and `biome_cache` agreed | `confirmed in game` |
| The cycles after deaths | Overgrown Ruins `100100000000/x0x/3447476755 (default)` after the first death, then `100110011000/x23/398916269 (default)` four times; `biome_cache` agreed each time | `confirmed in game` |
| The folder rebuild | The story state SpeedrunKit worked out matched the game's in every load: no "expected the story state" warning | `confirmed in game` |
| The fallback off from the console | Every forced load passed the read-back, which needs `HMQ.LevelGenFlagFallback` to read 0 | `confirmed in game` |
| The profile | Run 1: 26 flags added by play and 0 removed, also after a force quit. Run 2: unchanged | `confirmed in game` |
| `Engine.ini` | No `HMQ.` line after the game closed: the console variables are not saved | `confirmed in game` |
| A resumed cycle | It resumed without a hang. It was logged `(forced)`, since its saved layout is the one SpeedrunKit picks for that story state | `confirmed in game` (the "different from the forced seed" case is not seen yet) |
| A mid-load status | Run 1's first load logged "could not be read: Loading Generator" and stopped watching too early. Fixed in 688b699; run 2 logged the finished layout | found and fixed in game |

Not tested yet: `srk_use` switching layouts off and on, the "same layout as the last load" note, and the shipped seeds of Derelict Citadel, Echoing Ruins, Fractured Wastes and Abyssal Scar. Other seeds of those biomes' first-visit folders loaded in the research runs (F3). The daily-challenge and Tower checks remain a code reading.

### Questions to the reverse-engineering session (asked and answered 23 Dec)

1. **The hook:** a handler of `OnBiomeChanged`, such as `/Script/Returnal.TouristGameState:OnBiomeChanged`. It is reached through `ProcessEvent` on every way into a biome, with the biome as its one parameter, before the generator spawns. Expect a call with `NoBiome` first when a biome is left. `EnterBiome_Async` fires only when a Blueprint calls it (doors, the boot menu), and `SetCurrentBiome` is called natively, so neither covers restarts and resumes. The last moment is the generator's construction (`NotifyOnNewObject` on `/Script/Returnal.LevelGenBaseActor`). (RE-079)
2. **The folder:** built when `KickoffGeneration` starts, from the profile's flags at that moment. A mod reads them with `TouristGameplayStatics:GetSaveGame` → `GameState.GameplayFlags`, not with `TouristGameState:GetLevelGenParameters()`, a copy refreshed only at loads (RE-081). The latest moment a mod can catch is the generator's construction. The exact moment, the delegate `OnLevelGenParametersLoaded`, has nothing bound to it to hook. No reflected function lists a folder's files, so the seeds per folder are a table the mod ships. A miss with the fallback on rewrites the profile (RE-083).
3. **The exact-file path:** not reflected, so Lua can't use it (RE-080).
4. **A room's sublevel dressing:** `rand()` as the room loads, like the spawner choices (RE-082).
5. **`HMQ.ForceIdenticalLevelGen`:** the generator's whole folder, the last file listed, layout 0 (RE-081).
6. **`-FixedSeed`:** only `srand(0)` and `SRandInit(0)` at start-up. Nothing reseeds `rand()` at a biome load (RE-082).

## On-screen overlay (R15, research, 23 Dec 2026)

Nothing is built. F6 cycles none, minimal, extended. Minimal shows lines 1, 2, 4 and 12; extended shows all sixteen.

| # | Line | Source |
|---|---|---|
| 1 | Verification: version, rules set, a short fingerprint of the rules file | new: a hash of the file |
| 2 | State: rules on, off, or left to the game (daily challenge, Tower) | already read (0.1.0) |
| 3 | Rules and seed warnings, counted | already read |
| 4 | This biome's layout: story state, seed, forced, default or random | already read (0.2.0's log line) |
| 5 | The seed each of the six biomes would get in the current story state | already read (`srk_status`) |
| 6 | How long the last biome took to load | new: the watch's start and end |
| 7 | The weapon in hand: name, level, alt-fire, tier 1 to 4 traits with locks | already read (`srk_weapons`) |
| 8 | The last pickup rolled: weapon, level, traits, whether the rules applied | already read |
| 9 | The weapon level the next pickup rolls at, and the next tier threshold (5, 15, 25) | asked of RE |
| 10 | Integrity (HP) now and max, Obolites | asked of RE |
| 11 | The room the player is in | asked of RE |
| 12 | A run timer (real time since the cycle started) and biome splits | new: SpeedrunKit's own clock and the `OnBiomeChanged` hook; not an official timer |
| 13 | The game's own cycle time, if it keeps one | asked of RE |
| 14 | FPS or frame time | new |
| 15 | Deaths and cycles this session, layout loads, rolls applied | mostly already read; deaths through `HandlePlayerDeath`, as CutRooms hooks it |
| 16 | Hooks registered (roll, challenge, biome, generator), and the problem count | already read |

**How to draw it** (`read in code`, the UE4SS 4.0.0 docs): UE4SS's ImGui GUI opens as a separate window ("it appears as a separate window (rendered with OpenGL by default)") and is open only to C++ mods ("Expose IMGui to C++ mods"). Lua gets no GUI or drawing API. A C++ mod would need a Windows toolchain we don't install. So the overlay draws through the game's own UI: a UMG text widget, or text on the HUD canvas. Which of them works in this shipping build was asked of the RE session (23 Dec), along with lines 9, 10, 11 and 13. Key binding is settled: `RegisterKeyBind` works in game (CutRooms, TheiaFight).

**The RE answers (RE-101 to RE-104, editor commit 0d41edb; all `read in code`, untested):**
- **The HUD canvas is out.** The HUD is `ATouristHUD` (Blueprint `BP_HUD_C`). It doesn't override `DrawHUD`, and no Blueprint implements `ReceiveDrawHUD`, so nothing reflected runs while the canvas is valid.
- **`PrintString` and on-screen debug messages are out:** both are one empty function in this build.
- **A game text widget works on paper:** `/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C`.
  - It is a plain `UserWidget` whose tree is one TextBlock, `TextWidget`, with `SetText`, `SetFontSize`, `SetFontFamily`, `SetShadowOffset` and `SetShadowColorAndOpacity`.
  - 20 packages use it, the HUD's among them, so it is loaded whenever the HUD is.
  - The stock calls exist: `WidgetBlueprintLibrary:Create`, `AddToViewport`, `SetPositionInViewport`, `SetAlignmentInViewport`, `SetVisibility` (3 = HitTestInvisible), `RemoveFromParent`.
  - Fonts are in `/Game/UI/Fonts/`, among them the monospaced `SourceCodePro-SemiBold_Font`.
  - Line breaks within one TextBlock: `hypothesis`.
- **Short notices:** `TouristHUD`'s statics `HUDShowOverlayNotification` and `HUDShowNotificationMessage` show transient text, fit for "overlay: minimal".
- **Values:**
  - integrity: `HealthComponent:GetHealth()` and `GetMaxHealth()`;
  - Obolites: `Inventory:GetMoney()`, a candidate until compared in game;
  - weapon level: `ProficiencyComponent:GetLevel()`. A pickup is made at that level; an Improved pickup at +1 (85%) or +2 (15%), a shop at +3, capped at the maximum (RE-064);
  - the game's cycle time: `TouristGameplayStatics:GetGameplayTime(WorldContext)`, the number behind the game's own session timer;
  - deaths: `TouristGameplayStatics:GetPlayerDeathCount(WorldContext, Biome)`;
  - the room: `TouristGameplayStatics:GetLocalPlayerRoomIndex` and `TouristHelperLibrary:GetRoomNameByIndex`.
- **Events:**
  - a death: `TouristPlayerState:MulticastRecordLastCharacterDeath`;
  - a cycle: `TouristHUD:GameplayStarted` and `GameplayEnded`, where the cycle time near 0 marks a fresh cycle;
  - also `TouristHUD:PlayerRoomChanged` and `BiomeStateChanged`.
- **UE4SS** (`read in code`, its 4.0.0 `Types.lua`): `FText(Text)` makes the widget's text, and `Key.F6` exists.
