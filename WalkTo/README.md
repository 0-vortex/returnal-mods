# WalkTo

Version 0.1.0 (26 Dec 2026). **Status: not run yet.** It has run on this repo's stand-in for UE4SS, never in game.

Walks Selene to a point you choose, with the game's own functions. Returnal ships a small tool for walking its character to a spot, a cinematic AI controller, and uses it in one place: the co-op lobby device. WalkTo makes the same calls from the console, prints what each one answered, and undoes them when the walk ends. It has console commands only: no keys, no hooks, and it writes no file, save or flag.

This is a fan-made mod, not affiliated with the makers or the publisher of Returnal.

## It is a cheat while a walk runs

The game only walks Selene this way in its cinematic mode. In that mode she takes no damage and enemies don't see her. All she can do then is walk and look: no shooting, jumping, dashing or interacting, no menu opens, and what a parasite or an artefact does over time stops. The console works. So:

- keep Steam offline, and don't use it in a timed run;
- use a separate save folder (`-saveddirsuffix=<name>` in Returnal's launch options) or [back up yours](../README.md#save-folders): the mod writes nothing, but the game saves where a walk took you like any other play;
- WalkTo refuses to walk in the daily challenge, in the Tower of Sisyphus and in co-op.

## Install

1. Set up UE4SS 4.0.0 as in the [repo README](../README.md#set-up-ue4ss-for-returnal).
2. With the game closed, copy the `WalkTo` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, so that `Mods/WalkTo/enabled.txt` and `Mods/WalkTo/Scripts/main.lua` exist.
3. Put Steam in offline mode and start the game. About 2 minutes after start-up, `Win64/ue4ss/UE4SS.log` has the line `[WalkTo] 0.1.0 loaded, not run in game yet: …`.

To remove it, close the game and delete `Mods/WalkTo`. Nothing stays behind.

## Use

In a cycle, open the console: the key left of 1, or Insert. One press gives a line to type in, a second press the tall console, which also shows the answers. Close it with the same key before you play on, because it takes every key.

Type `walkto_mark` where you want to come back to, go somewhere else, up to about 50 m away, and type `walkto_back`. The commands are in lower case.

| Command | What it does |
|---|---|
| `walkto X Y Z [RADIUS] [path\|direct] [stick]` | walks to a position |
| `walkto_mark` | keeps where you stand as the mark, until the game closes or you set another |
| `walkto_back [RADIUS] [path\|direct] [stick]` | walks to the mark |
| `walkto_speed [PACE]` | the pace, a share of her run: above 0, up to 1. It also changes a walk under way. Without a number it shows the pace. Until you set one, the walk keeps the game's own, 0.3 |
| `walkto_stop` | ends the walk. If something could not be undone, it tries that again |
| `walkto_info` | your position, the mark, the state, whether a walk could start now and why not, and how the last walk ended. It changes nothing |

- `RADIUS` is how near the end of the path counts as there: 1 to 1000 units, 50 if you leave it out. A unit is a centimetre. The game's own walk uses 20. The path can end up to a metre beside a mark at a wall, because the game's walkable ground stops short of walls.
- `path`, the default, looks for a way round what is between. `direct` goes straight at the goal, as the game's own walk does.
- `stick` leaves your stick on. Without it the game ignores your stick until the walk ends.
- A position the mod printed can be pasted as it is: `walkto (1234, -567, 89)`. A comma needs a space after it: `1234,5` is not taken.

The first answers go to the console and to `UE4SS.log`. While she walks, a line a second goes to the log alone: where she is, how far the goal is, how fast she goes. `walkto_info` shows how the walk ended.

## How a walk ends

She arrives, the game ends the move (something is in the way, or the path stops short), you type `walkto_stop`, she has been off the ground for a second (a quarter of a second in two biomes, see [Limits](#limits)), or the time limit is reached: three times what a straight walk at this pace would take, and 10 seconds. A walk also ends when the character or its controller is replaced, as in a level change, when the game or another mod switches cinematic mode off, or when one of the calls fails.

Every one of these undoes what the walk changed: cinematic mode off and the stick back, the character's turning as it was, and the walking controller destroyed. The log has a line for each. A part that can't be undone is tried again every second, five times, and no new walk starts before it worked. **If you are ever left without your stick after a walk, type `walkto_stop`.** If it finds nothing to undo and shows `IsMoveInputIgnored true`, something other than WalkTo holds the stick; [MegaDebug](../MegaDebug/)'s `md_unstuck` lets it go. No menu opens while cinematic mode is on, so if nothing else helps, `quit` in the console closes the game.

## Limits

- **Short distances only.** The game keeps the ground its AI can walk on, its navigation mesh, only around Selene, and puts away rooms she has left. A goal up to about 50 m away, in a room that is still there, is safe. Further off, or anywhere off that ground, the walk fails at once.
- **She walks off ledges.** In cinematic mode the game doesn't catch her when she falls into a pit, so WalkTo ends the walk once she has been off the ground for a second. The game then puts her back where the walk began, with the damage of any fall. In the Crimson and the Fractured Wastes a pit catches her only as she enters it, so there WalkTo ends the walk after a quarter of a second: a drop of about a metre is enough. With `path` the way may also lead over a gap, along the jumps and drops of the game's enemies, and she doesn't jump.
- **Stay out of water.** If she leaves a pool during a walk, the game leaves the water's half gravity on her, on dry land too. Walk into the same water and out again yourself to end it.
- **Other mods.** With PlayerAI's bot on she would stand still, so WalkTo refuses: type `playerai off` first. Close MegaDebug's menu (F2) before a walk, because it keeps stopping her. Don't reload UE4SS's mods during a walk.
- No jump, no teleport, and no help when she is stuck: a closed door or a high step ends the walk there, or holds her until the time limit.
- She has to stand on the ground when a walk starts.
- The mark is a position in the world, not a place in a room. Set a new one in another biome or a new cycle.
- WalkTo doesn't check for the game's own scenes. One that starts on the way stops her and so ends the walk, and with it goes cinematic mode, for the scene too: she can be hurt while it plays. The log then shows `IsCinematicRunning true`.
- An open gate to the next biome blanks the screen when she walks into it, until the walk ends. `walkto_stop` ends it, and the gate takes her on.
- The daily challenge, the Tower and co-op are checked when a walk starts, not on the way.
- The time limit and the second off the ground count real time. The limit runs on while the game is paused (`pause` in the console). In slow motion (`md_slow`) it can cut a long walk off, and a small drop can end one.

## The game functions it calls

A walk, in this order (finding RE-274 of [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)):

1. UE4SS's `LoadAsset` for the class `/Game/Cinematics/BP_CinematicPlayerAIController`, when it isn't in memory. If the log ends at the line `from … to …`, it ended here.
2. `PlayerController:SetCinematicMode(true, false, false, true, false)`: cinematic mode on and the stick ignored; the HUD and the view are not asked for. With `stick` the fourth value is `false`.
3. `CharacterMovement.bOrientRotationToMovement = true`, as the game does, so she faces where she goes.
4. `GameplayStatics:BeginDeferredActorSpawnFromClass` and `FinishSpawningActor` with that class.
5. `Controller:SetPlayerController`, read back with `GetPlayerController`. A move without it crashes the game, so without it there is no move.
6. `PathFollowingComponent.PathMoveInputScale`, only if you used `walkto_speed`.
7. `Controller:CinematicMoveToLocation(goal, radius, pathfinding)`, then `Controller:IsCinematicMoving()` ten times a second.
8. At the end `PlayerController:SetCinematicMode(false, false, false, true, false)`, `bOrientRotationToMovement` as it was, and `Controller:K2_DestroyActor()`.

The rest only reads: the position, `IsInCinematicMode`, `IsMoveInputIgnored`, `IsCinematicRunning`, `IsMovingOnGround`, the path's kind and end (`GetPathActionType`, `GetPathDestination`), the biome, the daily challenge, co-op, and the switch of the game's bot.

## Testing in game

One launch, in a separate save folder, with Steam offline. Stand in a cleared room of an ordinary biome, away from pits and water, with an open door and level ground to the next room. After each walk, close the console, take a step and dash: both must work again. `walkto_info` shows how far away the mark is, in units: 2000 are 20 m. Afterwards look at `UE4SS.log`.

1. **`walkto_info`**: it should say `a walk can start here`. *Why in game:* only the running game shows that the checks read what they should.
2. **`walkto_mark`, then about 20 m away with nothing between, `walkto_back direct`**: the game's own way of making this move. *Why in game:* whether the Blueprint's class loads, whether each call works from a mod, and how she walks at the game's pace. Watch the HUD and the camera.
3. **`walkto_mark` about 10 m before the open door, then about 10 m past it, `walkto_back`**: the same with pathfinding. *Why in game:* whether it finds a way between rooms, and where it stops if not.
4. **About 20 m away in the mark's room, `walkto_back stick`, and push the stick while she walks**, for about 7 seconds. *Why in game:* whether leaving the stick on is the better default.
5. **About 25 m away in the same room, `walkto_back`, and `walkto_stop` while she still walks**, within about 9 seconds: she should stop, and you should have control at once. If it answers `no walk is running`, she had arrived: do it again from further away. *Why in game:* this is the way out if a walk goes wrong.
6. **`walkto_speed 1`, then about 25 m away, `walkto_back`**: *Why in game:* whether she runs, and how fast. It comes last because the pace stays set.

## Checks outside the game

From the repo's root, with Docker running:

```bash
docker compose run --rm wt-tests
```

It runs the real `main.lua` on the repo's stand-in for UE4SS, in a game made up from RE-274 ([`tools/lua/wt-tests.lua`](../tools/lua/wt-tests.lua)). It checks the calls of a walk and their order, that every way a walk can end or fail leaves nothing changed, that a refused walk changes nothing, and what the commands take. It shows WalkTo's own mistakes, not how the game answers.

## Changes

- **0.1.0** (26 Dec 2026): first version.
