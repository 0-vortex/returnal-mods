# SpeedrunKit 0.3.0: the on-screen overlay (design, 23 Dec 2026, not built)

## Intent

Runners want everything they now check in the console on screen, like a performance HUD (R15). F6 cycles none, minimal and extended. The user cares about the result and its performance, not the method.

The facts behind the decisions are in [RESEARCH.md](RESEARCH.md), "On-screen overlay", and in RE-101 to RE-104 of the editor's reverse-engineering README.

## Goals

- **G1.** Sixteen lines (below). **Minimal** shows lines 1, 2, 4 and 12; **extended** shows all sixteen (the user, 23 Dec).
- **G2.** F6 cycles none → minimal → extended → none. Each change shows a short game notice, such as "SpeedrunKit overlay: minimal".
- **G3.** No cost you can feel. While the overlay is off, only two light hooks run, and they only store a line: the last layout load and the last roll. While it is on, the values refresh a few times a second and the text is set only when it changed.
- **G4.** The game's own UI draws it, over the game, in a monospaced font, readable in a recording.
- **G5.** Settings in `settings.lua`: the key, the mode at start-up, the corner, the font size, and the refresh rate.

## Non-goals

- An official timer, an autosplitter, or a link to LiveSplit. Line 12 is SpeedrunKit's own clock.
- Changing the game's HUD, or anything it shows.
- Choosing lines one by one: the two sets are fixed (my call, YAGNI).

## Anti-goals

- **Taking input.** The widget is HitTestInvisible: mouse and keys go to the game.
- **A lost frame.** No per-frame Lua. Everything runs on the refresh timer, and nothing at all with the overlay off.
- **A crash or an error where there is no player:** at the title, in menus and in cinematics. A value that can't be read shows `-`.
- **Changing the game.** The overlay only reads, apart from adding its own widget.
- **Writing more than the timer's state.** The only file SpeedrunKit writes is `Mods/SpeedrunKit/state/timer.lua`, and only at a fresh cycle and at each split: never on a timer, and never a save or a story flag.

## Constraints

- UE4SS 4.0.0 Lua, as in 0.1.0 and 0.2.0. Only reflected functions, with the names RE-101 to RE-104 give.
- No Lua runtime here and no third-party installs. The pure checks run in game through `srk_selftest`.
- The overlay works with any rules set, `default` included, and in daily challenges and the Tower too, since it only reads.

## Approaches (decided)

| Approach | Decision |
|---|---|
| **A game text widget on the viewport:** `WBP_BorderHeadingText_C`, one TextBlock | **Chosen.** The game's own UI draws it, and it is cheap: the text changes a few times a second at most (RE-101). |
| UE4SS's ImGui | Out. It is a separate window, open only to C++ mods (the UE4SS docs). |
| Text on the HUD canvas | Out. Nothing reflected runs while the canvas is valid (RE-101). |
| `PrintString` and on-screen debug messages | Out. Both are an empty function in this build (RE-101). |
| A widget tree built at run time | Not needed while the game's widget works. It is the fallback (`hypothesis`). |

## The lines

| # | Line | From | Refresh |
|---|---|---|---|
| 1 | `SpeedrunKit 0.3.0 · glitchless · 3fa9c1`: version, rules set, and the first six hex digits of an FNV-1a hash of the rules file's bytes | the file, read once per set switch | on a set switch |
| 2 | State: `rules on`, `rules off`, or `left to the game (daily challenge)` or `(Tower)` | 0.1.0's checks | fast |
| 3 | Warnings: rules and seeds, counted | `State.warnings`, `Layout.warnings` | on a set switch |
| 4 | This biome's layout: folder, variant and seed of the last load, whatever the set, and its source: forced, default, random, or the game's own | a read-only hook on `TouristHUD:BiomeStateChanged` (RE-104) reads `GetLastLoadStatus` when the biome is Running; the source comes from 0.2.0's watch when it decided that load | on each load |
| 5 | The seed each of the six biomes would get in the current story state | `ReadFlags` and `Seeds.Pick` | slow |
| 6 | The last biome's load time, from `OnBiomeChanged` into that biome to its Running state | the same two hooks, for every load | on each load |
| 7 | The weapon in hand: name, level, alt-fire, tier 1 to 4 traits with their locks | `DescribeWeapon`, for the weapon the player holds | slow |
| 8 | The last pickup rolled, whatever the rules did: weapon, level, traits, tagged rules, the game's own, or left alone (challenge, Tower) | `AfterRoll`, which then describes every roll, read-only | on each roll |
| 9 | Weapon level L, the next tier at 5, 15 or 25, and the levels of the next pickups: L, Improved L+1 or L+2, shop L+3, up to the maximum | `ProficiencyComponent:GetLevel()`, `GetMaxLevel()` (RE-103, RE-064) | fast |
| 10 | Integrity now and max, and Obolites | `HealthComponent:GetHealth()`, `GetMaxHealth()`, `Inventory:GetMoney()` (RE-103) | fast |
| 11 | The room: its index and name | `GetLocalPlayerRoomIndex`, `GetRoomNameByIndex` (RE-103) | fast |
| 12 | Run timer, real time since the cycle started, and the last biome split (the biome and its time). It keeps counting across Suspend Cycle and a relaunch, the time the game was closed included (the user, 23 Dec) | a wall clock in milliseconds, anchored at a fresh `GameplayStarted`, with a split at each `OnBiomeChanged` into one of the six. The anchor and the splits are saved to `state/timer.lua` | fast |
| 13 | The game's cycle time, as `HH:MM:SS.t` | `GetGameplayTime` (RE-102) | fast |
| 14 | FPS, averaged over the last refresh | the frame time between refreshes (to settle in game) | fast |
| 15 | Deaths this session and in the profile, cycles this session, layout loads (all of them), rolls applied | a hook on `MulticastRecordLastCharacterDeath`, `GetPlayerDeathCount(…, 0)`, fresh `GameplayStarted` calls, the load hook of line 4, and 0.2.0's counters | fast |
| 16 | Hooks registered (roll, challenge, biome, generator, overlay) and the problem count | the `…HookDone` flags | slow |

- **Fast** is every refresh (250 ms by default). **Slow** is every fourth refresh.
- The grouping in extended mode is the table's: run and rules, layouts, weapons, player, timing, session.

## How it works

- **The widget.** When a mode other than none is first needed, and the class is loaded, the mod:
  1. creates one widget with `WidgetBlueprintLibrary:Create(World, class, PlayerController)`;
  2. adds it with `AddToViewport` at a high Z order;
  3. places it in the configured corner with a 16-pixel margin (`SetPositionInViewport`, `SetAlignmentInViewport`);
  4. makes it `HitTestInvisible`;
  5. sets the font: `SourceCodePro-SemiBold_Font`, size 14, with a 1-pixel black shadow at 80%.
  - The class is looked up with `StaticFindObject`, never loaded on purpose: it loads with the HUD.
  - Each refresh checks the widget is still valid. A biome load or a restart can remove it from the viewport, and then the next refresh makes a new one.
- **The text.** One string, the lines joined with line breaks, through `SetText(FText(…))`, and only when it differs from the last one. If a TextBlock shows only the first line (`hypothesis`), the fallback is one widget per line, stacked.
- **The loop.** `ExecuteWithDelay(refresh_ms)` then `ExecuteInGameThread`, the pattern 0.2.0's watch uses. It runs only while the mode isn't none.
- **The key.** `RegisterKeyBind(Key[settings.overlay.key])` cycles the mode on the game thread, then shows `HUDShowOverlayNotification` for 1.5 s. With none, the widget is removed from its parent and the loop stops.
- **The run timer.**
  - **The clock:** wall time in milliseconds from `KismetMathLibrary:UtcNow()`, through `ToUnixTimestamp` plus `GetMillisecond`. If those don't read in game, it falls back to `os.time()`, in whole seconds.
  - **A fresh cycle,** a `GameplayStarted` with `GetGameplayTime` under 1 s, sets the start to now, clears the splits, and writes `state/timer.lua`.
  - **Each `OnBiomeChanged` into one of the six** adds a split, the biome and its time since the start, and writes the file.
  - **Any other `GameplayStarted`** (a resume, a continued cycle, or the first one after a relaunch) keeps the start from the file. So the timer goes on across Suspend Cycle and a relaunch, the time the game was closed included.
  - **The file** is a Lua table, written with `io.open`. A missing or unreadable file means no start: the timer shows `-` until the next fresh cycle.
- **Values that can't be read** show `-`, and never stop the loop: every read is in `pcall`.
- **Settings:**

  ```lua
  overlay = {
      key = "F6",          -- cycles none, minimal, extended
      start = "none",      -- the mode at start-up
      corner = "top-left", -- or top-right, bottom-left, bottom-right
      size = 14,           -- font size
      refresh_ms = 250,
  },
  ```

  A missing or wrong value gets its default, with a warning in `srk_status`.

- **Every load, not only forced ones** (my call, after the builder check). Lines 4, 6, 8 and 15 read hooks that run for every biome load and every roll, so they never go blank on `default`, and are never stale after the Tower or a daily challenge. 0.2.0's tested watch is unchanged: it only adds the source of the loads it decided.

## Module split

- `Scripts/srk_overlay.lua`, pure:
  - the mode cycle;
  - the time format;
  - the FNV-1a fingerprint;
  - the tier thresholds and the next-pickup levels;
  - the composition of minimal and extended from a snapshot table of values, `-` for each missing one.
- `main.lua`: reading the values into the snapshot, the widget, the loop, the key, and the hooks for deaths and cycles.

## Tests

- **Pure** (`srk_tests`, in game), with exact strings:
  - the mode cycle;
  - times: 0, 59.95 s, 3,600 s, and over a day;
  - the fingerprint of a fixed string (a known FNV-1a vector);
  - the thresholds at levels 0, 4, 5, 14, 15, 25 and the maximum;
  - minimal and extended from a full snapshot, from an empty one (all `-`), and with a missing player;
  - the timer: its state file written and read back, a fresh cycle resetting it, a resume keeping it, and the time across a gap.
- **In game,** on the test profile:
  - T1: F6 cycles none, minimal, extended, none, and the notice shows each time.
  - T2: minimal shows lines 1, 2, 4 and 12, and extended shows all sixteen.
  - T3: the values move: integrity on damage, the room on a door, the timer and FPS all the time.
  - T4: the overlay survives a biome change, a death, and a resume. After Suspend Cycle, a wait, and a relaunch, the run timer has gone on by the time the game was closed, and line 13 has not.
  - T5: it takes no input: aim, shoot, menus.
  - T6: the FPS line with the overlay on is the same as the game's own FPS reading with it off, within noise.

## To settle in the first test

- Line breaks within one TextBlock, or the one-widget-per-line fallback.
- `os.clock()` keeps wall time under CrossOver, as the Windows C runtime's `clock()` does (`hypothesis`).
- `Inventory:GetMoney()` is Obolites.
- Whether `GetGameplayTime` runs on in the pause menu.
- Room names: `GetRoomNameByIndex` gives readable names.
- The FPS source: the frame time between refreshes.
- `io.open` is available, for reading the fingerprint and for writing `state/timer.lua`. Without it, the fingerprint hashes the rules table, normalized, and the timer can't survive a relaunch: it then starts over, labeled "since relaunch".
- The millisecond wall clock: `UtcNow`, `ToUnixTimestamp` and `GetMillisecond`, read from Lua.

## Release

- Version 0.3.0. The README gets an "Overlay" section, with the official fingerprints of `glitched` and `glitchless` so a moderator can compare.
- The README and the Nexus page stop saying SpeedrunKit writes no files: it writes `state/timer.lua`, and nothing else.
- The Nexus page is updated as for 0.2.0.
