# SpeedrunKit: research

SpeedrunKit is meant to be one mod with everything Returnal speedrunners need. Their first request: lower the chance of bad weapon traits, or make chosen weapons always spawn with chosen traits. This file says what the game allows, and which route needs the least change.

Every claim has a status:
- `hypothesis`: not checked.
- `read in code`: read in the game's code, assets or the save files it wrote, but not tried in play.
- `confirmed in game`: the user saw it in game.

`RE-…` ids point to [`research/reverse-engineering/README.md`](https://github.com/0-vortex/returnal-save-editor/blob/main/research/reverse-engineering/README.md) in returnal-save-editor.

## Requirements (the user, 22 Dec 2026)

| | Question | Answer |
|---|---|---|
| R1 | Platforms | PC only |
| R2 | Must every runner in a race have the same rules? | No: each runner picks their own |
| R3 | Which save does a race start from? | A fresh save, a prepared full-unlock save, or both |
| R4 | Should a bad trait never appear, or appear less often? | Never, or a per-trait choice in the runner's rules (never or a rate), whichever the routes allow |
| R5 | Which traits are bad, for each weapon? | asked, waiting |
| R6 | Which weapon-and-trait combinations should be forceable? | asked, waiting |

What follows from the answers:
- **R1:** a UE4SS mod is acceptable for every runner. No PS5 route is needed.
- **R2:** the rules are per runner. "Reproducible" here means one runner's rules file gives the same result in every session and on every machine. Runners can share a file, but they don't have to.
- **R3:** a profile edit can only help from a prepared save, because a fresh profile has no trait progress at all (below). The fresh-save case needs a route that works while the game runs.

## What the saves hold

Read with the editor's parser from the user's saves (`returnal-save-editor/saves/`):

- **Trait progress** (`read in code`, from the saves). The profile (`SaveProfile.sav`) has `WeaponTraitsProgress`: for each weapon, a list of trait names, each with `UnlockedLevel` (0–3) and `NextLevelProgress` (0–1).
  - The fresh baseline has none.
  - The story-complete save has 10 weapons with 6 to 10 traits each.
  - Four of its entries are named `None`; what they are is open.
- **The carried weapon** (`read in code`, from the saves). A suspended cycle (`SaveProfile.susres.sav`) stores the weapon's class, `WeaponLevel`, `StatBlocks`, and its traits as `{Type, Slot, Level, UnlockGoal, UnlockProgress}`.
  - `Type` is a number, not a name.
  - `Slot` is 0 for always unlocked, 1 for a trait that kills unlock ("Grindable"), and 2 for the alt-fire (`read in code`, RE-063).
- **A locked trait is unlocked by kills** (`hypothesis`, from two saves). On a fresh profile, the pistol carried slot-1 trait `Type 2` with `UnlockGoal 15, UnlockProgress 6`, while the profile showed `Ricochet` at level 0 and 40% (6/15). After the unlock, the goal was 0 and `Ricochet` was at level 1.

## How the game picks a weapon's traits

**Known:**
- **The roll is Blueprint code**, not native (`read in code`, RE-063). It lives in `BP_PlayerWeaponWithTraits`, `BPL_PlayerWeaponUtils` and `BPC_PlayerWeaponProgressManager`, and it reads the per-weapon pools and weights from `GunTraitSpawnDataTable` and `AltFireDataTable`.
- **There are three trait switches** (`read in code`, RE-060). They are "tweakables", the game's own settings, and none is set in the shipped game:
  - `tourist__weapons__traits__disable_locked_traits` (default false)
  - `…__force_trait_level` (default -1)
  - `…__one_kill_level_up` (default false)

  What each does to a roll is a `hypothesis` from its name, because the Blueprints that read them are not unpacked yet.
- **A tweakable can be set two ways** (`read in code`, RE-061):
  - a call to the static `HMQTweakableBlueprintLibrary.SetTweakableValueBool/Int`, which a UE4SS Lua mod can make;
  - an entry in `RawData/Tweakables.xml`, which needs a patch pak.
- **No cheat or console variable sets traits or their odds** (`read in code`, RE-060).
- **The developers' weapon spawner** (`read in code`, RE-062) queues a weapon's traits on a game-state component, `BPC_DebugWeaponSpawner`: `Clear()`, then `AddTrait(Type, Level, Slot)` for the alt-fire and up to four traits. It then equips the weapon class (`TouristGameplayStatics.PlayerCollectActorOfClass`) or spawns its pickup.
  - Lua can call all of these.
  - Not read: whether only the next weapon takes the queued traits, or every weapon after it.

**Blocked:** all of this waits on unpacking `Gameplay/PlayerWeapons/`, which the reverse-engineering session has asked the user to approve.
- the roll's steps;
- the trait names behind `Type`;
- the pools and weights;
- how the profile limits a roll;
- where a mod could hook in;
- the random source (whether a fixed seed would make drops repeat).

## Routes, least change first

| Route | Never or less often (R4) | Force a weapon's traits (R6) | Fresh save | Prepared save | Reproducible | Status |
|---|---|---|---|---|---|---|
| **1. Save edit:** unlearn bad traits in `WeaponTraitsProgress` | Only if an unlearned trait can't roll unlocked. It may still roll locked. | No: the profile has no per-drop data. A suspended cycle's carried weapon can be edited, but that is one weapon, at resume. | No (nothing to unlearn) | Yes | Yes: the save is a file | `hypothesis` (the profile's effect on the roll is blocked) |
| **2. The game's switches**, set by a few Lua lines | Not on their own. With route 1 and `disable_locked_traits`, unlearned bad traits might never roll. | No. `force_trait_level` might fix trait levels. | Partly (`disable_locked_traits`) | Partly | Yes: fixed values | `read in code` (they exist); their effect is a `hypothesis` |
| **3. A small Lua mod** that hooks the roll and rerolls or rewrites traits by the runner's rules | Yes: never or a rate, per trait | Yes, for every drop of a chosen weapon. The developer spawner gives one on demand. | Yes | Yes | The rules, yes. The same drops only if the random source can be fixed (blocked). | `hypothesis` (the hook points are blocked) |
| **4. A pak edit** of `GunTraitSpawnDataTable` weights | Yes: weight 0, or lower | No | Yes | Yes | Yes, but it redistributes game data, needs a pak per runner's rules, and a rebuild after each game update | `hypothesis` |

**Recommendation** (`hypothesis` until the unpack is read):
- Route 3 is the only one that covers R3, R4 and R6 together.
- Routes 1 and 2 are worth testing first, because they need no hook. If an unlearned trait cannot roll while locked traits are switched off, a prepared save gets "never" with no mod logic beyond one switch.
- Route 4 is not needed for anything route 3 can do.

## Proposed first prototype (not built)

**SpeedrunKit 0.1.0: the game's own trait switches.**
- **What it is:** one UE4SS Lua mod.
- **What it does:** it sets the three trait switches from a short rules file once the game is ready. Two console commands: `srk_apply` sets them again, and `srk_status` prints their values through the game's own getters.
- **What it leaves alone:** saves, flags and game files. It writes nothing.
- **How it is tested:** one change at a time, from a backed-up save, with Steam offline:

  | Test | Change | Prediction (`hypothesis`) |
  |---|---|---|
  | T1 | `disable_locked_traits = true`, fresh save | the first weapon drops carry no locked trait |
  | T2 | `force_trait_level = 3`, full-unlock save | every trait on a drop is level III |
  | T3 | `one_kill_level_up = true`, fresh save | one kill unlocks a locked trait |
  | T4 | T1's switch, plus one bad trait unlearned in a prepared profile | that trait never appears on that weapon |

- **The risk:** if the game reads a switch only once, at start-up, a value set later does nothing (`hypothesis`). T1 would show it, and the patch-pak entry (RE-061) would be the fallback.
- **Why first:** it is the smallest change. It needs no further reverse engineering. Its results decide whether routes 1 and 2 can deliver R4 for prepared saves, and each switch that works can become a kit option. The roll hook (route 3) comes next, designed from the unpacked Blueprints and the trait lists R5 and R6.
