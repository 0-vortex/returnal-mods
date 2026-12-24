# MegaDebug

Returnal's own in-game developer menu, "Mega Debug", on PC. The menu still ships whole in the game's files, but nothing in the released game can open it: its key (F6, or both sticks held) no longer runs, and the call behind it is empty. The mod creates the menu with the engine's stock widget functions and adds it to the screen. Four of the menu's dead buttons come back as console commands (0.2.0).

**Status: works in game** (24 Dec 2026, Steam build, UE4SS 4.0.0). F2 showed the menu, it took input, and a lot of its buttons worked; F2 closes it and, since 0.2.1, you can move again; `UE4SS.log` had no error. The four commands of 0.2.0 are not run yet. Which buttons do what is still the reading below, not a list checked one by one. It was written on 23 Dec 2026 from the returnal-save-editor research (RE-105 and RE-106). Every call is wrapped, so one that fails prints a line in `UE4SS.log` and nothing else changes.

## What the menu offers

Read from the game's Blueprints; seen in game only as a whole ("a lot of buttons work"):
- **Works:** teleport to a room picked from a list; reveal the minimap; money, clarity and keys; clear status effects; create a resume point, and the auto-save modes; first-person view; the enemies-cannot-see toggle; the debug settings panel; the loadout, meta-modifier, interactable and weapon-spawner panels; switch biome (only in a fast-boot game).
- **Empty in this build:** god mode and every demigod or one-shot toggle, kill all enemies, spawn enemy, spawn collectible, slow motion, infinite ammo, the alt-fire toggle, damage numbers, the notification test, map copy and paste, the entitlement boxes, and the menu's own close button.
- **Writes to your save:** Reset Save (wipes all three saves), the two developer-save buttons, Max and Reset abilities, the ciphers box, Start Challenge and the challenge tier buttons.

## The dead buttons, as commands (0.2.0)

The menu's own buttons for these call functions that are empty in this build. The commands use functions that still work instead. **Not run yet.**

| Command | What it does | Built on |
|---|---|---|
| `md_god` | god mode on or off: you take no damage | the player's health component, `ChangeGodMode` (a community mod's author saw it work) |
| `md_demigod` | demigod on or off: you take damage but don't die | the player's health component, `ChangeDemigodMode` (likewise) |
| `md_killall` | kills every enemy there is now | the cheat manager's `KillAllEnemies`, which kept its code (RE-106) |
| `md_slow [x]` | the game's speed: 1, 0.5, 0.25, then 1 again; or the factor you give, 0.05 to 2 | the cheat manager's `SetTimeDilation` (RE-106) |

They are refused in the daily challenge and in the Tower, which both submit scores to leaderboards, and when the biome can't be read. Each says in the console and in `UE4SS.log` whether it took. The two god modes read the switch back, so a call that does nothing says so. Spawning enemies and items, and infinite ammo, are not here yet: spawning needs a list of the game's classes, and no working path for infinite ammo is known.

## What you need

- Returnal on PC (written for the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal). Its bundled CheatManagerEnablerMod must be on: the money, clarity, keys, abilities and first-person buttons run console commands, which need a cheat manager.

## Install

Copy the `MegaDebug` folder into `Returnal/Binaries/Win64/ue4ss/Mods/` (the folder that holds `mods.txt`). The `enabled.txt` file inside it makes UE4SS start it with the game.

To uninstall, delete the folder.

## Use

1. **Use a separate save folder:** add `-saveddirsuffix=<name>` to Returnal's launch options, and put Steam in offline mode. Several buttons write to the save.
2. Start a cycle: the menu needs a player in a biome.
3. Press **F2**, or open the console and type `megadebug`. The same key or command takes the menu away again and gives your input and movement back; the menu's own close button does nothing in this build.
   If you are ever left unable to move, type `md_unstuck`: it takes any copy of the menu off the screen and gives input back.
4. `megadebug_info` prints the player controller, whether the menu's class is loaded, and whether a cheat manager exists. It changes nothing.
5. `md_god`, `md_demigod`, `md_killall` and `md_slow` work with the menu open or closed.

While the menu is up, it stops your movement every frame; the game is not paused.

## Known issues

- **0.2.0 left you stuck after closing** (24 Dec, in game). The menu went away, but you couldn't move: the menu's Tick stops your movement every frame, and that stayed. **Fixed in 0.2.1** (seen in game on 24 Dec: six opens and closes, and you could move after each). At each close the move-input block was off and the movement mode was walking, so the block was the camera input or the character's input, which 0.2.1 also gives back; which of the two is not known.

## Not known yet

- What each control does in practice, one by one.

## Credits

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project (RE-105, RE-106), 23 December 2026.
