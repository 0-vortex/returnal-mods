# SpeedrunKit 0.7.0: trait levels by weapon level (design, 24 Dec 2026)

Approved by the user on 24 Dec, to be built "on top of the existing version 0.6.0 and latest tower config". It was drafted before 0.6.0 as `DESIGN-0.6.0.md`; this is that design fitted to 0.6.0. What changed: its own `tower = true` is gone, because 0.6.0's Tower part does that job, and the set `tower` keeps the runners' picks.

## Intent

The runners want less trait RNG, so that a weapon is predictable, mostly in Tower runs (the user, 24 Dec). `trait_level = 0` becomes a mode of SpeedrunKit's own: every trait and alt-fire comes at the level speedrun.com's "Proficiency Requirements" table gives.

| Weapon level | Traits | Trait and alt-fire level |
|---|---|---|
| 0 to 4 | 1 | 1 |
| 5 to 9 | 2 | 1 |
| 10 to 14 | 2 | 2 |
| 15 to 19 | 3 | 2 |
| 20 to 24 | 3 | 3 |
| 25 and up | 4 | 3 |

These are the game's own gates (RE-064). In the game the level is only a cap: below it the game draws (levels 1 and 2 at 40% and 60%, or 1 to 3 at 20%, 30% and 50%), and the profile's unlocks cap it too. The number of traits is the game's already, except on a profile with missing unlocks, where a tier can come up empty or locked.

## Goals

- **G1.** `trait_level = 0`: every trait and alt-fire gets the table's level, whatever the profile has unlocked. The game never receives the 0. -1 and 1 to 3 work as before.
- **G2.** The weapon's level counts, as in the game's own cap: proficiency, plus 1 or 2 for an Improved pickup, plus 3 in a shop.
- **G3.** The set `tower` gets `trait_level = 0` and `disable_locked_traits = true`, on top of the runners' picks. The second line makes the number of traits hold on every profile. It is my addition, approved with the design; the runners' own `phase3` file has it false.
- **G4.** It shows: `srk_status` says how the level is chosen, and counts the rolls whose levels differ from the table; the log says which.

## Non-goals

- Which traits roll: a set's weapon rules do that already.
- Whether rules apply in the Tower, and the online check: 0.6.0's Tower part.
- Stat blocks, and the +1 or +2 of Improved pickups: they stay random.
- Alt-fires whose biome the profile hasn't entered: they still wait for it (RE-077).

## Anti-goals

- **A changed roll where 0.6.0 leaves rolls alone:** a daily challenge, the Tower online, or a set without a Tower part there.
- **A new fingerprint for `default`, `glitched` or `glitchless`.** Their files don't change.
- **A switch left set after a roll.**

## Approaches

| Approach | Decision |
|---|---|
| The game's own switch, set before the roll and corrected during it, once the game has settled the weapon's level | **Chosen** (my call, approved). Exact for every pickup, and nothing but the switch changes, as for 1 to 3 today. |
| Only before the roll, from the proficiency | Out. The game draws an Improved pickup's +1 or +2 inside the roll, so at proficiency 8 a +2 would come one level low. |
| Rewriting the levels after the roll | Out. It edits a live weapon, which co-op replicates and the firing scripts have already read. |

## How it works

1. **Before the roll** (the callback there is now), the switch `force_trait_level` gets the table's level for the proficiency of the player the weapon is for. In co-op that can be the guest (RE-P031).
2. **During the roll**, a new hook on `/Script/Returnal.ProficiencyComponent:GetSettings` reads the weapon's `WeaponProficiencyLevel` and sets the switch to that level when it differs. `FindTraits` calls this function after it has settled the weapon's level (`m 1913`) and again before each draw. The hook goes in only once a set with `trait_level = 0` is in use, so `glitchless`, `glitched` and `default` run without it. After a change to another set it stays until the game is restarted. Outside such a roll its callback returns at once.
3. **After the roll** (the callback there is now), the switch goes back to -1, as today. Each trait's level is compared with the table; a difference is logged and counted as a problem.

If the new hook doesn't fire, step 1's level stands: right for ordinary pickups, one low when an Improved or shop bonus crosses 10 or 20. Step 3 would show it.

## Known, and not known yet

- **Known since 0.6.0's test:** a hook on a native function catches a call from a Blueprint in this game (`RemoveGear`, called by the Tower's door; RESEARCH.md, R48).
- **Seen in game on 24 Dec** (RESEARCH.md, R54): the levels of the table, the hook during the roll and nothing locked. Not seen yet: an Improved pickup, and the fourth trait from weapon level 25.

## To check it

- **Outside the game:** `srk_tests`, and the real `main.lua` against a stand-in that rolls as the game's code was read.
- **In game**, offline, one launch, with a test copy of the set `tower` whose rules also apply in the main game (`only = false`), and MegaDebug's `md_spawn` for the pickups:
  1. `srk_proficiency 17`, a new cycle, then ordinary weapons (`md_spawn spitmaw`): weapon level 17, three traits and an alt-fire, all at level 2.
  2. In the same cycle, shop weapons (`md_spawn BionicShotgun_WithTraits_Shop`): weapon level 20, all at level 3. Only the hook during the roll can give that.
  3. `srk_use tower`, then the Tower: the first drops should have one trait at level 1, and `srk_status` should count 0 rolls that differ.
- **With the extended overlay on** during all of it, since it asks the player's proficiency component four times a second while the hook is in.
