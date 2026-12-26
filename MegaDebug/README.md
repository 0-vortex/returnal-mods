# MegaDebug

Returnal's own in-game developer menu, "Mega Debug", on PC. The menu still ships whole in the game's files, but nothing in the released game can open it: its key (F6, or both sticks held) no longer runs, and the call behind it is empty. Since 0.6.0 the mod opens it the way the game opens its own menus: it asks the game's screen stack to push the debug screen the menu lives in, and to pop it again. The menu's dead buttons come back as console commands, with more besides: god mode, demigod, kill all and slow motion (0.2.0), spawning (0.3.0), and items, money, abilities and switches for enemies (0.6.0).

**Status: 0.8.0 (26 Dec 2026): a line `MegaDebug : 0` in `Mods/mods.txt` now switches it off.** Not run in game yet.

**0.7.0 (25 Dec 2026) adds class paths to `md_spawn`**, for the enemies `md_spawnlist` doesn't have, among them the seventeen classes the game never spawns ([By class path](#by-class-path-070)). **Ran in game once** (25 Dec 2026, Steam build, UE4SS 4.0.0): all seventeen were spawned by path; two crashed the game, which two wasn't recorded (the game writes no crash report, and each launch overwrites `UE4SS.log`). The last launch's log has `BP_NewIceSentinel`, `BP_IceSentinel` and `BP_IceDroneLarge_Ground` spawned and caught, with no crash.

**0.6.1 (25 Dec 2026) changes only `md_killall`, `md_onehit` and `megadebug_info`.** `md_killall` and `md_onehit` now never end or drain a boss, whatever the game's own `IsBoss` answers (0.6.0 could end the Judge's turrets, whose `IsBoss` says no), and `md_killall` names the bosses it left alone ([Bosses are never ended](#bosses-are-never-ended-061)). The check ran on a stand-in for UE4SS (`docker compose run --rm md-tests`), not in game yet: `megadebug_info` tries it on your own character, so one launch shows whether this UE4SS answers it, with no boss in reach. The rest is 0.6.0's.

**0.6.0 ran in game once** (25 Dec 2026, Steam build, UE4SS 4.0.0, the SRKTest profile, with SpeedrunKit 0.7.0 beside it). `UE4SS.log` of that run shows: the screen route works, the first open built the menu in 9.4 s and the three reopens took no time, the menu's own close key closed it twice, and every close report was clean (controller 0, no first person, no control flags, no input hold, walking). `md_slow 0.5` read 0.50, still 0.50 after the menu opened and closed, and 1.00 after `md_slow 1`; `md_money 1000` read 1000; `md_give silphium` collected; a spawned Obolite Ingot had its statistics switch cleared; `md_ability hook` set the grapnel from 0 to 1; `md_killall` ended 3 enemies. Not run yet: `md_onehit`, `md_enemygod`, `md_invisible`, `md_duodemigod`, the abilities given again after a death, the relays and `xN`, `md_biome` and `md_unstuck`. Up to 0.4.0 works in game too (24 Dec 2026); 0.4.1 to 0.5.0 were never run (below). A separate mod from SpeedrunKit: SpeedrunKit is for runs, MegaDebug for testing and practice. Seen in game until 0.5.0: F2 showed the menu (then a widget of the mod's own), it took input, and a lot of its buttons worked; six opens and closes with 0.2.1 left you free to move; since 0.2.2 one build and five instant reopens, with every close report clean. Spawning works too (0.3.0): enemies, and a weapon pickup. The game stands still about 10 seconds while the menu builds. Which buttons do what is still the reading below, not a list checked one by one. It was written on 23 Dec 2026 from the returnal-save-editor research (RE-105 and RE-106). Every call is wrapped, so one that fails prints a line in `UE4SS.log` and nothing else changes.

## Opening and closing (0.6.0)

- **F2**, or `megadebug` in the console, asks the game's screen manager to push `WBP_DebugUIBase`, the debug screen that holds the menu and its panels. Of the 16 debug widgets it is the only one that is a screen of the game's stack, so one push brings them all (RE-164). Str4ng3's mod found this route (Nexus 111); our reverse engineering read the same in the code (RE-167).
- The game carries the push out at its next frame and stands still while the menu builds: about 10 seconds the first time. `UE4SS.log` says how long it took: `menu on the screen, 9.8 s after it was asked for`. F2, F6 and pad B presses made while the game stands still are dropped.
- **While it is up**, the screen applies UI-only input: no key reaches the game, so you don't move or shoot while clicking and Escape no longer opens the system menu under it. The console still opens. The screen shows the cursor, draws above the game's menus, and does not pause the game (RE-167). Its menu still stops your movement every frame, as before.
- **Closing:** F2 or `megadebug` again, or the menu's own close: F6, or pad B held for 0.3 s. Both only called an empty HUD function in this build (RE-166); MegaDebug now hooks the screen's exit and pops it. F6 is also SpeedrunKit's overlay key, so with SpeedrunKit installed it toggles the overlay too. The game pops the screen at its next frame, takes it off and gives game input back, as with its own menus; `UE4SS.log` then has the close report (below, in Use).
- **Only the first open in a world builds the menu.** MegaDebug keeps the screen in the HUD's own `DebugScreen` slot, which the developers made for it and nothing in this build uses (RE-P040), and the next open pushes the same screen again: the menu does its set-up once per widget, so it skips the scans that take most of the 10 s (RE-P035). Seen in game on 25 Dec: three reopens, each on the screen in the frame it was asked for. A new world (a new cycle, another biome) brings a new HUD, and the first open there builds the menu again.
- **The fallback:** if the screen can't be pushed (no screen manager, or its class doesn't load), MegaDebug shows the menu 0.5.0's way, as a widget of its own, and says why.
- **Not in the daily challenge or the Tower:** the menu doesn't open there, like the commands, since its money, clarity, keys and teleport change a scored run. Closing works anywhere.
- **The way out:** `md_unstuck` pops the menu's screen too, with anything the game opened above it. `md_unstuck all` pops every screen of the game's stack at once, the call the game itself makes at a death.

The menu's Reset Save button is why Str4ng3 ships this route switched off: use a separate save folder (Use, below).

## What the menu offers

Read from the game's Blueprints; seen in game only as a whole ("a lot of buttons work"):
- **Works:** teleport to a room picked from a list; reveal the minimap; money, clarity and keys; clear status effects; create a resume point, and the auto-save modes; first-person view; the enemies-cannot-see toggle; the debug settings panel; the loadout, meta-modifier, interactable and weapon-spawner panels; switch biome (only in a fast-boot game).
- **Empty in this build:** god mode and every demigod or one-shot toggle, kill all enemies, spawn enemy, spawn collectible, slow motion, infinite ammo, the alt-fire toggle, damage numbers, the notification test, map copy and paste, the entitlement boxes, and the menu's own close button (F6 and pad B close it through MegaDebug, above).
- **Writes to your save:** Reset Save (wipes all three saves), the two developer-save buttons, Max and Reset abilities, the ciphers box, Start Challenge and the challenge tier buttons; the money button, which adds to the profile's statistics `MoneyCollected` and `Currency` (RE-P039); and the clarity button: it sets your ether to 99, and raising ether adds to the profile's statistic `clarity_gained` and can write the achievement `GainClarity` (RE-P037).

## The dead buttons, as commands (0.2.0, more in 0.6.0)

The menu's own buttons for these call functions that are empty in this build. The commands use functions that still work instead. **Not run yet.**

| Command | What it does | Built on |
|---|---|---|
| `md_god` | god mode on or off: you take no damage | the player's health component, `ChangeGodMode` (Str4ng3 saw it work) |
| `md_demigod` | demigod on or off: you take damage but don't die | the player's health component, `ChangeDemigodMode` (likewise) |
| `md_duodemigod` | the co-op demigod switch on or off (0.6.0) | the player's health component, `ChangeDuoDemigodMode`; what it changes in a solo game is not read |
| `md_invisible` | enemies can't see you, or can again, until your character is replaced: a death, a new biome (0.6.0) | the player character's `DebugToggleEnemiesCanSee` |
| `md_killall` | ends every enemy there is now but the bosses, and names the bosses it left alone; nothing happens during a boss fight (the boss check made sure in 0.6.1, below) | each enemy's health component's `Die`, the enemies taken from the enemy manager's own list. Until 0.5.0 it sent the cheat `KillAllEnemies`, which ends in an empty function in this build (RE-194) and so killed nothing |
| `md_enemygod` | enemies take no damage: the ones there now, and every second the ones that came since, until you give it again (0.6.0) | each enemy's health component, `ChangeGodMode` |
| `md_onehit` | enemies drop to 0.01 health, so the next hit ends them, the same way; bosses are left alone, by `md_killall`'s check (0.6.0, the check made sure in 0.6.1) | each enemy's health component, `Drain` |
| `md_slow [x]` | the game's speed: 1, 0.5, 0.25, then 1 again; or the factor you give, 0.05 to 2 | a request of its own to the game's time dilation manager, the way the Reflex Stimulant slows time: `PushTimeDilation` on the world track, held until speed 1 ends it (RE-P036). Setting the world's speed directly doesn't hold, since that manager writes it every tick. Until 0.5.0 it sent the cheat `SetTimeDilation`, which sets nothing in this build (RE-194). A new world (a new cycle, another biome) starts at normal speed, and md_slow lets go of its request there |

They are refused in the daily challenge and in the Tower, which both submit scores to leaderboards, and when the biome can't be read. Each says in the console and in `UE4SS.log` whether it took: the switches read back what they changed, so a call that does nothing says so. `md_enemygod` and `md_onehit` run one at a time, and stop by themselves in the daily challenge and the Tower; while the biome can't be read (a load), they wait. Bosses are left out of `md_killall` and `md_onehit` (below). An enemy `md_killall` ends counts no kill: `Die` makes the enemy its own killer, so the player's kill handler doesn't run, and neither the thing statistic `EliteKill` nor the co-op elite flag is written (RE-P039). One you end after `md_onehit` counts as your kill, as in normal play. md_slow's request is multiplied with the game's own (RE-P041): with the Reflex Stimulant's 0.4, a 0.5 runs the world at 0.2, and unlike the stimulant it slows you too; an open menu doesn't change it. None of these needs a cheat manager any more. Infinite ammo is not here: no working path for it is known.

### Bosses are never ended (0.6.1)

A boss's own death handler doesn't look at who killed it. `BP_BossBase.NotifyonDeath`, bound to the boss's health component's `OnDeath`, adds to the profile's `Stats` (`UpdateThingStatsByName`, the boss's `_VirtualEntry` thing) and, on the host, unlocks the boss's trophy: FirstBoss to FifthBoss for Phrike, Ixion, Nemesis, Hyperion and Ophion, and SinglePhaseBoss or ThreePhaseBoss for the Tower's Algos (RE-P039). The Judge's turrets and Theia set no trophy name, so on the host theirs reports the name None. In co-op a boss's death also sets the co-op boss flag, whoever killed it. So `Die` on a boss, or the hit after `md_onehit`'s drain, would write those statistics and report that trophy, and MegaDebug does neither.

0.6.0 left alone only the enemies the game's own `IsBoss` called bosses, did nothing during a boss fight, and ended an enemy when its `IsBoss` call failed. Neither guard covered every boss (RE-P039):

- `BP_BossBase`'s own `IsBoss` says yes, but `BP_JudgeTurret` overrides it again to say no. So 0.6.0's `md_killall` ended the Judge's turrets whenever the boss-fight test was false, and `md_onehit`, which has no boss-fight test, drained them at any time. A turret's death still runs the base's handler: it adds `BP_JudgeTurret_VirtualEntry_C` to the profile's `Stats` and, on the host, reports the achievement name None.
- The game's boss-fight test (`IsBossFightInProgress`) looks only at bosses whose `IsBoss` says yes and that have been made a threat, which a boss's tree does when its combat starts. It never counts a Judge turret or Theia, counts each story boss only once its combat has started, and counts the Tower's boss from its spawn. The first such boss it finds decides, so a dead one found first hides a live one.
- So beyond the turrets, 0.6.0 could reach a boss only when its `IsBoss` call failed: then `md_onehit` could drain any boss, and `md_killall` end a story boss before its combat started, or Theia.

0.6.1 checks the class too, and the boss-fight refusal stays as a second guard. Every boss is of a class derived from `BP_BossBase` (`/Game/Gameplay/Enemies/00_Shared/Bosses/BP_BossBase`, read in the game's files), and the game has eight: the five story bosses, the Judge's turrets (`BP_JudgeTurret`), Theia (`BP_TheiaBoss`) and the Tower's boss (RE-P039). `md_killall` and `md_onehit` leave an enemy alone when:

- its class is one of the eight;
- the game's `IsBoss` says it is a boss;
- it is a `BP_BossBase` by UE4SS's `IsA`, or by the class names up its chain. While that class isn't loaded, no class derived from it is either, and the two checks above are enough;
- or its class can't be checked: a check that fails never ends an enemy. The console line then says "not ended, the class could not be checked" and names it.

`md_killall`'s console line names the bosses it left alone, by their in-game names where `md_spawnlist` has them: `md_killall: 3 enemies ended; bosses left alone: Nemesis, BP_JudgeTurret x2`. `md_onehit`'s first line does the same. During a boss fight `md_killall` still does nothing at all. `md_spawn` and `md_relay` never bring a boss: the six bosses in the spawn list are refused, and the turrets and Theia are not in it.

`megadebug_info` ends with a line on the check, tried on your own character, which is no boss: whether `BP_BossBase` is loaded, whether `IsA` answers, whether the class chain reads, and that your character counts as no boss. If neither class check answers while `BP_BossBase` is loaded, `md_killall` and `md_onehit` leave every enemy alone and say so: nothing is written, but they do nothing until that is fixed.

**The Tower.** Every command that changes play, `md_killall` among them, is refused in all three sections of the Tower (biomes 13 and 14, RE-076, RE-P042). There it would matter for ordinary enemies too: when the last enemy of a Tower room dies, whoever killed it, the game sets the profile flags `CleanRoom` and `CleanRoomMelee` (a room emptied before you shot anything counts as melee), and for the boss `QuickKill` and `BossSurviver`: tasks of the PC activities TowerExpert and RapidClimber (RE-P039).

## Items, money and abilities (0.6.0)

**Not run yet.** Refused in the daily challenge and the Tower, like the commands above.

- **`md_give NAME [COUNT] [anyway]`** puts a pickup or an artifact from `md_spawnlist` straight into your inventory, up to 10, one about every 1.1 s: `md_give silphium`, `md_give obolite extractor 2`. The inventory's `Server_CollectItem` makes the pickup, and the server's own collect takes it, the steps of walking over it (RE-164). That is Str4ng3's route, which they saw work on 21 Dec; they also saw 23 grants in one second crash the game, hence the gap. Each item is checked again before it is made: a give stops in the daily challenge and the Tower, and when your character is replaced. That collect would add the item to the profile's statistics, so MegaDebug first clears the pickup's own statistics switch (`bStatsUpdate`), and collects nothing it couldn't clear (RE-P039). The profile flag that marks the item as found is still written, as for one you walk over. Pickups that write to your profile need `anyway`, as with `md_spawn`. Never given: weapons, which are picked up by hand (`md_spawn` puts one in front of you); the three difficulty artifacts, Easy, Hard and Nightmare Mode (a profile holding all three crashed Str4ng3's game); and what `md_spawn` never spawns either (below), which includes everything that raises your maximum health, parasites and ether.
- **`md_money [N]`** gives N obolites, 1000 if you give none, up to 100,000 in all. The inventory's `AddMoney`, Str4ng3's call and the developer menu's, adds what it gives to the profile's statistics (RE-P039), so MegaDebug writes the count into the inventory instead and tells the HUD (`OnRep_SetKeys`), the priority session's reading, not tried. It writes only when the inventory's slot reads what you carry, puts it back if the count doesn't take, and never lowers a count above 100,000. The obolites last for the cycle.
- **No ether command, and no ether pickup** from `md_give` or `md_spawn`: raising ether, by any call there is, adds to the profile's statistic `clarity_gained`, and once that totals 3 it writes the achievement `GainClarity` (RE-P037). No MegaDebug command writes a statistic or an achievement itself. The menu's own clarity and money buttons do (above).
- **`md_ability`** lists your abilities and their levels. `md_ability NAME [LEVEL]` sets one, level 1 if you give none; `md_ability all` gives each its top level; `md_ability reset` puts back the levels the game gave this character, and stops keeping the others. The names: `blade`, `dash` (level 2 is Fog Scatter, the phasing dash), `hook` (level 2 is TR-021 "Barbed Trail Hook"), `ballasts` (Hadal Ballasts), `insulators` (Promethean Insulators), `pressure` (Pressure Suit) and `visor` (Delphic Visor); the pickups' names work too: `md_ability fog scatter`. It sets the level on your ability system, which is what the ability's pickup does (RE-162), and writes nothing to your profile (RE-P039). The game refuses an ability your character has no slot for, and MegaDebug says so. So a new character starts with the profile's levels again, and MegaDebug gives its levels back after each death and each new biome, until `md_ability reset` or the game closes. Level 2 of the blade, the Blade Charger, only unlocks a charged attack that the player's blade doesn't have, so it changes nothing (RE-162).

## Spawning (0.3.0)

`md_spawn NAME [COUNT]` spawns an enemy, a weapon pickup, another pickup or an artifact in front of you, up to 10 at once: `md_spawn titanops 2`, `md_spawn spitmaw`. A name or class is enough, or part of one; when it fits several, the command lists them. `md_spawnlist` shows all 243, and takes a kind (`enemies`, `weapons`, `pickups`, `artifacts`) and words to filter by: `md_spawnlist enemies citadel`. Seen working on 24 Dec (0.3.0): enemies and a weapon pickup.

- It uses the cheat manager's own `SpawnActor`, in the form that also loads a class not in memory, such as an enemy of another biome (RE-155, RE-169). A spawned enemy gets its AI by itself.
- **Never spawned:** the six bosses, Proteron (not an enemy pawn), and the Crimson Turret, which the developer menu itself blacklists. Since 0.6.0, no pickup that unlocks a trophy however you reach it, by the priority session's reading (RE-P039): what raises your maximum health (the resins, the Integrity Augments, the Upgrade Mechanoid and the Resin Enhancer), since twice the base unlocks MaxHP; and parasites, since the fifth one you carry unlocks MaxParasites (the list has none, only artifacts about parasites). Nor ether (below).
- **A spawned pickup books no statistic** (0.6.0): MegaDebug clears its statistics switch as it is made, so collecting it doesn't add to the profile's statistics, though it still marks itself found (RE-P039). The console says if one kept its switch.
- **Pickups that write to your profile** when you collect them need the word `anyway`: the keys, the house and car keys, the abilities (Thrustpack, Icarian Grapnel and the others), the prisms, the transmitter, the sunface fragments, the datacube, the white poppy, the tutorial modules and the story logs. `md_spawn house key anyway`. Ether is never spawned since 0.6.0: raising ether writes the profile's statistics and can write an achievement (RE-P037).
- Refused in the daily challenge and the Tower: a spawned enemy you end counts as your kill, as in normal play.
- **A weapon comes with no traits at all** on a profile that hasn't unlocked alt-fires yet (the flag `AltFireUnlocked`): the game skips its roll there, for spawned and found weapons alike (RE-151). Seen on 24 Dec: a Spitmaw Blaster spawned on an early test profile had none, and the profile had neither alt-fire flag.
- **A spawned enemy counts for its room** (RE-170, read in code): it joins the enemy list of the room it stands in. In a room whose fight is running, it delays the clear. Its death can clear an explored room that was never cleared, which also counts in the run's statistics. In a room already cleared, it changes nothing.

The list is `Scripts/megadebug_spawnlist.lua`, derived from the returnal-save-editor research (RE-169).

### By class path (0.7.0)

`md_spawn` also takes an enemy's class path in place of a name, with the same count and `xN`: `md_spawn /Game/Gameplay/Enemies/IceComplex/IceLurker/BP_IceLurker.BP_IceLurker_C 2`. The Blueprint's path (`/Game/.../BP_IceLurker.BP_IceLurker`), its package (`/Game/.../BP_IceLurker`) and `md_spawnlist`'s `Blueprint'...'` form work too. The game's console takes a pasted line.

- **Only an enemy, and never a boss.** MegaDebug loads the class and reads its class chain first: it spawns the class only when the chain reaches the game's enemy base, `EnemyBase` (the class the developer menu fills its own spawn list from), and contains no boss class, neither one of the eight nor `BP_BossBase`, since a boss's own death handler unlocks its trophy whoever ends it (RE-P039). A class whose chain can't be read is not spawned. Then it is the same cheat-manager `SpawnActor` as for a name, refused in the daily challenge and the Tower.
- **The developer menu's blacklist doesn't stop a path.** The blacklist only filters the menu's own spawn dropdown; nothing in the game's code says why a class is on it (RE-P059). `md_spawnlist` still refuses the Crimson Turret by name.
- **The seventeen the game never spawns** (RE-P059: no map places them and no placed spawner picks them; read in the game's files, none spawned yet). Complete on paper first, in the priority session's order:

  | Class | What it is, by its data | Path |
  |---|---|---|
  | `BP_IceLurker` | a Fractured Wastes Gorgolith, 280 health | `/Game/Gameplay/Enemies/IceComplex/IceLurker/BP_IceLurker.BP_IceLurker_C` |
  | `BP_ShieldThrower` | a shield-bearing machine on the Automaton's skeleton, 60 | `/Game/Gameplay/Enemies/Citadel/ShieldThrower/BP_ShieldThrower.BP_ShieldThrower_C` |
  | `BP_ShieldThrower_Broken` | its broken variant | `/Game/Gameplay/Enemies/Citadel/ShieldThrower/BP_ShieldThrower_Broken.BP_ShieldThrower_Broken_C` |
  | `BP_SwampSporeWizard` | an Echoing Ruins Mycomorph, 30 | `/Game/Gameplay/Enemies/Swamp/SwampSporeWizard/BP_SwampSporeWizard.BP_SwampSporeWizard_C` |
  | `BP_SwampChaser` | an Echoing Ruins Kerberonyx, 30 | `/Game/Gameplay/Enemies/Swamp/SwampChaser/BP_SwampChaser.BP_SwampChaser_C` |
  | `BP_SwampTeleporter` | an Echoing Ruins Lamiadon, 8 | `/Game/Gameplay/Enemies/Swamp/SwampTeleporter/BP_SwampTeleporter.BP_SwampTeleporter_C` |
  | `BP_SwampFlyerLarge_Elite` | a Strixera Matriarch with the elite flag, 390 | `/Game/Gameplay/Enemies/Swamp/SwampFlyerLarge/BP_SwampFlyerLarge_Elite.BP_SwampFlyerLarge_Elite_C` |
  | `BP_CD_Shockwaver` | a Crimson Wastes Trichozoid, 65 | `/Game/Gameplay/Enemies/CrimsonDesert/CD_EnemyVariations/CD_Shockwaver/BP_CD_Shockwaver.BP_CD_Shockwaver_C` |
  | `BP_CD_Chaser_Small` | a small Crimson Wastes chaser, 3.2 | `/Game/Gameplay/Enemies/CrimsonDesert/CD_EnemyVariations/CD_ChaserSmall/BP_CD_Chaser_Small.BP_CD_Chaser_Small_C` |
  | `BP_CD_Turret` | the "Crimson Turret", 10 | `/Game/Gameplay/Enemies/CrimsonDesert/CD_EnemyVariations/CD_Turret/BP_CD_Turret.BP_CD_Turret_C` |
  | `BP_IceTripod` | a Fractured Wastes tripod with no mesh of its own, 50 | `/Game/Gameplay/Enemies/IceComplex/IceTripod/BP_IceTripod.BP_IceTripod_C` |
  | `BP_CitadelDrone_Dumb` | a Drone on a "dumb" tree, 7 | `/Game/Gameplay/Enemies/Citadel/CitadelDrone/BP_CitadelDrone_Dumb.BP_CitadelDrone_Dumb_C` |
  | `BP_IceDroneLarge` | the large flyer: no settings asset, so no health or weapons | `/Game/Gameplay/Enemies/IceComplex/IceDroneLarge/BP_IceDroneLarge.BP_IceDroneLarge_C` |
  | `BP_IceDroneLarge_Ambush` | the same, for an ambush | `/Game/Gameplay/Enemies/IceComplex/IceDroneLarge/BP_IceDroneLarge_Ambush.BP_IceDroneLarge_Ambush_C` |
  | `BP_IceDroneLarge_Ground` | the same, on the ground | `/Game/Gameplay/Enemies/IceComplex/IceDroneLarge/BP_IceDroneLarge_Ground.BP_IceDroneLarge_Ground_C` |
  | `BP_IceSentinel` | a mesh; its controller starts no behaviour tree | `/Game/Gameplay/Enemies/IceComplex/IceSentinel/BP_IceSentinel.BP_IceSentinel_C` |
  | `BP_NewIceSentinel` | the same | `/Game/Gameplay/Enemies/IceComplex/IceSentinel/BP_NewIceSentinel.BP_NewIceSentinel_C` |

  The last five are not usable as they stand: the large flyers spawn with no settings, which the game skips rather than reads (RE-P059), and the sentinels have no behaviour to run. `UE4SS.log` has a line for each class path, written before the spawn, and how many of it were made.

  **First run** (25 Dec 2026): two of the seventeen crashed the game, both among the first fourteen rows; which two wasn't recorded. A crash leaves the class's line last in `UE4SS.log`, so copy the log before you start the game again. `BP_NewIceSentinel`, `BP_IceSentinel` and `BP_IceDroneLarge_Ground` spawned without a crash.

## Relays and stronger enemies (0.4.0, fixed in 0.4.1, 0.4.2 and 0.6.0)

`md_relay NAME [SECONDS]` places the game's own relay for that enemy 6 m in front of you: the red portal, or the purple one for a Malformed enemy. It counts down with a growing glow and sound, and then the enemy comes, as in the game, so you can get ready instead of being ambushed: `md_relay titanops`, `md_relay malformed kerberonyx 10`.

**First test** (0.4.0, 24 Dec, with every other mod on): the first relay (Titanops) and `md_spawn` worked. Three later relays failed with "the materializer's class did not load", `x2` and `x3` did not make a tougher enemy, no room locked, and spawning with `xN` made the game stutter. What the log and the game's code showed, and what 0.4.1, 0.4.2 and 0.6.0 change:

- **Relays.** `LoadAsset` finds an asset by its object path (`/Game/A/BP_X.BP_X`), and 0.4.0 gave it the package path, so only relays already in memory worked. 0.4.1 gives it the object path, and says why when a class still doesn't load.
- **xN.** The log shows a Titanops at 255 maximum health right after `x3`, which is its 85 × 3, and the game's code has nothing that lowers it afterwards (RE-P022). The first `x3` Titanops appeared as the player died, so it was never fought, and one `x2` read 0, which the code doesn't explain. 0.4.1 waited for the enemy's AI controller because I misread RE-129. 0.4.2 applies it at once again, and logs each enemy's full name and its raw maximum, maximum and current health before, after and 3 s later. 0.6.0 loads the enemy's class before watching for it: the watch needs the class in memory, so from 0.4.1 to 0.5.0 an enemy of another biome got no xN for the whole session.
- **Stutter.** 0.4.0 searched every object in the game up to three times per `md_spawn` with `xN`, and the log shows 0.1 to 0.4 s between its lines there. 0.4.1 catches its enemies as they are made and keeps what it finds.
- **No lockdown.** SpeedrunKit's forced lockdowns (on in the glitchless set) turn the game's lockdown switch off in random rooms, and that stops a relay's lock too. 0.4.1 says, when you place a relay, whether the switch is off, which room you are in and whether its countdown runs; the log says when a room locks. The first relay's enemy came 48 s after it was placed instead of 15 to 20; the countdown runs in game time, so a pause or slow motion stretches it (RE-P023), and 0.4.2 logs the game and real time to its enemy.

**0.4.1 to 0.4.3 are not run yet.** 0.4.3 counts its delays on the game thread with UE4SS's `ExecuteInGameThreadWithDelay`: `ExecuteWithDelay`'s callback runs on UE4SS's own thread without the lock the game-thread hooks take, a risk Str4ng3 found in UE4SS (relayed by the community-mods session).

- **The countdown** is the game's own for that relay unless you give one (1 to 120 s): Titanops 15 to 20 s, the red base relay 15 to 30 s, the purple ones 3 s. 24 enemies have a relay of their own; the others use the base red or purple one.
- **The room locks** as with the game's relays: when you are in the relay's room, the portal has a clear line to you, the doors can lock and the room allows it. The enemy holds the lock until it dies. Not in Derelict Citadel or Abyssal Scar, and not for a few relays (the Crimson Wastes ones and four others). With SpeedrunKit's forced lockdowns on, a relay in a random room doesn't lock it either.
- Refused in the daily challenge and the Tower, like `md_spawn`.

**Stronger enemies:** the main game has no enemy level; an enemy's health and damage are the same everywhere, except for the Malformed versions, co-op and the Tower (RE-P004). So `xN` after `md_spawn` or `md_relay` multiplies the enemy's health and the damage it deals by N, from 0.1 to 100, through the call the game uses for co-op (RE-P008): `md_spawn titanops x3`, `md_relay malformed typhonops 15 x20`. It is applied as soon as the enemy exists, and UE4SS's log says its health before, after and 3 s later (a Titanops has 85). **Not run yet** in 0.4.2.

Read in the game's code by the Priority reversing session (RE-P001 to RE-P008); the relay classes and their countdowns come from its `materializers.md`.

## Biomes (0.5.0)

`md_biome 1-6|NAME` takes you to a biome the way a biome door does: `md_biome 3` or `md_biome citadel` for Derelict Citadel. It was SpeedrunKit's `srk_biome` until SpeedrunKit 0.5.0 kept only what a run needs. It is a real biome switch, so the game may write story progress into your save: back it up first. Refused in the daily challenge and the Tower. Only Crimson Wastes has been switched to this way in game (through SpeedrunKit, 23 Dec). **Not run yet** as `md_biome`.

`md_spawn` also stands in for SpeedrunKit's old `srk_spawn`: with SpeedrunKit installed, a weapon pickup you spawn rolls with its rules set, like a dropped one.

## What you need

- Returnal on PC (written for the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal). Its bundled CheatManagerEnablerMod must be on for `md_spawn` and for the menu's buttons that run console commands (money, clarity, keys, abilities, first person), which need a cheat manager; since 0.6.0 the other commands don't. With it on, the game's leftover developer keys come on too (RE-163): Space, which also jumps, toggles the `stat fps` and `stat unit` displays, M a debug mouse aim, the digits a debug enemy type. Since 0.4.4 MegaDebug switches those keys off after each respawn and before each cheat command; the cheat commands still work.

## Install

Copy the `MegaDebug` folder into `Returnal/Binaries/Win64/ue4ss/Mods/` (the folder that holds `mods.txt`). The `enabled.txt` file inside it makes UE4SS start it with the game.

To switch it off without removing it, add `MegaDebug : 0` to `Mods/mods.txt`.

To uninstall, delete the folder.

## Use

1. **Use a separate save folder:** add `-saveddirsuffix=<name>` to Returnal's launch options, and put Steam in offline mode. Several buttons and commands write to the save, and the menu has a Reset Save button. Offline mode keeps the leaderboards away; an achievement the game unlocks while offline is still sent once Steam goes online, and a separate save folder doesn't separate achievements.
2. Start a cycle: the menu needs a player in a biome.
3. Press **F2**, or open the console and type `megadebug`. The first time in a world, the game stands still about 10 seconds while the menu builds; later opens are instant. F2, `megadebug`, F6, or pad B held closes it.
   Each close writes to `UE4SS.log` what can hold you: your controller's number, the character and first person, its control flags, the game screen on top, the pause, the input holds, whether the menu's screen is still up, and any copy of the menu MegaDebug showed itself.
   If you are ever left unable to move, type `md_unstuck`. It pops the menu's screen, takes every copy of the menu MegaDebug showed itself off the screen, sets your controller's number back to 0, ends first person, clears the character's control flags, lifts the input holds, and logs the state before and after. `md_unstuck all` also pops every screen of the game's stack.
4. `megadebug_info` prints the player controller, the screen manager and the screen on top, whether the debug screen's class is loaded, whether the menu is up or kept for a quick reopen, whether a cheat manager exists, and (0.6.1) whether the boss check of `md_killall` and `md_onehit` works on your own character. It changes nothing.
5. The commands work with the menu open (in the console) or closed.

## Known issues

- **0.2.0 left you stuck after closing once** (24 Dec, in game). Why is not known. The menu's Tick only stops your movement while the menu is up and leaves nothing behind, and the menu writes no input or movement setting of its own (RE-166). What a control did can stay: **Set controller** moves your controller's id, so your keys and pad stop reaching the player; **First person** gives you a first-person body; a **teleport** sets the player's control flags. A game screen opened under the menu, or a menu still on the screen, would also hold you. With 0.2.1, six opens and closes left you free to move. Since 0.2.2 closing undoes nothing, since those holds can also be the game's own, such as during a cutscene; it logs them instead, and `md_unstuck` undoes them. Since 0.6.0 the game's own screen stack sets and gives back the input, as for its own menus.
- **F6 closes the menu, and with SpeedrunKit installed it also toggles SpeedrunKit's overlay** (0.6.0).

## Not known yet

- What each control does in practice, one by one.
- Whether this UE4SS answers 0.6.1's boss check (`IsA` and the class chain): `megadebug_info` says. On the stand-in both answer; in game they were never run.
- Which two of the seventeen crash the game, and how the others act (RE-P059). `GetSuperStruct` does read their class chains in this UE4SS: the path spawns passed the check in game.
- What the log can't show from 0.6.0's run: what you saw (the menu, moving after a close, the slow motion, the obolites in the HUD and a purchase, the silphium, the grapple), and the commands not run yet (Status, above).
- Whether md_money's direct write keeps the HUD and the shops in step with the count (a reading, not tried), and whether md_give's and md_spawn's cleared switch keeps the statistic out (the switch reads cleared; the profile wasn't read).

## Credits

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project (RE-105, RE-106, RE-164, RE-166, RE-167, RE-194, RE-P035 to RE-P037, RE-P039 to RE-P041), 23 and 24 December 2026.

Str4ng3us, ["a Str4ng3 MOD"](https://www.nexusmods.com/returnal/mods/111) (Nexus 111): the route that pushes the debug screen on the game's screen stack; the give that makes a pickup and collects it the way walking over it does, and its spacing; and the calls behind `md_god`, `md_demigod`, `md_duodemigod`, `md_invisible`, `md_killall`, `md_enemygod`, `md_onehit`, `md_money` and `md_ability`. Also the threading risk behind 0.4.3's delays, from their reading of UE4SS's source. Their techniques are described here in our own words; none of their code is used.
