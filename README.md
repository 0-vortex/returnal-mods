# Returnal mods

Small UE4SS mods for Returnal on PC. Each folder is one mod. The research behind them is in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor).

| Mod | What it does | Keys |
|---|---|---|
| [TheiaFight](TheiaFight/) | The cut boss fight against Theia | F7, or `theia` in the console |
| [CutRooms](CutRooms/) | 13 cut and test maps you can play in, and a free camera | F8 / Shift+F8 next or previous map, F9 back to base, F5 free camera |
| [LayoutCheck](LayoutCheck/) | Shows the current biome and the layout and seed the game loaded, to check and reproduce a run | `biome_cache`, `biome_info`, `biome_enter` in the console |
| [MegaDebug](MegaDebug/) | Returnal's own in-game developer menu, Mega Debug, opened as the game's own screen: teleport to a room, money, keys and more; god mode, demigod, kill all, slow motion, spawning, the game's own enemy relays, items, abilities and switches for enemies as commands | F2, or `megadebug` in the console; `md_god`, `md_killall`, `md_slow`, `md_spawn`, `md_relay`, `md_give`, `md_ability`, `md_biome` and more |
| [SpeedrunKit](SpeedrunKit/) | Speedrun tools: rules sets for which weapon traits and alt-fires can roll, fixed layouts (one seed, or one drawn at random from a list) and forced lockdowns only, with sets for the glitched and glitchless categories, a Tower of Sisyphus practice set (offline only), practice starts, and an on-screen overlay (F6) | `srk_status`, `srk_use`, `srk_lockdowns`, `srk_proficiency` and more in the console; the testing commands are MegaDebug's |
| [TowerCoop](TowerCoop/) | On Nexus as [Redux Tower Co-Op](https://www.nexusmods.com/returnal/mods/113). Partly tested, and it ships switched off: rename its `enabled.txt.off` to `enabled.txt` on both PCs. Two players in the Tower of Sisyphus, with co-op climbs kept off its leaderboard, and co-op opened from anywhere with a key, which is also the way back in after a drop. In the Tower: the door opens in a session, the guest rides each elevator along with the host, the tether is off in the Tower, the guest is moved to the host after each elevator ride that couldn't be shared, a new section, a lost room or a fall, the black screen of a broken tether is lifted, the guest gets into Algos' arena before the fight, and both players' kills show on both screens. Each PC's log carries both sides of the run, for testing from one PC | F3 (guest: go to the host), F7 (open co-op), F8 (a mark in both logs); `redux_coop` in the console |
| [AtropianBlade](AtropianBlade/) | An experiment: one melee press makes up to three fast slashes, in three versions to compare in the game (fan, hop and circle). Nothing else of the game's melee changes | F4 on or off, F3 the next version; `blade` in the console |
| [DMJKey](DMJKey/) | Untested, and its key is off at every launch: type `dmj on` in the console. One key for the DMJ, dash, melee and jump at the community macro's timing, with a tag on screen while it is on | the mouse's back thumb button once on; `dmj`, `dmj on`, `dmj off`, `dmj reload` in the console |
| [CrossoverTweaks](CrossoverTweaks/) | Untested, and it ships switched off: put `CrossoverTweaks : 1` in `Mods/mods.txt` to try it. Sets twelve engine console variables for loading, streaming and garbage collection, to test against the hitches under CrossOver, and logs the game's and its own value of each | `crossover_tweaks`, `crossover_tweaks off` and `crossover_tweaks on` in the console |
| [PlayerAI](PlayerAI/) | Switches the game's own automated player on and off: a developer bot in the player character that walks from room to room, picks things up and fights. It is real play, so the game saves what it does | `playerai [on\|off]` and `playerai_info` in the console |
| [WalkTo](WalkTo/) | Its first version ran in game once and worked, but her legs didn't match her speed; the current one, not run yet, is there to fix that. Walks Selene to a point you choose, with the tool the game itself uses at the Chronosis, the co-op machine: to a mark you set, or to a position, straight or round what is in the way, at a pace you set. A cheat while it runs (no damage, unseen by enemies), so it refuses the daily challenge, the Tower and co-op | `walkto`, `walkto_mark`, `walkto_back`, `walkto_speed`, `walkto_stop` and `walkto_info` in the console |

BiomeSwitchMod, the research build TheiaFight and LayoutCheck grew out of, was retired on 26 Dec 2026, and is in the repository's history before that date.

## Set up UE4SS for Returnal

UE4SS's default settings don't work with Returnal: it hangs while starting up, then crashes. Do this once (tested with the Steam version, 20 to 23 Dec 2026):

1. Download UE4SS **v4.0.0**, the file `UE4SS_v4.0.0.zip` (not the `zDEV` one), from [its release page](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). Unzip it into `Returnal/Binaries/Win64/`, so `dwmapi.dll` and a `ue4ss` folder sit next to `Returnal-Win64-Shipping.exe`. That's the inner `Win64` folder, not the one with the top-level `Returnal.exe`.
2. Copy everything in this repo's [`ue4ss-setup`](ue4ss-setup/) folder into `Win64/ue4ss/`, and replace the files when asked. That's the whole Returnal configuration: UE4SS's own Returnal settings with the three hooks that crash the game turned off, plus the engine signature UE4SS's config is missing. Nothing else needs editing. [`ue4ss-setup/README.md`](ue4ss-setup/README.md) says what each file is.
3. **Steam Deck, Linux and Mac (CrossOver) only:** add `WINEDLLOVERRIDES="dwmapi=n,b" %command%` to Returnal's launch options in Steam. Windows loads the `dwmapi.dll` next to the game by itself.
4. Put Steam in offline mode and launch. Some mods use the game's cheat functions, and the daily challenge and the Tower of Sisyphus feed online leaderboards. UE4SS needs about 2 minutes after start-up before mods work; `Win64/ue4ss/UE4SS.log` shows its progress.

To remove UE4SS, delete `Win64/dwmapi.dll` and `Win64/ue4ss/`.

## Install a mod

Back up your save folder first (below). Then copy the mod's folder, e.g. `TheiaFight`, into `Win64/ue4ss/Mods/`; the `enabled.txt` inside makes UE4SS start it. To uninstall, delete the folder.

## On and off, and settings

Copying a mod's folder into `Mods` is the install: there is nothing else to edit or create. What one PC wants on top of that lives outside the mod folders, so they stay as shipped. This works in mods that have a `Scripts/mods_switch.lua`, and takes effect at the next start of the game.

**Off.** Add a line to `Win64/ue4ss/Mods/mods.txt` with the mod's folder name:

```
SpeedrunKit : 0
```

The mod then registers nothing, and prints `[SpeedrunKit] off in mods.txt: nothing registered`. UE4SS's own log still says it starts the mod, because of its `enabled.txt`. Keep notes off that line: UE4SS skips a line that has a `;` anywhere in it.

**Settings.** `Win64/ue4ss/Mods/mods-settings.lua`, beside `mods.txt`, is optional: create it to change a mod's settings without editing its `settings.lua`. Each mod's settings go under its folder name, with the names its own `settings.lua` uses. Either form works:

```lua
SpeedrunKit = { rules = "glitched" }
```

```lua
return {
    SpeedrunKit = { rules = "glitched" },
}
```

A key there replaces the shipped value. Tables with named keys merge key by key, and a list replaces the shipped list whole. If the file doesn't load, or a mod's section isn't a table, that mod logs a warning and uses its shipped settings.

**If you change a mod,** the first statement of its `Scripts/main.lua`, before anything is required or registered, is this line:

```lua
do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end
```

`Scripts/mods_switch.lua` is a copy of [`common/mods_switch.lua`](common/mods_switch.lua), and `Scripts/mods_core.lua`, in a mod on the shared core, a copy of [`common/mods_core.lua`](common/mods_core.lua): change the master, never a copy. This checks every mod's copies and first statement:

```bash
python3 -I tools/check_mods_switch.py
```

## The console

UE4SS's bundled ConsoleEnablerMod adds Unreal's console; it is on by default in `ue4ss/Mods/mods.txt`. Open it with the key left of 1 (`~` on a US keyboard, `§`, `^` or `²` on others) or Insert. The first press gives one line to type in, which Enter closes; the second the tall console, which also shows the mods' answers; the third closes it. Avoid F10: it opens the console too, but can switch the game's debug keys on. The mods' own keys work without the console.

## When something doesn't work

- **Nothing happens:** look at `Win64/ue4ss/UE4SS.log`. No log means UE4SS isn't loading: check step 1's folder, and step 5 on a Steam Deck, Linux or a Mac. If the log doesn't name the mod, its folder is in the wrong place or nested twice, like `Mods/TheiaFight/TheiaFight/`.
- **`dwmapi.dll` disappears after a launch:** Windows Defender quarantined it.
- **Hangs at start-up:** step 3. **Crashes once UE4SS is ready:** step 4.
- **Steam Deck:** use a physical keyboard for the console key.

## Save folders

- Windows: `%LOCALAPPDATA%\Returnal\Steam\Saved\SaveGames`
- Steam Deck, Linux: `~/.local/share/Steam/steamapps/compatdata/1649240/pfx/drive_c/users/steamuser/AppData/Local/Returnal/Steam/Saved/SaveGames`
- Mac (CrossOver): `~/Library/Application Support/Steam/steamapps/compatdata/1649240/pfx/drive_c/users/steamuser/AppData/Local/Returnal/Steam/Saved/SaveGames`

To test without touching your save, add `-saveddirsuffix=Test` to Returnal's launch options in Steam. The game then makes a folder `Saved_Test` next to `Saved`, with saves and settings of its own, and starts in it as if new, with the first settings screens. Take the option out to play on with your own save. To test with your progress, copy `SaveGames` and `Config` from `Saved` into `Saved_Test` with the game closed.

To share a save without your account details: [Anonymize and share](https://0-vortex.github.io/returnal-save-editor/#share).

## Checking the Lua scripts

The mods' Lua runs outside the game in one Docker container, Lua 5.4.7 (the version UE4SS 4.0.0 runs) with luacheck 1.2.0, so every machine checks the scripts the same way before a game launch. You need Docker with Compose (Docker Desktop on a Mac or Windows). From the repo's root:

```bash
docker compose run --rm syntax
```

```bash
docker compose run --rm luacheck
```

```bash
docker compose run --rm locals
```

```bash
docker compose run --rm srk-tests
```

```bash
docker compose run --rm srk-page-sim
```

```bash
docker compose run --rm tc-tests
```

```bash
docker compose run --rm tc-sim
```

```bash
docker compose run --rm md-tests
```

```bash
docker compose run --rm wt-tests
```

- `syntax` parses every `.lua` of every mod as UE4SS would load it: a file that doesn't parse stops its whole mod in game.
- `luacheck` checks them with [`.luacheckrc`](.luacheckrc): undefined globals (it knows UE4SS's), unused values, shadowed names. Give it paths to check fewer: `docker compose run --rm luacheck SpeedrunKit`.
- `locals` prints, for every file, the most local variables one of its functions has in scope at once. Lua 5.4 refuses to load a function with more than 200, and SpeedrunKit's `main.lua` is close: check it after adding a top-level `local` there.
- `srk-tests` runs SpeedrunKit's tests (`srk_selftest` runs the same ones in game).
- `srk-page-sim` runs SpeedrunKit's own `main.lua` and its Settings page on a stand-in for UE4SS ([`tools/lua/fake/`](tools/lua/fake/)): it opens a simulated Settings menu, changes the page's rows, closes and reopens the menu and runs the console commands, then checks the files the page wrote. It shows SpeedrunKit's own mistakes before a launch, not how the game takes the page.
- `tc-tests` runs TowerCoop's tests of its decisions, its line to the guest, its panel and its settings.
- `tc-sim` runs TowerCoop's own `main.lua` on the same stand-in, once as the guest's PC, once as the host's, once alone and once with its gate settings on, in a made-up co-op Tower: rooms that load late, an elevator ride, the boss room, a fall, a broken tether, kills, the host's line, the door, the gates and the lines both PCs send each other's logs. Like `srk-page-sim` it shows TowerCoop's own mistakes, not how the game answers.
- `md-tests` runs MegaDebug's own `main.lua` on the same stand-in: `md_killall`, `md_onehit` and `megadebug_info`'s boss check, with ordinary enemies and enemies of boss classes, whatever the game's `IsBoss` answers and when a class can't be read, and the refusals in a boss fight and in the Tower. It shows MegaDebug's own mistakes, not what the game does with the calls.
- `wt-tests` runs WalkTo's own `main.lua` on the same stand-in: the calls of a walk and their order, that every way a walk ends or fails undoes what it changed, that her gait fits her pace, and that a refused walk changes nothing. It shows WalkTo's own mistakes, not how the game answers.
- `docker compose run --rm lua -e 'print(_VERSION)'` runs any Lua 5.4 command in the repo.

The first run builds the image from [`tools/lua/Dockerfile`](tools/lua/Dockerfile): Alpine's Lua 5.4 and luacheck from LuaRocks. The containers mount the repo read-only and have no network.

