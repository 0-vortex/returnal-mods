# MegaDebug

Returnal's own in-game developer menu, "Mega Debug", on PC. The menu still ships whole in the game's files, but nothing in the released game can open it: its key (F6, or both sticks held) no longer runs, and the call behind it is empty. The mod creates the menu with the engine's stock widget functions and adds it to the screen.

**Status: works in game** (24 Dec 2026, Steam build, UE4SS 4.0.0). F2 showed the menu, it took input, and a lot of its buttons worked; `UE4SS.log` had no error. Which buttons do what is still the reading below, not a list checked one by one. It was written on 23 Dec 2026 from the returnal-save-editor research (RE-105 and RE-106). Every call is wrapped, so one that fails prints a line in `UE4SS.log` and nothing else changes.

## What the menu offers

Read from the game's Blueprints; seen in game only as a whole ("a lot of buttons work"):
- **Works:** teleport to a room picked from a list; reveal the minimap; money, clarity and keys; clear status effects; create a resume point, and the auto-save modes; first-person view; the enemies-cannot-see toggle; the debug settings panel; the loadout, meta-modifier, interactable and weapon-spawner panels; switch biome (only in a fast-boot game).
- **Empty in this build:** god mode and every demigod or one-shot toggle, kill all enemies, spawn enemy, spawn collectible, slow motion, infinite ammo, the alt-fire toggle, damage numbers, the notification test, map copy and paste, the entitlement boxes, and the menu's own close button.
- **Writes to your save:** Reset Save (wipes all three saves), the two developer-save buttons, Max and Reset abilities, the ciphers box, Start Challenge and the challenge tier buttons.

## What you need

- Returnal on PC (written for the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal). Its bundled CheatManagerEnablerMod must be on: the money, clarity, keys, abilities and first-person buttons run console commands, which need a cheat manager.

## Install

Copy the `MegaDebug` folder into `Returnal/Binaries/Win64/ue4ss/Mods/` (the folder that holds `mods.txt`). The `enabled.txt` file inside it makes UE4SS start it with the game.

To uninstall, delete the folder.

## Use

1. **Use a separate save folder:** add `-saveddirsuffix=<name>` to Returnal's launch options, and put Steam in offline mode. Several buttons write to the save.
2. Start a cycle: the menu needs a player in a biome.
3. Press **F2**, or open the console and type `megadebug`. The same key or command takes the menu away again; the menu's own close button does nothing in this build.
4. `megadebug_info` prints the player controller, whether the menu's class is loaded, and whether a cheat manager exists. It changes nothing.

While the menu is up, it stops your movement every frame; the game is not paused.

## Not known yet

- What each control does in practice, one by one.

## Credits

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project (RE-105, RE-106), 23 December 2026.
