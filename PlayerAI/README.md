# PlayerAI 0.2.0

A UE4SS Lua mod for Returnal PC with two console commands. `playerai` switches the game's own automated player on or off; `playerai_info` prints whether it is on. The mod sets one tweakable through the game's own function and reads it back. It will not switch the bot on while a daily challenge may be on. It has no keys and writes no files; its hooks are only on the start of a daily challenge. At start it reads `Mods/mods.txt` once, to see whether it is switched off there.

**Status: ran in game on 25 Dec 2026** (Steam build of 25 Apr 2023, UE4SS 4.0.0, next to MegaDebug and SpeedrunKit). `playerai on` and `playerai off` each printed out state `Success` and the value read back, twice, and the automated player played while it was on (RE-273, run PAI-1). `playerai` without a word and `playerai_info` were not typed in that run. That run was version 0.1.0. **0.1.1 and 0.2.0 have not run in game.** 0.1.1 adds the `mods.txt` check below; 0.2.0 moves the mod onto the shared core and adds the daily challenge check.

## What it switches

The game ships a developer bot inside the player character (finding RE-273 in the reverse-engineering notes of the returnal-save-editor repository, `research/reverse-engineering/README.md`). With the tweakable `tourist__player__ai__enabled` on, the player:

- walks from room to room through the doors, choosing at random among the joined rooms it has not visited;
- goes to collectibles within 800 units and presses interact there;
- shoots the nearest enemy it can see within 3,000 units and swings at one within 250;
- dashes and uses the grapple on timers, and closes tutorials;
- jumps after standing still for 3 seconds and teleports to its target after 6.

All of that is read from the code. In the one run so far (25 Dec 2026) the user saw it cross a door, attack enemies, pick things up, jump or teleport after standing still, and saw the view drift when it stopped. The grapple and the dash were not asked about.

## Before using it

- **It is not switched on in a daily challenge.** `playerai on`, and `playerai` alone when it would switch the bot on, print `[PlayerAI] refused: a daily challenge may be on` and change nothing while the game says a challenge is on, after one was started (until the game is restarted), and whenever the game can't be asked. Switching off is always allowed. A bot switched on with `playerai` switches itself off when a daily challenge starts, and the log says `[PlayerAI] switched the bot off: a daily challenge started`.
- **It is real play.** The bot uses the same calls as the controller, so the game saves what it does like anything you do: pickups, kills, deaths, statistics, flags. Copy the save folder first, or use a separate one (`-saveddirsuffix=<name>` in the launch options).
- **Keep Steam offline**, and stay out of the daily challenge and co-op. A bot's run must not reach a leaderboard or another player's session.
- **One crash is predicted by the code:** if the bot is idle in a room that no door joins to another room, it reads through an empty list. Switch it on in an ordinary biome room.
- **It stops by itself in cinematics** and starts again after them. The stick and buttons keep working while it is on.

## Install

With the game closed:
1. UE4SS must already work (the set-up is in this repository's [README](../README.md), "Set up UE4SS for Returnal").
2. Copy this whole `PlayerAI` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`. The `enabled.txt` inside makes UE4SS start it. The install touches nothing else: not `mods.txt`, not `mods-settings.lua`.

## Switch off

A line `PlayerAI : 0` in `ue4ss/Mods/mods.txt` switches the mod off from the next start; `PlayerAI : 1` or no line means on. UE4SS itself starts a mod that has `enabled.txt` whatever `mods.txt` says, so the mod reads `mods.txt` as its first statement and registers nothing when it is off. The log then has one line:

```
[PlayerAI] off in mods.txt: nothing registered
```

This is the convention of all our mods ([`DESIGN-mods-settings.md`](../DESIGN-mods-settings.md)). `Scripts/mods_switch.lua` is an unchanged copy of [`common/mods_switch.lua`](../common/mods_switch.lua); a change goes in there first and is then copied here. PlayerAI has no settings, so it uses only the off switch.

`Scripts/mods_core.lua` is likewise an unchanged copy of [`common/mods_core.lua`](../common/mods_core.lua), the foundation our mods share ([`DESIGN-mods-core.md`](../DESIGN-mods-core.md)).

## Use

1. Launch, and wait until `UE4SS.log` shows `[PlayerAI] 0.2.0 loaded: on: none; 1 hooks, 0 watchers, 0 keys, 2 commands, 0 timers`. The line comes at the game's first tick, a few seconds after the mods start; the hook is the daily challenge check. With `0 hooks` the check isn't in yet, and `playerai on` is refused until it is; the core tries again at each pawn restart and at each `playerai on`.
2. In a biome room, open the console with `~` and type `playerai on`. The mod prints the value it asked for and the value the game reports back.
3. `playerai off` stops it. `playerai` alone switches to the other state. `playerai_info` only prints.

The output goes to the console and to `ue4ss/UE4SS.log`:

```
[PlayerAI] asked for true (out state {…})
[PlayerAI] tourist__player__ai__enabled = true (out state {…})
```

The tweakable lives in memory only. It is off again at the next launch.

## The game functions it calls

- `HMQTweakableBlueprintLibrary.SetTweakableValueBool(TweakableName, NewValue, OutState)`
- `HMQTweakableBlueprintLibrary.GetTweakableValueBool(TweakableName, DefaultValue, OutState)`

Both on the class default object `/Script/Returnal.Default__HMQTweakableBlueprintLibrary`, with the name `tourist__player__ai__enabled`.

For the daily challenge check (through the shared core):

- `TouristGameplayStatics.IsChallengeMode(WorldContext)`, with the player's controller
- `SocialChallengeManager.IsChallengeModeActive()`
- a hook on `SocialChallengeManager:StartChallenge`, and a second one there while the bot is on, which switches it off
- only while one of those is wanted but can't be registered yet: a hook on `PlayerController:ClientRestart`, which tries again at each pawn restart and is removed once it is in

## Remove

With the game closed, delete `ue4ss/Mods/PlayerAI`.

## Changes

- **0.2.0** (26 Dec 2026): on the shared core (`mods_core.lua`); refuses to switch the bot on during a daily challenge, or when that can't be ruled out, and the bot switches itself off when a daily challenge starts. The start line, at the game's first tick, is now `[PlayerAI] 0.2.0 loaded: on: none; 1 hooks, 0 watchers, 0 keys, 2 commands, 0 timers`. Not run in game yet.
- **0.1.1** (26 Dec 2026): `PlayerAI : 0` in `Mods/mods.txt` switches the mod off. Moved into this repository from returnal-save-editor, where it was built. Not run in game yet.
- **0.1.0** (25 Dec 2026): first version. Ran in game on 25 Dec 2026 (RE-273, PAI-1).
