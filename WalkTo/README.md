# WalkTo

Version 0.1.0 (25 Dec 2026). **Status: not run yet.** It has run on this repo's stand-in for UE4SS, never in game.

Walks Selene to a point you choose, with the game's own functions. Returnal ships a small tool for walking its character to a spot, a cinematic AI controller, and uses it in one place: the co-op lobby device. WalkTo makes the same calls from the console, prints what each one answered, and undoes them when the walk ends. It has console commands only: no keys, no hooks, and it writes no file, save or flag.

This is a fan-made mod, not affiliated with the makers or the publisher of Returnal.

## It is a cheat while a walk runs

The game only walks Selene this way in its cinematic mode. In that mode she takes no damage and enemies don't see her, and the dash, alt-fire, the grapple and focus aim are off. So:

- keep Steam offline, and don't use it in a timed run;
- use a separate save folder (`-saveddirsuffix=<name>` in Returnal's launch options) or [back up yours](../README.md#save-folders): the mod writes nothing, but the game saves where a walk took you like any other play;
- WalkTo refuses to walk in the daily challenge, in the Tower of Sisyphus and in co-op.

## Install

1. Set up UE4SS 4.0.0 as in the [repo README](../README.md#set-up-ue4ss-for-returnal).
2. With the game closed, copy the `WalkTo` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, so that `Mods/WalkTo/enabled.txt` and `Mods/WalkTo/Scripts/main.lua` exist.
3. Put Steam in offline mode and start the game. About 2 minutes after start-up, `Win64/ue4ss/UE4SS.log` has the line `[WalkTo] 0.1.0 loaded, not run in game yet: …`.

To remove it, close the game and delete `Mods/WalkTo`. Nothing stays behind.

## Use

In a cycle, open the console (the key left of 1, or Insert). Type `walkto_mark` where you want to come back to, go somewhere else, and type `walkto_back`.

| Command | What it does |
|---|---|
| `walkto X Y Z [RADIUS] [path\|direct] [stick]` | walks to a position |
| `walkto_mark` | keeps where you stand as the mark, until the game closes or you set another |
| `walkto_back [RADIUS] [path\|direct] [stick]` | walks to the mark |
| `walkto_speed [PACE]` | the pace, a share of her run: above 0, up to 1. It also changes a walk under way. Without a number it shows the pace. Until you set one, the walk keeps the game's own, 0.3 |
| `walkto_stop` | ends the walk. If something could not be undone, it tries that again |
| `walkto_info` | your position, the mark, the state, whether a walk could start now and why not, and how the last walk ended. It changes nothing |

- `RADIUS` is how near counts as there: 1 to 1000 units, 50 if you leave it out. A unit is a centimetre. The game's own walk uses 20.
- `path`, the default, looks for a way round what is between. `direct` goes straight at the goal, as the game's own walk does.
- `stick` leaves your stick on. Without it the game ignores your stick until the walk ends.
- Brackets and commas are passed over, so a position the mod printed can be pasted: `walkto (1234, -567, 89)`.

The first answers go to the console and to `UE4SS.log`. While she walks, a line a second goes to the log alone: where she is, how far the goal is, how fast she goes. `walkto_info` shows how the walk ended.

## How a walk ends

She arrives, the game ends the move (something is in the way, or the way there stops short), you type `walkto_stop`, she has been off the ground for a second, or the time limit is reached: three times what a straight walk at this pace would take, and 10 seconds. A walk also ends when the character or its controller is replaced, as in a level change, when the game switches cinematic mode off, or when one of the calls fails.

Every one of these undoes what the walk changed: cinematic mode off and the stick back, the character's turning as it was, and the walking controller destroyed. The log has a line for each. A part that can't be undone is tried again every second, five times, and no new walk starts before it worked. **If you are ever left without your stick after a walk, type `walkto_stop`.** If it finds nothing to undo and shows `IsMoveInputIgnored true`, something other than WalkTo holds the stick; [MegaDebug](../MegaDebug/)'s `md_unstuck` lets it go.

## Limits

- **She walks off ledges.** In cinematic mode the game doesn't catch her when she falls into a pit, so WalkTo ends the walk once she has been off the ground for a second. The game then puts her back as after any fall, with its damage. With `path` the way may also lead over a gap, along the jumps and drops of the game's enemies, and she doesn't jump.
- **Stay out of water.** If she leaves a pool during a walk, the game leaves the water's half gravity on her, on dry land too. Walk into the water and out again yourself to end it.
- No jump, no teleport, and no help when she is stuck: a closed door or a high step ends the walk there, or holds her until the time limit.
- The goal has to be on the ground the game's AI can walk on, its navigation mesh. Anywhere else the walk fails at once.
- She has to stand on the ground when a walk starts.
- The mark is a position in the world, not a place in a room. Set a new one in another biome or a new cycle.
- If the game starts a cinematic of its own during a walk, WalkTo can't tell. The end of the walk then switches cinematic mode off for both.
- The daily challenge, the Tower and co-op are checked when a walk starts, not on the way.
- The time limit runs on while the game is paused.

## The game functions it calls

A walk, in this order (finding RE-274 of [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)):

1. `PlayerController:SetCinematicMode(true, false, false, true, false)`: cinematic mode on and the stick ignored; the HUD and the view are not asked for. With `stick` the fourth value is `false`.
2. `CharacterMovement.bOrientRotationToMovement = true`, as the game does, so she faces where she goes.
3. `GameplayStatics:BeginDeferredActorSpawnFromClass` and `FinishSpawningActor` with `/Game/Cinematics/BP_CinematicPlayerAIController`, loaded with UE4SS's `LoadAsset` when it isn't in memory.
4. `Controller:SetPlayerController`, read back with `GetPlayerController`. A move without it crashes the game, so without it there is no move.
5. `PathFollowingComponent.PathMoveInputScale`, only if you used `walkto_speed`.
6. `Controller:CinematicMoveToLocation(goal, radius, pathfinding)`, then `Controller:IsCinematicMoving()` ten times a second.
7. At the end `PlayerController:SetCinematicMode(false, false, false, true, false)`, `bOrientRotationToMovement` as it was, and `Controller:K2_DestroyActor()`.

The rest only reads: the position, `IsInCinematicMode`, `IsMoveInputIgnored`, `IsMovingOnGround`, the path's kind and end (`GetPathActionType`, `GetPathDestination`), the biome, the daily challenge and co-op.

## Testing in game

One launch, in a separate save folder, with Steam offline. Stand in a cleared room of an ordinary biome, away from pits and water, with level ground to the next room. After each walk, take a step and dash: both must work again. Afterwards look at `UE4SS.log`.

1. **`walkto_info`**: it should say `a walk can start here`. *Why in game:* only the running game shows that the checks read what they should.
2. **`walkto_mark`, then about 20 m away with nothing between, `walkto_back direct`**: the game's own way of making this move. *Why in game:* whether the Blueprint's class loads, whether each call works from a mod, and how she walks at the game's pace. Watch the HUD and the camera.
3. **A room away, `walkto_back`**: the same with pathfinding, through a door. *Why in game:* whether it finds a way between rooms, and where it stops if not.
4. **`walkto_speed 1`, a room away again, `walkto_back`**: *Why in game:* whether she runs, and how fast.
5. **About 20 m away, `walkto_back stick`, and push the stick while she walks**: *Why in game:* whether leaving the stick on is the better default.
6. **`walkto_back` once more and `walkto_stop` on the way**: she should stop, and you should have control at once.

## Checks outside the game

From the repo's root, with Docker running:

```bash
docker compose run --rm wt-tests
```

It runs the real `main.lua` on the repo's stand-in for UE4SS, in a game made up from RE-274 ([`tools/lua/wt-tests.lua`](../tools/lua/wt-tests.lua)). It checks the calls of a walk and their order, that every way a walk can end or fail leaves nothing changed, that a refused walk changes nothing, and what the commands take. It shows WalkTo's own mistakes, not how the game answers.

## Changes

- **0.1.0** (25 Dec 2026): first version.
