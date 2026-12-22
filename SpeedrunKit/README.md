# SpeedrunKit

Speedrun tools for Returnal on PC, as one UE4SS mod. Version 0.1.0 does one thing: you decide which weapon traits and alt-fires can roll, in a rules file of your own.

**Status: built 23 Dec 2026, not tested in game yet.** It has been reviewed by reading and its tests traced by hand, but nothing has run. What it relies on is read in the game's code (see [RESEARCH.md](RESEARCH.md)). Nothing here is called working until it has been seen in game.

## What it does

- **How the game rolls a weapon.** Every weapon rolls its alt-fire and traits once, as soon as its pickup appears.
  - It gets one alt-fire, plus one trait per tier its weapon level reaches: tier 1 always, tier 2 from weapon level 5, tier 3 from 15, tier 4 from 25.
  - Each tier draws from a short list in the game's own table, weighted by each entry's chance.
- **What SpeedrunKit changes.** For the moment a weapon rolls, it writes your rules from `rules.lua` into that weapon's line of the table: a chance of 0 means that entry never rolls. Right after the roll, it puts the game's own chances back.
- **The game's own switches.** It sets them for each roll the same way, from the same file, and puts them back after:
  - no locked traits;
  - one fixed level for every trait;
  - locked traits that unlock after one kill.
- **The daily challenge and the Tower.** The table is never left edited. The daily challenge builds its loadout from the same table at moments of its own, so it never sees your rules. Rolls in a daily challenge or in the Tower are left alone. So is every roll after a daily challenge has been started in that game session, until you restart the game.
- **What it leaves alone.** It writes no files, saves or story flags.

## The baseline rules

`rules.lua` as shipped:

- **Traits:** every weapon keeps one trait per tier, so four at most, and no trait rolls by chance.
  - The picks are placeholders: the first trait of each tier as the game's table lists it. They are not recommendations.
  - Replace them with your own.
- **Locks and levels:** no trait comes locked, and every trait and alt-fire is level 1. Both are settings in the file.
- **Alt-fires:** they roll as the game rolls them. To change that, pick one alt-fire per weapon or a pool, or turn some alt-fires off everywhere.

## What you need

- Returnal on PC (written for the Steam version).
- UE4SS 4.0.0, set up for Returnal as in the [repo README](../README.md#set-up-ue4ss-for-returnal). Its bundled ConsoleEnablerMod gives you the console for the commands below.

## Install

1. Back up your save folder ([where it is](../README.md#save-folders)).
2. Copy the `SpeedrunKit` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`, the folder that holds `mods.txt`. The `enabled.txt` file inside makes UE4SS start it with the game.
3. Put Steam in offline mode, as for every mod here.
4. Launch the game. **Wait at the title screen** until `ue4ss/UE4SS.log`, or UE4SS's own console window, shows `[SpeedrunKit] SpeedrunKit 0.1.0 loaded` and `[SpeedrunKit] rules ready for the next rolls`.
   - UE4SS takes about 2 minutes.
   - `hook /Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer: true` may come then, or when you spawn.
   - In the game's console, `srk_status` tells you all of it.
   - Pickups roll as soon as they appear, so weapons that appeared before the hook was in rolled with the game's own chances.

To uninstall, delete the folder.

## Your rules

Edit `Mods/SpeedrunKit/rules.lua`. Then type `srk_apply` in the console, or restart the game. The new rules apply from the next roll. The file explains itself and lists every weapon's options per tier. In short:

```lua
weapons = {
    ["Tachyomatic Carbine"] = {
        tier1 = "Armor Piercing",                  -- only this
        tier2 = { "High Caliber", "Rising Pitch" }, -- only these, equally likely
        tier3 = { ["Leech Rounds"] = 1, ["Payload Rounds"] = 0.5 }, -- Payload Rounds half as likely
        -- tier4 left out: the game's own chances
        altfire = { "Killsight", "Blast Shell" },  -- an alt-fire pool, or one name
        never = { "Accelerated" },                 -- never, in whichever pool has it
    },
},
disabled_altfires = { "Proximity Mine" }, -- never, on any weapon
disable_locked_traits = true,             -- no trait comes locked
trait_level = 1,                          -- every trait and alt-fire at this level, 1 to 3; -1 for the game's rules
one_kill_level_up = false,                -- a locked trait unlocks after one kill
```

- **Names:**
  - Weapons and traits go by their in-game names, without regard to case or spaces. The game's internal names work too.
  - A trait's name is the one it has on that weapon: the same trait can be called something else on another weapon.
- **Mistakes:**
  - Names that are not in the pool are ignored, and `srk_status` shows a warning.
  - If none of a pool's names match, that pool keeps the game's chances.
  - Unknown keys, such as a misspelt `tier1` or `weapons`, are reported the same way.
- **Unlearned traits:** with `disable_locked_traits = false`, a trait your profile hasn't unlocked can only come as the weapon's one locked trait. A tier whose only allowed trait isn't unlocked may then give nothing.

## Commands

Type these in the console.

| Command | Does |
|---|---|
| `srk_status` | Shows the rules file, whether the roll hook is in, whether you are in a daily challenge or the Tower, and what each weapon's roll will use (with how many traits it can roll). It also counts what the rolls since start-up did, and checks that between rolls the table holds the game's own chances. |
| `srk_apply` | Reads `rules.lua` again. The rules apply from the next roll. |
| `srk_off` | The game's own rolls, until `srk_apply` or a restart. Your file is kept. |
| `srk_weapons` | Lists every weapon that exists right now, in your hand and on pickups, with its alt-fire, traits, levels and locks. |
| `srk_selftest` | Runs the tests of the rules logic. |

## Testing 0.1.0

One change at a time, from a backed-up save, with Steam offline. Before you start, make sure no other test is set up in the save folder, the game folder or the Steam launch options.

| Test | Do | Expected |
|---|---|---|
| T0 | `srk_selftest` | `self-test: N passed, 0 failed` |
| T1 | In a cycle: `srk_off`, then `srk_status` and `srk_weapons` | `srk_status` shows "roll hook: registered", "challenge mode false, challenge active false", "field names from RE-073, confirmed by the game", the switches reported as false, -1 and false, and "between rolls the table holds the game's own chances". `srk_weapons` shows your weapon as the game's weapon screen does. |
| T2 | `srk_apply`, then go on until new weapon pickups appear; then `srk_status` and `srk_weapons` | `UE4SS.log` has a `rolled …` line for each new pickup. Each one carries only the baseline picks for the tiers its weapon level reaches, unlocked and at level 1, with any alt-fire from the pool. `srk_status` counts those rolls "with the rules", shows "4 possible traits" for each weapon, and still says the table holds the game's own chances between rolls. |
| T3 | Change one pick in `rules.lua`, `srk_apply`, then wait for new pickups | New pickups of that weapon carry the new pick. |

Report what the commands print, including any warning.

## Limits and what is not known yet

- **Not checked in game:**
  - the roll hook, and whether the callback before it runs before the roll;
  - the table's member names;
  - the calls that set the switches;
  - the daily-challenge and Tower checks.

  T1 and T2 check most of them. The daily-challenge check is not tested: until it is, type `srk_off` before a daily challenge, to be sure.
- **What keeps its traits:** a pickup that already exists, and a weapon restored from a suspended cycle (it is rebuilt from the save, not rolled). Whether pickups in a resumed room roll again is not known.
- **The switches apply to every weapon your rules apply to,** including weapons whose pools your rules leave out.
- **`one_kill_level_up` may do nothing.** It is set only for the instant of a roll. If the game reads it again at each kill, it has no effect. Off in the baseline; untested.
- **Rolls left alone when something can't be checked:** if the challenge mode or the biome can't be read, the roll is left alone and `srk_status` counts it as "unchecked".
- **A pool where every chance is 0** gives no trait in that tier, or no alt-fire. It is applied, with a warning.
- **Other things that still roll:** stat blocks, and the weapon-level bonus of improved and shop weapons.

## For developers

The rules logic is in `Scripts/srk_core.lua`, with no UE4SS calls. Its tests are in `Scripts/srk_tests.lua`. With any Lua 5.4, run them from this folder:

```bash
lua -e 'package.path="Scripts/?.lua;"..package.path; local p,f=require("srk_tests")(require("srk_core"), print, dofile("rules.lua")); print(p.." passed, "..f.." failed"); os.exit(f==0 and 0 or 1)'
```

That command also checks the baseline in `rules.lua`. `srk_selftest` in game does not, since your file may differ.
