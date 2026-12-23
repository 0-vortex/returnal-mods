# SpeedrunKit 0.2.0: fixed layouts (design, 23 Dec 2026, not built)

## Intent

Speedrunners want the same rooms in biomes 1 to 6 on every run, so a route can be learned and runs compared. The user's words (23 Dec): "one fixed set of layouts, configurable for each biome, ideally". Only the rooms must repeat (R13).

SpeedrunKit runs are to sit in a new "Modded" category, with glitched and glitchless variants like the game's other categories, at least at first (R14). So layouts follow the weapon feature's pattern: the `glitched` and `glitchless` rules sets each carry their own seed set.

The facts behind every decision below are in [RESEARCH.md](RESEARCH.md), "Predictable layouts for biomes 1 to 6", and in RE-079 to RE-083 of the editor's reverse-engineering README. This file decides how 0.2.0 uses them.

## Goals

- **G1.** With a seed set on, every load of biomes 1 to 6 gets the layout the set names. This holds on a fresh save, on a prepared full-unlock save (R3), and in the cycles after a death.
- **G2.** The `glitched` and `glitchless` rules sets each carry a seed set, and a runner changes any biome's layout by writing one seed in it. `default` has none, so it still changes nothing.
- **G3.** The runner can see which layout each biome will get, and the log says which layout each load got and why.
- **G4.** One switch picks a category variant, weapons and layouts together: `rules = "…"` in `settings.lua`, or `srk_use NAME`.

## Non-goals

- A room's dressing (hazards, props), enemies, loot and drops. They are drawn with `rand()` as each room loads (RE-082), and stay random.
- The Tower, the daily challenge, the Nightmare and house sequences, and maps opened directly.
- Layouts the game doesn't ship (RE-044, RE-050).
- PS5. Seeding through `Engine.ini` or launch options.

## Anti-goals: a failure even if the layouts repeat

- **Any change to the profile.** If a forced seed isn't in the story state's folder, the game strips that biome's story flags from the profile while `HMQ.LevelGenFlagFallback` is on (RE-083).
- **A forced seed in a daily challenge or the Tower.** In a challenge it would be searched for in the `Challenge` folder (RE-081).
- **A random layout the runner doesn't know about.** Every load is logged as forced, default, random or resumed.
- **A hung load.** The mod never forces a seed that isn't in the current folder.

## Constraints

- UE4SS 4.0.0 Lua, as in 0.1.0. Only reflected functions and properties, with the exact names RE-079 and RE-081 give.
- The Steam version as shipped. The table of layouts comes from the game's 2,379 layout files. A game update could change them, so the generated table records its inputs' SHA-256.
- 0.1.0's rules still apply: challenges and the Tower are left alone, nothing is written to disk, and settings are read at start-up and on a set switch.

## Approaches (decided)

| Approach | Decision |
|---|---|
| **The game's forced seed, set by the mod just before each biome load, with the fallback off** (RESEARCH.md route 1) | **Chosen.** It is the game's own mechanism, confirmed in all six biomes (F2, F3) and mid-cycle (D2). |
| The resume hand-over of an exact file (route 5) | Out: not reachable from Lua (RE-080). |
| `HMQ.ForceIdenticalLevelGen` (route 7) | Rejected: one layout per biome, no choice, and it ignores the story state (RE-081). |
| An `Engine.ini` line or the console by hand (routes 2, 3) | Rejected for runs: one biome per launch, or error-prone, and they carry the fallback hazard (RE-083). The README warns about them. |
| **Seed sets inside the rules sets**, one per category variant | **Chosen** (the user, 23 Dec). It is the weapon feature's pattern, and the Modded category's glitched and glitchless variants each get their layouts with their weapon rules. |
| A separate `seeds` setting, so any seed set goes with any rules | Rejected by the user (23 Dec): it doesn't follow the weapon feature's pattern. |
| **A runner gives only seeds; the mod finds each seed's story state in its table** | **Chosen** (my call). Each seed lives in exactly one folder of its biome; one Overgrown Ruins seed lives in two, and works in both. So runners never write folder names. |

## How it works

### Seed sets, inside the rules sets

- A rules set gets an optional `seeds` table. `rules/glitched.lua` and `rules/glitchless.lua` ship with one, and `rules/default.lua` has none.
- A rules set without `seeds` forces no layout, so a runner's own 0.1.0 rules files keep working.
- There is no separate switch. `settings.lua`'s `rules = "…"` and `srk_use NAME` pick the weapons and the layouts together.
- `rules/template.lua` explains the `seeds` options, commented out like the rest.
- A `seeds` table, as it sits in a rules set:

  ```lua
  seeds = {
    ["Overgrown Ruins"]  = 1011824799,
    ["Crimson Wastes"]   = 2513707001,
    ["Derelict Citadel"] = 1890367152,
    ["Echoing Ruins"]    = 11503626,
    ["Fractured Wastes"] = 1108192972,
    ["Abyssal Scar"]     = 116114111,
    others = "default",
  },
  ```

  - A biome's value is a seed, or a list of seeds: one per story state, for example a fresh save's first visit and a full-unlock save's state.
  - `others` covers every story state without a listed seed: `"default"` (the table's pick for that state, the shipped value) or `"random"` (the game's own draw).
  - Biome keys are the in-game names, matched loosely like 0.1.0's weapon names. The internal names (`AlienForest`, `CrimsonDesert`, `Citadel`, `Swamp`, `IceComplex`, `UnderwaterRuins`) work too.
  - At load, a warning names every seed that is in no folder of its biome (it is ignored), every key that is not a biome or `others`, and a biome given two seeds of the same folder (the first wins).
- **The defaults** are one rule, used for both shipped seed sets and for every folder's default (my call). `glitched` and `glitchless` start with the same six seeds. The runners can make them differ, for example where a glitch route suits another layout better. The rule: the shortest route in the table (`route_m`, the walk to the boss, or along the first-visit route the seed sheet uses for the Citadel and the Scar). Fractured Wastes has no boss, so there it's the most max-HP pickups, then the most health. Ties go to the lowest seed. In the first-visit folders the rule gives:

  | Biome | Seed | Layout | Route | Status |
  |---|---|---|---|---|
  | Overgrown Ruins | `1011824799` | `x2x/2055692206` #19 | 21 rooms, 2,611 m | `confirmed in game` (F3) |
  | Crimson Wastes | `2513707001` | `xx0/1389721195` #81 | 19 rooms, 2,219 m | `confirmed in game` (F2) |
  | Derelict Citadel | `1890367152` | `1270383722` #54 | 14 rooms, 2,775 m, via the climb and the teleport | untested |
  | Echoing Ruins | `11503626` | `x20/3941070822` #26 | 12 rooms, 1,488 m | untested |
  | Fractured Wastes | `1108192972` | `10/1448409657` #5 | no boss; 11 max-HP, 37 health | untested |
  | Abyssal Scar | `116114111` | `x/3588142762` #125 | 16 rooms, 3,589 m, via the Eye of Truth platform | untested |

### The layout table: `Scripts/srk_layouts.lua` (generated)

- It covers the story-state folders of the six generators: `AlienForest`, `CrimsonDesert_TE`, `Citadel`, `Swamp`, `IceComplex`, `UnderwaterRuins`. Each generator's `Challenge` folder (600 layouts) is left out, since the mod never forces a seed in a challenge. That is 295,659 layouts in 99 folders.
- Per generator: the folder's flag names in order, from the reflected `<Biome>LevelGenInfo` structs (RE-047, RE-081). Per folder: the default seed, and every seed as one sorted string of fixed-width hex, searched by halving. That is about 2.4 MB.
- `tools/make-layouts.py` writes it from the editor's decoded catalog (`catalog-shipped.tsv`, 327,172 layouts) and the reflected structs (`levelgen-structs.json`). Both are in `returnal-save-editor/.claude/tmp/2026-12-21-layouts/`. The script also prints the rule's picks for the shipped seed sets, and records the inputs' SHA-256 and the date.
- The mod loads the table once, and only when the active rules set has `seeds`.

### At each biome load

1. **`OnBiomeChanged`.** A `RegisterHook` on `/Script/Returnal.TouristGameState:OnBiomeChanged`, whose one parameter is the `EBiome` (RE-079).
   - `NoBiome` (0) is sent when a biome is left; ignore it.
   - If the biome is not one of the six, or a challenge is on (0.1.0's checks), set the forced seed to 0.
2. **The generator's construction.** `NotifyOnNewObject` on `/Script/Returnal.LevelGenBaseActor`, the latest moment a mod can catch (RE-079).
   - The class name gives the biome: `BP_AngenLevelGen_<Biome>_C`, with `_TE_C` for Crimson Wastes. Any other class, a challenge, or the Tower: set the seed to 0 and stop.
   - Read the flags: `/Script/Returnal.TouristGameplayStatics:GetSaveGame(WorldContext)` → `GameState.GameplayFlags` (RE-081). Not `TouristGameState:GetLevelGenParameters()`, a copy that can be stale.
   - Build the folder: one digit per flag name in the table's order, 1 when the name is in the flags.
   - Pick the seed. First the set's seed for this biome whose folder is this one. Otherwise, with `others = "default"`, the folder's default. Otherwise none. A folder the table doesn't know also gets none, with a log line.
   - **With a seed:** run `HMQ.LevelGenFlagFallback 0` first, then `HMQ.LevelGenCacheForcedSeed <seed>`, with `KismetSystemLibrary:ExecuteConsoleCommand`, the way `srk_spawn` runs `SpawnActor`. Then read the fallback back with `KismetSystemLibrary:GetConsoleVariableIntValue`. If it isn't 0, set the seed back to 0 and log that this load is random.
   - **Without a seed:** run `HMQ.LevelGenCacheForcedSeed 0`.
3. **After the load.** Check `LevelGenCache:GetLastLoadStatus()` (what LayoutCheck's `biome_cache` reads) every 0.5 s, for up to 60 s, until it differs from its value at step 2.
   - Log one line: the biome, the folder, the variant, the seed, and one of: forced, default, random, or "different from the forced seed". The last is normal for a resumed cycle, which keeps its own layout (RE-004). An `Error-…` status is logged loudly.
   - Then set the seed to 0 and the fallback to 1, so a load the mod didn't decide never sees a leftover seed.
4. `srk_off`, `srk_use` and a game exit leave both variables at 0 and 1.

### Commands

- `srk_status` gains, for each biome, the folder of the current flags and the seed it would get, with its source: set, default, random, or no table entry.
- `srk_use NAME` switches the layouts along with the weapons. There is no new command.

### Tests

- **Pure** (`srk_core` or a new `srk_seeds` module, run by `srk_selftest`):
  - the folder from flags, including missing and extra flags;
  - the hex search: the first seed, the last, one missing, and empty input;
  - seed-set checks: names, typos, lists, `others`, and the warnings above;
  - the pick in each case: set, default, random, unknown folder.
- **The generator** checks itself:
  - every default is in its folder, and every shipped seed is in its biome's first-visit folder;
  - the per-biome layout counts match the catalog without its `Challenge` folders (88,959 for Overgrown Ruins, and so on).
- **In game, on a copy of a profile** in `Saved_SRKTest`. A miss could change the profile it runs on (RE-083), so the backup rule applies.
  - T1: a fresh save with `rules = "glitchless"`. Overgrown Ruins loads `1011824799`, per the log and `biome_cache`.
  - T2: through the door into Crimson Wastes, which loads `2513707001`.
  - T3: a death. The new cycle's Overgrown Ruins gets its new folder's default, and the log names that folder.
  - T4: `-BootBiome=` for the other four biomes. Each loads its shipped seed.
  - T5: `rules = "default"`. The variables are untouched and the layouts are random. Then `srk_use glitched`: the next load gets the glitched seed.
  - T6: after the runs, the profile has no story flag removed. Compare `GameplayFlags` before and after with the editor.
  - The challenge check stays a code reading: with Steam offline, a daily challenge can't start.

### Release

- Version 0.2.0. The Nexus zip leaves out `RESEARCH.md`, `DESIGN-0.2.0.md` and `tools/`.
- The README gets a "Fixed layouts" section. It covers:
  - that `glitched` and `glitchless` fix the layouts and `default` doesn't;
  - changing one biome's seed in a rules set;
  - what stays random: dressing, enemies and loot;
  - a warning not to also put a forced seed in `Engine.ini`.

## Left to the builder

The module split, the log wording, the exact delay loop, the table's encoding if a faster-loading form exists, and how loosely biome names match (follow 0.1.0).

## To settle in the first test

- That `NotifyOnNewObject` on `LevelGenBaseActor` fires for the Blueprint generators. The UE4SS docs say "Inheritance is taken into account" (`read in code`, the docs).
- Whether `HMQ.LevelGenFlagFallback` can be set from the console in this build. The read-back exists: the game's own `WBP_BootMenu` calls `GetConsoleVariableIntValue` (`read in code`). If the fallback can't be set to 0, no seed is forced.
- Whether a flag can change between the generator's construction and `KickoffGeneration`. The doors that work (`BP_BiomeEnterTrigger`) write no flags (layout-newgame §D). With the fallback off, a wrong guess only fails that load (RE-083), and the after-load check reports it.

## Review

A fresh reader checked this design against the catalog and the research on 23 Dec: nothing important left. It re-ran the default rule over the catalog and got the six seeds above. Its one note, leaving out the `Challenge` folders, is in.

Revised the same day after the user's answer (R14): the seed sets moved into the rules sets, and the separate `seeds` setting and the `srk_seeds` command are gone.
