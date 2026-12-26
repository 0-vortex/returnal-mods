# WalkTo

Version 0.1.0 (26 Dec 2026). **Status: ran in the game once** (26 Dec 2026, Steam build, UE4SS 4.0.0), and it works: five walks of 15 to 35 m arrived, and she could be steered again afterwards. Her legs don't match her speed ([Limits](#limits)). A door, `direct` from a distance and `walkto_stop` are still to try ([Testing in game](#testing-in-game)).

Walks Selene to a point you choose, with the game's own functions. Returnal ships a small tool for walking its character to a spot, a cinematic AI controller, and uses it in one place: the Chronosis, the co-op machine. WalkTo makes the same calls from the console, prints what each one answered, and undoes them when the walk ends. It has console commands only: no keys, no hooks, and it writes no file, save or flag.

This is a fan-made mod, not affiliated with the makers or the publisher of Returnal.

## It is a cheat while a walk runs

The game only walks Selene this way in its cinematic mode. In that mode she takes no damage and enemies don't see her. All she can do then is walk and look: no shooting, jumping, dashing or interacting, no menu opens, and what a parasite or an artefact does over time stops. The console works. So:

- keep Steam offline, and don't use it in a timed run;
- use a separate save folder or back up yours ([how](../README.md#save-folders)): the mod writes nothing, but the game saves where a walk took you like any other play;
- WalkTo refuses to walk in the daily challenge, in the Tower of Sisyphus and in co-op.

## Install

1. Set up UE4SS 4.0.0 as in the [repo README](../README.md#set-up-ue4ss-for-returnal).
2. With the game closed, copy the `WalkTo` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, so that `Mods/WalkTo/enabled.txt` and `Mods/WalkTo/Scripts/main.lua` exist.
3. Put Steam in offline mode and start the game. About 2 minutes after start-up, `Win64/ue4ss/UE4SS.log` has a line that begins `[WalkTo] 0.1.0 loaded`.

To remove it, close the game and delete `Mods/WalkTo`. Nothing stays behind.

## Use

In a cycle, open the console: the key left of 1, or Insert. One press gives one line to type in; Enter runs the command and closes it. A second press gives the tall console, which also shows the answers. It covers most of the screen and stays open until the same key closes it, and while either is open it takes every key. So type a walk on the one line, to see her walk, and read the answers in the tall console afterwards.

Type `walkto_mark` where you want to come back to, go somewhere else, up to about 50 m away, and type `walkto_back`. The commands are in lower case.

| Command | What it does |
|---|---|
| `walkto X Y Z [RADIUS] [path\|direct] [stick]` | walks to a position (`walkto_info` shows yours) |
| `walkto_mark` | keeps where you stand as the mark, until the game closes or you set another |
| `walkto_back [RADIUS] [path\|direct] [stick]` | walks to the mark |
| `walkto_speed [PACE]` | the pace, a share of her run: above 0, up to 1. It also changes a walk under way. Without a number it shows the pace. Until you set one, the walk keeps the game's own, 0.3, about 270 units a second; 1 is about 895 |
| `walkto_stop` | ends the walk. If something could not be undone, it tries that again |
| `walkto_info` | your position, the mark, the state, what each check reads, whether a walk could start now and why not, and how the last walk ended. It changes nothing |

- `RADIUS` is how near she has to get: she has arrived once she is this close to the end of the path. 1 to 1000 units, 50 if you leave it out; a unit is a centimetre. The game's own walk uses 20. The path can end up to a metre beside a mark at a wall, because the game's walkable ground stops short of walls.
- `path`, the default, looks for a way round what is between. `direct` goes straight at the goal, as the game's own walk does.
- `stick` leaves your stick, or your movement keys, on. Without it the game ignores them until the walk ends.
- A position the mod printed can be pasted as it is: `walkto (1234, -567, 89)`. A comma needs a space after it: `1234,5` is not taken.

The first answers go to the console and to `UE4SS.log`. While she walks, a line a second goes to the log alone: where she is, how far the goal is, how fast she goes. `walkto_info` shows how the walk ended.

## How a walk ends

She arrives, the game ends the move (something is in the way, or the path stops short), you type `walkto_stop`, she has been off the ground for a second (a quarter of a second in two biomes, see [Limits](#limits)), or the time limit is reached: three times what a straight walk at this pace would take, plus 10 seconds. A walk also ends when the character or its controller is replaced, as in a level change, when the game or another mod switches cinematic mode off, or when one of the calls fails.

Every one of these undoes what the walk changed: cinematic mode off and the stick back, the character's turning as it was, and the walking controller destroyed. The log has a line for each. A part that can't be undone is tried again every second, five times, and no new walk starts before it worked. **If you are ever left without your stick after a walk, type `walkto_stop`.** If it finds nothing to undo and shows `IsMoveInputIgnored true`, something other than WalkTo holds the stick; [MegaDebug](../MegaDebug/)'s `md_unstuck` lets it go. No menu opens while cinematic mode is on, so if nothing else helps, `quit` in the console closes the game.

## Limits

- **Short distances only.** The game keeps the ground its AI can walk on, its navigation mesh, only around Selene, and puts away rooms she has left. A goal up to about 50 m away, in a room that is still there, is safe. Further off that ground may be gone, and a walk to a spot without it fails at once.
- **Her legs don't match her speed.** The game picks her walking or running legs by your stick, and a walk leaves that alone, so she has the walking ones at any pace. They keep up to about 220 units a second, a pace of 0.24: at the game's own 0.3 her feet slide a little, at 1 a lot. A pace of 0.18 to 0.24 should look right. This was read from the game's files after the first run, where she was seen to slide; the slower paces haven't been tried.
- **Doors.** A door shuts once Selene is more than about 8 m away, and the way then ends on her side of it. It opens again as she comes near, and the game should then find the way on; if she stops in front of it, type the command again.
- **She walks off ledges.** In cinematic mode the game doesn't catch her when she falls into a pit, so WalkTo ends the walk once she has been off the ground for a second. The game then puts her back where the walk began, with the damage of any fall. In the Crimson Wastes and the Fractured Wastes a pit catches her only as she enters it, so there WalkTo ends the walk after a quarter of a second: a drop of about a metre is enough. With `path` the way may also lead over a gap, along the jumps and drops of the game's enemies, and she doesn't jump.
- **Stay out of water.** If she leaves a pool during a walk, the game leaves the water's half gravity on her, on dry land too. Walk into the same water and out again yourself to end it.
- **Other mods.** The game has a bot that plays by itself, off unless a mod such as PlayerAI switches it on. With it on she would stand still, so WalkTo refuses: switch it off first (`playerai off`). Close MegaDebug's menu (F2) before a walk, because it keeps stopping her. Don't reload UE4SS's mods during a walk.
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
2. `PlayerController:SetCinematicMode(true, false, false, true, false)`: cinematic mode on and the stick ignored; the HUD and the camera are left alone. With `stick` the fourth value is `false`.
3. `CharacterMovement.bOrientRotationToMovement = true`, as the game does, so she faces where she goes.
4. `GameplayStatics:BeginDeferredActorSpawnFromClass` and `FinishSpawningActor` with that class.
5. `Controller:SetPlayerController`, read back with `GetPlayerController`. A move without it crashes the game, so without it there is no move.
6. `PathFollowingComponent.PathMoveInputScale`, only if you used `walkto_speed`.
7. `Controller:CinematicMoveToLocation(goal, radius, pathfinding)`, then `Controller:IsCinematicMoving()` some twenty times a second, about as often as the game's own walk asks.
8. At the end `PlayerController:SetCinematicMode(false, false, false, true, false)`, `bOrientRotationToMovement` as it was, and `Controller:SetLifeSpan(0.01)`, with which the game destroys it a moment later. `K2_DestroyActor` does nothing on a controller.

The rest only reads: the position, `IsInCinematicMode`, `IsMoveInputIgnored`, `IsCinematicRunning`, `IsMovingOnGround`, the path's kind and end (`GetPathActionType`, `GetPathDestination`), the biome, the daily challenge, co-op, and the switch of the game's bot.

## Testing in game

### The first run

26 Dec 2026, one launch, in a cleared room of Overgrown Ruins: five walks with pathfinding, at 0.3 and at 1, with and without `stick`, and one `direct` typed on the mark itself.

- Every call works from a mod, and every walk was undone: cinematic mode off, the stick back, her turning as it was, the walking controller gone.
- She made 264 to 273 units a second at 0.3 and 890 to 895 at 1, and stopped 43 to 49 units from the goal.
- The HUD stayed, the camera could be turned, and she faced where she went. Whether the camera follows her by itself isn't clear yet.
- Her legs didn't match how she moved ([Limits](#limits)).

### Still to try

One more launch, in a separate save folder, with Steam offline. Stand in a cleared room of an ordinary biome, away from pits and water, with an unlocked door and level ground to the next room, which is cleared too. Type every walk on the one line, so that you see her. If she doesn't move, read the answer in the tall console.

`walkto_info` in the tall console shows how the last walk ended and how far away the mark is, in units: 2000 are 20 m. Close it before you go on. Write down the answers to *Look*, because the log can't have them. Afterwards look at `UE4SS.log`. If the game crashes, copy it before you start the game again: each start begins a new log, and the last `[WalkTo]` line of this one is the last call that came back.

1. **`walkto_speed 0.22`, `walkto_mark`, then about 20 m away with nothing between, `walkto_back direct`. Dash when she has arrived.** *Why in game:* whether her legs match at this pace, and `direct`, the game's own way of making this move. *Look:* do her feet stay put on the ground? Does the camera go along with her if you leave it alone? Does the dash work?
2. **About 25 m away in the same room, `walkto_back`, then the console key again and `walkto_stop` while she still walks**, within about 10 seconds: she should stop, and you should have control at once. Step away from the mark: nothing may pull her back to it. If she got there before you typed it, do it again from further away. *Why in game:* this is the way out if a walk goes wrong.
3. **`walkto_mark` about 10 m before the door, then about 5 m past it, `walkto_back`**: not much further, because a door shuts once she is more than about 8 m away, and a shut one cuts the way. *Why in game:* whether it finds a way between rooms, and where it stops if not. *Look:* if she stops early, what is in front of her?
4. **About 20 m away in the mark's room, `walkto_back stick`, and push the stick to one side while she walks**, or hold a movement key, for about 7 seconds. *Why in game:* whether leaving the stick on is the better default. *Look:* to which side did you push, and did she go there, her own way, or in between?

## Checks outside the game

From the repo's root, with Docker running:

```bash
docker compose run --rm wt-tests
```

It runs the real `main.lua` on the repo's stand-in for UE4SS, in a game made up from RE-274 ([`tools/lua/wt-tests.lua`](../tools/lua/wt-tests.lua)). It checks the calls of a walk and their order, that every way a walk can end or fail leaves nothing changed, that a refused walk changes nothing, and what the commands take. It shows WalkTo's own mistakes, not how the game answers.

## Changes

- **0.1.0** (26 Dec 2026): first version. Ran in game once, the same day.
