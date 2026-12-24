# AtropianBlade

The Infinite Chaos Atropian Blade for Returnal on PC: a faster swing, a higher rate with swings that repeat while melee is held, and a cleave that turns one melee into a pattern of swings, up to an omnislash. The design is in [DESIGN.md](DESIGN.md).

**This is version 0.1.0-probe, a test build. It gives you none of that yet.** It changes nothing by itself. It has the mod's pure logic with a self-test, and a probe: it logs how a swing runs, and each `blade probe …` command tries one game call the design rests on. One session with it, check 1 below, decides how the upgrades are built ([PLAN-1.md](PLAN-1.md)).

**Status: built 24 Dec 2026, not run in game.** Every game name in it is read in the game's code (RE-149 to RE-160 in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)'s reverse-engineering notes). None is seen working yet.

## What you need

- Returnal on PC (written for the Steam version), and a save that has the sword.
- UE4SS 4.0.0, set up for Returnal as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal). Its bundled ConsoleEnablerMod gives you the console.

## Install

1. Back up your save folder ([where it is](https://github.com/0-vortex/returnal-mods#save-folders)). For check 1, use a separate profile.
2. Copy the `AtropianBlade` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, the folder that holds `mods.txt`. The `enabled.txt` file inside makes UE4SS start it with the game.
3. In `Mods/AtropianBlade/settings.lua`, set `melee_key` to your melee key's Unreal name, such as `"N"`, `"LeftMouseButton"` or `"SpaceBar"`. The probe's key read needs it.
4. Put Steam in offline mode, as for every mod here.

To uninstall, delete the folder.

## Commands

Type these in the console. The answers go to the console and to `ue4ss/UE4SS.log`, prefixed `[AtropianBlade]`.

| Command | Does |
|---|---|
| `blade` | The status: the settings as read, whether the mod may act here, and whether your blade is found |
| `blade test` | The self-test of the pure logic. Expected: `self-test: 27 passed, 0 failed` |
| `blade reload` | Reads `settings.lua` again |
| `blade probe` | The probe's status: each hook and how often it fired, the blade's values, your integrity, the states that are on |
| `blade probe names` | Writes the functions and properties of the blade, the melee ability, your health and more to `UE4SS.log`, by name and type. In a cycle only |

The probe's test commands each make one write or one call. They refuse without a blade, at the title, and in the Tower and a daily challenge.

| Command | Does |
|---|---|
| `blade probe cooldown <seconds>` | Sets the blade's base cooldown. The game's is 1 |
| `blade probe air <n>` | Sets the swings per jump. The game's is 1 |
| `blade probe hitstop on\|off` | Switches the freeze on each hit, for this blade |
| `blade probe interrupt on\|off` | Lets a second melee press end a swing once you can act again |
| `blade probe speed <factor>` | Plays each swing's animation that much faster, from the moment its hit window opens. 1 is off |
| `blade probe swing` | Starts one swing through the game's melee ability, with no press |
| `blade probe chain <n> [now]` | After your next press, cuts each swing when its hit window closes and starts the next, n times. With `now` it does so inside the game's own call instead of at the next tick |
| `blade probe repair on\|off` | Repairs your integrity to 0.99 inside each hit you take |
| `blade probe low` | Drops your integrity to 0.99 |
| `blade probe turn <degrees> [angle]` | Turns your character, narrows the blade's targeting to the angle (10° if left out), and starts one swing. Minus is left |
| `blade probe view <degrees>` | Turns your view |
| `blade probe give <item>` | Gives one melee item directly: `blade probe give emergency melee` |
| `blade probe enemies [range]` | Lists the enemies within the range (2,000 if left out) |
| `blade probe key` | Logs for 3 seconds whether your melee key is down |
| `blade probe notice` | Shows a short notice on screen |
| `blade probe reset` | Writes back every value the probe wrote, and switches its states off |

## Check 1

About fifteen minutes, in one launch, on a profile that has the sword. Type each line in the console, then do what follows it.

- **If the game crashes,** stop there: the last lines of `UE4SS.log` say what was being tried.
- **If you die,** the probe's values and states are gone with that character. Type the last command again.

1. **At the title.** Wait until `UE4SS.log` shows `[AtropianBlade] 0.1.0-probe loaded` (UE4SS takes about 2 minutes). Then:
   - `blade test`. Expected: `self-test: 27 passed, 0 failed`.
   - `blade`. Expected: the settings, then `allowed: no (no biome: the title, or between biomes; biome 0)`. The blade line may already say `found`: the title screen has a character with a blade.
2. **In a cycle, with the sword.**
   - `blade`. Expected: `allowed: yes`, with the biome's number, and `blade: found`.
   - `blade probe`. Expected: each hook `in`.
3. **Plain swings.** Swing three times at an enemy and three times at nothing. Then hold melee for two seconds.
4. **The names.** `blade probe names`.
5. **A swing with no press.** Facing an enemy: `blade probe swing`. Note whether your character swung.
6. **The killing hit.**
   - `blade probe low`, then let an enemy hit you until one more hit would kill you. `blade probe` shows your integrity.
   - `blade probe repair on`, then take that hit. A fall into a pit counts too: the game treats it as a hit of 0.7.
   - Note whether you lived. Then `blade probe repair off`.
7. **Cut and restart.**
   - `blade probe chain 6`, then press melee once at an enemy.
   - `blade probe`. Expected: `states on: none`. If a chain is still on, `blade probe reset`.
   - `blade probe chain 6 now`, then press melee once at an enemy.
   - `blade probe` again, with the same check.
8. **The blade's values.**
   - `blade probe speed 2`, then two swings. Then `blade probe speed 1`.
   - `blade probe hitstop off`, then two swings at an enemy. Then `blade probe hitstop on`.
   - `blade probe cooldown 0.25`, then four swings.
   - `blade probe cooldown 0` and `blade probe interrupt on`, then press melee as fast as you can for three seconds.
   - `blade probe air 3`, then jump and press melee as often as you can before you land. Then `blade probe interrupt off`.
9. **Aiming.**
   - With an enemy straight ahead and none to your right: `blade probe turn 90`.
   - `blade probe view 90`.
10. **Items, enemies, the key.**
   - `blade probe give emergency melee`.
   - `blade probe enemies`.
   - `blade probe key`, then press and hold melee.
11. **The notice, last,** because it is the likeliest to crash: `blade probe notice`.
12. `blade probe reset`, then quit.

**What to send back:** `UE4SS.log`, and six things you saw:
- whether you lived through the killing hit;
- whether the swings the probe started looked and hit like pressed ones;
- whether the cut swings of the chain still hit;
- where the turned swing and its lunge went;
- whether the camera followed the view's turn;
- whether the notice showed.

## What it changes

- **By itself, nothing.** Its hooks only write lines to `UE4SS.log`.
- **By your commands,** in memory only: the values of your current blade, the speed of a swing's animation while it plays, your character's and your view's direction, your integrity, and one item on you. It writes no file, no save and no flag.
- **It never writes a shared game object,** such as an attack or an animation that every blade uses, the Tower's and the daily challenge's included.
- **In the Tower and in a daily challenge** every probe command refuses, and what the probe wrote is put back when you enter either, and again before any swing there. So it is for the rest of the game session once a daily challenge has been started.
- **At the title** the probe refuses too: the game reads no biome there.
- **Kills are the game's own.** A kill with the blade counts in your profile as in any play. `blade probe give` uses the game's call that records nothing (read in code, RE-157).
- **A given item stays for that cycle,** as a collected one would. The game takes every item off you at the Tower's door and at the start of a daily challenge (read in code, RE-168). A debug route into the Tower, such as a biome switch from a mod, skips that door: don't take one in a cycle where you gave an item.

## Not known yet

Everything check 1 asks: whether UE4SS reaches these functions at all, whether a repair inside the game's damage event stops a killing hit, whether a cut swing can be restarted at once, and whether a swing follows the character's turn. The design's "In-game checks" has the full list.

## Changes

- **0.1.0-probe** (24 Dec 2026): the pure logic with its self-test, and the probe for check 1.
