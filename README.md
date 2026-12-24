# Returnal mods

Small UE4SS mods for Returnal on PC. Each folder is one mod. The research behind them is in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor).

| Mod | What it does | Keys |
|---|---|---|
| [TheiaFight](TheiaFight/) | The cut boss fight against Theia | F7, or `theia` in the console |
| [CutRooms](CutRooms/) | 13 cut and test maps you can play in, and a free camera | F8 / Shift+F8 next or previous map, F9 back to base, F5 free camera |
| [LayoutCheck](LayoutCheck/) | Shows the current biome and the layout and seed the game loaded, to check and reproduce a run | `biome_cache`, `biome_info`, `biome_enter` in the console |
| [MegaDebug](MegaDebug/) | Returnal's own in-game developer menu, Mega Debug, opened as the game's own screen: teleport to a room, money, keys and more; god mode, demigod, kill all, slow motion, spawning, the game's own enemy relays, items, abilities and switches for enemies as commands | F2, or `megadebug` in the console; `md_god`, `md_killall`, `md_slow`, `md_spawn`, `md_relay`, `md_give`, `md_ability`, `md_biome` and more |
| [SpeedrunKit](SpeedrunKit/) | Speedrun tools: rules sets for which weapon traits and alt-fires can roll, fixed layouts (one seed, or one drawn at random from a list) and forced lockdowns only, with sets for the glitched and glitchless categories, a Tower of Sisyphus practice set (offline only), practice starts, and an on-screen overlay (F6) | `srk_status`, `srk_use`, `srk_lockdowns`, `srk_proficiency` and more in the console; the testing commands are MegaDebug's |
| [CrossoverTweaks](CrossoverTweaks/) | Untested, and it ships switched off: rename its `enabled.txt.off` to `enabled.txt` to try it. Sets twelve engine console variables for loading, streaming and garbage collection, to test against the hitches under CrossOver, and logs the game's and its own value of each | `crossover_tweaks`, `crossover_tweaks off` and `crossover_tweaks on` in the console |

[BiomeSwitchMod](BiomeSwitchMod/) is the research build that TheiaFight and LayoutCheck grew out of. It is kept for the record and switched off.

## Set up UE4SS for Returnal

UE4SS's default settings don't work with Returnal: it hangs while starting up, then crashes. Do this once (tested with the Steam version, 20 to 23 Dec 2026):

1. Download UE4SS **v4.0.0**, the file `UE4SS_v4.0.0.zip` (not the `zDEV` one), from [its release page](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). Unzip it into `Returnal/Binaries/Win64/`, so `dwmapi.dll` and a `ue4ss` folder sit next to `Returnal-Win64-Shipping.exe`. That's the inner `Win64` folder, not the one with the top-level `Returnal.exe`.
2. Copy everything in this repo's [`ue4ss-setup`](ue4ss-setup/) folder into `Win64/ue4ss/`, and replace the files when asked. That's the whole Returnal configuration: UE4SS's own Returnal settings with the three hooks that crash the game turned off, plus the engine signature UE4SS's config is missing. Nothing else needs editing. [`ue4ss-setup/README.md`](ue4ss-setup/README.md) says what each file is.
3. **Steam Deck, Linux and Mac (CrossOver) only:** add `WINEDLLOVERRIDES="dwmapi=n,b" %command%` to Returnal's launch options in Steam. Windows loads the `dwmapi.dll` next to the game by itself.
4. Put Steam in offline mode and launch. Some mods use the game's cheat functions, and the daily challenge and the Tower of Sisyphus feed online leaderboards. UE4SS needs about 2 minutes after start-up before mods work; `Win64/ue4ss/UE4SS.log` shows its progress.

To remove UE4SS, delete `Win64/dwmapi.dll` and `Win64/ue4ss/`.

## Install a mod

Back up your save folder first (below). Then copy the mod's folder, e.g. `TheiaFight`, into `Win64/ue4ss/Mods/`; the `enabled.txt` inside makes UE4SS start it. To uninstall, delete the folder.

## The console

UE4SS's bundled ConsoleEnablerMod adds Unreal's console; it is on by default in `ue4ss/Mods/mods.txt`. Open it with the key left of 1 (`~` on a US keyboard, `§`, `^` or `²` on others) or Insert. Avoid F10: it opens the console too, but can switch the game's debug keys on. The mods' own keys work without the console.

## When something doesn't work

- **Nothing happens:** look at `Win64/ue4ss/UE4SS.log`. No log means UE4SS isn't loading: check step 1's folder, and step 5 on a Steam Deck, Linux or a Mac. If the log doesn't name the mod, its folder is in the wrong place or nested twice, like `Mods/TheiaFight/TheiaFight/`.
- **`dwmapi.dll` disappears after a launch:** Windows Defender quarantined it.
- **Hangs at start-up:** step 3. **Crashes once UE4SS is ready:** step 4.
- **Steam Deck:** use a physical keyboard for the console key.

## Save folders

- Windows: `%LOCALAPPDATA%\Returnal\Steam\Saved\SaveGames`
- Steam Deck, Linux: `~/.local/share/Steam/steamapps/compatdata/1649240/pfx/drive_c/users/steamuser/AppData/Local/Returnal/Steam/Saved/SaveGames`
- Mac (CrossOver): `~/Library/Application Support/Steam/steamapps/compatdata/1649240/pfx/drive_c/users/steamuser/AppData/Local/Returnal/Steam/Saved/SaveGames`

To share a save without your account details: [Anonymize and share](https://0-vortex.github.io/returnal-save-editor/#share).
