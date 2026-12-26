# TheiaFight

Returnal's cut boss fight against Theia, playable on PC. The arena (`NM_Theia_00`) and the whole boss are still in the game's files; the game just never takes you there.

The mod opens the arena and lights it. When you die there, you go back to base like after any death, and a new cycle starts.

## Cut consumables

Consumables that the normal game never gives you can drop in the arena. Some of them were never finished. These were seen there:

- **Ether Attack Booster**: "Consumes 4 Ether. +50% Weapon Damage for 10secs."
- **Ether Protection Booster**: "Consumes 4 Ether. +50% Protection increased for 10secs."
- **Ether Salvage Booster**: "Consumes 6 Ether. The next 2 kills drop Salvage."
- **Iridic Extractor**: "Changes 5 parasites into 1 Iridic Key."
- **KEYSTOMAXHP.NAME**: no name, only its text key; the description reads "Each Iridic Key held is converted into 100 Obolites."
- **Clarity Bomb**: its name and description still read "CLARITY BOMB NAME" and "CLARITY BOMB DESC".

They use terms the released game doesn't, such as Iridic Keys and Salvage.

## What you need

- Returnal on PC (tested with the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal); its default settings don't work with Returnal. Its bundled ConsoleEnablerMod gives you the console, which you only need for the `theia` command.

## Install

Copy the `TheiaFight` folder into `Returnal/Binaries/Win64/ue4ss/Mods/` (the folder that holds `mods.txt`). The `enabled.txt` file inside it makes UE4SS start it with the game.

To switch it off without removing it, add `TheiaFight : 0` to `Mods/mods.txt`.

To uninstall, delete the folder.

## Play

1. Start a run. It was tested from Helios.
2. Press **F7**, or open the console and type `theia`.
3. The arena loads. The light comes about 3 seconds after you spawn.

- **When you die,** you go back to base about 2 seconds later and a new cycle starts. Once you have control again, press F7 for another try.
- **When you win,** Theia stays where she fell and nothing else happens. That is everything the game files have after the fight.
- F7 does nothing while you are in the arena.

## What the mod does

- It opens `/Game/Maps/Nightmare/NM_Theia_00`, the same as typing `open /Game/Maps/Nightmare/NM_Theia_00` in the console.
- It loads `/Game/Maps/Global/AF_WorldAtmosphere` into the arena. That level is the Nightmare biome's sky and light; the arena itself has only three small lights, so without it the fight is dark.
- In this arena the game skips the game-over screen. About half a second after you die, it starts its own restart. For a map opened this way, that restart reloads the map with a kind of travel that doesn't work in the released game, so nothing happens. 1.5 seconds after the game's restart call, the mod opens `/Game/Maps/System/Boot` instead. That is the map the whole game runs in, and the game's own benchmark returns there the same way.

The mod writes no files and changes no save data. The game's own death handling still runs as usual.

## Known issues

- **Opening the arena right after another load can crash the game.** The engine stops with "Could not find SuperStruct BP_DST_Generic_C to create BP_DST_FogBoss_C". It happened when the arena was reloaded from inside itself (0.1.0 did that after every death), and when it was opened while a new cycle was still starting. Opened from a base you have been standing in, it worked every time we tried. So wait until you have control in the new cycle before you press F7.
- The arena also lists a development post-process level, `AF_PostProcess_dev`, which the mod does not load.
- What happens to your current cycle after you leave the arena (quit to the menu, or restart the game) is untested. Back up your `SaveGames` folder before you play.

## Credits

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project, 21 December 2026.

## Changes

- **0.3.0** (26 Dec 2026): a line `TheiaFight : 0` in `Mods/mods.txt` now switches it off.
