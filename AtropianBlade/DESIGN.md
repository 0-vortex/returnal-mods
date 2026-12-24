# AtropianBlade: Infinite Chaos Atropian Blade (design of 24 Dec 2026: off the point, see the note)

> **24 Dec 2026, after check 1: this design is off the point, by the user's word.** What is wanted is an experiment: one action, an omnislash-style burst from a single melee, judged by eye first and by its mechanics second. It is a mod for Returnal as it plays, not a rework of its melee. The levels, the rate, the kit and the auto-repair below are parked. The experiment is built as 0.2.0: `README.md` says what it does.
>
> **The amendment below is withdrawn.** It read the user's "a maximum of 3 swings" as a cap they chose. It is what they saw in the game: with the probe's chain of six, more than three attacks is not possible, because the game breaks. What the user reports from the game is the fact to build on.

## Amendment after check 1 (withdrawn)

### The user's direction after the run

"the chain worked but could be interrupted by damage so a maximum of 3 swings I would argue is best there, the number of melees we can speedup in the time of 1 normal melee, keeping the i-frames and general feel of the game, just boosting damage and survivability"

Read as one rule for the whole mod: **at most three swings in the time of the game's one, each a whole swing with its own invulnerability.** The whirl, the fan of five and the chain of twelve go.

### What check 1 showed

The run was the user's, on the live save in biome 1: 468 swings in 22 minutes, no Lua error, the self-test at 27 of 27. The numbers and the lines behind them are in `atropian-blade-probe-results.md` in the shared notes ("Check 1"). In short:

- **The game's own swing:** the hit window opens 0.10 s after the start and lasts 0.24 s. You can act from 0.42 s (0.45 s in the air). You are invulnerable from 0.08 s to that point. The cooldown is 1.0 s.
- **Speed works.** At ×2 the hit window lasts 0.11 s and you can act from 0.28 s standing, 0.23 s moving, 0.24 s in the air.
- **The cooldown write works, and 0 is the wrong value.** A standing swing is ended by the end of its cooldown. With the cooldown at 0 nothing ended it for 1.42 s, so standing swings came every 1.5 s, while moving and air swings came every 0.4 s. That is the difference the user saw. At 0.25 s a swing came every 0.29 to 0.33 s in every stance: three a second.
- **At 0.25 s and the game's speed each swing cut the one before** while its hit window was still open. At ×2 each swing finished first.
- **Swings per jump works:** at 3, three air swings came 0.31 s apart.
- **Starting a swing from the mod works.** It ran as a whole swing with its cooldown.
- **Cutting a swing and starting the next works,** but each cut drops the invulnerability for 0.16 to 0.26 s, and a hit landed in one such gap. Three of four chains stopped early because the game ended a restarted swing in the tick it started. It did the same to twelve of the user's own presses, most of them in the air. Why is asked (round 9).
- **The repair works for hits that don't kill:** 38 hits, each repaired with one call. No hit reached 0 while it was on, so the killing hit is still unshown.
- **The key read works** (`IsInputKeyDown` with N).
- **The turn works for a standing swing:** it went where the character was turned. A turned swing at an enemy is not shown.
- **The view:** the value written was still there seconds later. Whether the picture followed is the user's to say.
- **The give did nothing visible:** no error, and the item was not held afterwards. Why is asked (round 9).
- **Hit-stop off:** written; none of the 8 swings after it was slowed, against about half with it on. Which swings hit an enemy is not in the log.

### What changes

| Part | Approved | Proposed |
|---|---|---|
| Levels | 0 to 4 for each upgrade | speed and rate 0 to 2, cleave 0 to 3 |
| Swing speed | ×1, ×1.5, ×2, ×3, ×4; settings up to ×10 | ×1, ×1.5, ×2; settings up to ×2 |
| Cooldown | 1.0, 0.5, 0.25, 0.1 s, none | 1.0, 0.5, 0.25 s: one, two or three swings in the game's one second |
| Swings per jump | 1, then no limit | 1, 2, 3 |
| Hold | cuts each swing when its hit window closes | starts the next swing when the cooldown ends, and cuts nothing |
| Cleave | fan of 3, fan of 5, whirl of 8, chain of 12 | three swings at most: narrow fan, wide fan, chain of three |
| A pattern's swings | cut at the hit window's close | whole: the next starts where the one before lets you act |
| The chain's reach | 2,000 units, height limit lifted | the game's own reach and height limit |
| The fallback switch `bInterruptByComboButton` | kept for the hold | not needed |

**Swing speed.** Level 2 is ×2, measured above. Above ×2 nothing was measured, and three swings fit in the game's second without it.

**Rate.**
- **The cooldown is never written under 0.25 s.** Below it, swings cut each other; at 0 the standing swing hangs.
- **At rate level 2 the swing speed is ×2 at least,** whatever the speed level, so each swing finishes before the next starts.
- **The game's items still multiply the cooldown.** Three a second stays the ceiling: when items would take it under 0.25 s, the mod holds it there. How is the plan's, after round 9's first answer.

**Hold.** While melee is held, the mod starts the next swing in the step after the game's own cooldown-ended event.
- Every swing is whole: hit window, invulnerability, exit point.
- Starting it after that event avoids a fault of the game's own: a press that lands as the cooldown runs out can have its swing ended by the old cooldown's event. That happened 29 times in the run, and six of those swings never hit.
- "Held" is read from the game's own state for the melee action (RE-P012, not tried from a mod), or from the key (seen working).

**Cleave.**

| Level | Pattern | Swings |
|---|---|---|
| 0 | off | one swing |
| 1 | narrow fan | 0°, −15°, +15° |
| 2 | wide fan | 0°, −30°, +30° |
| 3 | chain of three | the game's own swing, then the nearest enemy in reach not yet hit, twice |

- **The first swing is the game's own,** as approved. The mod starts the second and the third where the swing before lets you act (0.23 to 0.28 s at ×2).
- **A pattern's swings play at ×2 at least.** Three take 0.7 to 0.9 s: about the game's one swing and its cooldown. At the game's speed they would take 1.3 s.
- **After the third swing the cooldown counts,** as the rate level sets it.
- **Invulnerability:** each swing keeps its own, from 0.08 s after its start to the point where you can act. Between two swings there is 0.08 to 0.2 s without it, as at the start of any swing in the game. Whether the mod may hold the game's own invulnerability across the three is asked (round 9); it is added only if that answer says it can be given back safely.
- **A swing the game ends as it starts ends the pattern.**
- Turning the character and narrowing the targeting are as approved. Both camera modes stay.

**Auto-repair, the kit, the scaled items, hit-stop, the keys and "off means off"** stay as approved.
- The kit waits for round 9's answer on the give.
- The check after the auto-repair is built has to include a hit that would kill. In biome 1 no hit was larger than 0.9, so that check holds integrity lower.

### What is still open

| Question | Decides | Where |
|---|---|---|
| What ends a standing swing, and the smallest cooldown that still does | how the 0.25 s floor is kept with items on top | round 9, 1 and 2 |
| Why the game ends some swings in the tick they start | how often a pattern stops short | round 9, 3 |
| Whether a mod may hold the game's invulnerability and give it back | invulnerability across a pattern | round 9, 4 |
| Why the give left no item | the kit | round 9, 5 |
| Whether the picture follows the view's turn, and whether the notice shows | the locked camera; the level notices | the user saw them; the log can't |
| A turned swing at an enemy; the enemy list with enemies near | the fans; the chain of three | the check after the cleave is built |

### Order

1. The probe: done.
2. Swing speed, rate, hold, the hit-stop switch, the on-off key and the level commands. Everything it needs was seen working in check 1.
3. The auto-repair, the kit and the scaled items.
4. The cleave: the two fans and the chain of three, with both camera modes.

## Intent

Push the Atropian Blade as far as it goes, to explore and manipulate it:
- a faster swing;
- a higher rate, with swings that repeat while melee is held;
- a cleave that turns one melee into a pattern of swings, up to an omnislash that chains across enemies;
- the game's own melee artifacts from the start of a cycle, with numbers you can scale;
- an auto-repair that keeps you alive at low integrity, where Emergency Melee works.

It is a mod of its own, for the user's exploration now. A melee-only category for the speedrunners comes later, in another session, as a config or sibling of SpeedrunKit: no weapons after the Trackerswarm room, no pistol, a trimmed artifact pool, a heal on blade hits against bosses. This mod keeps its whole state in one settings table so that session can drive it.

**Where the facts come from.** The reverse-engineering session's findings, in returnal-save-editor's `research/reverse-engineering/README.md`:
- RE-149: one swing and its rate.
- RE-150: what changes melee.
- RE-152: the target, the lunge and the direction.
- RE-153: ending and starting a swing from a mod, and which values are shared.
- RE-154: integrity and the low band.
- RE-155 and RE-157: giving items, and what that writes.
- RE-156: what melee kills count toward.
- RE-158: the enemies near the player, and the live ability object.
- RE-159: when an item's numbers count.
- RE-160: hit-stop, shields and barriers.
- RE-161 and RE-162: what a community no-cooldown pak changes, and what the melee ability's level does.
- RE-168: what the game takes off the player on the way into the Tower and a daily challenge.
- RE-121 to RE-125, RE-061, RE-076 and RE-106: damage, stagger, tweakables, the Tower and the daily challenge, the cheat commands.

All of them are `read in code`: nothing about melee is tested in game yet. Anything here that goes beyond them is marked `hypothesis`.

From 24 Dec 2026 the mod's questions go to the "Priority reversing" session instead. Its findings are in `research/reverse-engineering/priority/` of the same repo, numbered RE-P###.
- RE-P007: what the probe's first launch showed in game (24 Dec). It is the first in-game evidence for the hooks on the blade and on the damage event.
- RE-P010 and RE-P011: the dash's data and what it blocks. Not used here. The dash cancels a running swing when it starts, as RE-149 has it.

**Words used here.**
- A **swing** is one attack of the blade.
- A **pattern** is the set of swings one melee becomes when the cleave is on.
- The **chain** is the top pattern, the omnislash.
- To **cut** a swing is to end it early, as a dash or a jump does in the game.
- The **low band** is integrity at or under 1.0, where the game's low-integrity mode is on.

## How the blade works today

Read in code and data. Not tested in game.

- **One press is one swing.** Combos exist in the code, are switched off, and can't work on this blade as shipped (RE-153).
- **The rate is a cooldown that starts when the swing starts** (RE-149): `max(0, (CoolDown + additives) × multipliers)`.
  - `CoolDown` is 1.0 s, a property of the player's blade.
  - Items multiply it: Adrenaline Fury ×0.5 at adrenaline level 5, Emergency Melee ×0.4 in the low band, Lighter Blade ×0.5 in the daily challenge.
  - Penalties add to it: the Melee Delay malfunction +2 or +3 s, and some parasites +4 s.
  - Nothing resets it: not a hit, a kill, a stagger or a cancel.
- **One swing,** in seconds into its attack animation:

  | Attack | Hit window | You can shoot, aim and move from |
  |---|---|---|
  | standing | 0.03 to 0.26 | 0.33 |
  | moving | 0.04 to 0.26 | 0.36 |
  | in the air | 0.04 to 0.26 | 0.42 |

  If you do nothing after that point, the animation runs on to 2.5 s.
- **What ends a swing:** a dash or a jump at any time; after the point above, also moving, aiming and more. None of them touches the cooldown.
- **One swing per jump** in the air, reset on landing.
- **Where a swing aims** (RE-152). The camera is not read. A swing starts from a reference direction: where the movement keys point if one is held, else the way the character faces.
- **The target** is the best-scored enemy within a search range and an angle of that direction:

  | Attack | Search range | Angle |
  |---|---|---|
  | standing | 300 units | 75° |
  | moving | 1,050 units | 45° |
  | in the air | 800 units | 90° |

  - The score favours near enemies and enemies close to the reference direction.
  - There is no lock-on, crosshair or line-of-sight test, and no call names a target.
  - A ground swing drops flying enemies more than 200 units above the floor (RE-158).
- **The lunge.** With a target, the blade turns the character to it at 1,440° a second, starts the attack once it faces it, and carries the player there at 3,500 units a second. That is ordinary movement, so collision applies. With no target the swing goes along the reference direction: 100 units when standing, none when moving or in the air.
- **The hit.** During the hit window the blade sweeps three small spheres every tick. Each enemy they touch is hit once per swing, so one swing can already hit several. A swing that is cut keeps what it has hit and loses what the blade hadn't reached (RE-153).
- **Hit-stop** (RE-153, RE-160). Each hit freezes the player and the enemy it hit for 0.075 to 0.13 s, and a kill for 0.13 to 0.2 s, with a ramp in and out. The swing's own animation freezes with the player. The world doesn't, and the cooldown runs on. Any blade hit also breaks an enemy shield or a melee barrier.
- **An early press** is kept for 0.18 s and fires when the cooldown ends.
- **Damage:** 6 a swing on the ground. Your weapon damage bonuses don't apply to the blade (RE-128), and the blade is not under the soft damage cap (RE-122). A staggered enemy takes melee ×3, then ×2, then ×1 (RE-123).
- **What is the blade's own and what is shared** (RE-153):
  - **The blade's own,** gone with that blade: the cooldown, the swings per jump, the attack sets (range, angle, score weights, turn and lunge speeds), the two height limits for targets, and a switch for hit-stop (RE-158, RE-160).
  - **Shared by every blade for the whole game session,** the Tower and the daily challenge included: each attack's play rate, damage and hit-stop lengths, and the animations.
- **The low band** (RE-154): low-integrity mode is on at or under 1.0 integrity, as an absolute number. Inside it there is no last chance, so a hit that takes integrity to 0 kills. Enemy hits run from 0.35 to 1.8.

## Goals

- **G1. Swing speed:** the swing plays faster, so the hit and the moment you can act again come sooner. The freeze on each hit can be switched off.
- **G2. Rate and hold:** a shorter cooldown, down to none, and swings that repeat while melee is held.
- **G3. Cleave:** one melee becomes a pattern of swings in different directions. Every swing is the game's own, with its lunge, hit and stagger.
- **G4. Camera locked or free,** for every pattern.
- **G5. The melee kit:** the melee fabricator's seven artifacts at the start of a cycle.
- **G6. Scaled items:** the numbers of the game's own melee items can be changed.
- **G7. Auto-repair:** integrity held in the low band, so Emergency Melee stays on and you can take hits constantly.
- **G8. Levels you change during a run,** by key or console, with a short notice on screen. `settings.lua` holds the start-up values.
- **G9. Off means off:** one key puts the game's own values back at once.

## Non-goals

- **The runners' category:** which weapons and artifacts exist, the pistol, heal on hit against bosses. That is the packaging session's.
- **A layout.** A fixed layout that passes the melee fabricator is a seed, and seeds are SpeedrunKit's part.
- **New animations, models, effects or sounds.**
- **Balance.** This is a sandbox.
- **Smooth camera turns.** The first version turns the view at once.
- **A shorter hit-stop.** Its lengths sit on a shared asset. The mod can only switch hit-stop off for the blade.
- **More knobs** (lunge speed, reach, damage, shooting during a swing, adrenaline held at 5). They can follow when asked for.
- **Co-op and gamepad** are not tested.

## Anti-goals

- **Anything changed in the Tower or the daily challenge.** Both score melee kills: a submission carries the run's count, and bonuses pay 1,500 points a melee kill (RE-156).
- **A shared game object written.** The mod writes only what belongs to the player in this cycle: the blade, the modifiers, integrity, the character's and the view's direction, and the speed of an animation while it plays. It never writes an attack asset or an animation asset, because those stay changed into the Tower and the daily challenge (RE-153).
- **Saves, story flags, `Stats` or achievements written by the mod.** It writes none, and it gives items in the one way that makes the game write none (RE-157). Kills are the exception no mod can avoid: the game counts them as in any play (see "How it works").
- **A swing that isn't the game's own.** The mod never applies damage itself.
- **A stuck player:** a swing or pattern that never ends, a view that doesn't come back, input left blocked. On any error the mod lets go of everything.
- **Randomness of its own.** The same inputs give the same swings for everyone.
- **Lua that runs all the time.** The mod's hooks run on the game's own events, and its timer runs only while a swing, a hold or a pattern does.

## Constraints

- **UE4SS 4.0.0 Lua,** as the other mods here, with reflected names only.
- **Game facts come from the reverse-engineering session,** at the status it gives them. Nothing is read from the game's files in this session.
- **No Lua runtime here** and no third-party installs. The pure logic is checked in game by the mod's own self-test, as in SpeedrunKit.
- **Game files:** an install needs the user's go-ahead, with the game closed and after a backup. Only one session changes game files at a time, so installs are agreed with the SpeedrunKit session.
- **Testing** is on a separate profile (the launch option `-saveddirsuffix`, RE-019, confirmed in game) with Steam offline.
- **Keys:** F2, F5 to F9 and F11 are taken by other mods, and F10 and F12 are best avoided. F3 and F4 are free.
- **The melee key** is read from the game's binding (N on the user's keyboard), never assumed.
- **Nothing from the game's paks** goes into the mod.
- **UE4SS cautions.** Community mods for UE4SS 2.5.2 report three crashes. The main session passed them on, and none is checked on our 4.0.0:
  - an `FName` built from a Lua string. SpeedrunKit builds them for its switches on 4.0.0, and those were seen working;
  - an `FText` parameter. SpeedrunKit's overlay passes them, and that is not seen in game yet;
  - reading a property UE4SS can't convert, which crashes the game and which `pcall` can't catch.

  So the mod reads only values of types it knows (number, bool, name, vector, rotator, object). The probe tries the first two cautions once each, and never the third.

## Approaches

Three ways were on the table. The user picked on 24 Dec 2026.

| Way | Trade-off | Decision |
|---|---|---|
| **1. Write the blade's own values,** and start every extra swing through the melee ability | Every swing is the game's own. But only one swing runs at a time, so going fast means cutting each one early | **Chosen** ("absolutely necessary") |
| **2. The game's own melee items** | Closest to how the game itself speeds up the blade. But items reach only cooldown, damage and reach | **Chosen too,** as the kit, the scaled items and the auto-repair |
| **3. The mod runs its own attack:** it picks targets, moves the player and applies damage | Any chain is easy. But stagger, shields and the Execution items' kill effects would each have to be rebuilt | **Out.** It stays the fallback for the chain, and only if the user asks |

## The upgrades

Each has levels 0 to 4. Level 0 is the game's own behaviour. The numbers behind the levels are in `settings.lua`.

### 1. Swing speed

The swing's animation plays faster, so the hit window closes sooner and you can act again sooner. The turn towards the target before a swing is sped up by the same factor.

| Level | Speed | Hit window closes at | You can act from (standing / moving / air) |
|---|---|---|---|
| 0 | ×1, the game's | 0.26 s | 0.33 / 0.36 / 0.42 s |
| 1 | ×1.5 | 0.18 s | 0.23 / 0.25 / 0.29 s |
| 2 | ×2 | 0.15 s | 0.18 / 0.20 / 0.23 s |
| 3 | ×3 | 0.11 s | 0.13 / 0.14 / 0.16 s |
| 4 | ×4 | 0.09 s | 0.11 / 0.12 / 0.13 s |

- **How it is set.** The attack's stored play rate is shared with the Tower and the daily challenge, so the mod doesn't write it. It sets the speed of the swing's own animation as that swing plays, from the moment its hit window opens. So the first 0.03 s of a swing run at the game's speed, and the table counts that in.
- The times come from RE-149's numbers. Check 1 measures the real ones.
- At ×4 the hit window lasts about three frames at 60 frames a second. Whether so short a window still hits every time is for check 2. `settings.lua` takes any speed from 1 to 10.
- The lunge before the swing keeps the game's own speed.

**Hit-stop** is a switch next to the speed, not a level.
- **What it costs.** Each hit freezes you for 0.075 to 0.13 s, longer on a kill, while the cooldown runs on (RE-160). At several swings a second that is a large share of every swing that hits.
- **The switch.** The blade has its own on-off value for hit-stop, so the mod turns it off for this blade and touches nothing shared: `hit_stop = false`, or `blade hitstop off`.
- **It is on, as in the game,** until you turn it off. `blade max` turns it off.

### 2. Rate and hold

**The cooldown.**

| Level | Cooldown | Swings per jump |
|---|---|---|
| 0 | 1.0 s, the game's | 1, the game's |
| 1 | 0.5 s | no limit |
| 2 | 0.25 s | no limit |
| 3 | 0.1 s | no limit |
| 4 | none | no limit |

- **Levels 1 to 3 change the base number only.** The game's formula stays whole: the items still multiply it, and the penalties still add to it. At level 2, Emergency Melee makes it 0.1 s, and a +4 s parasite makes it 4.25 s.
- **Level 4 is no cooldown at all:** the mod clears what is left of the cooldown as each swing starts, so penalties don't count either.

**Hold.** While the melee key is held, the next swing starts as soon as the game allows it.
- **Hold is a switch of its own.** It works at every level. At rate level 0 it repeats at the game's own cooldown, or at whatever your items make it.
- **The mod cuts the running swing only when the next one may start:** the cooldown is over and the hit window has closed. So every swing in a hold lands its whole sweep, and a slow rate lets each swing play out.
- **The top rate** is set by the hit window, whatever the cooldown: about 3.8 swings a second at speed 0, 7 at speed 2 and 11 at speed 4. Each lunge takes time off that, and so does each hit's freeze while hit-stop is on.
- **There is no gap for a shot** while a hold or a pattern runs. Release the key to shoot.
- **The fallback, if cutting and restarting a swing can't be made to work,** is a switch the blade already has (`bInterruptByComboButton`, RE-161). With it on, a second press after the point where you can act ends the swing, and the game's own 0.18 s queue starts the next one. A community pak gets its speed this way. It needs presses, not a hold, and it tops out at that point: about 3 swings a second at speed 0.
- **`hold = false`** in the settings leaves presses only.

### 3. Cleave

One melee becomes a pattern. Each swing in it is a full swing of the game's: it picks its target, lunges, hits and staggers.

```
 fan of 3 (level 1)        whirl (level 3)           chain (level 4)

    2    1    3                8  1  2
     \   |   /                7   +   3              you → A → B → C → A …
      \  |  /                  6  5  4
        you                                          each swing goes to the nearest
  −15°   0°   +15°         every 45°, clockwise      enemy this chain hasn't hit yet
```

| Level | Pattern | Swings |
|---|---|---|
| 0 | off | one swing |
| 1 | fan of 3 | 0°, −15°, +15° |
| 2 | fan of 5 | 0°, −15°, +15°, −30°, +30° |
| 3 | whirl | eight swings, every 45° round the circle |
| 4 | chain (the omnislash) | up to 12 swings, each at the nearest enemy in range that this chain hasn't hit yet |

- **The first swing of a pattern is the game's own,** aimed as the game aims it. The way it ends up facing is the pattern's 0°.
- **Directions** are measured from that 0°. Minus is left.
- **A press runs one whole pattern.** With hold on, holding the key repeats it.
- **The cooldown counts between patterns, not inside one.** The mod clears what is left of the cooldown after each swing of a pattern except the last.
- **Each swing is cut** when its hit window closes, and the next starts at once.
- **A dash or a jump ends the pattern,** as they end a swing in the game. Releasing the key doesn't cut a pattern short. It also ends when you die, lose control (a cutscene, a menu) or lose the blade.
- **The one-swing-per-jump limit** doesn't apply inside a pattern.
- **The chain:**
  - Each swing after the first goes to the nearest enemy within `chain.range` (2,000 units by default) that this chain hasn't hit yet.
  - When every enemy in range has been hit once, it starts over.
  - It ends after `chain.swings` swings (12 by default), or when no enemy is left in range.
  - At level 4 the blade's search range is `chain.range` for every swing, the first included. So the press that opens a chain can lunge at an enemy up to 2,000 units away.
  - Its height limit for ground swings is lifted too, so it reaches flyers (RE-158).
  - Both values are written with the level and put back when the level changes.
  - The list of enemies comes from the query the blade itself makes of the game's enemy manager (RE-158).
  - The game's target choice has no line-of-sight test, so a chain can go for an enemy behind a wall and stop at the wall. The first version adds no test of its own. Check 2 shows how often that happens.
- **Stagger** (RE-123): a pattern that keeps hitting one enemy gains less from each further hit (×3, ×2, ×1). A pattern across several enemies keeps the bonus on each.

**How a swing is aimed.** By the code (RE-152, untested), a swing follows the movement keys or the character's facing, never the camera, and the best-scored enemy inside the blade's range and angle wins. So for every swing after the first, the mod does two things in the step that starts the swing:
1. **It turns the character to the swing's direction.** If a movement key is held, it points the game's movement direction (`MovementInputWorldSpace`) the same way.
2. **It narrows the blade's targeting angle to the swing's own slice.**
   - A slice is half the gap to the neighbouring directions: 7.5° in a fan, 22.5° in the whirl. So each enemy belongs to one swing of the pattern.
   - In the chain the slice is 10° around the chosen enemy, so the game's own choice lands on it.
   - A swing with no enemy in its slice cuts the air along its direction.

After the pattern the blade's targeting values are put back. That a value written in that step is the one the swing reads is a `hypothesis` for check 1.

### Camera

One setting, for every pattern. The game never reads the camera to aim a swing (RE-152), so the two modes differ only in what the mod does with your view.

- **Locked.** The mod turns the view left and right with each swing, so you look along every slash. The pattern's directions are fixed at its first swing, and the mouse doesn't steer it.
  - After a fan or a whirl the view returns to where it was before the press.
  - After a chain it stays on the last target.
- **Free.** The mod never moves the view. The pattern turns with your mouse: its 0° moves by as much as you have turned the view since the pattern began.
  - A fan follows your aim.
  - In a chain, each swing takes the unhit enemy nearest to where you look, not the nearest by distance.

  The lunges throw you around, and you try to keep up.

Turning the view is the engine's `SetControlRotation`. That Returnal's camera follows it at once is a `hypothesis` for check 1.

### The lunge

Every swing keeps the game's own lunge, so every swing of a pattern goes for the enemy in its slice. Its distance and speed are the game's, except at cleave level 4 (above). A swing with no enemy in its slice stays where you are, or steps 100 units when you stand still (RE-153).

### 4. The melee kit

At the start of each fresh cycle, once you have control and have the blade, the mod gives you the melee fabricator's seven items. They are simply on you, as if collected.

| Item | What it does (RE-150) |
|---|---|
| Blade Balancer | the blade adds its strong-slash damage |
| Emergency Melee | cooldown ×0.4 in the low band |
| Melee Response | when you are hit, melee damage ×2 for 10 s |
| Execution Bolts | a melee kill fires 2 bolts of 8 damage |
| Execution Blast | a melee kill explodes for 10 damage |
| Execution Rush | a melee kill gives speed ×1.25 and 25% less damage taken for 8 s |
| Execution Coolant | a melee kill takes 5 s off the alt-fire cooldown |

- **`blade kit`** gives the ones you don't hold, at any time in a cycle.
- **The list is a setting.** It decides which items you get. Adrenaline Fury (cooldown ×0.5 and melee damage ×2 at adrenaline level 5) is not in the fabricator's list and can be added.
- **How they are given:** directly, with the game's own call that puts an item's modifier on the player (RE-155, RE-157). It writes no flag and no statistic.
- **Why not as pickups.** The user asked for items "spawned in base". But collecting a pickup makes the game add 1 to that item's count in the profile's `Stats` and set its "collected" and "discovered" flags for good (RE-157). `Stats` is off limits, so pickups are out unless the user says otherwise. The same console route SpeedrunKit uses for weapon pickups would spawn them.
- **One of each.** The game refuses a second copy of an item you hold (RE-155). To make an item stronger, scale it (below).
- **Without the blade** (a new save, before the sword room) the mod gives nothing and changes nothing.
- **Into the Tower and a daily challenge** the kit's items don't follow you (RE-168): the Tower's door takes every item off the player, and a challenge loads the character's first state back. A debug route into the Tower skips the door.
- **The kit never gives inside either.** A cycle can start inside a scored mode (the Tower restarts after a death, and a challenge spawns its own character), so the kit asks the Tower and challenge guard before every give, not only at the mod's start.

### 5. Scaled items

Each of the game's melee items is a modifier on the player with a few numbers (RE-150). The mod can overwrite those numbers on the modifier you hold, so an item keeps its own rule and gets a different strength.

| Setting | The game's | What it scales |
|---|---|---|
| `items.emergency_melee_cooldown` | 0.4 | Emergency Melee's cooldown factor in the low band |
| `items.melee_response_damage` | 2 | Melee Response's damage factor for 10 s after you are hit |
| `items.adrenaline_fury_cooldown` | 0.5 | Adrenaline Fury's cooldown factor at adrenaline level 5 |
| `items.adrenaline_fury_damage` | 2 | Adrenaline Fury's damage factor |

- **A setting left out keeps the game's number.**
- **You need the item.** Scaling changes the modifier you hold. The kit is what gives it.
- **An item's numbers count only while its own condition holds** (RE-159). Adrenaline Fury's count at adrenaline level 5 and not under it, whatever they are set to.
- **The game makes some of these modifiers anew** each time their condition starts. Emergency Melee's appears one tick after you enter the low band, also when you get the item while already in it, and goes one tick after you leave (RE-154). So the mod writes the number again before each swing.
- **With the rate level at 0 and Emergency Melee at 0.1,** the cooldown is 0.1 s in the low band and 1.0 s outside it, and a hold follows it. The rate then comes from the artifact, not from the mod's level.

### 6. Auto-repair

While it is on, integrity is held at the top of the low band: every hit that leaves it under 0.99 is repaired back to 0.99. Emergency Melee stays on, and hits keep landing, so Melee Response keeps firing too.

- **A killing hit doesn't kill.** The game sends an event about each hit after it has taken the integrity and before it tests for death (RE-154). The mod repairs inside that event, so the test finds you alive. This is read in code and untested, and it is the first thing check 1 tries.
- **It only repairs.** If you heal above the band, it waits until hits bring you back down.
- **`blade low`** drops your integrity to 0.99 at once, for a test.
- **A fall out of the world** is a hit of 0.7 to the game, through the same event, so it is repaired the same way (RE-154).
- **The low band has no time limit** for the player (RE-154), so Emergency Melee stays on for as long as integrity is held there.
- **If the event can't be hooked,** the game has other switches a mod can call (RE-154): a damage modifier of −95%, under which hits take 0.02 to 0.09, or invulnerability, under which no hit lands at all. Which one to use then is the user's call.

## Controls

| Input | What it does |
|---|---|
| Melee, pressed | one swing, or one pattern when the cleave is on |
| Melee, held | repeats, when hold is on |
| Dash, Jump | end the swing as in the game, and with it the pattern |
| F4 | the mod on or off. Off puts the game's own values back at once |
| F3 | the next cleave level, from 4 back to 0 |
| Shift+F3 | camera locked or free |

The console command `blade`:

| Command | What it does |
|---|---|
| `blade` | the status: on or off, each level and its numbers, the camera, the kit, the scaled items, the auto-repair, warnings |
| `blade speed 0-4`, `blade rate 0-4`, `blade cleave 0-4` | sets a level |
| `blade hold on\|off`, `blade hitstop on\|off`, `blade camera locked\|free` | the three switches |
| `blade max`, `blade zero` | every level to the top with hit-stop off, or every level to 0 with hit-stop on |
| `blade kit` | gives the kit's items you don't hold |
| `blade reload` | reads `settings.lua` again and applies it |
| `blade repair on\|off`, `blade low` | the auto-repair, and the drop into the low band |
| `blade on`, `blade off` | the same as F4 |
| `blade test` | the self-test of the pure logic |

Every change shows a short notice through the game's own notice call, as SpeedrunKit's overlay key does, and a line in `UE4SS.log`.

## Settings

`settings.lua`, read at start-up and again by `blade reload`. A missing or wrong value gets its default, with a warning in `blade`.

```lua
return {
    enabled = true,       -- at start-up; F4 switches it
    speed = 0,            -- start-up levels, 0 to 4; 0 is the game's own
    rate = 0,
    cleave = 0,
    hold = true,          -- holding melee repeats
    hit_stop = true,      -- false: no freeze on a hit of this blade
    camera = "locked",    -- or "free"

    levels = {            -- the numbers behind levels 0 to 4
        speed = { 1, 1.5, 2, 3, 4 },           -- times the game's speed
        cooldown = { 1.0, 0.5, 0.25, 0.1, 0 }, -- seconds; 0 is none at all
    },
    air_swings = 99,      -- swings per jump from rate level 1 on; the game's is 1
    patterns = {          -- cleave levels 1 to 3, in degrees; minus is left
        { 0, -15, 15 },
        { 0, -15, 15, -30, 30 },
        { 0, 45, 90, 135, 180, 225, 270, 315 },
    },
    chain = { swings = 12, range = 2000 },     -- cleave level 4

    kit = {
        at_cycle_start = true,
        items = { "Blade Balancer", "Emergency Melee", "Melee Response", "Execution Bolts",
                  "Execution Blast", "Execution Rush", "Execution Coolant" },
    },
    items = {             -- scaled items; a line left out keeps the game's number
        -- emergency_melee_cooldown = 0.4,
        -- melee_response_damage = 2,
        -- adrenaline_fury_cooldown = 0.5,
        -- adrenaline_fury_damage = 2,
    },
    repair = { on = false, hold_at = 0.99 },

    melee_key = "auto",   -- or the key's Unreal name ("N", "LeftMouseButton"), if the game's binding can't be read
    keys = { toggle = "F4", cleave = "F3" },   -- Shift + the cleave key switches the camera
}
```

- **Out of the box** every level is 0, nothing is scaled and the auto-repair is off, until you change them by key, console or this file. Two things are on from the start:
  - holding melee repeats swings, at the game's own cooldown;
  - the kit is given at each cycle start.
- **F4 turns the whole mod off.** That, or the mod's folder removed, is the unmodified game.
- **This table is the mod's whole state.** The packaging session can ship another file, or set the same values from a rules set.
- **Nothing is saved between launches.**

## How it works

- **Finding the blade.** The player's `CurrentMeleeWeapon` (RE-149). With no blade, at the title, in a menu or in a cutscene, the mod does nothing.
  - "No blade" is not how the mod knows it is at the title. SpeedrunKit's in-game log of 23 Dec shows biome 0 there, with a blade already set up for a character. So the mod also does nothing in biome 0.
- **Writing and restoring.**
  - Everything the mod writes belongs to one blade, to one modifier on the player, or to the player's health. A new blade or a new modifier starts with the game's values.
  - A new blade passes `PlayerWeapon:MulticastSetupWeaponForPlayer` (RE-153; SpeedrunKit has seen the blade pass there in game). The mod writes its values then, and checks them again before each swing.
  - Before its first write to a blade, the mod keeps the game's value of everything it is going to write.
  - "Off", the Tower, a daily challenge and any failed check put the kept values back.
- **Knowing where a swing is.** The blade's reflected functions: `MulticastStartMelee`, `MulticastDoMeleeAttack`, `OnNotifyBeginReceived` and `OnNotifyEndReceived` (the hit window and the exit point), and the ability's `MeleeEnded` and `MeleeCooldownEnded`.
  - The names are the reverse-engineering session's, from its answer A1 in `atropian-blade-answers.md` (shared notes) and from RE-152.
  - That UE4SS hooks fire on them is a `hypothesis`. SpeedrunKit's hook on a function of the same kind, `MulticastSetupWeaponForPlayer`, is confirmed in game.
  - The fallback is a 16 ms timer that runs only while a swing, a hold or a pattern runs. It reads the remaining cooldown, whether the ability is active, and how far the swing's animation has played (the engine's `Montage_GetPosition`), which it compares with the hit window's end time.
- **The swing speed:** the engine's `Montage_SetPlayRate` on the character's animation instance, for the swing's animation, when the hit window's notify arrives (`hypothesis`). The turn speed is the attack sets' `OrientationRotationSpeed`, written with the level.
- **The driver** is a small state machine for holds and patterns.
  - **In:** those events and the melee key.
  - **Out:** start a swing, cut the running swing, clear the remaining cooldown, aim.
  - **It stops** on any error, a missing blade, a death, a load, or one second without an event. It then lets go: nothing left blocked, and the view put back in locked mode.
- **Starting a swing:** `TryActivateAbilityByClass` with `GA_Melee` on the player's `AbilitySystemComponent` (RE-153). It reaches the same activation as a press, so the game runs its own checks, and a dash or a jump still cancels the swing.
  - The mod starts a swing only when the remaining cooldown is 0. An activation during the cooldown would sit in the game's 0.18 s queue and fire on its own.
  - The fallback is the blade's `MulticastStartMelee` (RE-152). It skips the cooldown test and the ability's cancels, so with it the mod itself would have to end a pattern on a dash or a jump.
- **Cutting a swing:** `K2_CancelAbility` on the live melee ability object, which the ability system's `GetAbilityByClass(GA_Melee, true)` returns (RE-153, RE-158). It ends the swing as a dash does: the animation stops, every block is lifted, and the cooldown is untouched.
  - The second argument must be `true`. With `false` the call returns the class's default object, which must not be cancelled.
  - The fallback is `Montage_Stop` on the swing's animation, which also cancels the swing cleanly.
  - `MulticastEndMelee` is not used: it leaves the ability active.
- **The chain's enemies:** `EnemyManager:GetNearbyEnemies(position, chain.range, none, false)`, the query the blade makes itself (RE-158). An enemy's position is its actor location.
- **Hit-stop:** the blade's own `bUseTimeDilations` (RE-160), written with the other blade values.
- **Aiming a swing:** the engine's `K2_SetActorRotation` on the character, a write to the player's `MovementInputWorldSpace`, and writes to the blade's attack sets (RE-152), as "How a swing is aimed" says.
- **Reading the hold:** the engine's `IsInputKeyDown` on the key bound to the game's `Melee` action, or on `melee_key` (`hypothesis`).
- **The kit:** a fresh cycle is the game's `GameplayStarted` with a cycle time under one second, as SpeedrunKit's timer detects it. Each item is given with `SpawnMetaModifier(Name)` on the player's `MetaModifierOwnerComponent`, after `Inventory:HasArtefact(Name)` says it isn't held (RE-157). An item's name is its class name (RE-155).
  - SpeedrunKit's timer is not seen in game yet, so this detection is a `hypothesis` for check 1. The fallback is the player's restart (`ClientRestart`, which TheiaFight uses in game) with the same cycle-time test.
- **The notices:** `TouristHUD:HUDShowOverlayNotification`, as SpeedrunKit's overlay key calls it. That is not seen in game yet either, so it is a `hypothesis` for check 1. `UE4SS.log` gets the same line in any case.
- **Scaled items:** a write to the melee fields of the modifier component the player holds (RE-155). Emergency Melee's number is on its child modifier `LowHealthMeleeCD` (RE-154), Melee Response's on `MeleeDMGUp` (RE-150), and Adrenaline Fury's two on the item's own modifier (RE-159).
- **The auto-repair:** a hook on `HealthComponent:MulticastDamageTaken`, for the player's own component. In it the mod calls `Heal` with the missing amount (RE-154). `Heal` multiplies the amount by the game's heal factor, so the mod reads integrity back and heals again until it is at 0.99. `blade low` uses the component's `ModifyHealth`.
- **Left to the game.** In the Tower (biomes 13 and 14) and in a daily challenge, the mod puts the game's values back and does nothing: no writes, no kit, no repair. So it does for the rest of the session once a daily challenge has been started. These are SpeedrunKit's checks (RE-076). `blade` says so.
- **What it changes,** all in memory: the blade's own values, the remaining cooldown, the speed of a playing animation, the character's direction, the view's direction, the player's own modifiers (the kit's included), and integrity. It writes no file.
- **Kills with it are the game's own kills** (RE-156). The README will say so:
  - Each kill by a blade hit adds 1 to the blade's kills-per-weapon number and to that enemy's own number in the profile's `Stats`, as in any play. A faster blade raises them faster, and nothing else.
  - No achievement reads a melee count. One activity without a trophy, `MeleeMaster`, reads the first ten blade kills.
  - A melee kill also triggers what it triggers in the game: the Execution items, and the malfunctions that repair on melee kills.
  - To keep a profile's numbers as they are, play on a separate profile, as the checks do.

## Module split

- **`Scripts/ab_core.lua`,** pure:
  - the settings' defaults and checks, and the level tables;
  - the pattern directions, the slices and the angle arithmetic;
  - the chain's order, from a list of positions;
  - the repair rule;
  - the driver as a transition function: state and event in, new state and actions out.
- **`Scripts/ab_tests.lua`:** the pure checks behind `blade test`.
- **`Scripts/main.lua`:** everything that touches the game: finding the blade, writing and restoring, the hooks, the key reads, the calls, the notices, the console command.
- **`settings.lua`, `README.md`, `enabled.txt`,** as the other mods.

## Tests

- **Pure** (`blade test`, in game):
  - **The settings:** levels to numbers at 0 and 4, and wrong values replaced by their defaults.
  - **The patterns:** each fan's directions and slices in order, the whirl, and angles past 180°.
  - **The chain:**
    - nearest unhit first;
    - starting over when all are hit;
    - ending when none is in range, and at the swing count;
    - by angle in free mode.
  - **The driver:**
    - a press gives a pattern of the right length and stops;
    - a hold repeats;
    - a cut comes only when the window has closed and the cooldown is over;
    - a dash, a jump, a death and a silent second each stop it.
  - **The repair rule:** under the level, at it, above it, and at 0.
- **In game:** checks 1 and 2 below.

## What has to be learned first

The reverse-engineering session has answered most of it. The ids are those of `atropian-blade-questions.md` in the shared notes.

| Id | Question | What it decides | Status |
|---|---|---|---|
| A1 to A3, A8 | One swing, its rate, the game's levers | upgrades 1 and 2 | **answered:** RE-149, RE-150 |
| A4, A5 | A swing's direction and target, and what moves the player | how a pattern's swings are aimed | **answered:** RE-152 |
| B1 to B3 | Ending and starting a swing from a mod; what is shared | holds, patterns, and what may be written | **answered:** RE-153 |
| C1 | Giving the fabricator's items, and what that writes | the kit, the scaled items | **answered:** RE-155, RE-157 |
| C2 | Surviving a killing hit; the repair call; the low band | the auto-repair | **answered:** RE-154 |
| A6 | What melee kills count toward | the README; why the Tower and the daily challenge are off limits | **answered:** RE-156 |
| B6 | The living enemies near the player, and which ones a swing refuses | the chain | **answered:** RE-158 |
| B5, B4 | What the hit-stop slows; what a hit does to shields and barriers | the top rate; fast hits on things that aren't enemies | **answered:** RE-160 |
| Round 5 | The live ability object; the height limits; Adrenaline Fury's numbers; the low band's time limit; a fall out of the world | the cut; the chain; scaled items; the auto-repair | **answered:** RE-158, RE-159, RE-154 |
| Round 6 | What the melee ability's level 2 changes (a lead, below) | whether the game has an upgraded blade of its own | **answered:** RE-162. Nothing on this blade |
| — | Whether the enemy list still holds enemies that are dying | a chain swing wasted on a dying enemy | not read; check 2 shows it |
| Round 7 | Whether items a player holds in a cycle carry into the Tower or a daily challenge, and how a mod takes a given item away again | whether the kit's items must be removed before either | **answered:** RE-168. The game strips the player itself |
| Round 8 | The reflected call that gives the keys bound to the game's `Melee` action, remaps, mouse buttons and gamepad included | whether `melee_key = "auto"` can work, or the key has to be named in the settings | **answered:** RE-P012. `HMQInputBlueprintLibrary:GetHMQInputActionKeys("Melee", …)` gives the keys; "held" is `InputPressed` on the melee ability's spec. Not tried from a mod |
| Round 9 | After check 1: what ends a standing swing; the cooldown event that ends the next swing; swings ended as they start; the game's invulnerability calls; why the give left no item; hit-stop against a play rate set by a mod | the amendment at the top | asked of Priority reversing, not read |

All of the answers were `read in code`, untested, when this was approved. Check 1 has since shown some of them in game (the amendment at the top, and `atropian-blade-probe-results.md`). Open on the reverse-engineering side, with no bearing on this design: the runners' eight melees a second. The items read so far explain five.

**Leads from community mods** (passed on by the main session on 24 Dec; tried in game by their authors on UE4SS 2.5.2, not checked by us). The reverse-engineering session compared them with the game's files (RE-161, RE-162):
- **A pak that removes the sword's cooldown** (Nexus mod 98) changes 17 values and no animation.
  - **On the blade:** the cooldown to 0, and `bInterruptByComboButton` on. Both are the blade's own, so a mod can write them. The first is this design's rate. The second is now the fallback for the hold ("Rate and hold").
  - **On the six attacks:** the hit-stop's hold times to 0. Those are shared assets. This design switches hit-stop off on the blade instead.
  - **On the melee ability:** it may start while an enemy holds you still. Not used here.
  - **Its rate** is two to three swings a second, set by the point where you can act. It has no cut and no faster animation, which is what this design adds.
- **An "improved sword"** by melee ability level 2: on the player's blade the level changes nothing (RE-162). It was written for a cut katana with a three-hit combo and a charged attack, which the shipped game never hands out. Not used.
- **Giving items** through the pickup's collect calls, in the same mod. RE-157 says that route writes `Stats`, so the direct give stays.

More leads, from the community-mods session's catalogue (`community-mods-leads.md` in the shared notes, 24 Dec). They are leads: nothing here is copied from a mod, and each is checked before it is built on.
- **One more value of the no-cooldown pak** (JobesJoestar, Nexus 98; RE-161): the blade's `PreviousAttackBlendOutTime`, 0.2 to 0. It is the blade's own. It may matter for how swings blend when one follows another at once, so the plan for rate and hold can try it.
- **A ray from the camera** (ChaddingtonDuck, on GitHub; read in its code, and its author reports it working on UE4SS 2.5.2): the engine's `LineTraceSingle` from the camera's place along its view, with the hit actor read from the result. Two uses here:
  - the camera's direction, for the free camera mode (`PlayerCameraManager:GetCameraRotation`);
  - a line-of-sight test for the chain, which the game's own target choice doesn't have.
- **Enemies from Lua** (Str4ng3us, Nexus 111; read in its code): `FindAllOf("EnemyBase")` lists the enemies. It is the fallback for the chain's list if the enemy manager's query can't be called. The same mod deals damage with `HealthComponent:Drain`; that is way 3, and stays out.
- **A kill event** (yakuzadeso, Nexus 53 and 59; read in their code): a hook on `/Script/Returnal.AdrenalineComponent:OnEnemyKilled` fires once for each enemy killed. It is for the packaging session's heal rule. This design has no use for it.
- **Health calls their authors report working** (the same mods, and Str4ng3us): `HealthComponent:Heal(amount, true, true, 1)`, `GetHealthPercent()`, `GetMaxHealth()`, `SetMaxHealth(x)`. Check 1 has since shown `Heal(amount, false, false, 0)` repairing in game.
- **For a check's set-up** (Str4ng3us, version 5; read in its code): it drains every enemy to 0.01 health, sets `ChangeGodMode` on enemies, and calls the pawn's `DebugToggleEnemiesCanSee()` so that enemies don't see the player. Candidates for the checks that need an enemy that stands still: a turned swing at an enemy, the chain of three. They are debug calls, so a check uses one only on the user's say.
- **The dash paks** (Nexus 7, 8 and 97; RE-P013): data only, the dash's block list and its settings. Not used here.
- **Timers and threads** (the community-mods session's reading of UE4SS 4.0.0's source, 24 Dec; not tested): a function given to `ExecuteWithDelay` or `LoopAsync` runs on UE4SS's own thread, without the lock that hooks and key binds take. Str4ng3us's mod avoids them and works from a hook on the player's `ReceiveTick`. The move (0.2.0) uses UE4SS 4.0.0's game-thread timers where the build has them, and the older call only to hand over to the game thread.
- **The melee ability's level from Lua** (Str4ng3us, version 5): `SetAbilityLevel(asc, class, level, true)`. RE-162 found level 2 changes nothing on this blade. Not used.

**The community-mods session's hand-over of 24 Dec** (at the user's request; read in code or data, not tried in game unless it says so). What each means for the move of 0.2.0:

| Item | Source | For the move |
|---|---|---|
| The dash's numbers can be written in memory and apply from the next dash (two settings assets) | RE-P010, RE-P013; Nexus 97 | not part of the move; parked |
| What the dash blocks: jump by a tag on `GA_Dash`, fire by an effect in the dash's settings. `GA_Melee` has the same kind of block, the tag `Player.Abilities.MeleeOff` | RE-P011, RE-P013, RE-161 | parked |
| The no-cooldown pak's sword values: `CoolDown` 0, `bInterruptByComboButton` true, `PreviousAttackBlendOutTime` 0, `ComboInputQueueTime` 0.05, hit-stop 0 on six attacks | RE-161; JobesJoestar | check 1 showed that a write to the blade applies from the next swing (cooldown, interrupt). The blend-out time is a candidate if chained slashes blend badly. The attacks are shared assets and are not written |
| A real press from Lua: `ServerSetInputPressed(Handle)`, the start by class, `ServerSetInputReleased(Handle)` | RE-P030 | not needed: a start by class reaches the same start as a press for melee (seen in game in check 1). The pair matters for a held dash or a short jump |
| Knowing melee is held: `IsInputKeyDown`, or the melee ability spec's `InputPressed` | RE-P012; Native Gyro (neolud) | the move has no hold. `IsInputKeyDown` was seen working in check 1 |
| A ray from the camera to what you look at: `KismetSystemLibrary:LineTraceSingle` from the camera manager's location along its rotation | ChaddingtonDuck (its author reports it working under UE4SS) | a candidate for aiming a slash at what you look at; not in 0.2.0 |
| A kill event: `AdrenalineComponent:OnEnemyKilled`, once for each enemy killed by the player's own hit | RE-P028; yakuzadeso | not needed by the move; for the runners' heal rule |

Their ideas are credited here and none of their code is copied.
- **Held buttons and live bindings** (Native Gyro, Nexus 101; read in its code). It is a native mod: it hooks the controller's key input and asks the player's input object for the keys bound to an action, remaps included. Neither is open to UE4SS Lua as it is.
  - For this mod the hold is read with the engine's `IsInputKeyDown`, which check 1 tries with the key named in `settings.lua`.
  - Reading the melee key by itself (`melee_key = "auto"`) needs a reflected call that gives the keys of the game's `Melee` action. RE-P012 names it (round 8).
- **Dash, melee, jump by script** (dilirity/returnal-dmj, AutoHotkey): its author spaces the three presses 10 ms apart, because sent at once they failed. That fits the probe trying its cut-and-restart both at the next tick and at once.

## In-game checks

Only what reading the code can't settle. Both are on the test profile, with Steam offline, after a backup and with the user's go-ahead for the install.

**Check 1: the probe.** Run by the user on 24 Dec 2026, on the live save; what it showed is in the amendment at the top. As planned: one launch, about fifteen minutes. It needs a person because only the running game shows whether UE4SS reaches these functions, and what a swing started, cut or turned by a mod looks like.

The probe build changes nothing by itself. It adds test commands, shows a notice for each, and logs:
- the reflected functions and properties of the blade and of the melee ability, by name and type only, so every name here is checked before anything is built on it;
- every swing event and every hit you take, with its time;
- each cycle start it detects.

The user:
1. starts a cycle with the blade, swings three times at an enemy and three times at nothing, and holds melee for two seconds;
2. turns the probe's repair on and lets an enemy hit them until a hit would have killed;
3. types the other probe commands, with a swing or two after each:
   - a hold that cuts each swing and starts the next at once;
   - speed ×2;
   - hit-stop off;
   - cooldown 0.25;
   - a swing with the character turned 90° and the targeting narrowed;
   - the view turned 90°;
   - one item given;
4. sends `UE4SS.log`, and says five things seen on screen:
   - whether they survived the killing hit;
   - whether the mod's swings looked and hit like pressed ones;
   - whether cut swings still hit;
   - where the turned swing and its lunge went;
   - whether the camera followed the view's turn.

The log settles the rest: which hooks fire, the real times of the hit window and the exit point (against RE-149), what a hit's hit-stop costs, the cooldown, the swings a second of the hold, and the key read.

**Check 2: the play-through,** of the built mod. One session:
- each upgrade at level 2 and at level 4, with hit-stop on and off;
- a fan, the whirl and the chain against three or more enemies, in both camera modes;
- the kit at a fresh cycle, and Emergency Melee scaled;
- the auto-repair under fire, with Emergency Melee given before and after entering the low band;
- F4 off in the middle of a fight;
- a death, a new cycle and a biome change with the mod on.

It needs a person because it asks whether swings land at ×4, whether anything sticks, and whether the chain reads as an omnislash.

**Not checked in game:** the Tower and the daily challenge. The guard is SpeedrunKit's. Entering a scored mode with a mod loaded is the user's call.

## Order

My proposal:
1. The probe.
2. Swing speed, rate and hold.
3. The kit, the scaled items and the auto-repair. They don't depend on the rest.
4. The fans and the whirl, with both camera modes.
5. The chain.

The build plan is written only after the user approves this design.
