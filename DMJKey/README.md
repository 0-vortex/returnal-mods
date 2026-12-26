# DMJKey

Version 0.2.0. **Untested: it has never run in game.** It is in this repo, but not on Nexus.

One key for Returnal's DMJ: dash, melee, jump. The timing is exact, so you don't have to press the three keys in a row yourself. It's for a speedrun category where combat-heavy play meets easy mobility.

The key is **off at every launch**. While it is on, a small tag, `DMJKey 0.2.0`, shows on screen, so a run's video shows that the key is in use. The key presses nothing while the tag isn't on screen.

## What one press does

The key presses and releases the game's three abilities, Evasion (the dash), Melee and Jump, at the times the community macro presses their keys:

| Time after the press | Step |
|---|---|
| 0 ms | dash pressed |
| 10 ms | melee pressed |
| 20 ms | jump pressed |
| 30 ms | melee let go |
| 40 ms | dash let go |
| 540 ms | jump let go |

Why it works, from the game's code (returnal-save-editor RE-175, RE-176, RE-177 and RE-P018). The melee's start cancels the dash. A dash that is cancelled keeps its 3,000 units a second, while one that ends on its own slows to 900. The jump's start then cancels the melee, and a jump leaves a lateral speed that high untouched. Held for 0.4 s or more, it is a full jump of 430 units.

## Install

1. Set up UE4SS 4.0.0 as in the [repo README](../README.md#set-up-ue4ss-for-returnal).
2. Back up your save folder ([repo README](../README.md#save-folders)).
3. Copy the `DMJKey` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, so that `Mods/DMJKey/enabled.txt` and `Mods/DMJKey/Scripts/main.lua` exist. On a Mac with CrossOver that is `~/Library/Application Support/Steam/steamapps/common/Returnal/Returnal/Binaries/Win64/ue4ss/Mods/`.
4. Put Steam in offline mode, as for all modded play, and start the game. About 2 minutes after start-up, `Win64/ue4ss/UE4SS.log` has the line `[DMJKey] 0.2.0 loaded, untested in game: key XBUTTON_ONE, off until 'dmj on'`.
5. In a cycle, open the console (the key left of 1, or Insert) and type `dmj on`. The tag shows at the top of the screen, and the mouse's back thumb button now does DMJ.

To switch it off without removing it, add `DMJKey : 0` to `Mods/mods.txt`.

To uninstall, delete the `DMJKey` folder. The mod writes no files, so nothing stays behind.

## Commands

Type these in the console. Their answers go to the console and to `UE4SS.log`, each line starting with `[DMJKey]`. Each press and test also logs its steps and a measurement of your movement, in `UE4SS.log` only.

- `dmj`: the status. On or off, the key, the timing, the tag, whether a press would go ahead now and why not, every value the key decides on, and the three abilities' specs.
- `dmj on` and `dmj off`: the key and its tag on or off, until the game is closed.
- `dmj reload`: reads `settings.lua` and `mods-settings.lua` again. A new key works at once; the old one stops counting.
- `dmj dash [ms]`: one dash press, let go after ms milliseconds (0, the default, lets go in the same tick), then measured. Needs `dmj on`, since it presses like the key.
- `dmj jump [ms]`: the same for the jump.
- `dmj measure [ms]`: measures your own movement for ms milliseconds (1,500 by default), so you get the same numbers for the game's own keys.

A measurement reads like this: `over 2000 u/s for 0.20 s covering 600 u; peak lateral speed 3000 u/s; rose 0 u (at 0.00 s); moved 790 u in 0.80 s (49 samples)`. Over 2,000 units a second is faster than a sprint (1,500), so that part is the dash. `rose` is the most height you gained.

## Settings

[`settings.lua`](settings.lua) holds the shipped settings. Yours go in `Mods/mods-settings.lua`, beside `mods.txt`, and an update of the mod doesn't touch them. For example:

```lua
DMJKey = { key = "MIDDLE_MOUSE_BUTTON", tag = "top-left" }
```

Then type `dmj reload` or restart the game. A wrong value falls back to its default, and `UE4SS.log` says so.

| Setting | Default | What it is |
|---|---|---|
| `key` | `"XBUTTON_ONE"` | The key, by UE4SS's name for it. XBUTTON_ONE is the mouse's back thumb button, which the game's default keys leave unbound |
| `start_on` | `false` | `true` switches the key and its tag on at every launch |
| `timing` | the macro's | The six steps' times, in whole milliseconds after the tick that took your press, 0 to 2,000. A release can't come before its press. Two steps with the same time come in the same tick |
| `tag` | `"top"` | Where the tag shows: `"top"`, `"top-left"`, `"top-right"`, `"bottom-left"` or `"bottom-right"` |

With any timing other than the macro's, the tag reads `DMJKey 0.2.0, custom timing`.

### Keys

UE4SS's key names include `XBUTTON_ONE` and `XBUTTON_TWO` (the thumb buttons), `MIDDLE_MOUSE_BUTTON`, `A` to `Z`, `ZERO` to `NINE`, `NUM_ZERO` to `NUM_NINE`, `F1` to `F24`, `SPACE`, `TAB`, `HOME`, `END`, `INS`, `DEL`, `PAGE_UP`, `PAGE_DOWN` and the arrows (`LEFT_ARROW` and so on). UE4SS doesn't see the mouse wheel.

Pick a key that nothing else uses. A key that is also bound to a game action does both. The game's defaults bind ONE to THREE, X, C and V to consumables, Q and XBUTTON_TWO to alt-fire, E, F, R, T, Z, G, M, P, Tab, Left Alt, Left Ctrl, Left Shift and Space. The other mods in this repo use F2 to F9 and HOME. B, H, J, K, L, N, U and Y are free in the game's defaults.

## When the key does nothing

A press is refused, with nothing pressed, in each case below. The log says which one. The reason: a mod's call skips the game's own input gate, so the mod refuses instead wherever the game's own keys wouldn't reach the abilities, or wherever a score is at stake.

- The key is off, or the tag isn't on screen.
- The last press's steps are still running (540 ms with the macro's timing).
- Your character isn't the player character, for example in the ship's first-person view.
- You are a co-op guest. A guest's presses would go to the host, and that path isn't done yet (RE-P030).
- The daily challenge is running, or you are in the Tower of Sisyphus while the game is online. Both feed online leaderboards. In the Tower offline, the key works.
- The game is paused, or a game screen is up: a menu, the map, photo mode and so on. The tutorial frame is the one exception, since play goes on under it.
- The loading screen is up.
- The game ignores movement input, as in a cinematic, or your character's control flags are set: during a ledge vault, a mist elevator ride (a Tower elevator and a rabbit hole too) and while you hold a door that needs several players. The game refuses the dash and the jump there itself; the mod only says so first (RE-P056).
- The game took up the press more than 0.25 s late, as in a hitch.

When one of these comes up while a press is under way, the later presses are skipped, and what was pressed is always let go.

If the game can't answer one of these questions, the press is refused too, and the log says which value couldn't be read.

The game refuses the rest itself. Each of the three abilities, as it starts, tests that you are playable: gameplay ready, no cinematic mode, alive. So cinematics, loads and death need no check of the mod's (RE-P056). One case isn't known to be covered: after a biome gate's teleport, the gate switches your character's input off for a while, and nothing a mod can read shows that. The loading screen or the abilities' own tests may refuse there; the test launch can show it.

## How a press is made

This is read in code (returnal-save-editor RE-P030 and RE-P056, with RE-P012 and RE-153), and not yet tried from a mod. Starting an ability by its class alone is not a press: the dash then always comes out shortest and the jump always full. The engine has a reflected pair that runs the same handlers as a key:

- **Press:** the ability's spec is found in `PlayerCharacter.AbilitySystemComponent.ActivatableAbilities.Items` by its class (`GA_Dash_C`, `GA_Melee_C`, `GA_Jump_C`). Then `ServerSetInputPressed(Handle)` sets the spec's `InputPressed` and, if the ability is running, calls its `InputPressed`. If it isn't running, `TryActivateAbilityByClass(Class, true)` starts it. The flag comes first, as the engine does it, because the dash reads it as it starts.
- **Release:** `ServerSetInputReleased(Handle)`.

The jump starts the way a key starts it, and its release marks the early let-go that its height rule reads. A jump runs until you land, so a press in the air reaches its `InputPressed`: the second jump, where the game allows one (RE-P056).

By UE4SS's source, both forms of the handle work: a table is filled by its fields' names, and a struct of the same type is copied (RE-P056, read on UE4SS's main branch, not in its 4.0.0 release). The mod tries a table `{ Handle = n }` first, then the spec's own `Handle` struct. It reads the spec's `InputPressed` back after each call and keeps, for the session, the form that worked. `dmj` says which one did.

What still differs from the game's own keys:

- the engine's generic `InputPressed` and `InputReleased` events are not sent (none of the three abilities listens to them);
- other bindings of the same actions are not reached. For example, holding the dash key on a keyboard turns into a sprint (RE-187), and the jump key also skips cinematics;
- the game's input gate is skipped, so the mod refuses instead (above).

Don't hold the game's own dash, melee or jump key while you press DMJ: the mod's release would let go of that ability while your key is still down.

## Timing, exactly

Every step runs on the game thread at the start of an engine tick. A step runs at the first tick at least its time after the tick that took your press. When several steps are due in one tick, they run in the order of the table, which is the order the game takes keys that arrive within one frame. The ticks are counted with UE4SS 4.0.0's frame-based delays. Without those, each step waits with UE4SS's game-thread delay instead, and the status says so.

At 60 fps a tick is 16.7 ms, so the macro's times come out as:

| Step | Tick | Time |
|---|---|---|
| dash pressed | 0 | 0 ms |
| melee pressed | 1 | 17 ms |
| jump pressed | 2 | 33 ms |
| melee let go | 2 | 33 ms, after the jump |
| dash let go | 3 | 50 ms |
| jump let go | 33 | 550 ms |

At 144 fps they are ticks 0, 2, 3, 5, 6 and 78. So at a given frame rate, every press gives the same ticks.

The macro can't do that. Its keys arrive at any point of a frame, and at 60 fps two keys 10 ms apart fall into the same frame about 4 times in 10. To put two steps in one tick on purpose, give them the same time.

## Testing in game

This is one launch, on the test profile, with Steam offline and a backup of the save. Stand on open, flat ground in a cycle in the Overgrown Ruins, then type `dmj on`. Each step below needs a person because it shows something only the running game can show. After the launch, send `UE4SS.log`.

1. **`dmj`**: expect `now: a press would go ahead`, and three `spec` lines with `GA_Dash_C`, `GA_Melee_C` and `GA_Jump_C`, each with a handle and an input number. *Why a person:* only the running game shows whether UE4SS reads the specs' fields and classes.
2. **A held dash, then a tapped dash:** `dmj dash 400`, then `dmj dash`. The held one should read about `over 2000 u/s for 0.38 s covering 1140 u` and the tapped one about `0.20 s` and `590 u` (RE-176: 0.195 to 0.38 s at 3,000 units a second). Each line's first step should say `ok, ServerSetInputPressed (table)` or `(struct)`, without `unverified`. *Why a person:* whether UE4SS passes the handle, and whether the engine's pair reaches the dash's handlers from Lua, only the game shows. A held dash that lasts longer than a tapped one proves that the press and the release both work like a key's.
3. **A tapped jump:** `dmj jump`. It should read about `rose 270 u`, against about 430 for `dmj jump 500` (RE-177). *Why a person:* the jump's height rule reads the release, and only the game shows that a release from Lua reaches it.
4. **The key:** press the back thumb button, standing and then running. The `key:` line should show all six steps `ok`, and `key, measured` should show a peak lateral speed near 3,000 that stays over 2,000 for most of the jump. Compare by feel with DMJ by hand, or with the macro if you have it (not both at once), with `dmj measure` for the numbers. *Why a person:* how the three abilities hand over to each other frame by frame (the cancels, the speed carried into the jump) and how it feels are only in the game.
5. **Refusals and leftovers:** press the key with the pause menu open. It should be refused (`the game is paused` or `a game screen is up`). Then do a real held dash and a real jump with the game's own keys: they should behave as always, and `dmj` should show `pressed false` for all three specs. `dmj off` takes the tag away and makes the key do nothing. *Why a person:* what the screen stack answers in play, and whether a flag is left set for the next real press, only the game shows.

## Checks outside the game

From the repo's root, with Docker running:

```bash
docker compose run --rm dmj-tests
```

It runs 72 checks of the decisions (`Scripts/dmj_core.lua`). Then it runs 96 checks of the real `main.lua` on the repo's stand-in for UE4SS ([`tools/lua/fake/`](../tools/lua/fake/)), in a simulated game made in [`tools/lua/dmj-tests.lua`](../tools/lua/dmj-tests.lua): engine ticks of 1/60 s, an ability system that answers the engine's calls as RE-P030 reads them, and a crude model of the three abilities. The checks cover the six steps' order and ticks, each flag set before its start, the releases, both handle forms, every refusal, the tag and the test commands. They show the mod's own mistakes, not what the game does with the calls. `syntax`, `luacheck` and `locals` cover DMJKey's files too (the [repo README](../README.md#checking-the-lua-scripts)).

## Credits

The idea and the timing come from dilirity's [returnal-dmj](https://github.com/dilirity/returnal-dmj), an AutoHotkey macro (May 2025) whose sequence its author credits to a post on r/Returnal. DMJKey uses its six times and none of its code. The way to press comes from the returnal-save-editor project's reverse engineering: RE-P030, RE-P012, RE-153 and RE-175 to RE-177 for the abilities, RE-166 and RE-167 for the screen stack, and RE-P056 for the jump, the handle and the guard. The tag follows SpeedrunKit's overlay, and the screen-stack lookup follows MegaDebug.

## Changes

- **0.2.0** (26 Dec 2026): a line `DMJKey : 0` in `Mods/mods.txt` now switches it off, and your settings can go in `Mods/mods-settings.lua`.
- **0.1.0** (25 Dec 2026): first version. Untested, private.
