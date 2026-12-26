# CutRooms

Opens Returnal's cut and test maps that you can actually play in, on PC. They are still in the game's files, but the game never takes you to them.

## Which maps

These are the maps that were opened with the console `open` command during this research, on 20 to 22 Dec 2026, where you spawned and could stand. The hospital and house maps were tried on 22 Dec 2026. The notes are what was seen then ([research notes](https://github.com/0-vortex/returnal-save-editor/blob/main/research/cut-content/README.md), rows E06o, E06p, E06ad, E06q, E06s and E06ai).

| # | Map | What it is |
|---|---|---|
| 1 | `DM_Start_01` | Debug Minimal, the test biome's start room: a Reconstructor, an online orb and a door mesh |
| 2 | `DM_Corridor_01` | Debug Minimal: a test corridor. The first time it was opened, the game crashed in its travel-failure handler; on a later try it loaded |
| 3 | `DM_Corridor_02` | Debug Minimal: a large corridor |
| 4 | `PS5_TestLevel1_HT` | A PS5 test level you can explore |
| 5 | `Social_Empty_Sandbox` | The online-features sandbox |
| 6 | `Hospital_Empty` | A small hospital room. The bed plays a cutscene, once |
| 7 | `Hospital_Master` | The hospital: the master map of the hospital levels. You start outside; use F5 to get in |
| 8 | `House_Master_01` | The house, visit 1. You start outside the entrance; use F5 to get in |
| 9 | `House_Master_02` | The house, visit 2. You start outside the entrance; use F5 to get in |
| 10 | `House_Master_03` | The house, visit 3. You start outside the entrance; use F5 to get in |
| 11 | `House_Master_04` | The house, visit 4. You start outside the entrance; use F5 to get in |
| 12 | `House_Master_05` | The house, visit 5. You start outside the entrance; use F5 to get in |
| 13 | `House_Master_06` | The house, visit 6. You start outside the entrance; use F5 to get in |

Left out:
- The Theia arena (`NM_Theia_00`), because [TheiaFight](../TheiaFight/) handles it.
- The endings (`NM_Start`, `NM_Start_Cine`, `NM_Theia_Cine`).
- The benchmark maps. `AF_Benchmark_Boot` starts the game's benchmark, and leaving it while the benchmark runs crashed the game in `UBenchmarkManager::PopulateData`.
- Every map where you fell through: room layers, showpieces, and the Fractured Wastes versions of Crimson Wastes rooms.

## Use

- Set up UE4SS 4.0.0 for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal), then copy the `CutRooms` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`. To switch it off without removing it, add `CutRooms : 0` to `Mods/mods.txt`. To uninstall, delete the folder.
- During a run:
  - **F8** opens the next map and **Shift+F8** the previous one.
  - **F9** takes you back to base from one of these maps.
  - **F5** switches to a free camera that flies through walls; press **F5** again to put your character where the camera is. To get into the house or the hospital, face the entrance, press F5, fly in with W, then press F5 again.
  - In the UE4SS console, `cutroom` lists the maps, `cutroom <number or name>` opens one, `cutroom base` goes back to base, and `cutroom fly` is the same as F5.
- When you die in one of these maps, you go back to base and a new cycle starts.
- Wait about 10 seconds between maps. Opening a map right after another load crashed the game in the Theia tests.

## What it does

It opens the map with `open`, exactly like the console command, and loads nothing else. F5 uses the game's own cheat `ToggleDebugCameraWithTeleport`. While its camera is on, the camera's controller has no cheat manager, so the second press would go nowhere; the mod gives it one, the way UE4SS's CheatManagerEnabler does for the normal controller. A death sends you to `/Game/Maps/System/Boot`, the map the whole game runs in, because the game's own restart does nothing in a map opened this way. It writes no files and changes no save data.

## Tested

On 22 Dec 2026, on one setup (the Steam version): all 13 maps open, F8 / Shift+F8 / F9 work, and F5 gets you into the house and the hospital and puts you down inside.

## Not known yet

- What happens to your current cycle when you leave it for one of these maps. Back up your `SaveGames` folder first.
- Whether the house maps change your story progress when you visit them this way.

## Changes

- **0.4.0** (26 Dec 2026): a line `CutRooms : 0` in `Mods/mods.txt` now switches it off.
