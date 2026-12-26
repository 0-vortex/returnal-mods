# WalkTo

Version 0.1.2 (26 Dec 2026). **Status: put aside, with one test launch still to make ([PLAN.md](PLAN.md)).** Nobody has tried a walk with 0.1.1 or 0.1.2 in the game yet. 0.1.0 ran once (26 Dec 2026, Steam build, UE4SS 4.0.0), and it worked: five walks of 15 to 35 m arrived, and she could be steered again afterwards. But her legs didn't match her speed, and 0.1.1 is there to fix that ([Changes](#changes)). A door, `direct` from a distance and `walkto_stop` are still to try too ([Testing in game](#testing-in-game)).

Walks Selene to a point you choose, with the game's own functions. Returnal ships a small tool for walking its character to a spot, a cinematic AI controller, and uses it in one place: the Chronosis, the co-op machine. WalkTo makes the same calls from the console, prints what each one answered, and undoes them when the walk ends. It has console commands only: no keys, no hooks, and it writes no file, save or flag.

This is a fan-made mod, not affiliated with the makers or the publisher of Returnal.

## It is a cheat while a walk runs

The game only walks Selene this way in its cinematic mode. In that mode she takes no damage and enemies don't see her. All she can do then is walk and look: no shooting, jumping, dashing or interacting, no menu opens, and what a parasite or an artefact does over time stops. The console works. So:

- keep Steam offline, and don't use it in a timed run;
- use a separate save folder or back up yours ([how](../README.md#save-folders)): the mod writes nothing, but the game saves where a walk took you like any other play;
- WalkTo refuses to walk in the daily challenge, in the Tower of Sisyphus and in co-op.

## Install

1. Set up UE4SS 4.0.0 as in the [repo README](../README.md#set-up-ue4ss-for-returnal).
2. With the game closed, copy the `WalkTo` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, so that `Mods/WalkTo/enabled.txt`, `Mods/WalkTo/Scripts/main.lua` and `Mods/WalkTo/Scripts/mods_switch.lua` exist.
3. Put Steam in offline mode and start the game. About 2 minutes after start-up, `Win64/ue4ss/UE4SS.log` has a line that begins `[WalkTo] 0.1.2 loaded`.

To switch it off without removing it, add the line `WalkTo : 0` to `Mods/mods.txt`: from the next start it registers nothing. To remove it, close the game and delete `Mods/WalkTo`. Nothing stays behind.

## Use

In a cycle, open the console: the key left of 1, or Insert. One press gives one line to type in; Enter runs the command and closes it. A second press gives the tall console, which also shows the answers. It covers most of the screen and stays open until the same key closes it, and while either is open it takes every key. So type a walk on the one line, to see her walk, and read the answers in the tall console afterwards.

Type `walkto_mark` where you want to come back to, go somewhere else, up to about 50 m away, and type `walkto_back`. The commands are in lower case.

| Command | What it does |
|---|---|
| `walkto X Y Z [RADIUS] [path\|direct] [stick\|nostick]` | walks to a position (`walkto_info` shows yours) |
| `walkto_mark` | keeps where you stand as the mark, until the game closes or you set another |
| `walkto_back [RADIUS] [path\|direct] [stick\|nostick]` | walks to the mark |
| `walkto_speed [PACE]` | the pace, a share of her run: above 0, up to 1. It also changes a walk under way. Without a number it shows the pace. Until you set one it is 0.22, her own walk, about 200 units a second. From 0.42 up she runs; 1 is about 895 |
| `walkto_stop` | ends the walk. If something could not be undone, it tries that again |
| `walkto_info` | your position, the mark, the state, what each check reads, whether a walk could start now and why not, and how the last walk ended. It changes nothing |

- `RADIUS` is how near she has to get: she has arrived once she is this close to the end of the path. 1 to 1000 units, 50 if you leave it out; a unit is a centimetre. The game's own walk uses 20. The path can end up to a metre beside a mark at a wall, because the game's walkable ground stops short of walls.
- `path`, the default, looks for a way round what is between. `direct` goes straight at the goal, as the game's own walk does.
- `stick`, the default, leaves your stick, or your movement keys, on, so pushing it takes her off her way. With `nostick` the game ignores them until the walk ends, as in its own walk, but then her legs stop and start all the way.
- A position the mod printed can be pasted as it is: `walkto (1234, -567, 89)`. A comma needs a space after it: `1234,5` is not taken.

The first answers go to the console and to `UE4SS.log`. While she walks, a line a second goes to the log alone: where she is, how far the goal is, how fast she goes, and what her animation goes by. `walkto_info` shows how the walk ended.

## How a walk ends

She arrives, the game ends the move (something is in the way, or the path stops short), you type `walkto_stop`, she has been off the ground for a second (a quarter of a second in two biomes, see [Limits](#limits)), or the time limit is reached: three times what a straight walk at this pace would take, plus 10 seconds. A walk also ends when the character or its controller is replaced, as in a level change, when the game or another mod switches cinematic mode off, or when one of the calls fails.

Every one of these undoes what the walk changed: cinematic mode off and the stick back, the character's turning as it was, and the walking controller destroyed. The log has a line for each. A part that can't be undone is tried again every second, five times, and no new walk starts before it worked. **If you are ever left without your stick after a walk, type `walkto_stop`.** If it finds nothing to undo and shows `IsMoveInputIgnored true`, something other than WalkTo holds the stick; [MegaDebug](../MegaDebug/)'s `md_unstuck` lets it go. No menu opens while cinematic mode is on, so if nothing else helps, `quit` in the console closes the game.

## Limits

- **Short distances only.** The game keeps the ground its AI can walk on, its navigation mesh, only around Selene, and puts away rooms she has left. A goal up to about 50 m away, in a room that is still there, is safe. Further off that ground may be gone, and a walk to a spot without it fails at once.
- **Her legs fit some paces only.** Her walking legs keep up with 160 to 220 units a second, a pace of 0.18 to 0.24, and her running legs with 765 and more, a pace of 0.85 and up. Between the two her feet slide: she has walking legs up to 0.41 and running ones from 0.42. On a run she may now and then play a turn that she doesn't make, because the game works her turns out from your stick. All this was read from the game's files after the first run, and hasn't been tried yet.
- **Doors.** A door shuts once Selene is more than about 8 m away, and the way then ends on her side of it. It opens again as she comes near, and the game should then find the way on; if she stops in front of it, type the command again.
- **She walks off ledges.** In cinematic mode the game doesn't catch her when she falls into a pit, so WalkTo ends the walk once she has been off the ground for a second. The game then puts her back where the walk began, with the damage of any fall. In the Crimson Wastes and the Fractured Wastes a pit catches her only as she enters it, so there WalkTo ends the walk after a quarter of a second: a drop of about a metre is enough. With `path` the way may also lead over a gap, along the jumps and drops of the game's enemies, and she doesn't jump.
- **Stay out of water.** If she leaves a pool during a walk, the game leaves the water's half gravity on her, on dry land too. Walk into the same water and out again yourself to end it.
- **Other mods.** The game has a bot that plays by itself, off unless a mod such as [PlayerAI](../PlayerAI/) switches it on. With it on, the game steers a walk in another way: with `nostick` she would stand still, and without it nobody has tried. So WalkTo refuses: switch it off first (`playerai off`). Close MegaDebug's menu (F2) before a walk, because it keeps stopping her. Don't reload UE4SS's mods during a walk.
- No jump, no teleport, and no help when she is stuck: a locked door or a high step ends the walk there, or holds her until the time limit.
- She has to stand on the ground when a walk starts.
- The mark is a position in the world, not a place in a room. Set a new one in another biome or a new cycle.
- WalkTo doesn't check for the game's own scenes. One that starts on the way stops her and so ends the walk, and with it goes cinematic mode, for the scene too: she can be hurt while it plays. The log then shows `IsCinematicRunning true`.
- An open gate to the next biome blanks the screen when she walks into it, until the walk ends. `walkto_stop` ends it, and the gate takes her on.
- The daily challenge, the Tower, co-op and the game's bot are checked when a walk starts, not on the way.
- The time limit and the second off the ground count real time. The limit runs on while the game is paused (`pause` in the console). In slow motion (MegaDebug's `md_slow`) it can cut a long walk off, and a small drop can end one.

## The game functions it calls

A walk, in this order (finding RE-274 of [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)):

1. UE4SS's `LoadAsset` for the class `/Game/Cinematics/BP_CinematicPlayerAIController`, when it isn't in memory. UE4SS then writes `Asset was found but not loaded, could be a package` even when it worked; the `[WalkTo]` line after it says whether it did. If the game crashed and the log ends at the line `from … to …`, it crashed here.
2. `PlayerController:SetCinematicMode(true, false, false, false, false)`: cinematic mode on; the stick, the HUD and the camera are left alone. With `nostick` the fourth value is `true`, and the stick is ignored.
3. `CharacterMovement.bOrientRotationToMovement = true`, as the game does, so she faces where she goes.
4. `GameplayStatics:BeginDeferredActorSpawnFromClass` and `FinishSpawningActor` with that class.
5. `Controller:SetPlayerController`, read back with `GetPlayerController`. A move without it crashes the game, so without it there is no move.
6. `PathFollowingComponent.PathMoveInputScale`, the pace.
7. For a pace of 0.42 and up, the gait of a run: `TargetGroundMovementType = 3` on her character, then `MulticastSetGroundMovementType(3)`, now and at every look of step 8. The game takes her gait from the stick, which is idle during a walk, so it takes the run back by itself 0.04 seconds after the last look. If she has running legs and is to walk, as after `walkto_speed` on the way or after you pushed the stick, the same two once with 1.
8. `Controller:CinematicMoveToLocation(goal, radius, pathfinding)`, then `Controller:IsCinematicMoving()` some twenty times a second, about as often as the game's own walk asks.
9. At the end `PlayerController:SetCinematicMode(false, false, false, true, false)`, `bOrientRotationToMovement` as it was, and `Controller:SetLifeSpan(0.01)`, with which the game destroys it a moment later. `K2_DestroyActor` does nothing on a controller.

The rest only reads: the position, `IsInCinematicMode`, `IsMoveInputIgnored`, `IsCinematicRunning`, `IsMovingOnGround`, the path's kind and end (`GetPathActionType`, `GetPathDestination`), her gait, the stick and what her animation goes by (`GroundMovementType`, `MovementInputWorldSpace`, `CurrentPlayerStatus`), the biome, the daily challenge, co-op, and the switch of the game's bot.

## Testing in game

### The first run

0.1.0, 26 Dec 2026, one launch, in a cleared room of Overgrown Ruins: five walks with pathfinding, at 0.3 and at 1, with the stick on and ignored, and one `direct` typed on the mark itself.

- Every call works from a mod, and every walk was undone: cinematic mode off, the stick back, her turning as it was, the walking controller gone.
- She made 264 to 273 units a second at 0.3 and 890 to 895 at 1, and stopped 43 to 49 units from the goal.
- The HUD stayed, the camera could be turned, and she faced where she went. Whether the camera follows her by itself isn't clear yet.
- Her legs didn't match how she moved. Two reasons were found in the game's files afterwards. While the stick is ignored, as it was by default, the game counts her as not allowed to move, so her legs stop and start. And the stick is idle, so she never gets the gait of a run: with walking legs her feet slide a little at 0.3 and a lot at 1.

### Still to try

One more launch, in a separate save folder, with Steam offline. [PLAN.md](PLAN.md) says how to read its log and what to do then. Stand in a cleared room of an ordinary biome, away from pits and water, with an unlocked door and level ground to the next room, which is cleared too. Type every walk on the one line, so that you see her. If she doesn't move, read the answer in the tall console.

`walkto_info` in the tall console shows how the last walk ended and how far away the mark is, in units: 2000 are 20 m. Close it before you go on. Write down the answers to *Look*, because the log can't have them. Afterwards look at `UE4SS.log`. If the game crashes, copy it before you start the game again: each start begins a new log, and the last `[WalkTo]` line of this one is the last call that came back.

1. **`walkto_mark`, then about 20 m away with nothing between, `walkto_back direct`. Dash when she has arrived.** *Why in game:* whether her legs match at the new pace, and `direct`, the game's own way of making this move. *Look:* do her feet stay put on the ground? Does the camera go along with her if you leave it alone? Does the dash work?
2. **`walkto_speed 1`, then from as far away as the room allows, `walkto_back`.** *Why in game:* whether the gait of a run reaches her legs. *Look:* does she run as she does by your stick? Does she turn or lean where the way is straight? Does she stop cleanly?
3. **`walkto_speed 0.22`, about 25 m away, `walkto_back nostick`, then the console key again and `walkto_stop` while she still walks**, within about 10 seconds: she should stop, and you should have control at once. Step away from the mark: nothing may pull her back to it. If she got there before you typed it, do it again from further away. *Why in game:* this is the way out if a walk goes wrong, and it matters most when the stick is ignored. It also shows whether that is what spoils her legs. *Look:* do her legs stop and start, unlike in step 1?
4. **`walkto_mark` about 10 m before the door, then about 5 m past it, `walkto_back`**: not much further, because a door shuts once she is more than about 8 m away, and a shut one cuts the way. *Why in game:* whether it finds a way between rooms, and where it stops if not. *Look:* if she stops early, what is in front of her?
5. **About 20 m away in the mark's room, `walkto_back`, and push the stick to one side for about 2 seconds while she walks**, or hold a movement key. *Why in game:* the stick stays on by default now, so a push must not break the walk. *Look:* to which side did you push, and did she go there, her own way, or in between? Did she go on to the mark afterwards, and with walking legs?

Each second the log shows what her animation went by. In steps 1, 2, 4 and 5 `bMovementAllowed` should be `true`, and in step 3 `false`. `GroundMovementType` should be 3 in step 2 and 0 in the others, but for the push.

## Checks outside the game

From the repo's root, with Docker running:

```bash
docker compose run --rm wt-tests
```

It runs the real `main.lua` on the repo's stand-in for UE4SS, in a game made up from RE-274 ([`tools/lua/wt-tests.lua`](../tools/lua/wt-tests.lua)). It checks the calls of a walk and their order, that every way a walk can end or fail leaves nothing changed, that her gait fits her pace in every frame, that a refused walk changes nothing, that a line in `mods.txt` switches the mod off, and what the commands take. It shows WalkTo's own mistakes, not how the game answers.

## Changes

- **0.1.2** (26 Dec 2026): a line `WalkTo : 0` in `Mods/mods.txt` now switches it off. Not run in game yet.
- **0.1.1** (26 Dec 2026): her legs are to match her speed. Not run in game yet.
  - Your stick stays on. 0.1.0 had the game ignore it unless you typed `stick`, and that made her legs stop and start. Type `nostick` to have it ignored.
  - Until you set a pace it is 0.22, her own walk, instead of the 0.3 of the game's tool.
  - From a pace of 0.42 up she has the gait of a run.
  - The log shows each second what her animation goes by.
- **0.1.0** (26 Dec 2026): first version. Ran in game once, the same day.
