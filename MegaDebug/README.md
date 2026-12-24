# MegaDebug

Returnal's own in-game developer menu, "Mega Debug", on PC. The menu still ships whole in the game's files, but nothing in the released game can open it: its key (F6, or both sticks held) no longer runs, and the call behind it is empty. The mod creates the menu with the engine's stock widget functions and adds it to the screen. The menu's dead buttons come back as console commands: god mode, demigod, kill all and slow motion (0.2.0), and spawning (0.3.0).

**Status: works in game** (24 Dec 2026, Steam build, UE4SS 4.0.0), up to 0.4.0; 0.4.1 to 0.5.0 are not run yet (below). A separate mod from SpeedrunKit: SpeedrunKit is for runs, MegaDebug for testing and practice. Spawning works too (0.3.0, 24 Dec): enemies, and a weapon pickup. F2 showed the menu, it took input, and a lot of its buttons worked; F2 closes it, and six opens and closes with 0.2.1 left you free to move. `UE4SS.log` had no error. The game stands still about 10 seconds while the menu builds the first time. Since 0.2.2, closing hides and keeps it, and opening it again is instant: seen in game on 24 Dec, one build and five instant reopens, with every close report clean (controller 0, no first person, no control flags, no screen on top, not paused, no input hold). The four commands of 0.2.0 and `md_unstuck` are not run yet. Which buttons do what is still the reading below, not a list checked one by one. It was written on 23 Dec 2026 from the returnal-save-editor research (RE-105 and RE-106). Every call is wrapped, so one that fails prints a line in `UE4SS.log` and nothing else changes.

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

They are refused in the daily challenge and in the Tower, which both submit scores to leaderboards, and when the biome can't be read. Each says in the console and in `UE4SS.log` whether it took. The two god modes read the switch back, so a call that does nothing says so. Infinite ammo is not here: no working path for it is known.

## Spawning (0.3.0)

`md_spawn NAME [COUNT]` spawns an enemy, a weapon pickup, another pickup or an artifact in front of you, up to 10 at once: `md_spawn titanops 2`, `md_spawn spitmaw`. A name or class is enough, or part of one; when it fits several, the command lists them. `md_spawnlist` shows all 243, and takes a kind (`enemies`, `weapons`, `pickups`, `artifacts`) and words to filter by: `md_spawnlist enemies citadel`. Seen working on 24 Dec (0.3.0): enemies and a weapon pickup.

- It uses the cheat manager's own `SpawnActor`, in the form that also loads a class not in memory, such as an enemy of another biome (RE-155, RE-169). A spawned enemy gets its AI by itself.
- **Never spawned:** the six bosses, Proteron (not an enemy pawn), and the Crimson Turret, which the developer menu itself blacklists.
- **Pickups that write to your profile** when you collect them need the word `anyway`: the keys, the house and car keys, the abilities (Thrustpack, Icarian Grapnel and the others), the prisms, the transmitter, the sunface fragments, the datacube, ether, the white poppy, the tutorial modules and the story logs. `md_spawn house key anyway`.
- Refused in the daily challenge and the Tower: a spawned enemy's kills count like any kill.
- **A weapon comes with no traits at all** on a profile that hasn't unlocked alt-fires yet (the flag `AltFireUnlocked`): the game skips its roll there, for spawned and found weapons alike (RE-151). Seen on 24 Dec: a Spitmaw Blaster spawned on an early test profile had none, and the profile had neither alt-fire flag.
- **A spawned enemy counts for its room** (RE-170, read in code): it joins the enemy list of the room it stands in. In a room whose fight is running, it delays the clear. Its death can clear an explored room that was never cleared, which also counts in the run's statistics. In a room already cleared, it changes nothing.

The list is `Scripts/megadebug_spawnlist.lua`, derived from the returnal-save-editor research (RE-169).

## Relays and stronger enemies (0.4.0, fixed in 0.4.1 and 0.4.2)

`md_relay NAME [SECONDS]` places the game's own relay for that enemy 6 m in front of you: the red portal, or the purple one for a Malformed enemy. It counts down with a growing glow and sound, and then the enemy comes, as in the game, so you can get ready instead of being ambushed: `md_relay titanops`, `md_relay malformed kerberonyx 10`.

**First test** (0.4.0, 24 Dec, with every other mod on): the first relay (Titanops) and `md_spawn` worked. Three later relays failed with "the materializer's class did not load", `x2` and `x3` did not make a tougher enemy, no room locked, and spawning with `xN` made the game stutter. What the log and the game's code showed, and what 0.4.1 and 0.4.2 change:

- **Relays.** `LoadAsset` finds an asset by its object path (`/Game/A/BP_X.BP_X`), and 0.4.0 gave it the package path, so only relays already in memory worked. 0.4.1 gives it the object path, and says why when a class still doesn't load.
- **xN.** The log shows a Titanops at 255 maximum health right after `x3`, which is its 85 × 3, and the game's code has nothing that lowers it afterwards (RE-P022). The first `x3` Titanops appeared as the player died, so it was never fought, and one `x2` read 0, which the code doesn't explain. 0.4.1 waited for the enemy's AI controller because I misread RE-129. 0.4.2 applies it at once again, and logs each enemy's full name and its raw maximum, maximum and current health before, after and 3 s later.
- **Stutter.** 0.4.0 searched every object in the game up to three times per `md_spawn` with `xN`, and the log shows 0.1 to 0.4 s between its lines there. 0.4.1 catches its enemies as they are made and keeps what it finds.
- **No lockdown.** SpeedrunKit's forced lockdowns (on in the glitchless set) turn the game's lockdown switch off in random rooms, and that stops a relay's lock too. 0.4.1 says, when you place a relay, whether the switch is off, which room you are in and whether its countdown runs; the log says when a room locks. The first relay's enemy came 48 s after it was placed instead of 15 to 20; the countdown runs in game time, so a pause or slow motion stretches it (RE-P023), and 0.4.2 logs the game and real time to its enemy.

**0.4.1 to 0.4.3 are not run yet.** 0.4.3 counts its delays on the game thread with UE4SS's `ExecuteInGameThreadWithDelay`: `ExecuteWithDelay`'s callback runs on UE4SS's own thread without the lock the game-thread hooks take, a risk Str4ng3 found in UE4SS (relayed by the community-mods session).

- **The countdown** is the game's own for that relay unless you give one (1 to 120 s): Titanops 15 to 20 s, the red base relay 15 to 30 s, the purple ones 3 s. 24 enemies have a relay of their own; the others use the base red or purple one.
- **The room locks** as with the game's relays: when you are in the relay's room, the portal has a clear line to you, the doors can lock and the room allows it. The enemy holds the lock until it dies. Not in Derelict Citadel or Abyssal Scar, and not for a few relays (the Crimson Wastes ones and four others). With SpeedrunKit's forced lockdowns on, a relay in a random room doesn't lock it either.
- Refused in the daily challenge and the Tower, like `md_spawn`.

**Stronger enemies:** the main game has no enemy level; an enemy's health and damage are the same everywhere, except for the Malformed versions, co-op and the Tower (RE-P004). So `xN` after `md_spawn` or `md_relay` multiplies the enemy's health and the damage it deals by N, from 0.1 to 100, through the call the game uses for co-op (RE-P008): `md_spawn titanops x3`, `md_relay malformed typhonops 15 x20`. It is applied as soon as the enemy exists, and UE4SS's log says its health before, after and 3 s later (a Titanops has 85). **Not run yet** in 0.4.2.

Read in the game's code by the Priority reversing session (RE-P001 to RE-P008); the relay classes and their countdowns come from its `materializers.md`.

## Biomes (0.5.0)

`md_biome 1-6|NAME` takes you to a biome the way a biome door does: `md_biome 3` or `md_biome citadel` for Derelict Citadel. It was SpeedrunKit's `srk_biome` until SpeedrunKit 0.5.0 kept only what a run needs. It is a real biome switch, so the game may write story progress into your save: back it up first. Refused in the daily challenge and the Tower. Only Crimson Wastes has been switched to this way in game (through SpeedrunKit, 23 Dec). **Not run yet** as `md_biome`.

`md_spawn` also stands in for SpeedrunKit's old `srk_spawn`: with SpeedrunKit installed, a weapon pickup you spawn rolls with its rules set, like a dropped one.

## What you need

- Returnal on PC (written for the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal). Its bundled CheatManagerEnablerMod must be on: the money, clarity, keys, abilities and first-person buttons run console commands, which need a cheat manager, and so do `md_spawn`, `md_killall` and `md_slow`. With it on, the game's leftover developer keys come on too (RE-163): Space, which also jumps, toggles the `stat fps` and `stat unit` displays, M a debug mouse aim, the digits a debug enemy type. Since 0.4.4 MegaDebug switches those keys off after each respawn and before each cheat command; the cheat commands still work.

## Install

Copy the `MegaDebug` folder into `Returnal/Binaries/Win64/ue4ss/Mods/` (the folder that holds `mods.txt`). The `enabled.txt` file inside it makes UE4SS start it with the game.

To uninstall, delete the folder.

## Use

1. **Use a separate save folder:** add `-saveddirsuffix=<name>` to Returnal's launch options, and put Steam in offline mode. Several buttons write to the save.
2. Start a cycle: the menu needs a player in a biome.
3. Press **F2**, or open the console and type `megadebug`. The first time, the game stands still about 10 seconds while the menu builds; F2 presses in that time are ignored. The same key or command closes the menu: it is hidden and kept, so opening it again is quick. The menu's own close button does nothing in this build.
   Each close writes to `UE4SS.log` what can hold you: your controller's number, the character and first person, its control flags, the game screen on top, the pause, the input holds, and any menu still showing.
   If you are ever left unable to move, type `md_unstuck`. It takes every copy of the menu off the screen, sets your controller's number back to 0, ends first person, clears the character's control flags, lifts the input holds, and logs the state before and after.
4. `megadebug_info` prints the player controller, whether the menu's class is loaded, and whether a cheat manager exists. It changes nothing.
5. `md_god`, `md_demigod`, `md_killall` and `md_slow` work with the menu open or closed.

While the menu is up, it stops your movement every frame; the game is not paused.

## Known issues

- **0.2.0 left you stuck after closing once** (24 Dec, in game). Why is not known. The menu's Tick only stops your movement while the menu is up and leaves nothing behind, and the menu writes no input or movement setting of its own (RE-166). What a control did can stay: **Set controller** moves your controller's id, so your keys and pad stop reaching the player; **First person** gives you a first-person body; a **teleport** sets the player's control flags. A game screen opened under the menu, or a menu still on the screen, would also hold you. With 0.2.1, six opens and closes left you free to move. 0.2.1's close also reset the usual input holds, and found none of them on. Since 0.2.2 closing undoes nothing, since those holds can also be the game's own, such as during a cutscene; it logs them instead, and `md_unstuck` undoes them.

## Not known yet

- What each control does in practice, one by one.

## Credits

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project (RE-105, RE-106), 23 December 2026.

The threading risk behind 0.4.3's delays: Str4ng3's reading of UE4SS's source, from their Returnal mod; none of their code is used.
