# WalkTo: pick-up plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

Put aside on 26 Dec 2026, because other mods come first. The mod works; one test launch is still to make.

**Goal:** find out in one launch whether Selene walks as she should, fix what doesn't fit, and write down what was seen. Then WalkTo is done.

**Where it stands:**

- **0.1.0 ran once.** Five walks arrived, and every walk was undone. Her legs didn't match her speed.
- **0.1.1 is to fix her legs, and 0.1.2 can be switched off in `mods.txt`.** Both loaded in the game on 26 Dec without an error, but nobody has typed a walk with either, and the switch hasn't been used on WalkTo there.
- **Outside the game** all 547 checks pass.

**What it takes:** Task 1 needs no Claude: one launch, five walks. The first launch had six and took five minutes. Task 2 is one log to read, and Task 4 a few lines to write. Task 3 is only for what went wrong.

**Spec:** [`README.md`](README.md), and finding RE-274 in returnal-save-editor's `research/reverse-engineering/README.md`.

## Global constraints

- **The game folder and the save folders:** nothing is written there without the user's go-ahead, and only with the game closed and no other session's test set up. The shared note `megadebug-isolated-test.md` is the log of the `Mods` folder: read it first, and add a dated line after a change.
- **Launches:** Steam offline, and a save folder of their own. As few as possible, each with its reason.
- **The mod stays small:** console commands that call the game's own functions and print. No hooks, no keys, no file, save or flag writes, and nothing from the game's files in this repo.
- **RE-274 belongs to the reverse-engineering session:** read it, never edit it. Corrections go to that session.
- **Commits** carry no attribution lines, and a push needs the user's word.

## Review focus

What is most likely to go wrong when this is picked up:

1. **Another WalkTo is installed than the one here,** or `mods.txt` has it off by then. Task 1, step 1.
2. **The test room is gone,** because another test used that save folder. Task 1, step 2.
3. **Nobody remembers how her legs looked.** The log can't show it. Task 1, step 3.
4. **The log is overwritten:** each start of the game begins a new one. Task 1, step 4.
5. **She is left without her stick after `walkto_stop`.** Task 2, before anything else.

---

### Task 1: the test launch

- [ ] **Step 1: check what is installed.** The line `[WalkTo] … loaded` in `UE4SS.log` should name the version in the README, and `Mods/mods.txt` should have no line `WalkTo : 0`. A session compares `Mods/WalkTo/Scripts` with `Scripts` here too, and asks the user before it changes anything there.
- [ ] **Step 2: pick the room.** The save folder `Saved_SRKTest` (launch option `-saveddirsuffix=SRKTest`) stood in a cleared room of Overgrown Ruins on 26 Dec, and a copy of it is kept ([below](#what-is-kept-where)). The walks can also be the end of another mod's test, once that test is over: any cleared room of an ordinary biome will do.
- [ ] **Step 3: make the five walks** under [Still to try](README.md#still-to-try), and write down the answers to *Look* at once. If there is time for two only, make walk 3 and then walk 1: walk 3 is the way out when something goes wrong, and walk 1 shows whether her legs are right.
- [ ] **Step 4: copy `UE4SS.log`** before the game starts again.

### Task 2: read the log

The mod's lines begin `[WalkTo]`. A walk writes its calls, then one line a second, how it ended, and what was undone:

```
N s: at (X, Y, Z), N units to go, N units a second; stick N, bMovementAllowed true, GroundMovementType 0, MovementInputAndVelocityDirDiff N
arrived, N units from the goal; she was at (X, Y, Z), …
cinematic mode: off (IsInCinematicMode false, IsMoveInputIgnored false, IsCinematicRunning false)
bOrientRotationToMovement: back to false
the walking controller: destroyed
```

- [ ] **Step 1: look at every walk's end first.** The last three lines have to be there. `NOT UNDONE` in one of them says what failed and why: that comes before everything else. If the log just stops, the game crashed in the call after the last line; the [README](README.md#the-game-functions-it-calls) has them in order.
- [ ] **Step 2: compare each walk** with this table and with what the user saw.

| Walk | As it should be | If it isn't |
|---|---|---|
| 1: `direct` at 0.22 | `bMovementAllowed true`, `GroundMovementType 0`, about 198 units a second, `arrived`. Her feet stay put, and a dash works afterwards | **Her feet slide with these values:** her walking legs fit another speed than the one read. Find it with `walkto_speed`, from 0.18 to 0.24, and change `WALK_PACE`. **Her legs stop and start:** the animation's other reason to stop is "not accelerating" (`ABP_Player_New`, `GroundLoco`). Read that next |
| 2: `walkto_speed 1` | `GroundMovementType 3` and up to 895 units a second. She runs | **0 instead of 3:** the gait that `Legs` in `main.lua` sets doesn't last from one look to the next. **3, but walking legs:** her animation goes by something else too. **She turns where the way is straight,** and the angle at the line's end is 85 or more: it is left over from the stick. See whether a short push towards the goal before the command helps, and put that in the README |
| 3: `nostick`, then `walkto_stop` | `bMovementAllowed false`, legs that stop and start, `stopped by walkto_stop`, and control at once | **Her legs look right all the same:** then it wasn't the ignored stick that spoiled them in 0.1.0. Correct the README and the note. **She is drawn back to the mark:** the walking controller lives on after `SetLifeSpan(0.01)`. Call `StopMovement()` on it first; this build has that function, and nobody has tried it |
| 4: the door | `a path to the goal`, `arrived` | **`ended short`:** what stood in front of her decides. A shut door is the limit the README names. If the door was open, the game didn't find the way anew: ask the user whether WalkTo should ask for the move again |
| 5: the stick pushed | `stick` above 0 during the push. Then back on her way with `GroundMovementType 0`, `arrived` | **`ended short` after the push:** ask the user what they want, the move asked for again or a line in the README. **She keeps running legs:** setting gait 1 once isn't enough |

If all five are as they should be, go on to Task 4.

### Task 3: fix what went wrong

Only for what Task 2 found.

**Files:** `tools/lua/wt-tests.lua`, `WalkTo/Scripts/main.lua`, `WalkTo/README.md`

- [ ] **Step 1: write the failing test.** Make the stand-in in `wt-tests.lua` behave as the launch showed, add the check, and see it fail: `docker compose run --rm wt-tests`.
- [ ] **Step 2: fix `main.lua`** until it passes. The new version, 0.1.3, goes into the header and `VERSION`, into the tests that name it, and into the README (status, install step 3, Changes).
- [ ] **Step 3: run every check** in the [repo README](../README.md), `python3 -I tools/check_mods_switch.py`, and the two deeper ones: the broken copies and the random walks ([below](#what-is-kept-where)).
- [ ] **Step 4: commit,** ask the user for the go-ahead to install it, and ask for one more launch with only the walks that went wrong.

### Task 4: write down what was seen

- [ ] **Step 1: this mod's README.** The status at the top; under Limits, "Her legs fit some paces only" and "Doors", which so far say what was read; a section "The second run", and nothing left under "Still to try" that it answered. Then WalkTo's row in the repo README.
- [ ] **Step 2: RE-274.** Add the launch to the hand-over note and tell the reverse-engineering session. RE-274 has the first launch (WT-1) but only half the reason for her legs: the gait. The note has the other and bigger half, the ignored stick.
- [ ] **Step 3: commit,** push when the user says so, and remove this plan or mark it done.

## Left out on purpose

Read in code, described under Limits in the README, and not worth a launch of their own: a fall, the pits of the Crimson Wastes and the Fractured Wastes, water, a gate to the next biome, a scene on the way, and a goal without ground to walk on (result 0).

## Ideas, none decided

- **Walk, then fight:** WalkTo can't fight, and the game's own bot ([PlayerAI](../PlayerAI/)) can't be told where to go. Taking turns, they could play through a known route.
- **Further than 50 m:** several marks walked one after the other, because the game keeps walkable ground only near her.
- **Paces between 0.25 and 0.84** without sliding feet. This needs more reading first.

## What is kept where

- **In this repo:** the mod, its README, and `tools/lua/wt-tests.lua` with the stand-in it runs on.
- **On the user's computer,** git-ignored: `.claude/tmp/2026-12-25-walkto/` in the main checkout. Its README says what each file is. It has the first launch's log and the user's answers, a copy of the test room's save folder, `update.sh` (compares the installed mod with a commit, or replaces it), and the two deeper checks: broken copies of `main.lua` that the tests have to catch, and random walks.
- **The hand-over note** `walkto-0.1.0.md`, in the reverse-engineering session's shared notes, with a copy in that folder: the addresses behind every reading.
