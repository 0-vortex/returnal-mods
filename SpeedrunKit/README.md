# SpeedrunKit

Speedrun tools for Returnal on PC, as one UE4SS mod. Version 0.11.1 does five things: a rules set decides which weapon traits and alt-fires can roll and at which level, can fix the layouts of biomes 1 to 6 and the version of a room the game draws as it loads, can keep only the lockdowns that come every time, and can give the Tower of Sisyphus a start weapon, its rolls, its Disgorgers and fixed layouts, offline only; and an on-screen overlay shows what you would otherwise check in the console. For practice, `srk_proficiency` starts cycles at the proficiency you choose. It ships with sets for the glitched and glitchless variants of a Modded category, and you can write your own, in a file or on SpeedrunKit's page in the game's own Settings menu.

**Status of 0.11.1, 26 Dec 2026:** 0.11.0, plus a copy of `mods_core.lua`, the shared foundation our mods are moving onto ([DESIGN-mods-core.md](../DESIGN-mods-core.md)). SpeedrunKit carries it only for `srk_selftest`, which runs its checks; nothing else changes. Not run in game yet.

**Status of 0.11.0, 26 Dec 2026:** 0.10.0, plus: `SpeedrunKit : 0` in `mods.txt` switches the mod off, and your settings go in `Mods/mods-settings.lua`, which an update of the mod doesn't touch (below, [Install](#install)); `settings.lua` holds the shipped settings; `srk_status` says which files the settings come from. Not run in game yet.

**Status of 0.10.0, 26 Dec 2026:** 0.9.0, plus room versions: a set's `rooms` names the versions a room may load, by the letters the layout viewer gives, and `glitched` makes Echoing Ruins' boss tower, the room before Hyperion, load version H (below, [Room versions](#room-versions)); the overlay hides behind the game's menus, the co-op pause menu and Settings from the title screen included; F6's notice stays 3 seconds; the Settings page has rows for the Tower's layouts and for the boss tower's version; and the fixes of two code reviews, among them the Tower's layout line from phase 3 on, a repeated seed's load, the daily challenge's latch for the Tower, the climb's kills, the overlay after a window resize, a nil in a seed list, and state files saved whole. Seen in game on 26 Dec (UE4SS.log): with `glitched`, six fresh loads of Echoing Ruins each loaded version H of the boss tower, with H's own pieces (three ledge hooks and a floater); the pieces' heights read 0 then and were fixed after. Not seen yet: the Tower from phase 2 on, the overlay under the co-op pause menu and the title screen's Settings, and the other review fixes.

**Status of 0.9.0, 25 Dec 2026:** 0.8.1, plus fixed Tower layouts: a set's Tower part can give each phase of the climb its own seeds, and the set `tower` fixes phases 1 to 3 and draws every later phase from one layout of each of phase 3's 48 kinds (below, [Fixed Tower layouts](#fixed-tower-layouts)); and the overlay follows a climb from the game itself: the phase and room as the HUD counts them, the section's time, splits with your kills, and the game's own counters, read only (below, [The Tower's climb](#the-towers-climb)). Seen in game on 25 Dec, in the user's tests on a completed profile (UE4SS.log): phase 1 got its forced seed, 4183399820 in folder 10, at every start and restart, with no hang; the overlay read the phase, room, time, score and the difficulty manager's counters, with the game's kills matching SpeedrunKit's; each section's and room's seed popped up. Not seen yet: phases 2 and up, since no climb went past phase 1.

**Status of 0.8.1, 25 Dec 2026:** 0.8.0, plus a quieter Tower door: the door Blueprint's hook, a backup, is registered only when the hook on RemoveGear is missing, with up to three tries. In 0.8.0 it was registered every time and failed on some starts while its Blueprint was still loading, leaving a long error in the log (seen by the MegaDebug session, 25 Dec); the start weapon was never affected. Not run in game yet.

**Status of 0.8.0, 25 Dec 2026:** 0.7.0, plus a SpeedrunKit page in the game's own Settings menu (Settings, Gameplay, SPEEDRUNKIT; below, [The Settings page](#the-settings-page)) and the rules set `ui` it writes: a template copied into it, then every rule changed on the page, with the overlay settings and the console commands' switches. The overlay names `ui` with the set it was copied from and a `*` once it was changed. Seen in game on 25 Dec, in the user's test (UE4SS.log): the page is built on the Gameplay tab with all its rows, reached and used like the game's own; the template row copied tower, default and glitched into `ui`, the overlay rows kept their values in `state/page.lua`, and `settings.lua` stayed as it was. Two things seen then were changed: the first row changed its height at every change and moved the whole page, and the template row copied each set it was moved past. Seen again in a second test the same day, with both fixed: SpeedrunKit started with `ui`, the page's choice from `state/page.lua`; the rows kept their height; each change was done once, 0.7 s after its row rested (the template, rules off, forced lockdowns and four overlay settings), and kept in `state/page.lua`, with `settings.lua` as it was. Not seen yet: a rule changed in the rules section, Restore Defaults on the page, and the overlay naming `ui`.

**Status of 0.7.0, 24 Dec 2026:** 0.6.1, plus trait levels by the weapon's level: with `trait_level = 0`, every trait and alt-fire comes at the level of speedrun.com's "Proficiency Requirements" table instead of the game's draw (below, [Trait levels by the weapon's level](#trait-levels-by-the-weapons-level)). The set `tower` has it, with no locked traits; `default`, `glitched` and `glitchless` are unchanged. Seen in game on 24 Dec, in the user's test with Steam offline (UE4SS.log): at proficiency 17 a Spitmaw Blaster pickup came with its alt-fire and three traits at level 2, and its shop version, at weapon level 20, with all four at level 3; in the Tower the door's sidearm had its alt-fire at level 1, and the first drop its alt-fire and one trait at level 1. Five rolls, none with another level than the table's, nothing locked. Not seen yet: an improved pickup, and the fourth trait from weapon level 25. That test was before 0.6.1 was merged in; the two together have not been run in game yet.

**Status of 0.6.1, 24 Dec 2026:** 0.6.0, plus `disabled_consumables`: a set can leave out consumables, so far the Disgorgers, which come only in the Tower. A left-out one is replaced by an allowed one: the Tower altars' own lists are rewritten before you reach them, and a key chest's or an elite's is swapped as it appears, with the game's own loot spawn (RE-P033). The set `tower` keeps only Absolution and Dire-Beam. Not run in game yet.

**Status of 0.6.0, 24 Dec 2026:** 0.5.2, plus a Tower of Sisyphus part for rules sets, and the set `tower`: a start weapon at the Tower's door and the set's rolls in the Tower, offline only, with the main game left to the game (below, "The Tower of Sisyphus"). Seen in game on 24 Dec, in the user's test with Steam offline (UE4SS.log): the game answered that it was offline; the door handed out the Electropylon Driver, and so did two restarts in the Tower, each rolled with the set (Tendrilpod); back in Echoing Ruins the next cycle had the Modified Sidearm, and its rolls were the game's own. The start weapon comes with its alt-fire only, as the sidearm does at every cycle start (also at weapon level 15); tier traits come on weapons that drop as pickups. It also counts your kills and kills per minute on the overlay, for the runners' Tower practice: since the cycle started or the Tower was entered, from the game's per-kill call (the one yakuzadeso's kill counters hook). In minimal mode it shows in the Tower only. Seen counting in the Tower on 24 Dec, in 0.7.0's test.

**Status of 0.5.2, 24 Dec 2026:** 0.5.1, plus a fix for a game bug in the Nemesis fight: often the platform doesn't split in three at the start of phase 2. SpeedrunKit now keeps it able to split (below, [Nemesis' platform in phase 2](#nemesis-platform-in-phase-2)). Confirmed in game on 24 Dec: the platform split in all four of a runner's fights.

**Status of 0.5.1, 24 Dec 2026:** 0.5.0, plus a fix for a game bug that left the Electropylon Driver with no alt-fire in `glitchless`: after the Act 1 ending, Echoing Ruins' Tendrilpod stayed locked, and SpeedrunKit now runs the game's own unlock again (below, [The alt-fire unlock after a restart](#the-alt-fire-unlock-after-a-restart)). Confirmed in game on 24 Dec: from the runner's save, the Act 1 ending, then the pylon room, the pylon came with Tendrilpod.

**Status of 0.5.0, 24 Dec 2026:** only what a speedrun needs. The testing and travel commands went to MegaDebug, a separate mod: `srk_spawn` is MegaDebug's `md_spawn`, `srk_biome` its `md_biome`, and `srk_level` is gone. SpeedrunKit doesn't need UE4SS's CheatManagerEnablerMod. Not run in game yet.

**Status of 0.4.5, 24 Dec 2026:** 0.4.4, plus: the game's developer keys that UE4SS's cheat manager arms (Space's FPS display, M's debug mouse aim) are switched off. Not run in game yet.

**Status of 0.4.4, 24 Dec 2026:** 0.4.3, plus: a rules file that doesn't load says so on the overlay's line 2 and in a game notice, with its line and Lua's message (two runners' files had failed silently). The speedrunners tested the 0.4.4 build, with Derelict Citadel's fast-tower draw and a rules set of their own, and it works for them (the user, 24 Dec).

**Status of 0.4.3, 24 Dec 2026:** 0.4.2, plus seed lists: when a set gives one story state several seeds, each read of the rules draws one of them at random. `glitched` and `glitchless` now draw Derelict Citadel's first visit from its 103 fast-tower layouts, and leave every other layout to the game. Tested by the speedrunners with 0.4.4.

**Status of 0.4.2, 24 Dec 2026:** 0.4.0, plus three changes. Forced lockdowns also open Overgrown Ruins' big rooms before the teleporter (the runners' clips); the shotgun and healer obelisk rooms still lock. That worked as intended in game (the user, 24 Dec). Practice starts come with `srk_proficiency`, not run in game yet. The log tells a weapon that already had its traits from a roll. (0.4.1, given out on 24 Dec only as a zip, opened every Overgrown Ruins lockdown; 0.4.2 replaces it.)

**Status of 0.4.0, 24 Dec 2026:** the runners' `glitched` and `glitchless`, with their fixed layouts switched off. The overlay is seen in game, on the right, left-justified and outlined. Forced lockdowns only: its hooks register and the room switch reads each room and its class in game, but a random room with its doors open isn't seen yet.

**Status of 0.3.0's seeds: confirmed working in game by the user, 23 Dec 2026.**

**Status of the overlay:** first seen in game on 23 Dec 2026, drawn centred and hard to read over the scene. Since then it is left-justified and outlined, with shorter lines. Seen again on 24 Dec: better, but still too big and badly placed, so it is smaller now (size 10) and sits on the right, where the game's Performance HUD was. Seen so on 24 Dec; the log confirms it is left-justified and outlined.

**Status of 0.2.0's fixed layouts: tested in game on 23 Dec 2026.**
- **Seen working:** a fresh save's first Overgrown Ruins got the forced seed, and so did Crimson Wastes after a biome switch. The cycles after six deaths got their story states' defaults, a suspended cycle resumed, and no story flag was lost.
- **Not seen yet:** `srk_use` turning layouts off and on, and the shipped seeds of Derelict Citadel, Echoing Ruins, Fractured Wastes and Abyssal Scar.

**Status of the weapon rules: built 23 Dec 2026, partly tested in game on 23 Dec.**
- **Seen working:**
  - the self-test, the roll hook, reading the trait table, the switches, and the read-outs;
  - `srk_use`;
  - the `glitched` set applied to a weapon's roll: a Spitmaw Blaster with Slug Shot and Blast Shell, with the table put back after the roll;
  - `glitchless`, on eight Spitmaw Blasters: each had Slug Shot and Horizontal Barrage, the Spitmaw's own alt-fire winning over the disabled list. At weapon level 15, tier 2 was Explosive Spit three times out of three. The Sidearm never got a disabled alt-fire.
- **Not seen yet:**
  - the other weapons' picks;
  - the daily-challenge and Tower checks.

**To test a rules set with spawned weapons,** use MegaDebug's `md_spawn`, a separate mod: a pickup it spawns rolls through the same hook as a dropped weapon. SpeedrunKit itself has only what a run needs since 0.5.0.

See [RESEARCH.md](RESEARCH.md). Nothing here is called working until it has been seen in game.

## What it does

- **How the game rolls a weapon.** Every weapon rolls its alt-fire and traits once, as soon as its pickup appears.
  - It gets one alt-fire, plus one trait per tier its weapon level reaches: tier 1 always, tier 2 from weapon level 5, tier 3 from 15, tier 4 from 25.
  - Each tier draws from a short list in the game's own table, weighted by each entry's chance.
- **What SpeedrunKit changes.** For the moment a weapon rolls, it writes the rules set into that weapon's line of the table: a chance of 0 means that entry never rolls. Right after the roll, it puts the game's own chances back.
- **The game's own switches.** It sets them for each roll the same way, if the set asks for them, and puts them back after:
  - no locked traits;
  - one level for every trait and the alt-fire: a fixed one, or the one for the weapon's level (since 0.7.0);
  - locked traits that unlock after one kill.
- **The daily challenge and the Tower.** The table is never left edited. The daily challenge builds its loadout from the same table at moments of its own, so it never sees your rules. Rolls in a daily challenge are left alone, and so are rolls in the Tower, unless the set has a Tower part and the game is offline (below, "The Tower of Sisyphus"). So is every roll after a daily challenge has been started in that game session, until you restart the game.
- **What it leaves alone.** It writes no saves or story flags. It writes files only in `state/`, which an update keeps: the overlay's run timer, and since 0.8.0 the Settings page's set `ui` and its choices (below, [The Settings page](#the-settings-page)). It never writes `settings.lua` or `mods-settings.lua`.

## The rules sets

They are files in `rules/`. The `rules` setting picks the one used from start-up (`SpeedrunKit = { rules = "glitched" }` in `Mods/mods-settings.lua`; see [Install](#install)), and `srk_use NAME` switches to another in game.

| Set | What it changes |
|---|---|
| `default` | Nothing: every weapon rolls as in the shipped game, with every trait and alt-fire possible, and the layouts are the game's own. This is the set used from start-up. |
| `glitched` | Every weapon's tier 1 is fixed to its best trait (listed in the file). The Spitmaw Blaster's tier 2 is always Rapid Spitter, and its alt-fire is always Trackerswarm; the Electropylon Driver's alt-fire is always Tendrilpod. Shockstream, Trackerswarm, Horizontal Barrage, Shieldbreaker and Killsight never roll on the other weapons. Locked traits and trait levels are the game's own. Derelict Citadel's first visit is one of its 103 fast-tower layouts, drawn at random at each read of the rules; every other layout is the game's own (see [Fixed layouts](#fixed-layouts)). Random lockdowns are off: only the lockdowns that come every time close the doors (see [Forced lockdowns only](#forced-lockdowns-only)). Since 0.10.0 Echoing Ruins' boss tower, the room before Hyperion, loads version H only (below, [Room versions](#room-versions)). |
| `glitchless` | The same, except that the Spitmaw Blaster's tier 2 is always Explosive Spit. |
| `tower` | The Tower of Sisyphus only, and only while the game is offline: the Tower's door hands out the Modified Sidearm as in the game (the runners set no start weapon), its Disgorgers are only Absolution and Dire-Beam, and the Tower's weapons roll with the runners' picks from their `phase3` file: the sidearm Homing Missile, Piercing, Shrapnel and Voidbeam, Dreadbound Fourth Shard, Expanding Shards, Explosive Shards, Damage Steal and Shieldbreaker, the others as in `glitchless`. Since 0.7.0 no trait comes locked, and every trait and alt-fire has the level speedrun.com's table gives for the weapon's level. The main game is left to the game (below, "The Tower of Sisyphus"). |
| `template` | Nothing, as it is. It lists every weapon's options per tier, by in-game name, ready to copy into a set of your own. |
| `ui` | Not shipped: the set the Settings page writes, `state/ui.lua`, made the first time you change a rule there (below, [The Settings page](#the-settings-page)). `srk_use ui` uses it like the others. |

In `glitched` and `glitchless`, everything else rolls as in the shipped game, the locks and the levels included (the runners' choice, 23 Dec 2026). A trait your profile hasn't unlocked comes only as the weapon's one locked trait, and a trait's level is drawn up to what your profile has unlocked and the weapon level allows.

## Trait levels by the weapon's level

New in 0.7.0, for less luck in a weapon. In the game, a weapon's level only caps the level of its traits, and below the cap the game draws. With `trait_level = 0` in a set, every trait and the alt-fire come at the level of speedrun.com's "Proficiency Requirements":

| Weapon level | Traits | Level of every trait and of the alt-fire |
|---|---|---|
| 0 to 4 | 1 | 1 |
| 5 to 9 | 2 | 1 |
| 10 to 14 | 2 | 2 |
| 15 to 19 | 3 | 2 |
| 20 to 24 | 3 | 3 |
| 25 and up | 4 | 3 |

- **The weapon's level** is your proficiency, plus 1 or 2 on an improved pickup and 3 on a shop's weapon, as for the game's own cap (RE-064).
- **Your profile's unlocks** don't limit the level: a trait you have at level 1 comes at level 3 from weapon level 20.
- **The number of traits** is the game's own, and the game takes your unlocks into account: on a profile that lacks some traits, a tier can come empty or locked. With `disable_locked_traits = true` as well, the table holds on every profile. `tower` has both. While nothing comes locked, kills unlock no traits on your profile: the game counts them only for a locked trait (read in code).
- **The gun you start with** has its alt-fire only, as in the game, at the table's level.
- **How:** just before a roll, SpeedrunKit gives the game's own switch `force_trait_level` the level for your proficiency. Inside the roll, once the game has settled the weapon's level, a hook on `ProficiencyComponent:GetSettings` corrects it for improved and shop weapons. After the roll the switch is back at -1. The game never gets the 0. The hook goes in only once a set that has it is in use; after a change to another set it stays, doing nothing, until the game is restarted.
- **To check it:** a roll's line in `UE4SS.log` has the weapon's level and the level of every trait. SpeedrunKit compares them with the table itself: a difference is logged (`trait levels: 2 of 3 differ from level 2`), counted in `srk_status`, and counts as a problem on the overlay.
- **Other values:** 1, 2 or 3 is that level on every weapon; -1, or no `trait_level` at all, is the game's draw, as in the other shipped sets.
- **A set of your own from before 0.7.0** may have a 0, which was refused with a warning and left the levels to the game. It now means the table, in the main game too. For the game's own levels write -1.

## Fixed layouts

A rules set can fix a biome's layout: which rooms there are and how they connect, the same on every run and every machine. `glitched` and `glitchless` fix one since 0.4.3: Derelict Citadel's first visit is one of the 103 layouts whose central tower is the fast one (six grapple hooks and a floater on its lower floor, `CI_CentralTower_Floor_05`), drawn at random each time SpeedrunKit reads the rules (the runners, 24 Dec 2026). Every other layout is the game's own (`others = "random"`). The single picks of 0.2.0 for all six biomes, below, are kept in both files, commented out. `enabled = false` in a set's `seeds` keeps them in the file and leaves every layout to the game; a set of your own without `enabled` keeps its seeds on. `default` has no seeds.

- **How it works.** Just before a biome's layout is picked, SpeedrunKit sets the game's own forced seed, `HMQ.LevelGenCacheForcedSeed`, to that biome's seed.
  - It turns the game's flag fallback, `HMQ.LevelGenFlagFallback`, off first. So if a seed doesn't fit your save, that load fails instead of stripping story flags from your profile (RE-083): the loading screen never finishes, `UE4SS.log` says `THE LOAD FAILED`, and you quit the game. Your profile is unchanged.
  - After the load it puts both back.
- **The single picks of 0.2.0,** commented out in both sets: one per biome, for its first visit in a run. Each is the shortest route to the boss of its story state, through every stop the boss's door needs, teleporting where that saves the walk (a teleport weighed as 60 m, 5 to 10 s), with each expected lockdown on the route weighed as 250 m (about 30 s). A room counts once, at its chance of locking: 1 if it locks on every first visit, 1 for every Overgrown Ruins relay room (the runners see them lock), else the share of its enemy templates that carry a lockdown:

  | Biome | Seed | Route |
  |---|---|---|
  | Overgrown Ruins, after the tutorial (`100100000000`) | `3273257192` | 33 rooms and 4,167 m walked, with 2 teleports, through every stop the boss needs: `AF_Altar_00`, then the xeno device at `AF_Reward_opened`, the sword at `AF_ExitDesert_00`, the item at `AF_Reward_Sacrifice`, then `AF_Altar_BossKey_01` and the boss. It teleports instead of walking back, each teleport weighed as 60 m (5 to 10 s). The best of the 52 layouts with the sacrifice room and no `AF_Flat_00`, a lockdown room, on the way |
  | Crimson Wastes | `1061790627` | 19 rooms, 2,237 m, and 1.1 expected lockdowns, against the earlier `2513707001`'s 2,219 m and 1.8 |
  | Derelict Citadel | `3397508375` | 14 rooms, 2,775 m, via the climb and the teleport, the shortest of 200, with the fast central tower: the lower floor `CI_CentralTower_Floor_05` has hooks that skip much of the spiral stairs. `1890367152` has the same route with the slow tower |
  | Echoing Ruins | `2570108076` | 22 rooms and 2,631 m walked, with 2 teleports: both key altars (`SW_Altar_BiomeKey_01` and `_02`), then the boss's red door; 1 expected lockdown |
  | Fractured Wastes | `2261624291` | no boss: 24 rooms and 3,513 m walked, with 3 teleports: the three keys (`IC_Key_Mainpath_00`), then the door (`IC_BiomeExit_00`); 4.5 expected lockdowns, one of them an arena |
  | Abyssal Scar | `2947551009` | 28 rooms, 7,073 m: the Delphic Visor (`UR_EyeOfTruthPlatform_00`), the key on its platforms (`UR_BossKey_Platforms_00`), the key's altar (`UR_Altar_BossKey_00`), then the boss. The biome has no teleporters. Without the altar it is 5,065 m, still the shortest |

- **The tutorial.** A new save's first play of Overgrown Ruins is the tutorial, story state `000000000000`. Every run restarts the cycle at its first brute, so its layout doesn't matter: with the single picks and `others = "default"`, it gets the layout table's default. The run's first map is the cycle after it, story state `100100000000` (FirstPlay and ChaserIntro set), and that is the state the seed is for. `srk_status` and the overlay name both states.
- **Every other story state** gets one fixed layout too: the cycle after a death, or a save with more progress. It comes from SpeedrunKit's layout table (`others = "default"`, which is also what leaving `others` out means). `others = "random"` leaves those to the game.
- **To change a biome's layout,** replace its seed in your own copy of a set.
  - A biome can take a list of seeds: `["Overgrown Ruins"] = { 3273257192, 398916269 }`. Each seed belongs to one story state, and SpeedrunKit finds which; a single Overgrown Ruins seed belongs to two, and works in both.
  - **Several seeds for one story state are a draw** (since 0.4.3): each time SpeedrunKit reads the rules, at start-up or with `srk_apply` or `srk_use`, it draws one of them at random, and that one is the layout until the next read. The log says which seed was drawn, from how many, and `srk_status` lists it as `drawn from N for this load`; the overlay's "next" lines show it. A seed given twice counts once.
  - A seed that isn't a layout of that biome is ignored, with a warning in `srk_status`.
  - The editor's Layout section lists every layout with its seed.
- **What stays random:** each room's dressing (hazards, props), the enemies and the loot. The game draws them as each room loads (RE-082), and no seed fixes them.
- **What you see.** After each biome load, `UE4SS.log` has a line such as `layout Overgrown Ruins: 100100000000/x1x/3273257192 (forced)`. A second load of the same layout says `(forced, the same layout as the last load)`. `srk_status` lists the seed each biome will get in your current story state.
- **Left alone:** the daily challenge and the Tower. A resumed cycle keeps the layout it was suspended with.
- **Don't also put `HMQ.LevelGenCacheForcedSeed` in your `Engine.ini`.** A seed left there applies at every load. With the fallback on, a load whose story state lacks that seed strips that biome's story flags from your profile (RE-083).

### Room versions

New in 0.10.0. Some rooms come in versions, and the game draws one with `rand()` as the room first loads, so no seed or fixed layout decides it (RE-082). A set's `rooms` names the versions a room may load:

```lua
seeds = { ["Echoing Ruins"] = { 2570108076 } },
rooms = {
    SW_Boss_Tower_05 = "H",              -- Echoing Ruins' boss tower, the room before Hyperion: version H
    -- SW_Boss_Tower_05 = { "E", "H" },  -- or one of a list, drawn as the game would, half each here
},
```

- **Which version is the runner's choice:** SpeedrunKit knows no route. The layout viewer names each room's versions by letter, and its "Copy SpeedrunKit line" gives a layout's seed for `seeds` and its rooms' letters for `rooms`.
- **The room so far:** `SW_Boss_Tower_05`, Echoing Ruins' boss tower. Its live versions are A, C, E, F, G and H; B, D and I are in the game's files but never drawn. C, E, F and H have been seen in game (RE-P062).
- **How:** just before the room's pick, the other versions get weight 0 on the room's own copy of its selector, and just after they get their weights back (RE-P063). A suspend then saves what a natural pick of that version saves, and nothing is written to your profile. The draw makes the same calls whatever the weights, so other rooms' draws are not shifted.
- **When:** once per biome load, as the player nears the room. A set changed after the room has loaded counts from the next biome load. A resumed cycle keeps the version it was suspended with. In co-op the host's pick counts.
- **Left to the game:** with the rules off, with a Tower-only set (`only = true`), with `enabled = false` in `rooms`, and after a daily challenge in the same game session, whose draw is seeded the same for every player.
- **The log:** at each pick, `rooms: Echoing Ruins' boss tower: H (the set's H)`, with the versions and their weights; `srk_status` has the same. Once the version's level is in, a second line says what it holds, its hook points by kind and its mist elevator with their heights, lowest first, such as `rooms: Echoing Ruins' boss tower H holds: ledge hook at z 7998, ledge hook at z 10668, floater at z 19000, ledge hook at z 21570` (the heights are the game's, and may be shifted by the room's place). Both lines go to `UE4SS.log`, not to the game's console; `srk_status` in the console shows them for the biome you are in. The Settings page has a row for the room, in its Layouts section: the game's own, or one version by letter; a list shows as `custom`.
- **Not tried in game yet:** whether UE4SS's hook sees the pick, and whether the weights can be written in place. The log line says what happened.

## Forced lockdowns only

With `random_lockdowns = false` in a set, as in `glitched` and `glitchless`, only the lockdowns that come every time close the doors. In the other rooms the doors stay open: the enemies still come, and the room clears and rewards as usual, but you can walk out.

- **Kept,** since they lock every time:
  - Overgrown Ruins' healer obelisk rooms (`AF_Flat_00` and `AF_Well_00`), and the tutorial shotgun's materializer in `AF_Prologue_02`;
  - Crimson Wastes' `CD_Asc_Large_01`;
  - Derelict Citadel's three tower rooms;
  - the five arenas.
- **Doors open:**
  - the 55 rooms whose lockdown depends on the room's enemy draw: 13 in Overgrown Ruins, 13 in Crimson Wastes, 15 in Echoing Ruins and 14 in Fractured Wastes. Abyssal Scar has none;
  - **Overgrown Ruins' big rooms before the teleporter to the boss** (`AF_MainpathLarge_00` and `AF_MainpathLarge_01`, whose relay brings a Titanops), since 0.4.2. In the runners' clips their lock wasn't the same each time: one movement went through the doors while they were closing, and the same movement another time hit the closed room's invisible wall before the doors had moved (the user and the runners, 24 Dec 2026). The Titanops carries the room's lock with it (RE-P003), so after such a room the switch stays on in the rooms that have no class, until a room that locks every time, another biome or another cycle; otherwise it could lock the next room it follows you into (RE-P024). **Not run yet.**
- **How:** the game's own lockdown switch (`ManualLockdownDisableRequests`) is on while you are in one of those rooms, and off elsewhere. SpeedrunKit sets it from the HUD's room-change call, which the game makes before it checks for locks, so the doors never close. Out of a random room, it goes off at once into a forced room, and a moment later elsewhere.
- **What else changes in such a room,** as read in the game's code: no lockdown notice or sound; the music follows the enemies alone; a turret needs range and sight to come up, and can go back down; the rabbit hole works during the fight; and the lockdown no longer holds back a Suspend Cycle resume point.
- **Left to the game:** with the rules off, in a daily challenge and in the Tower, as for rolls.
- `srk_lockdowns forced|all|off` switches it in game, until `srk_lockdowns off` (the set's own) or a restart. `srk_status` shows the switch, your room and its class, and the locks it sees. The overlay's state line says "forced lockdowns" while it is on, and the extended room line gives the room's class.

## The alt-fire unlock after a restart

Entering a biome unlocks its alt-fires for good: the first time you enter Echoing Ruins, Tendrilpod joins the pool on your profile (RE-077). The game writes that unlock only while your character exists. The Act 1 ending takes you into Echoing Ruins through an in-session restart, as a death does, and that restart removes your character before it enters the biome. So the unlock is skipped, and Tendrilpod stays locked until a resume, a relaunch or a door into the biome (RE-P025, read in the game's code). The unmodded game then never rolls Tendrilpod on those cycles. `glitchless` and `glitched`, which give the Electropylon Driver Tendrilpod only, left it with no alt-fire at all (seen in the runners' save, 24 Dec).

- **The fix (0.5.1):** after each respawn, once your character exists, SpeedrunKit runs the game's own unlock again for the biome you are in. It writes what entering the biome writes, and nothing when that is there already, before any room or pickup of the biome exists. Tendrilpod is the only alt-fire it can change: it is the only one locked until Echoing Ruins, the only biome a restart enters first. Not with the rules off, in a daily challenge or in the Tower. `srk_status` says how often it ran; `UE4SS.log` has a line only if it fails. **Confirmed in game** (24 Dec, the user): the same path as the bug, from the runner's save after the Nemesis fight; the profile then had Tendrilpod unlocked with no resume, and the pylon rolled `alt-fire Tendrilpod 1; Silphium Extractor 1`.
- **A weapon with no alt-fire** is still possible with a rules set of your own that allows only alt-fires your profile hasn't unlocked yet. The game draws only from unlocked ones, so it then has none to give. SpeedrunKit doesn't change that roll: `UE4SS.log` says `no alt-fire:` with the weapon, and `srk_status` counts them.

## Nemesis' platform in phase 2

At the start of phase 2 the platform you stand on should split in three. Often it stays whole: about three times in four, says a speedrun.com moderator for Returnal, and suspending the cycle fixes it.

The cause, read in the game's code: an unseen holder carries each third of the platform, and phase 2 moves the holders apart. A holder destroys itself 3 seconds after its third ends play. That is meant for a third that is destroyed, but the game ends play for everything in a room whenever it hides the room. Nemesis' arena comes and goes with the room before it. When it is hidden and back within 3 seconds, the holders destroy themselves, and nothing moves the platform any more. Turning away from the room before the arena and back is probably what does it; that part is not checked.

- **The fix (0.5.2):** each time the arena is shown, SpeedrunKit stops the holders listening to their thirds, with the game's own function for that. The split is still the game's, and nothing else in the fight changes. It can't bring back holders that are already gone: suspend and resume the cycle for that. Not with the rules off, in a daily challenge or in the Tower. **Confirmed in game** (24 Dec, a runner, four fights): the platform split in three every time, and all three holders were still there more than a minute after the arena's last show. In three of the fights something of the arena had been hidden and back within 3 seconds, but the log doesn't say whether that was the part with the holders. Nobody has tried a fight with the rules off yet, so the cause still rests on the code (RE-P032).
- **To check it:** `srk_status` says how often it ran and how many holders the arena has now. `3 of 3 platform holders` means the platform can split; with fewer it won't. `UE4SS.log` has a line each time the arena is shown or hidden, `Nemesis' platform: arena shown: 3 holders, 3 floor pieces` and `arena hidden`. The arena has several parts and the lines don't say which one it was, so a gap of less than 3 seconds may or may not be the case the fix is for.
- **Co-op:** each player's game has its own holders (read in code), so each player needs the fix.

## Practice starts

`srk_proficiency 15` makes a cycle that starts in Overgrown Ruins or Echoing Ruins begin at proficiency 15, from your next cycle or death, until `srk_proficiency off` or a restart of the game. Any level from 0 to 30 works. The cap is then the normal 30 in both, so Overgrown Ruins plays like an Echoing Ruins start. **Not run yet.**

- **How:** the game's own start table (`DA_ProficiencySettings`) has one entry per starting biome, with a starting level and a cap: Overgrown Ruins 0 with a cap of 15, Echoing Ruins 15 with the normal cap. The game reads it when your character appears and at each death. SpeedrunKit changes the two entries in memory, and puts back what they held with `srk_proficiency off`. Nothing is written to a file (RE-P014).
- **Left alone:** the Tower's entry, and the daily challenge, which reads none of them.
- **On the overlay:** while it is on, the first line ends with "practice P15", so a practice run can't pass as a normal one. `srk_status` says it too.
- **Credit:** the idea is djoole's, from the Nexus mod [Start Biome 1 with 15 proficiency](https://www.nexusmods.com/returnal/mods/91), a pak that makes the same change for Overgrown Ruins. SpeedrunKit uses none of its files.

## The Tower of Sisyphus

New in 0.6.0, for the runners' Tower practice: a set can have a Tower part, and the set `tower` (`rules = "tower"` in your `SpeedrunKit` section of `mods-settings.lua`, or `srk_use tower`) has one and changes nothing else. The Tower part works only while the game says it is offline:

- **A start weapon.** The Tower's door takes your gear and hands out the default gun (RE-168). Just before it does, SpeedrunKit puts the set's `start_weapon` there, in the player and in the class defaults a restart's new player copies, so every restart inside the Tower starts with it too. Entering any biome outside the Tower puts the game's own back. The "just before" comes from a hook on `RemoveGear`, a native function, whose callback runs before it. Only if that hook isn't in, the door Blueprint's own `Interact` is hooked instead (since 0.8.1; before, it was hooked too and failed on some starts while its Blueprint was still loading, with a long error in the log). A Blueprint hook's callback runs after the function, so on its own it covers only the restarts. The technique is yakuzadeso's, from [Custom Starting Weapons](https://www.nexusmods.com/returnal/mods/54), in SpeedrunKit's own code.
- **The set's rolls.** That gun, and every weapon you pick up in the Tower, rolls with the set's weapon picks; in `tower`, the runners' picks from their `phase3` file, at the [levels of speedrun.com's table](#trait-levels-by-the-weapons-level). Tower weapons roll from the same table as any other (RE-076).
- **Offline only.** SpeedrunKit asks the game's own `IsConnectedToServers` at the door, when the Tower starts and at each roll. Online, or when it can't be asked, the Tower is left to the game, so a run that starts online gets none of the set's rules. The game submits a Tower score when the run ends, with no connection check of its own (RE-P029), so keep Steam offline until the run is over. Offline, the game's own submit fails and the game keeps nothing to send later; what Sony's leaderboard layer does with it is not known yet. The overlay's state line says which: "Tower rules on, offline" (with a start weapon, ", start" and its name after it) or "left to the game (Tower, online)".
- **The main game:** `only = true` leaves the main game's rolls, layouts and lockdowns to the game, whatever else the set has (`srk_lockdowns` still works, as a command you type). The state line then says "rules for the Tower only". `tower` has it.

- **Disgorgers (0.6.1):** `disabled_consumables` lists consumables that never appear, wherever the set applies; so far only the Disgorgers, which come only in the Tower, from altars, key chests and Tower elites (RE-P033). A left-out one becomes an allowed one, so each source drops a Disgorger as often as before. In `tower`, Quad-Swarm and Blight-Wave are left out: an altar's list becomes Absolution, Absolution, Dire-Beam, Dire-Beam as its room appears, and a chest's or an elite's left-out one is replaced by one that flies out from where the old one started, the old one going once the new one is there (it stays if no new one comes within 10 seconds, and so does an altar's own item). A set needs a Tower part that is on for this, and says so at load if it has none. The Blight-Wave the game gives you once per profile, at the Disgorgers' intro (the SuperWeapon room's second visit, if you use its prompt), is spawned and collected in one go (RE-P043), so SpeedrunKit can't swap it and it stays; whether a Dire-Beam can also appear beside you then is not checked. A completed profile never gets that visit. `srk_status` counts the altars rewritten and the Disgorgers swapped.

### Fixed Tower layouts

New in 0.9.0. Each section of a climb is a biome load of its own, drawn when its elevator starts, and the Tower keeps no suspend file (RE-P042). A set's Tower part can name seeds for each phase in `layouts`, and SpeedrunKit forces one at each section, while the game says it is offline, with the same switches as the six biomes' layouts: `HMQ.LevelGenCacheForcedSeed`, with `HMQ.LevelGenFlagFallback` off during the load. Room dressing, enemies and loot stay random (RE-082, RE-086).

- **The lists:** `phase1`, `phase2`, `phase3` and `later`, for every phase from 4 on. Each takes a seed or a list of seeds. The seeds are the Tower layout viewer's; `srk_tower_layouts.lua` holds all 27,900.
- **The phase:** phases 1 and 2 have generators of their own; phase 3's serves every phase from 3 on (RE-P026). SpeedrunKit counts the sections since you entered the Tower: the first after phase 2 is phase 3, each next one a phase more. A climb starts again at phase 1, and leaving the Tower ends it. With no section counted before it, the game's `TTPhaseCount` tells, which the elevator raises before the next section's generator is made (RE-P044, read in code); the log shows both at each section.
- **The folder:** phase 1 loads folder `10` once the SuperWeapon room's first orb was shot, and `00` before; phases 2 and up go by the room's second orb (RE-P043). A completed profile loads `10`. SpeedrunKit reads both flags at each section, from the profile's list and from the game's own `GetPersistentGameplayFlag`, and forces only a seed of that phase and folder: a seed outside it would fail the load. If the two readings differ, the section gets the game's own draw. A list can name seeds of both folders; a section with none for its folder gets the game's own draw.
- **Several seeds:** a list hands out each of its seeds once before any comes again, and never the section before's seed twice in a row while it has another; a fresh round starts at each read of the rules. That is unlike the biomes' seeds, which keep one drawn seed until the next read.
- **The set `tower`:** phases 1 to 3 get the layout with the most rewards on the climb that has the Elite midpoint, for each folder. Silphium, resin, calibrators, consumables and chests count 1 each, a pickup of Obolites 1/4. The Elite midpoint is the one sign of an elite a layout has, since the Tower rolls its enemies in play. The file lists each kind's best layout under its phase, to put in instead. Phase 4 and up draw from one layout of each of phase 3's 48 kinds for each folder: the one with the fewest reward and puzzle rooms (Platforming, Thinkfast) on its climb. Those are SpeedrunKit's own picks, made from the viewer's counts, for the runners to change.
- **Off:** `enabled = false` in `layouts` keeps the seeds in the file and leaves the Tower's layouts to the game; so does an online game, a Tower part that is off, or a daily challenge started earlier in the same game session (until a restart, as for rolls; the start weapon too).
- **The log:** each section says its phase, folder and seed, and the game's `TTPhaseCount` when it can be read; then `layout Tower phase 3: 10/000/3907283739 (forced)` once the section has loaded. `srk_status` says what each list holds for your profile's folders now. The overlay's layout line names the phase.
- **Co-op:** the host makes the map (RE-P042), and the Tower part works offline only, so it is for solo climbs.

Any set can have a Tower part: `tower = { enabled = true, only = false, start_weapon = "...", layouts = { ... } }` (`template.lua` explains it). Without one, as in `glitched` and `glitchless`, the Tower is left to the game. Since 0.6.0 a roll between the Tower's door and the Tower counts as the Tower's too.

`srk_status` has the Tower's lines: the part, the game's last answer on being online, the door's uses, and each object's default gun.

Not in it: artifacts and parasites; consumables other than the Disgorgers; which weapon types drop in the Tower; starting at a later phase.

## Overlay

F6 cycles the overlay through **none**, **minimal** and **extended**. The game's own text widget draws it over the game, left-justified and outlined in black, on the right edge a fifth of the way down by default, where the game's own Performance HUD sits: the game's own HUD fills the four corners. It takes no input, and hides while the game is paused or one of its menus is up, so a menu is never covered: the pause menu, in online co-op too, where the game doesn't pause, and Settings, opened from the title screen too (read in the game's code, RE-P061; not tried in game yet). Screens that show during play without pausing it, such as the tutorial's frame and the Xenoglyph overlay, don't hide it. Only a few light hooks run while it is off, each keeping a line or a number for when it is shown.

- **Minimal**, a few lines for a recording, and two more in the Tower: the climb's phase, room and section time (0.9.0), and your kills and kills per minute (0.6.0):
  - the version, the rules set and the rules file's fingerprint;
  - the state: rules on (with "forced lockdowns" when random ones are off), off, or left to the game in a daily challenge or the Tower; since 0.6.0, "Tower rules on, offline" in the Tower with a set's Tower part, and "rules for the Tower only" in the main game with `only = true`; or, since 0.4.4, `rules error:` with the file, line and message of a rules file that doesn't load, and whether an earlier set is still in use;
  - this biome's layout seed and its source;
  - the run timer and the last biome split;
  - in the Tower, `phase 3 | room 7 | section 00:02:31.2`: the phase and room as the game's HUD counts them, and how long the section under way has run, in real time from its layout's load (below, [The Tower's climb](#the-towers-climb));
  - in the Tower, your kills over the climb and how many a minute.
- **Extended** adds:
  - the warnings count, after the state;
  - the layout's story state, folder and variant, and the last load time;
  - the seed each biome, B1 to B6, would get in your current story state;
  - the weapon in hand and the last pickup rolled: the weapon, its level (L) and its alt-fire and traits;
  - your weapon level, with the next tier and the levels of the next pickups;
  - integrity and Obolites;
  - the room, and with forced lockdowns its class;
  - the game's own cycle time, and FPS;
  - your kills since the cycle started or the Tower was entered, and how many a minute in real time (0.6.0; in minimal mode too, in the Tower only). A kill counts when the enemy dies from your own hit; one killed by a hazard, a fall or another enemy doesn't (RE-P028). They are counted whether the overlay is on or off, and `srk_status` says them too;
  - deaths, cycles, loads and rolls;
  - the hooks registered, of six, and the problems count;
  - in the Tower, after the run line: the climb's line as in minimal mode, the finished sections' splits (`splits p1 00:04:12.5 18k, p2 00:06:03.0 22k`: phase, time and your kills, the last six), and the game's own counters (`game`: the scored run's time and score, then the difficulty manager's kills, the climb's explored rooms and the difficulty step).

  A line longer than 60 characters wraps, indented.
- **The fingerprint** is the start of an FNV-1a hash of the rules file in effect, taken when it is loaded, so a moderator can check a recording against the shipped sets:
  - `glitched`: `0cbbef` (`086580` in 0.5.0 to 0.9.0, `d74165` in 0.4.3 to 0.4.5, `ad9d91` in 0.4.0);
  - `glitchless`: `869cab` (`5ae6ec` in 0.4.3 to 0.4.5, `fc966b` in 0.4.0);
  - `tower`: `0824cc` (`a7025c` in 0.7.0 to 0.8.1, `b56783` in 0.6.1, `d1e4dd` in 0.6.0);
  - `default`: `65c862`.

  Any edit to the file changes it once the file is loaded again (`srk_apply`, `srk_use` or a restart); line endings don't count. With the rules off it shows `-`.
- **The seed popup** (0.9.0): while a rules set is on, each biome and each Tower section shows its layout's seed for 4 seconds in the game's own notification as it starts, whatever the overlay's mode: `1951375291`, or with `seed_prefix = "speedrun.com "` in the `overlay` table of your settings `speedrun.com 1951375291`. The prefix is shown as written, so it carries its own separator. Each room you enter shows it too, for 3 seconds, with the room's name after a colon, without its biome's prefix and underscores: `1951375291:Combat25` for `TT_Combat_25`. So the seed is in every recording without a line of its own on screen, however a section began.
- **The run timer** is SpeedrunKit's own clock, not an official one. It starts at each fresh cycle, except the restart that leaves the tutorial: a run from a new save is timed from its start. It splits at each of the six biomes, and keeps counting across Suspend Cycle and a relaunch, the time the game was closed included. For that it saves `state/timer.lua` at a fresh cycle and at each split. After a relaunch, the saved timer shows once the resumed cycle's time fits it; otherwise the timer shows `-` until the next fresh cycle. If you restore a profile backup or play without SpeedrunKit, delete the file: a cycle whose time happens to fit could take the old timer.
- **Settings,** in the `overlay` table of your `SpeedrunKit` section of `mods-settings.lua`, such as `SpeedrunKit = { overlay = { size = 12 } }`: the key, the mode at start-up, the place (`upper-right` or `upper-left` for that edge a fifth of the way down, `right` or `left` for its middle, or a corner), the font size (10 by default), the refresh rate, and since 0.9.0 `seed_prefix`, the text before the seed in its popup (one line, up to 40 characters); `under-map` centres the overlay under the game's map. A wrong value gets its default, with a warning in `srk_status`. `srk_status` also says whether the text came out left-justified and outlined.
- **The FPS and timings at the top right** are not SpeedrunKit's. They are either the game's own Performance HUD, a game setting (`PerformanceHUDSettings` in `GameUserSettings.ini`), or the engine's `stat fps` and `stat unit` displays, which Space toggles while UE4SS's CheatManagerEnablerMod is on (RE-163). Since 0.4.5 SpeedrunKit switches that key off; to clear a display already on, type `stat fps` and `stat unit` in the console.
- `srk_overlay [none|minimal|extended]` does the same from the console.

### The Tower's climb

New in 0.9.0, for the runners who race on kills rather than score (24 Dec). Everything comes from the game, never from the screen, and nothing is written:

- **Phase:** the scored run's own phase counter plus 1, which is what the HUD shows (RE-P026); without a scored run, the game's `TTPhaseCount` plus 1; without either, SpeedrunKit's own count of the climb's sections.
- **Room:** the rooms explored in this section, as the HUD counts them: the game state's `ProgressManager.GetBiomeExploredRooms()`, which the HUD's number copies as it is (RE-P044). It starts again at each section, as the HUD's does (the user, from play). The section's start room, its optional reward rooms, the murals room and one more room on the climb don't count. It needs no scored run; without one, the scored run's `DisplayRoomCounter` is used if there is one.
- **Section and splits:** SpeedrunKit's own, in real time: a section starts when its layout's load starts, and a phase 1 starts a new climb. A split keeps the section's time and your kills in it. Leaving the Tower ends the climb.
- **Kills:** yours, as everywhere: each enemy your own hit kills (RE-P028). Since 0.9.0 they count over the whole climb; before, a section from phase 2 on could start them again. In the Tower a climb's phase 1 starts them again, not a cycle start. The game's own count, the difficulty manager's `EnemyKillCounter`, counts every actor you kill while it is active, so it can be higher.
- **The game's counters** (`game` on the extended view, and `srk_status`): the scored run's time and score, read only (RE-P029); your kills by the difficulty manager's count, the rooms explored in the whole climb (`GetTotalExploredRooms()`, RE-P044) and the difficulty manager's `Step`. The difficulty manager's `ActiveTime` is left out: it gains only frames that last a second or more, so it is no clock (RE-P044). Not known yet: whether the scored run's time stops in a pause; one pause in a scored climb tells.
- **Credit:** the idea of tracking a Tower run's numbers is marcinjakubowski's [returnal-stream-reader](https://github.com/marcinjakubowski/returnal-stream-reader), which reads the HUD's numbers from a stream. SpeedrunKit reads the game instead and uses none of its code.

`srk_status` prints the same values, with each source of the phase.

## The Settings page

SpeedrunKit adds a category to the game's own Settings menu: **Settings, Gameplay, SPEEDRUNKIT**, below the game's GAMEPLAY category (0.8.0). It is made of the game's own setting rows, so you move through it like the game's: up and down, left and right to change a value, or the arrows with the mouse. The help line of each row says what it does. It sits on the Gameplay tab rather than Controls, where the Native Gyro mod adds its own category. The way it is added follows Native Gyro's (lud-berthe/Returnal-Native-Gyro, MIT, by neolud), rebuilt in Lua.

- **SpeedrunKit** and **Fingerprint:** the rules in effect and the start of their fingerprint, as the overlay's first line shows them. What a change did goes to the log and `srk_page`, not to the page, whose rows keep their length so the page doesn't move. Then the switches the console commands give, as they do:
  - **Rules set:** the set in use, also kept for the next start (`srk_use` changes it until a restart only);
  - **Template of ui:** copies `default`, `glitched`, `glitchless` or `tower` (or the set in use, when it is one of yours) into `ui`, and uses `ui`;
  - **Rules:** on, or off until the game is restarted (`srk_off`, `srk_apply`);
  - **Lockdowns now:** the set's own, forced only or every lockdown, until a restart (`srk_lockdowns`);
  - **Practice start:** off, or the proficiency cycles start at, until a restart (`srk_proficiency`);
  - **Overlay now:** none, minimal or extended (`srk_overlay`, F6).
- **Overlay:** its mode at start-up, its place, font size, refresh and key, kept for the next start. The place, size and refresh apply at once; a new key from the next start.
- **Rules of ui:** every rule a set can have, each one changed writes `ui`:
  - locked traits, the trait level (the game's own, by the weapon's level as in `tower`, or 1 to 3), the one-kill unlock and forced lockdowns;
  - each alt-fire: allowed, or never on any weapon (`disabled_altfires`);
  - each Disgorger: allowed, or replaced by an allowed one (`disabled_consumables`);
  - a weapon, then its alt-fire, its four tiers and one trait it never rolls: the game's own, or one of the pool by name;
  - fixed layouts on or off, each biome's seed (the game's own, SpeedrunKit 0.2.0's pick, or the seed or list the set had: Derelict Citadel's 103 fast-tower layouts in `glitched` show as "103 seeds"), the other story states, and since 0.10.0 each room's version (the game's own, or one by letter);
  - the Tower part, Tower only, the Tower's start weapon, and its fixed layouts on or off (0.9.0: the seeds stay as the set has them; "Fixed layouts" above covers the six biomes only).

  A rule the page can't show by itself, such as a pool with chances (`{ ["Leech Rounds"] = 1, ["Payload Rounds"] = 0.5 }`), shows as `custom: ...` and stays as it is until you pick another value.

  A row that does something, such as the template, the rules set, an overlay setting or a switch, does it once its value has rested for 0.7 s: going through a list, say from glitchless past tower and default to glitched, copies only glitched. Closing the menu does it at once. A rule changed in the rules section shows at once and is written 0.4 s after the last change. Weapons go by shorter names on the page (Sidearm SD-M8, Tachyomatic, Electropylon, Thermogenic, Coilspine), so every value fits one line.

**The set `ui`.** The page reads and writes one rules set, `state/ui.lua`, and uses it from the first change:
- The first change on the page copies the set in use into `ui` and changes it there. The template row copies a set into `ui` on purpose. Every later change writes `ui` again, and the page keeps `ui` as its rules set for the next start.
- A copy that replaces a changed `ui`, or one you wrote by hand, keeps the old one as `state/ui-backup.lua` (`srk_use ui-backup` uses it).
- The file is written whole, in one fixed form, 0.4 s after the last change on the page. Its header names the set it was copied from and the fingerprint of the rules as copied: the same rules always give the same file, whatever order the changes came in. You can edit it by hand like any set; `srk_apply` reads it again, and the page keeps your edit.

**Checking a run's rules.** The overlay's first line shows `ui:glitched` for a `ui` that is `glitched` as copied, and `ui:glitched*` once any rule differs, with the fingerprint of `state/ui.lua` after it. A runner shares that file; anyone can load it, or hash it (FNV-1a, Windows line endings read as Unix ones), and compare the first six hex digits with the recording. An unchanged copy of a shipped set always has the same fingerprint, so a moderator doesn't even need the file. In 0.9.0 the overlay shows:
- `ui:default` `6e4109`, `ui:glitched` `4444c2` (`5eb215` in 0.8.0 to 0.9.0: since 0.10.0 `glitched` has the boss tower's version), `ui:glitchless` `be51fe` and `ui:tower` `3cb16e` (`d08ac6` in 0.9.0 and `e454ac` in 0.8.0 and 0.8.1: since 0.9.0 the copy keeps the Tower layouts, and since 0.10.0 their switch only when it is off);
- the shipped sets used as themselves keep theirs (`default` `65c862`, `glitched` `0cbbef`, `glitchless` `869cab`, below under Overlay).

  `srk_page prints` lists them in game for the sets in your `rules` folder, and `srk_status` gives the whole fingerprint and that of the rules as copied. A shipped set changed in a later version gives its copy a new fingerprint.

**What it writes,** all in `state/`, which an update keeps (it replaces the rest of the folder):
- `state/ui.lua`, the set `ui`, and `state/ui-backup.lua` when a copy replaces a changed `ui`;
- `state/page.lua`, the page's own choices: the rules set it chose last and the overlay settings changed on it. At start-up they apply over `settings.lua` and your `SpeedrunKit` section of `mods-settings.lua`, unless you changed that section after them: then the values of the two files are used, and `srk_status` says so. Delete `state/page.lua` to go back to the two files alone.

The page never writes `settings.lua` or `mods-settings.lua`, so your edits and comments in `mods-settings.lua` stay as they are. Each file is written to a `.tmp` file first, then moved over the old one. Nothing of the game's own settings is read or written: the game saves a Gameplay setting only from the rows its tab ties to the save game when it is made, and SpeedrunKit's rows are tied to nothing (RE-P038: no native code applies, saves or resets a row).

**Not seen in game yet:** whether the menu moves to the added category with the keyboard, a controller and the mouse. In the game's code the menu ties a category to its page by child index only and counts them anew at each move, so an added last category is moved through like the game's own (RE-P038, read in code). The game's **Restore Defaults** prompt resets the Gameplay settings only while the tab's category index is 0, GAMEPLAY's: should the index stay 0 while SpeedrunKit's page is shown, the page sets it to its own, and `srk_page` counts how often it had to. After a pop-up such as that prompt, the menu may put the focus back on a Gameplay row. To turn the page off, set `page = false` in the `SpeedrunKit` section of `Mods/mods-settings.lua`, as in `SpeedrunKit = { page = false }`.

## What you need

- Returnal on PC (written for the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal). Its bundled ConsoleEnablerMod gives you the console for the commands below.
- **UE4SS's CheatManagerEnablerMod is not needed for runs.** It gives the player controller a cheat manager, which the retail game never makes, so the developers' cheat commands work. SpeedrunKit uses none of them since 0.5.0. To turn it off, set `CheatManagerEnablerMod : 0` in `ue4ss/Mods/mods.txt`; MegaDebug needs it on.
  - With it on, the game's leftover developer keys come on too (RE-163): Space, which also jumps, toggles the engine's `stat fps` and `stat unit` displays at the top right, M toggles a debug mouse aim, and the digits pick a debug enemy type. Since 0.4.5 SpeedrunKit switches those keys off on the cheat manager after each respawn and at each cycle start; the cheat commands still work. A display that is already on stays until you type `stat fps` and `stat unit` in the console.

## Install

1. Back up your save folder ([where it is](https://github.com/0-vortex/returnal-mods#save-folders)).
2. Copy the `SpeedrunKit` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, the folder that holds `mods.txt`. The `enabled.txt` file inside makes UE4SS start it with the game.
3. Put Steam in offline mode, as for every mod here.
4. Pick the set in `Mods/mods-settings.lua`, beside `mods.txt` (create it if it isn't there), or use `srk_use` in game:

   ```lua
   SpeedrunKit = { rules = "glitched" }
   ```

   `SpeedrunKit/settings.lua` holds the shipped settings, with every name you can use; leave it as it is.
5. Launch the game. **Wait at the title screen** until `ue4ss/UE4SS.log`, or UE4SS's own console window, shows `[SpeedrunKit] SpeedrunKit 0.2.0 loaded, rules set "…"` and `[SpeedrunKit] rules ready for the next rolls`.
   - With a set that fixes layouts, it also shows `NotifyOnNewObject /Script/Returnal.LevelGenBaseActor: true`, `hook /Script/Returnal.TouristGameState:OnBiomeChanged: true` and `layouts fixed by the set "…": 0 warnings`.
   - UE4SS takes about 2 minutes.
   - `hook /Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer: true` may come then, or when you spawn.
   - In the game's console, `srk_status` tells you all of it.
   - Pickups roll as soon as they appear, so weapons that appeared before the hook was in rolled with the game's own chances.

**Off.** Add the line `SpeedrunKit : 0` to `ue4ss/Mods/mods.txt`; the mod then registers nothing. Keep notes off that line: UE4SS skips a line that has a `;` anywhere in it.

To update, replace the folder but keep the `state` folder: `state/` holds the run timer and, since 0.8.0, the Settings page's set `ui` and its choices. `mods.txt` and `mods-settings.lua` are outside the folder. If you changed `settings.lua` before 0.11.0, copy your values into `mods-settings.lua` first. To uninstall, delete the folder.

## Your own rules set

Copy `rules/template.lua` to a new name in `rules/`, such as `rules/mine.lua`, and uncomment what you want. Then type `srk_use mine` in the console, or put `SpeedrunKit = { rules = "mine" }` in `Mods/mods-settings.lua`. After an edit, `srk_apply` reads the file again, and the new rules apply from the next roll. In short:

```lua
weapons = {
    ["Tachyomatic Carbine"] = {
        tier1 = "Armor Piercing",                  -- only this
        tier2 = { "High Caliber", "Rising Pitch" }, -- only these, equally likely
        tier3 = { ["Leech Rounds"] = 1, ["Payload Rounds"] = 0.5 }, -- Payload Rounds half as likely
        -- tier4 left out: the game's own chances
        altfire = { "Blast Shell", "Voidbeam" },   -- an alt-fire pool, or one name
        never = { "Accelerated" },                 -- never, in whichever pool has it
    },
},
disabled_altfires = { "Proximity Mine" }, -- never, on any weapon
disable_locked_traits = true,             -- no trait comes locked
trait_level = 0,                          -- every trait and alt-fire at the level for the weapon's level;
                                          -- or 1 to 3 for one fixed level, -1 for the game's rules
```

- **Names:**
  - Weapons and traits go by their in-game names, without regard to case or spaces. The game's internal names work too.
  - A trait's name is the one it has on that weapon: the same trait can be called something else on another weapon.
- **Which rule wins:** a weapon's own `altfire` rule wins over `disabled_altfires`. That is how the Spitmaw Blaster gets Trackerswarm in `glitched` and `glitchless` while the other weapons never roll it.
- **Mistakes:**
  - Names that are not in the pool are ignored, and `srk_status` shows a warning.
  - If none of a pool's names match, that pool keeps the game's chances.
  - Unknown keys, such as a misspelt `tier1` or `weapons`, are reported the same way.
  - **A file that doesn't load** (a Lua error, such as a missing `}` or a comma after the last one) gives no rules from it at all: weapons roll with the set used before it, or as in the game when there is none. Since 0.4.4 the overlay's state line says `rules error:` with the file, the line and Lua's message, such as `phase3.lua:101: unexpected symbol near <eof>`. The game's own notice shows it once at the next cycle start, so you see it with the overlay off too, and `srk_status` shows the whole message. It stays until a set loads.

## Commands

Type these in the console.

| Command | Does |
|---|---|
| `srk_status` | Shows the rules set, whether the roll hook is in, whether you are in a daily challenge or the Tower, and what each weapon's roll will use (with how many traits it can roll). It also counts what the rolls since start-up did, and checks that between rolls the table holds the game's own chances. With a set that fixes layouts, it lists the seed each biome will get in your current story state, and what the layout loads since start-up got. It also says whether Nemesis' platform can split. |
| `srk_use NAME` | Uses `rules/NAME.lua` until the game is restarted. Without a name, it says which set is in use. |
| `srk_apply` | Reads the set's file again. The rules apply from the next roll. |
| `srk_off` | The game's own rolls, until `srk_apply`, `srk_use` or a restart. |
| `srk_weapons` | Lists every weapon that exists right now, in your hand and on pickups, with its alt-fire, traits, levels and locks. |
| `srk_overlay [none\|minimal\|extended]` | Sets the overlay's mode; without a name it cycles, like F6. |
| `srk_lockdowns forced\|all\|off` | Forced lockdowns only, or every lockdown as in the game, whatever the set says, until `srk_lockdowns off` or a restart; to test it. Without a word it shows the state. |
| `srk_proficiency 0-30\|off` | Practice starts: a cycle that starts in Overgrown Ruins or Echoing Ruins begins at that proficiency, from your next cycle or death, until `srk_proficiency off` or a restart. The overlay's first line says "practice" while it is on. |
| `srk_selftest` | Runs the tests of the rules, layout, overlay, lockdown and Nemesis logic and of the set `ui` and the Settings page's rows, and checks the rules sets in your `rules` folder. |
| `srk_page [prints\|build]` | The Settings page: whether it was built, each step of the last build, and the Gameplay tab's categories and index. `prints` lists the fingerprint `ui` has as an unchanged copy of each shipped set; `build` builds the page on a Gameplay tab that is open now. |

## Limits and what is not known yet

- **Forced lockdowns only:**
  - Seen in game (24 Dec): the hooks register, and at each room entry the switch reads the room and its class. Not seen yet: a random room with its doors open.
  - In co-op the switch is global, and SpeedrunKit follows your own room. So while you are in a random room, a partner's forced room doesn't lock either. Lockdowns are the host's, so on a guest's game the option does nothing.
  - The game's cheat commands `SetManualRoomLockdownEnabled` and `ResetManualRoomLockdown` write the same switch; SpeedrunKit sets it again at the next room.
- **Not checked in game:**
  - the roll hook, and whether the callback before it runs before the roll;
  - the table's member names;
  - the calls that set the switches;
  - the daily-challenge and Tower checks.

  T1 and T2 check most of them. The daily-challenge check is not tested: until it is, type `srk_off` before a daily challenge, to be sure.
- **Before alt-fires are unlocked,** while the profile lacks the flag `AltFireUnlocked`, the game rolls no traits at all: every weapon comes bare, whatever the rules say (RE-151; seen 24 Dec on an early test profile).
- **Before the alt-fire tutorial,** while the profile lacks the flag `AltFireIntroduced`, the game gives every weapon Trackerswarm by itself, whatever the rules say. That doesn't go through the trait table.
- **Traits your profile hasn't unlocked,** under the game's own rules (`default`, or a set without `disable_locked_traits`), can only come as the weapon's one locked trait. So on a fresh profile, a tier whose only allowed trait isn't unlocked often gives nothing. `glitched` and `glitchless` leave this as the game does (the runners' choice); `disable_locked_traits = true` in your own copy changes it, and `tower` has it since 0.7.0.
- **Alt-fires:** seven join the pool only once your profile has entered their biome, and they stay for good (`read in code`, RE-077). "No locked traits" doesn't change that.
  - With the five that `glitched` and `glitchless` turn off, a profile that has never entered another biome gets only Blast Shell.
  - A save that has visited them all gets every allowed alt-fire from the first weapon.
- **What keeps its traits:** a pickup that already exists, and a weapon restored from a suspended cycle (it is rebuilt from the save, not rolled). Whether pickups in a resumed room roll again is not known. Such a weapon keeps its old traits, even ones the set turns off (seen 24 Dec in a resumed cycle). SpeedrunKit leaves the table alone for it and logs `set up with the traits it already had (no roll)`, since the game doesn't roll it (RE-151); before 0.4.1 the log called it a roll.
- **A pool where every chance is 0** gives no trait in that tier, or no alt-fire. It is applied, with a warning.
- **`trait_level`** has been seen in game as 0 (24 Dec); 1 to 3 set the same switch, but haven't been tried. Like the other switches it is set only for the instant of a roll, and the game reads it while it gives the traits (RE-068, read in code). With 0, should the hook inside the roll not run, ordinary weapons still get the right level; an improved or shop weapon whose bonus crosses level 10 or 20 comes one level low, and is reported.
- **`one_kill_level_up` may do nothing.** It is set only for the instant of a roll. If the game reads it again at each kill, it has no effect. Untested.
- **The Tower of Sisyphus (0.6.0).** Seen in game (24 Dec, Steam offline): the Tower starts offline, the game's `IsConnectedToServers` says false, and the door's hand-out and the Tower's restarts give the start weapon. The gun the door hands out rolls its alt-fire only, like the sidearm at a cycle start, so the set's tier picks show on dropped weapons, not on the start weapon. Not tried: the Tower with the game online. Not known yet:
  - what Sony's leaderboard layer does with a score it couldn't send. The game submits a Tower score when the run ends, with no connection check of its own, and keeps nothing it couldn't send (RE-P029). So the checks at the door, at the Tower's start and at each roll don't cover a connection that comes back before the run ends: keep Steam offline until the run is over.
- **Consumables (0.6.1), not run in game yet:** only the Disgorgers can be left out so far; any other consumable in `disabled_consumables` gets a warning and still appears. Co-op is not covered: a guest's game can spawn its own copies (RE-P034).
- **Your profile's local Tower bests** (best phase, room and score) are written by any scored run, online or not (RE-P029), so a run with a set's Tower part can set them.
- **Co-op in the Tower, not tried:** the host rolls every player's weapons, the guest's too (RE-P031), so the host's set covers the guest's weapons. The start weapon goes into the class defaults that both players' restarts copy.
- **Rolls left alone when something can't be checked:** if the challenge mode or the biome can't be read, the roll is left alone and `srk_status` counts it as "unchecked".
- **Other things that still roll:** stat blocks, and the weapon-level bonus of improved and shop weapons.

## For developers

The rules logic is in `Scripts/srk_core.lua`, the layout logic in `Scripts/srk_seeds.lua`, the overlay's in `Scripts/srk_overlay.lua`, the Nemesis fix's in `Scripts/srk_nemesis.lua`, and the set `ui` with the Settings page's rows in `Scripts/srk_ui.lua`, all with no UE4SS calls. Their tests are in `Scripts/srk_tests.lua` and `Scripts/srk_ui_tests.lua`. `Scripts/srk_menu.lua` builds the page from the game's widgets. Run the tests, with the checks of the shipped sets and of the shipped `settings.lua` (the form the Settings page writes), in the repo's Lua container ([the repo README](../README.md#checking-the-lua-scripts)), from the repo's root:

```bash
docker compose run --rm srk-tests
```

`docker compose run --rm syntax` and `docker compose run --rm luacheck SpeedrunKit` parse and check every script, `main.lua` and `srk_menu.lua` included, which only run in game. `docker compose run --rm srk-page-sim` runs `main.lua` and the Settings page on a stand-in for UE4SS, with a Gameplay tab built as the game's Blueprint builds it: the page is built, its rows changed, the menu closed and opened again, and the files it writes checked. The tests are plain Lua 5.4: [`tools/lua/srk-tests.lua`](../tools/lua/srk-tests.lua) runs them, from this folder, in any Lua 5.4 too.

`srk_selftest` runs the same checks in game, on the sets in your `rules` folder.

`Scripts/srk_layouts.lua` is generated. `tools/make-layouts.py` writes it from the editor's decoded catalog of the game's shipped layout files, and records both inputs' SHA-256. Local copies of the inputs live in `tools/inputs/`, which git ignores: the catalog is 328 MB of the game's room data. Its tests: `python3 -I -B tools/test_make_layouts.py`.
