# LayoutCheck

Version 1.1.0. Console commands that show which biome and which layout the game is in, so a run can be checked and reproduced. The layout and boot tests in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) use it.

## Commands

Type these in the UE4SS console. The output goes to the console and to `ue4ss/UE4SS.log`, prefixed `[LayoutCheck]`.

- `biome_cache`: the layout the game loaded last, as generator, story flags, variant and seed. For example `AlienForest_C/000000000000/x2x/1011824799`.
- `biome_info`: the boot mode, the current biome and the biome a transition is heading to.
- `biome_enter <BC_Name> [type 0|1|2] [id]`: switches biome the way a biome door does (`EnterBiome_Async`); the default type 2 is a teleport. This is a real biome switch, so the game may write story progress into your save afterwards: back up your save folder first.

## Install

Set up UE4SS as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal), then copy the `LayoutCheck` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`. It adds no keys or hooks and writes no files. Don't run it together with the older BiomeSwitchMod, which registers the same commands.

To switch it off without removing it, add `LayoutCheck : 0` to `Mods/mods.txt`.

## Reproducing a layout

- **New Game:** type `HMQ.LevelGenCacheForcedSeed <seed>` in the console at the title screen, then start a New Game.
- **Straight into a biome:** add ` -BootBiome=<Biome>` to Returnal's launch options, and put these lines at the end of your user `Engine.ini`:

  ```ini
  [ConsoleVariables]
  HMQ.LevelGenCacheForcedSeed=<seed>
  ```

  Only End Cycle is offered then, so the run has to be played in one go.

`biome_cache` then shows whether the forced layout loaded. The seed of every shipped layout is in the editor's Layout section.

## Changes

- **1.1.0** (26 Dec 2026): a line `LayoutCheck : 0` in `Mods/mods.txt` now switches it off.
- **1.0.0** (23 Dec 2026): first versioned release, with `biome_cache`, `biome_info` and `biome_enter`. The load line in the log names the version.
