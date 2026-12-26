# AtropianBlade 0.3.0: the triple slash, three ways

An experiment for Returnal on PC (UE4SS 4.0.0). One melee press makes up to three fast slashes. Nothing else of the game's melee is changed: not its cooldown, not its items. In the air the game allows one slash a jump; while a move runs it allows the move's three, and then its own number is back.

It comes in three versions, to compare in the game:

| Mode | What the second and third slash do |
|---|---|
| `fan` | go a little to the left and a little to the right of the first |
| `hop` | each starts next to another enemy near you, on about your level |
| `circle` | each starts on another side of the same enemy |

The first slash is always the game's own.

## Keys

- **F4:** the move on or off. Off is the game's own melee.
- **F3:** the next mode: fan, hop, circle.

A short notice names the mode when it changes.

In `fan`, a side slash lunges only when an enemy stands on its side. Otherwise it cuts from where you stand, which reaches about two metres: an enemy the first slash threw further back is out of its reach.

## Console

Open UE4SS's console and type `blade` for the status. Each of these changes one thing while you play:

| Command | What it sets |
|---|---|
| `blade on`, `blade off` | the move |
| `blade fan`, `blade hop`, `blade circle` | the mode |
| `blade swings 2` | slashes from one press: 1 to 3 |
| `blade speed 3` | how fast each slash plays: 1 (the game's own) to 4 |
| `blade angle 30` | fan: how far the second and third slash turn |
| `blade reach 1500` | hop and circle: how far away an enemy may be |
| `blade radius 200` | hop and circle: how far from the enemy you appear, 100 to 300 |
| `blade gap 4` | the pause before each further slash, in frames: 1 to 12 |
| `blade camera locked`, `blade camera free` | whether the view turns with each slash. After a fan it comes back; after a hop or a circle it stays on the last enemy |
| `blade iframes off`, `blade iframes on` | whether you can be hurt during the move |

`settings.lua` holds the shipped settings. Yours go in `Mods/mods-settings.lua`, beside `mods.txt`, and an update of the mod doesn't touch them. For example:

```lua
AtropianBlade = { mode = "hop", speed = 3 }
```

`blade reload` reads both files again; `enabled`, `keys` and `probe` count only when the game starts. If `settings.lua` has a mistake in it, the move starts switched off, and a reload changes nothing. If `mods-settings.lua` has one, the log says so and the shipped settings are used.

## Switch it off

To switch the mod off without removing it, add `AtropianBlade : 0` to `Mods/mods.txt`. It takes effect at the next start of the game.

## What is known and what is not

- **Seen working in the game** (the test of 24 Dec 2026): cutting a slash and starting the next, the faster play, the turn for a standing slash.
- **More than three slashes from one press breaks the game.** That is why three is the most.
- **A likely cause of that break** (read in the game's code, RE-P018): a slash that the mod cancels can still end the next one when that starts in the same frame and turns to an enemy. So each further slash waits a few frames (`gap`). If a slash is broken off all the same, the mod lets go of its pose.
- **Your dash or jump comes first:** pressed during the move, it ends the move.
- **Not yet seen in the game:** hop finding enemies, hop and circle moving you, and being unhurtable for the whole move. If one of them does nothing, the slash still goes where you face.
- **By the game's code you are unhurtable only while a slash's hit window is open** (RE-P019), and a faster slash shortens that. The move asks the game for the same protection from the first slash's hit window to the last one's.
- **Hop and circle move you without looking at the ground,** so near a ledge they can drop you. They do look for walls: with one between the landing spot and the enemy, you stay where you are.
- **It is off in the Tower and in a daily challenge,** and stays off for the rest of the game session once a daily challenge was started. Play it with Steam offline.

After a session, `UE4SS.log` has one line for each move: its mode, how many of its slashes ran, and how it ended.

## Files

- `Scripts/ab_blade.lua`: the move.
- `Scripts/ab_core.lua`: the logic that needs no game, with its checks in `Scripts/ab_tests.lua` (`blade test`).
- `Scripts/ab_probe.lua`: the test commands of 24 Dec. `probe = true` in `settings.lua` loads them in place of the move.
- `DESIGN.md`, `PLAN-1.md`: the earlier, larger design and the plan of the probe. Both are superseded by this experiment.

## Changes

- **0.3.0** (26 Dec 2026): a line `AtropianBlade : 0` in `Mods/mods.txt` now switches it off, and your settings can go in `Mods/mods-settings.lua`.
