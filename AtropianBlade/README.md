# AtropianBlade 0.2.0: the triple slash, three ways

An experiment for Returnal on PC (UE4SS 4.0.0). One melee press makes up to three fast slashes. Nothing else of the game's melee is changed: not its cooldown, not its items. In the air the game allows one slash a jump; while a move runs it allows the move's three, and then its own number is back.

It comes in three versions, to compare in the game:

| Mode | What the second and third slash do |
|---|---|
| `fan` | stay on the enemy in front: one turns a little left, the next a little right |
| `hop` | each starts next to another enemy near you |
| `circle` | each starts on another side of the same enemy |

The first slash is always the game's own.

## Keys

- **F4:** the move on or off. Off is the game's own melee.
- **F3:** the next mode: fan, hop, circle.

A short notice names the mode when it changes.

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
| `blade radius 400` | hop and circle: how far from the enemy you appear |
| `blade cut cancel`, `blade cut end` | how a slash makes room for the next (below) |
| `blade gap 0` | with `cut cancel`: the pause before the next slash, in milliseconds |
| `blade camera locked`, `blade camera free` | whether the view turns with each slash. After a fan it comes back; after a hop or a circle it stays on the last enemy |
| `blade iframes off`, `blade iframes on` | whether you can be hurt during the move |

`settings.lua` holds the values the game starts with. `blade reload` reads it again.

## What is known and what is not

- **Seen working in the game** (the test of 24 Dec 2026): cutting a slash and starting the next, the faster play, the turn for a standing slash.
- **More than three slashes from one press breaks the game.** That is why three is the most.
- **A likely cause of that break** (read in the game's code, RE-P018): a slash that the mod cancels can end the next one a frame later and leave its pose playing. This build has two ways round it, and the game has to show which holds:
  - `cut cancel`, the start-up value: the way of the test of 24 Dec, with the next slash started a few frames later (`gap`), after the cancelled slash has had its say. `blade gap 0` is exactly that test's way.
  - `cut end`: the mod ends the slash the way the game does when a cooldown runs out, and the next slash takes over. By the code this is the path of the game's own next press. What it does while you move is not known.
  - If a move stops short, try the other one.
- **Not yet seen in the game:** hop finding enemies, hop and circle moving you, and being unhurtable for the whole move. If one of them does nothing, the slash still goes where you face.
- **By the game's code you are unhurtable only while a slash's hit window is open** (RE-P019), and a faster slash shortens that. The move asks the game for the same protection from the first slash's hit window to the last one's.
- **Hop and circle move you without looking at the ground,** so near a ledge they can drop you.
- **It is off in the Tower and in a daily challenge,** and stays off for the rest of the game session once a daily challenge was started. Play it with Steam offline.

After a session, `UE4SS.log` has one line for each move: its mode, how many of its slashes ran, and how it ended.

## Files

- `Scripts/ab_blade.lua`: the move.
- `Scripts/ab_core.lua`: the logic that needs no game, with its checks in `Scripts/ab_tests.lua` (`blade test`).
- `Scripts/ab_probe.lua`: the test commands of 24 Dec. `probe = true` in `settings.lua` loads them in place of the move.
- `DESIGN.md`, `PLAN-1.md`: the earlier, larger design and the plan of the probe. Both are superseded by this experiment.
