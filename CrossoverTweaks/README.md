# CrossoverTweaks

Version 0.2.0. **Untested: it has never run in game, and it ships switched off.** Once the game is up, it sets twelve engine console variables for loading, level streaming, texture streaming and garbage collection, to test later against the hitches Returnal has under CrossOver on a Mac. It logs each variable's value before and after, so a test shows what really changed.

The list of variables comes from xNestya's Returnal Stuttering Fix; the values are our own guesses (see [Credits](#credits)).

## Switch it on

1. Set up UE4SS as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal).
2. Copy the `CrossoverTweaks` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`.
3. Add the line `CrossoverTweaks : 1` to `Mods/mods.txt`; that makes UE4SS start it.
4. Start the game. The first time a player character spawns (the engine's first pawn restart), `Win64/ue4ss/UE4SS.log` gets one `[CrossoverTweaks]` line per variable: the game's value, ours, the value read back, and whether it took. A variable whose value can't be read is not set, since it could not be put back.

To switch it off, change that line to `CrossoverTweaks : 0`. To uninstall, delete the folder. A value set through the console lasts only until the game is closed, so nothing stays behind.

## Commands

Type these in the UE4SS console. The output goes to the console and to `UE4SS.log`, prefixed `[CrossoverTweaks]`.

- `crossover_tweaks`: each variable's game value (read before the mod first set it), ours, and its value now.
- `crossover_tweaks off`: puts the game's values back for this session. Typed before the first pawn restart, it keeps the mod from setting anything this session.
- `crossover_tweaks on`: reads `settings.lua` and `mods-settings.lua` again and sets the values. Together with `off`, a test can compare the same place both ways in one session.

No keys: the other mods and the stutter fix already use F2 and F4 to F9.

## The variables

[`settings.lua`](settings.lua) holds the shipped list, one line each: the name, our value, and a comment with the UE4 default, the game's own value and why ours. Your own list goes in `Mods/mods-settings.lua`, beside `mods.txt`. It replaces the shipped list whole, so name every variable you want set, as in this line that sets only one:

```lua
CrossoverTweaks = { { "s.AsyncLoadingTimeLimit", 3 } }
```

Then restart the game or type `crossover_tweaks on`.

| Variable | What it does | UE4 4.25 | The game | Ours |
|---|---|---|---|---|
| `HMQ.ActorActivatorUpdatesPerFrame` | Housemarque's own. Actor activators switch an actor's ticking, visibility and components on and off as the player comes near or leaves (going by their property names). In the default, sliced, update the game updates this many of them per frame | none | 128 | 64 |
| `gc.TimeBetweenPurgingPendingKillObjects` | Seconds of game time between garbage collections, which free destroyed objects. A collection can hitch | 61.1 | 61.1 | 120 |
| `r.Streaming.HiddenPrimitiveScale` | Texture resolution for things not seen lately: 0.5 drops one mip, 1 ignores visibility | 0.5 | 0.5 | 0.75 |
| `r.Streaming.MaxNumTexturesToStreamPerFrame` | The most 2D textures copied from CPU to GPU memory per frame; 0 is no limit. Works only with the next one on | 0 | 0, 1 at Low textures | 4 |
| `r.Streaming.AmortizeCPUToGPUCopy` | Turns that limit on | 0 | 0, 1 at Low textures | 1 |
| `s.AsyncLoadingTimeLimit` | The most milliseconds per frame spent on asynchronous loading | 5 | 5 | 4 |
| `s.PriorityAsyncLoadingExtraTime` | Extra milliseconds for that during a high-priority load | 15 | 15 | 10 |
| `s.LevelStreamingActorsUpdateTimeLimit` | Milliseconds per frame for registering the actors of a level streaming in, such as a room becoming visible | 5 | 2.5 | 2.5, kept |
| `s.PriorityLevelStreamingActorsUpdateExtraTime` | Extra milliseconds for that during a high-priority load | 5 | 1 | 1, kept |
| `s.LevelStreamingComponentsRegistrationGranularity` | How many components are registered between two checks of that time limit | 10 | 10 | 5 |
| `s.LevelStreamingComponentsUnregistrationGranularity` | The same for unregistering, when a level streams out | 5 | 5 | 3 |
| `s.UnregisterComponentsTimeLimit` | Milliseconds per frame for unregistering a level's components; 0 does it all in one frame | 1 | 1 | 1, kept |

**Where the numbers come from** (the Steam build's files, read 24 Dec 2026). *UE4 4.25* is the engine's default as this build registers it in its Engine module, or as `BaseEngine.ini` and `BaseScalability.ini` set it; garbage collection is 60 in the code and 61.1 in `BaseEngine.ini`. *The game* is the value once the game's own files are applied: its `DefaultEngine.ini` sets the two level-streaming actor limits, and its HMQGame module registers the activator variable with 128. The two copy variables follow the texture-quality preset in `BaseScalability.ini`, which the game doesn't change: on, at 1 texture per frame, only at Low. The game leaves the rest at UE4's. Your own `Engine.ini` can change any of them, which is why the mod logs what it reads.

**Why these values:** spread loading and texture uploads over more frames in smaller steps, collect garbage less often, and keep what the studio already tuned. The changes are moderate on purpose. Three variables stay at the game's own value: the studio already cut two of them, and the third, `s.UnregisterComponentsTimeLimit`, is already small, while 0 would turn its time-slicing off. They are in the list so that the log reads them and other values can be tried.

## What is untested

All of it: the mod has never been run. Not known yet:

- whether each variable takes. The read-back in the log says so, variable by variable;
- whether the float getter works. The game's own Blueprints call `GetConsoleVariableIntValue`, and SpeedrunKit uses it; `GetConsoleVariableFloatValue` is reflected the same way in the Engine module, but nothing has called it in game yet. If it fails, the log gives the error, and the seven float variables are left alone;
- whether any value makes the hitches under CrossOver better or worse, and what it costs: memory for the longer garbage-collection interval, later or blurrier textures for the copy limit and the hidden-texture scale, longer loads for the loading limits.

Known in advance, from the game files:

- **`HMQ.ActorActivatorUpdatesPerFrame` will most likely not take.** The HMQGame module registers it as a cheat variable, and this build's console refuses to set those (RE-097 in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)). The log then says "NOT set". The stutter fix sets its variables in memory from its DLL, which may skip that check; a Lua mod only has the console. The variable matters only in the sliced update method, `HMQ.ActorActivatorUpdateMethod` 0, the default (1 is "Task"). That one is not a cheat variable, and the mod leaves it alone.
- **Garbage collection has a low-memory mode.** With little free memory, below `gc.LowMemory.MemoryThresholdMB` (the game sets 1000), the engine collects every `gc.LowMemory.TimeBetweenPurgingPendingKillObjects` seconds (30) instead. If the game sees that little free memory under CrossOver, the interval set here changes nothing. How the engine picks the mode was not read in this build.
- **Texture quality:** the two copy variables belong to the texture-quality presets. At Low the game already limits copies to 1 per frame, so ours, 4, is looser there. Once they are set through the console, the game's texture-quality setting no longer changes them until the game restarts, even after `crossover_tweaks off`.
- **Don't run it together with the stutter fix.** Both set the same variables, and which value holds depends on the order and on how the DLL sets them.

## What it does not do

No DLL, no pak, no game files: it only runs console commands, as typing `s.AsyncLoadingTimeLimit 4` in the console would. It writes no files and no save data. The stutter fix's DirectX 12 work (memory heaps, a pipeline cache, texture uploads, faster saves) needs a DLL; this mod does none of it.

## Credits

The twelve variables are the ones xNestya's [Returnal Stuttering Fix](https://www.nexusmods.com/returnal/mods/104) (Nexus Mods 104, ReturnalFix 1.0.0) sets at start, as read from the text in its DLL (`research/community-mods/notes.md` in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)). Its values aren't in that text, except a garbage collection every 5 minutes, so every value here is our own, and none of its code is used.

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project, 24 December 2026.

## Changes

- **0.2.0** (26 Dec 2026): `CrossoverTweaks : 1` in `Mods/mods.txt` switches it on and `0` off, and your own list can go in `Mods/mods-settings.lua`.
- **0.1.0** (24 Dec 2026): first version. Untested, ships switched off.
