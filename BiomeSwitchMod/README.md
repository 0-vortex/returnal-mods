# BiomeSwitchMod

A research build, kept for the record and switched off. Use [LayoutCheck](../LayoutCheck/) for its biome commands and [TheiaFight](../TheiaFight/) for the Theia arena instead; both grew out of this mod.

It has no version number. This is its last state, the build the biome-switch and Theia tests of 21 Dec 2026 ended on (written 16:29, installed 16:30). Apart from the `mods.txt` check line added on 26 Dec 2026 and the blank line after it, `Scripts/main.lua` is byte for byte the installed file; without those two lines its SHA-256 is `7c5ab53c94ed2475deffaad8caf3b51d331e0bdfdcafa4c35d0294a16742524f`. Its header still says "Untested"; that line predates the tests. The tests are written up in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor), `research/cut-content/fmodel-findings.md`.

## Commands

Type these in the UE4SS console. The output goes to the console and to `ue4ss/UE4SS.log`, prefixed `[BiomeSwitch]`.

| Command | What it does |
|---|---|
| `biome_info` | Prints the boot mode, `BiomeTransitionSystem_Version`, the current biome and its state, and the biome a transition is heading to. |
| `biome_enter <BC_Name or /Game/path> [type 0\|1\|2] [id]` | Loads the biome config and calls `BiomeTransitionManager:EnterBiome_Async(config, type, id)`, the call the developers' MegaDebug menu makes. Type 0 is WalkInDirect, 1 WalkInPortal, 2 Teleport (the default). It does not move the player. |
| `biome_enter_full <BC_Name or /Game/path> [type] [mode]` | The in-world door's sequence without its story-flag write: `RegisterBiomeTransition`, `EnterBiome_Async`, then `StartGameTransitionScreen`. Mode 0 is Boot, 1 Restart, 2 Switch (the default), 3 Resume. |
| `biome_cache` | Prints `LevelGenCache.GetLastLoadStatus()`: the layout the game loaded last, as generator, story flags, variant and seed. |
| `theia_info` | Prints the live positions of the player, every PlayerStart, the biome anchor and the Theia actors (boss, teleport point, chair). |
| `theia_tp` | Teleports the player 1.5 m above the Theia room's PlayerStart, else its teleport point, else the chair. It refuses while those actors sit at (0, 0, 0). |
| `theia_levels` | Lists the `NM_` streaming levels with their loaded and visible state and position, and every `LevelGenRoomStreamingActor`. |
| `theia_show` | Calls `SetShouldBeLoaded(true)` and `SetShouldBeVisible(true)` on the `NM_Theia_00` streaming level. |
| `theia_light [level]` | Loads `/Game/Maps/Global/AF_WorldAtmosphere`, or the level given, into the current world at the origin. This lights the arena after a bare `open`. |
| `theia_open` | Runs `open /Game/Maps/Nightmare/NM_Theia_00`, then loads the atmosphere 3 s after the new player pawn arrives. |
| `theia_go` | The MegaDebug "TeleportToRoom" for room 0: teleports the player 2 m above `GetRoomTeleportLocation(0)`, and calls the room's `Show()` if it is still hidden 5 s later. |
| `theia_end` | Reloads the arena at once, even while a reload is under way. |

It adds no keys and writes no files. It registers three hooks:

- `PlayerController:ClientRestart` (engine): loads the atmosphere after a reload this mod started, and registers the two hooks below on the first pawn.
- `TouristPlayerController:OnDismissGameOver`: in `NM_Theia_00`, reloads the arena 1.5 s later.
- `TouristPlayerController:HandlePlayerDeath`: in `NM_Theia_00`, reloads the arena 6 s later if nothing else did.

Outside `NM_Theia_00` the last two do nothing.

## What the tests showed

Steam version, 21 Dec 2026, from the write-up named above. Some of the Nightmare runs had a test layout pak (`zz_ReturnalTheiaLayout_P.pak`) in `Content/Paks`; the write-up says which.

- A normal start of the shipping game is in FastBoot (boot mode 2), the only mode in which the developers' own menu switches biomes.
- `biome_enter BC_Nightmare` returned Success and the biome changed. An ending cutscene followed and the story state moved on, so a biome switch can write story progress into the save.
- Entering the Nightmare biome did not bring up the Theia room: `theia_tp` found no Theia actors, and `theia_go` stopped at "no current biome map". Opening the map directly works, which is what `theia_open` does.
- With this build, `theia_open` lit the arena about 3 s after the pawn spawned, and each death reloaded the arena once. Theia was beaten with it.
- An earlier build reloaded twice per death, and the second death then crashed the game ("Could not find SuperStruct BP_DST_Generic_C to create BP_DST_FogBoss_C"). The cause is not proven.
- `biome_enter_full BC_Nightmare` made its three calls without errors, and the loading screen then never ended.

## Install

Only to repeat those tests. Set up UE4SS as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal) and back up your save folder. Then:

1. Copy the `BiomeSwitchMod` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`.
2. Switch off LayoutCheck and TheiaFight if they are installed: put `LayoutCheck : 0` and `TheiaFight : 0` in `Mods/mods.txt`. LayoutCheck registers the same `biome_cache`, `biome_info` and `biome_enter`, and TheiaFight also reloads the arena on death.
3. Put `BiomeSwitchMod : 1` in `Mods/mods.txt` to turn this mod on.

To switch it off without removing it, change that line to `BiomeSwitchMod : 0`. To uninstall, delete the folder.

## Changes

- 26 Dec 2026: a line `BiomeSwitchMod : 0` in `Mods/mods.txt` now switches it off.
