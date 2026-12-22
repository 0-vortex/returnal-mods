# Returnal mods

Small UE4SS mods for Returnal on PC. Each folder is one mod. The research behind them is in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor).

| Mod | What it does | Keys |
|---|---|---|
| [TheiaFight](TheiaFight/) | The cut boss fight against Theia | F7, or `theia` in the console |
| [CutRooms](CutRooms/) | 13 cut and test maps you can play in, and a free camera | F8 / Shift+F8 next or previous map, F9 back to base, F5 free camera |
| [LayoutCheck](LayoutCheck/) | Shows the current biome and the layout and seed the game loaded, to check and reproduce a run | `biome_cache`, `biome_info`, `biome_enter` in the console |

[BiomeSwitchMod](BiomeSwitchMod/) is the research build that TheiaFight and LayoutCheck grew out of. It is kept for the record and switched off.

## Set up UE4SS for Returnal

UE4SS's default settings don't work with Returnal: it hangs while starting up, then crashes. This setup works (Steam version, tested 20 to 22 Dec 2026):

1. Download UE4SS **v4.0.0**, the basic zip, from [its release page](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). Unzip it into `Returnal/Binaries/Win64/`, so `dwmapi.dll` and a `ue4ss` folder sit next to `Returnal-Win64-Shipping.exe`, not next to the top-level `Returnal.exe`.
2. Copy UE4SS's [Returnal config](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0/assets/CustomGameConfigs/Returnal), `UE4SS-settings.ini` and the `UE4SS_Signatures` folder, into `Win64/ue4ss/`, replacing the default settings file.
3. Copy [`ue4ss-setup/UE4SS_Signatures/GameEngineTick.lua`](ue4ss-setup/UE4SS_Signatures/GameEngineTick.lua) from this repo into `Win64/ue4ss/UE4SS_Signatures/`. Without it UE4SS loops at start-up on "UGameEngine::Tick is a requirement".
4. In `Win64/ue4ss/UE4SS-settings.ini`, set `HookLoadMap = 0`, `HookInitGameState = 0` and `HookAActorTick = 0`. These three hooks land on the wrong functions in Returnal's engine and crash the game.
5. **Steam Deck, Linux and Mac (CrossOver) only:** add `WINEDLLOVERRIDES="dwmapi=n,b" %command%` to Returnal's launch options in Steam. Windows loads the `dwmapi.dll` next to the game by itself.
6. Put Steam in offline mode and launch. The mods use the game's cheat functions, and the Tower of Sisyphus feeds online leaderboards. UE4SS needs about 2 minutes after start-up before mods work; `Win64/ue4ss/UE4SS.log` shows its progress.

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
