# TowerCoop: the next versions

Design, 26 Dec 2026, for TowerCoop after 0.9.9. Every decision here is the user's, made while reviewing mod 111 (Str4ng3us, "a Str4ng3 MOD") against TowerCoop; every game fact is priority RE's reading of the game's code and files (RE-P074 to RE-P084 in `research/reverse-engineering/priority/README.md` of returnal-save-editor), not yet seen in game unless a line says so.

## Why

TowerCoop is for two friends who are committed to climbing the Tower of Sisyphus together and have both installed it. Four two-player runs (25 and 26 Dec) worked in parts. The fourth ended on a guest who went down where neither player could reach the other, and showed that the partner's artifacts and parasites are lost at a rejoin. Reviewing mod 111, the user named what TowerCoop should do as well or better, and what it must never do. This design turns those decisions into three versions, each testable on its own.

## The rules it rests on

- **Change the base game as little as possible** (the user's rule for every choice below).
- **No writes to scores, statistics, achievements or challenge submissions by the mod**, and a co-op climb never reaches the Tower's leaderboard. What the game itself writes in normal play is left alone: a climb started at phase 2 or 3 may earn the host the boss achievement (the user, RE-P079).
- **No cheats:** no items, ether, weapons, parasites or god modes, no drop rates or extra enemies, and no god mode after a move. The game's own 5 s of invulnerability after a tether arrival is fine.
- **Both PCs install TowerCoop, always.** The best experience on both screens matters more than a host-only install. The two players are kept together at all times.
- **Light on both PCs:** no search of every object (`FindAllOf`, `FindFirstOf`) and no lookup by path of something that may not be in memory (`StaticFindObject`) on any timer, since UE4SS has no object hash tables in this game and each one walks every object (20 to 80 ms). Everything runs on the game thread. Every action is logged.
- **The project's rules:**
  - minimal, versioned UE4SS plugins with exact install steps;
  - nothing from the game's paks;
  - reverse engineering only in the RE sessions (priority RE answers questions);
  - nothing goes into the game or save folders without the user's go-ahead, the game closed, and a backup;
  - each version merges origin/main and goes to GitHub main, as 0.9.x did.

## Goals

- A partner who disconnects and rejoins loses nothing of their loadout.
- The two players are never stranded apart: whoever falls behind is brought to the other, both ways, with the game's own fade, never an abrupt cut where the game offers better.
- Both players ride the Tower's elevators together, and either may start a ride.
- The guest sees what can hurt him in Algos's fight.
- The Tower's own stats show in co-op, and nothing is sent to the leaderboard.
- A climb can start at phase 2 or 3.
- Each player chooses how the partner's suit looks.
- Obolites can last longer, be picked up from farther, and drop in larger numbers, each 1x to 3x.
- The host decides the server settings and the guest's PC takes them over.
- The parasite rooms stop re-rolling their pedestals at every jump.
- One log still tells the whole run, at no measurable cost.

## Non-goals

- **A host-only install** (decided: both PCs install).
- **Devices for player 2:** checkpoints, keys and upgrades. In the Tower only audio logs and murals carry the host-only condition (RE-P078), and audio logs for both are not wanted; it is a story co-op feature, for another mod.
- **The datacube for both**, which is mod 111's two-player progression.
- **Loadouts on disk, manual save and load keys, save states:** a suspended cycle would become a save state.
- **The in-game menu itself:** it is built first as its own experimental mod (proposed name ReduxUI, waiting on the user), to learn what the game's UI allows and what it costs.
- **BootMenu and the developer maps:** left to the mods redesign SpeedrunKit started.
- **Switching parts while the game runs** beyond what `redux_coop reload` does today.

## Anti-goals

- A fix that brings a pile of new bugs. Each risky part ships behind a setting, off until a two-player test has seen it work (the user: "as long as in practice doesn't result in a ton of other bugs").
- A flash, cut or lock on the guest's screen that the game's own presentation would have avoided, or anything that could set off a seizure.
- Lag on either PC, above all the guest's.
- Writing the inventory beyond giving back exactly what was there.

## Facts from RE (read in code, untested unless said)

- **Moving a player from the host's PC (RE-P074):** `K2_TeleportTo` on the host's copy of either player holds. It goes through `TeleportSucceeded`, which sends `MulticastNetSetTransform` to every PC and sets the player's safe spot on the host. The message is not reliable, so the mover checks a moment later and repeats. `K2_SetActorLocation` is undone by the client's next move. The moved player's PC shows an instant cut.
- **The game's tether, asked by the host (RE-P075):** `PlayerController.TetheringComponent:ServerTetherToOtherPlayer(Reason)` on the host runs at once for the player whose component it is. It moves that player to the partner's safe spot, facing the partner. The moved player's PC plays the presentation with nothing installed there:
  - the lock: `GE_AllMovementAndCombatOff`, `GE_InteractOff`, `GE_GravityScaleOff` and an invulnerability request;
  - the glitch look;
  - a camera fade, full only for reasons 4, 8 and 16 (2.0 s);
  - 5 s of invulnerability after arrival.

  Fights block it (RE-P046), Algos's room included. The game's own "too far" is 260 m in a straight line or 100 m in height (the settings' 13,000 times `Tourist.Player.TetheringHorizontalDistanceMultiplier` 2.0), with a warning at 200 m or 75 m; RE-P046's 130 m was wrong (RE-P085). TowerCoop's README and `settings.lua` still say 130 m.
- **Cancelling a pending tether (RE-P085):** the game's own `CancelPendingTethering` is not reflected, but its effect is, on the host, in one game-thread step, for the mover's controller `PC`:
  1. `C = PC.TetheringComponent`, and go on only if `C:GetCurrentTetheringState()` is 2 (TryingToTeleport);
  2. `C.ReplicatedTetheringStatus.TetheringState = 0`;
  3. `C:OnRep_TetheringStatus()`;
  4. `PC:ForceNetUpdate()`.

  Nothing is left on either PC: the lock, invulnerability, gravity hold and fade only start at state 3. After step 3 the state must read 0 in the same step, or the write went to a copy. Never in states 3 or 4: a started tether finishes by itself, and a cancel after its fade has started would leave the screen black. The room streamer a pending request spawned removes itself 5 s later. After a cancel the guest's component may ask by itself a tick later, so a cancel and its `K2_TeleportTo` go in the same step.
- **What blocks a tether, and how the host reads each (RE-P085):**
  1. the mover inside one of the game's own teleports (no read), or `bIsAffectedByHazard`;
  2. the tag `Status.Player.PlayerTetheringOff` on either pawn;
  3. a cinematic, mover or partner (`IsInCinematicMode`);
  4. a hookshot, either pawn;
  5. the mover immobilised (`IsImmobilized`);
  6. a boss fight (`EnemyManager:IsBossFightInProgress`);
  7. any ride in the host's world (`TouristGameplayStatics:IsAnyPlayerMistElevatoring`);
  8. the destination room not ready on every PC (`IsRoomMPGameplayReadByRoomIndex`); a pending request itself spawns the streamer that loads it, so this one clears by waiting;
  9. for reason 16, the partner more than 2 m from his own safe spot.

  The game never moves a player into a room that fails block 8.
- **Safe spots (RE-P083):** the host refreshes a player's safe spot at every tick while the host's copy of them walks on safe ground. It never does so while riding, in the air, on a moving base, or near hazards. A teleport on the host sets it at once. After a Tower ride it follows a tick or two after the player stands in the new room. Reason 16 waits until the moved player's partner is within 2 m of his own safe spot; reasons 0, 4 and 8 don't. **So moves ask with reason 16.**
- **Elevators (RE-P076):** two pawns can ride one Tower elevator only if each PC rides its own copy for its own pawn. The guest's copy must start when the host's copy starts, with its destination selected and loaded, not at the press. `PickClosestTarget` must be true on both copies, so both arrive at the same point. The guest's PC must never ride `TT_Bottom_00`'s start elevator: it would give that PC a scored play mode.
- **Algos's attacks (RE-P077):**
  - Every PC runs each attack's bullets, beams and damage itself.
  - A hit counts only from the PC of the player it hits, so an attack the guest's PC doesn't show can't hurt him.
  - One known way a weapon copy stays hidden: `AGunBase::BeginPlay` hides it when its owner isn't a valid character yet. A weapon copy that begins play before the boss copy would stay hidden.
  - Not to do: firing weapons from the guest's PC.
  - Cheap to try: `SetActorHiddenInGame(false)` on hidden weapon copies, and `BP_TTBoss_TiltComponent:Start()`.
- **Phase 2 or 3 (RE-P079):** the developer menu's Switch Biome is `BiomeTransitionManager:EnterBiome_Async(config, 2, 'None')`. Made on the host, it takes the guest along. The clean way:
  - on each PC, `HMQGameBlueprintLibrary:SetGameInstanceCounter(ctx, 'TTPhaseCount', N - 1)` and `SetGameInstanceFlag` for the phase flags;
  - then on the host, `EnterBiome_Async(BC_TimelessTower_pN, 2, 'None')`.

  No profile write. No scored run starts at phase 2 or 3.
- **The partner's suit (RE-P080):** `Returnal.Player.RemotePlayerSuitType` is read on each PC once, when the partner's character is set up there:
  - 0: the Blueprint's default suit;
  - 1: `Default_Remote`;
  - 2: the game's default, the remote form of the partner's own suit;
  - 3: the partner's suit as worn.

  No save is touched. Never `StartSwitchSuit`.
- **Pedestals (RE-P081):** an item pedestal (`BP_ItemBox_C` and its children) re-rolls its item at every begin overlap of a player with its `Box_Trigger`. This happens in co-op, in the Tower, and on the host's PC only. The trigger is 40 m wide and 2 m high, so a jump and its landing re-roll it. The fix: once `ItemSpawned` is true, `Box_Trigger:SetGenerateOverlapEvents(false)` on that pedestal, never before the first spawn. Seen so far:
  - `TT_Reward_06`'s Curses version, whose two parasite pedestals open the exit;
  - 33 free pedestals in 13 other rooms.
- **Obolites (RE-P082):** obolites don't replicate. Each PC has its own, and each player can collect a whole drop.
  - **Lifetime, per PC:** `Min_Lifetime` 5 and `Max_Lifetime` 6 on `BP_ColCur_Small_C`, on the class default and on live ones.
  - **Pickup radius, per PC:** `CollectibleSucker.BaseSuckRadius` (300) times k, then `HandleMetaModsChanged`, after the character's begin play.
  - **How many drop:** rolled on the host only. The handle that touches nothing else is a `TouristGameplayStatics:SpawnLoot` top-up of the obolites-only group `EnemyLightTT` at a kill.
  - **What it touches:** memory only. But the game counts what is collected: `Stats.MoneyCollected` on the collector's PC, and in the Tower the host's score bonus for obolites, which feeds the host's local best and the `HighScore` flag.
  - **Load:** one host-to-guest call and one actor per obolite, per PC.
- **The log channel (RE-P084):** neither `ClientMessage` (host to guest) nor `ServerSendGenericSignalFromClient` (guest to host) is risky.
  - A flood only closes the connection; it doesn't damage memory.
  - The guest's console scrollback is bounded.
  - No quieter carrier exists.
  - The likelier source of any memory damage was 0.9.6's poll sending them from UE4SS's own thread, which 0.9.7 moved to the game thread.
- **From the fourth run (seen in game):** the host's PC kept the guest's 9 modifiers at 01:46, and at the rejoin at 01:47 gave back 0. The rejoin at 01:18 also gave back 0, while the gun, consumables and obolites came back.

## Approaches, as chosen

- **Moving a player.**
  - (a) `K2_TeleportTo` from the host: dependable, but an instant cut.
  - (b) The game's own tether, reason 16, asked from the host: full fade, the game's lock and invulnerability, a fresh safe spot, but blocked in fights and only to the partner's safe spot.
  - (c) Copying the tether's sequence in the mod: rejected. A lock that never comes off, and the fade needs code on the moved player's PC.
  - **Chosen:** (b) wherever the game allows it, (a) with its check and repeat where it doesn't (fights, Algos's room).
- **Riding together.**
  - The host's PC carrying both: impossible (RE-P076).
  - `AllowMultiplePlayers` on the Tower elevators: they have no route, so it applies to nothing.
  - **Chosen:** each PC rides its own copy, with RE-P076's fix.
- **The shared log.**
  - (a) A slim live channel.
  - (b) No live log, and a tool that merges the two PCs' files afterwards.
  - (c) Both.
  - **Chosen** (my call on RE-P084's evidence, the user's to override): (a). The channel is needed anyway for the version check and the server settings. The merge tool stays an option for later.
- **Loadout keeping.**
  - In memory on the host: **chosen**, as today.
  - On disk: rejected, a save state.
- **The obolites' count.**
  - A modifier's `LootSubCountMultiplier` needs a carrier modifier.
  - `MultiplyLootGroupCount` also multiplies health, proficiency and weapons in the Tower.
  - **Chosen:** the `SpawnLoot` top-up of `EnemyLightTT`, pending a cost test.

## 0.9.9 (done)

On GitHub main, 3a1aedd: `TowerCoop : 0` in `Mods/mods.txt` switches it off, and `Mods/mods-settings.lua` can set its settings (`DESIGN-mods-settings.md`).

## 0.10.0: correctness (low risk, on by default)

1. **The loadout keeps the modifiers through a leave.** When the partner leaves, the game removes their modifiers from the old character's inventory. `HandleMetaModifierRemoved` fires for each, and `NoteModifier` counts them as real removals, so the kept count reaches 0 before the rejoin.
   - **The fix:** removals from a character that is going stop counting. Going means its controller has left, `bActorIsBeingDestroyed`, or its player state is leaving.
   - **Tests:** a leave that removes every modifier, in `tc_tests` and the sim.
   - **Also:** a partner who left while down gets their loadout back (decided: they left because nobody could revive them).
   - **The restore stays exact:** what was kept, nothing more. Its log line lists what came back and what was left out, as now.
2. **Versions must match.** The hello carries each PC's version. When they differ, both PCs switch their co-op parts off and say so on screen and in the log: the follow, the rescue, riding, lifts, gates and the door. They keep the leaderboard stop on, so a co-op climb still sends nothing.
3. **The Tower stats show.** `coop_scoring` defaults to `"display"`: the score, multiplier, phase and room counters show, and nothing is sent. The game keeps its own local best, as in normal play.
4. **The parasite-room pedestals, host's PC, in co-op in the Tower.**
   - Pedestals are noted at begin play by class name, through the existing hook: `BP_ItemBox_C` and, in the Tower, its children `BP_ItemBox_CursesL`, `BP_ItemBox_CursesR` and `BP_ItemBox_Freebie` (RE-P081).
   - At each poll, a noted pedestal whose `ItemSpawned` is true gets `Box_Trigger:SetGenerateOverlapEvents(false)`, once, and a log line.
   - The room is confirmed: `TT_Reward_06`'s Curses version, the two "potion-like" parasite pedestals with no extractor, 30 to 40% of the Tower's parasite rooms by the user's count. Its other two versions have loose parasites and an extractor, and no pedestal. Not known yet: what exactly a jump resets, and whether it refills the empty pedestal after the choice; the log below shows both.
   - A debug setting logs each pedestal's `SpawnedItem` once a second, RE's proof without a tester.
5. **Algos's weapons, a read-only log on the guest's PC.**
   - His weapons (`BPW_TTBoss_GunWeapon_C`, `BPW_TTBoss_BeamWeapon_C`) are noted at begin play.
   - During his fight, each one's owner, attach parent, `bHidden`, `bIsFiring`, `bLocalIsFiring` and `FiringSeed` are logged when they change, and `BPW_GunEnemyWeapon_C:ShootBurst` is hooked and counted.
   - Behind a setting, off by default, the guest's PC shows a hidden copy (`SetActorHiddenInGame(false)`) and starts the tilt component. That stays off until the log of a test says what is hidden.
6. **The tether's distance in the docs.** The README and `settings.lua` say the game's tether pulls past 130 m; it is 260 m in a straight line, or 100 m in height (RE-P085).
7. **The partner's suit.** A per-PC setting `partner_suit`, 0 to 3, default 2 (the game's own). It is written to `Returnal.Player.RemotePlayerSuitType` at load and at reload. It takes effect at the partner's next set-up (a join or respawn), and the log says so.

## 0.11.0: together (behind settings, off until a test has seen them)

1. **Moves both ways** (`follow_both_ways`).
   - The host's PC decides and moves. One mover at a time, so two moves never cross.
   - After a separation by a ride, a portal, a fall or a section change, the player left behind is moved to the player who went first. Within one room nobody is moved without a ride, since the open halls of the later phases are wider than any distance.
   - The move asks the game's tether, reason 16, for the player to be moved. A blocked request is not refused: it stays in TryingToTeleport while any block holds. So the host's PC first reads the moved player's tether state and reason (a request of the game's own may already be pending), then blocks 2 to 7 and 9 above, and asks only when they clear. Block 8, the room not ready on the mover's PC, can't be cleared first: the request's own streamer loads the room, so that pending time is loading.
   - A request still pending 10 s after it was asked, with the room ready (block 8 clear), is cancelled with RE-P085's four steps, and the player is moved with `K2_TeleportTo` in the same step (the waiting question below). Never while the room isn't ready: the game never moves a player into one.
   - Where the game blocks the tether for good (Algos's room), the move is `K2_TeleportTo` on the host, checked 1.5 s later, at most three tries.
   - While a request is pending, the guest's PC reads TryingToTeleport, so her own fallback waits, and the host's room hold keeps her room for at most 30 s. The two waits must agree.
   - The guest's own follow (her PC's `K2_TeleportTo`) stays the fallback for what only her PC knows: her room gone under her, or a fall.
   - The rescue of a partner who is down (0.9.7) stays as it is, and is the only move whose target may be down.
   - **Left to the builder:** how "who went first" is computed, for example from the times each player's room index changed.
2. **The guest may start a ride** (`guest_rides`).
   - Today her PC shows no prompt on the Tower's elevators (0.9.1). With the setting on, her press starts the host's ride, as mod 111 does, and both PCs ride their own copies (item 3).
   - **Before building:** ask priority RE what a guest's press does on each PC today (RE-P047, RE-P076) and how to turn it into the host's ride with no side effects on the host's character.
   - Never on `TT_Bottom_00`'s start elevator.
3. **Both ride** (`ride_along`, kept off until tested).
   - The guest's PC starts its own copy when the host's copy starts, not at the press.
   - `PickClosestTarget` is set on both copies.
   - The room holds (`hold_rooms`) stay as they are.
4. **Server settings.**
   - Settings split into two groups:
     - *general*, each player's own: panel, notices, keys, log, suit;
     - *server*, decided by the host: follow, rescue, tether, gates, client triggers, scoring, riding, obolites, phase start.
   - The host's server values go to the guest's PC at the hello, at each change (`redux_coop reload`, and later the menu's close), and at each phase start, end or transition.
   - The guest's PC uses them and logs any difference from its own file.
   - The message format is the builder's, within item 2 of 0.12.0.
5. **Phase 2 or 3 start** (`redux_coop phase 1|2|3`, host, in the Tower's bottom room).
   - Each PC sets `TTPhaseCount` to N - 1 and the phase flags. The host sends the guest's PC its part first, over the channel, and waits for its answer.
   - Then the host calls `EnterBiome_Async(BC_TimelessTower_pN, 2, 'None')`.
   - No profile write. The boss achievement is left to the game.

## 0.12.0: quality of life

1. **Obolites** (server settings, 1x to 3x, default 1x). They apply only in the Tower, while the climb has a partner (my call: a solo climb reaches the leaderboard, so it never gets a score the mod raised, and story co-op is out of scope):
   - **lifetime:** `Min_Lifetime` and `Max_Lifetime` on `BP_ColCur_Small_C`'s class default and on live obolites, each PC;
   - **pickup radius:** `CollectibleSucker.BaseSuckRadius` × k, then `HandleMetaModsChanged`, each PC for its own character after its begin play;
   - **count:** by default the drop stays the game's own size, and each collected obolite adds k - 1 more with `Inventory:AddMoney` when the local copy's `OnCollected` runs, on each PC for its own player: the same money with no extra actors or messages (my call, since only performance matters to the user). As an option, the host's PC tops up each kill with `SpawnLoot` of `EnemyLightTT` instead, for more obolites on screen, after a test of what it costs on the guest's PC;
   - **the score:** with `"display"` scoring, more obolites raise the host's Tower score, local best and `HighScore` flag. The user accepts that, since a co-op climb is never uploaded (26 Dec: "only performance matters"); the leaderboard stop stays as it is.
   - **the load:** the count is the costly one: each extra obolite is one more host-to-guest call and one more actor on each PC, and the Tower's obolites are not pooled. Lifetime and radius add no calls and no actors. If 3x is too heavy on the guest's PC, the same money comes without extra actors: the number is left alone, and each collected obolite adds k - 1 more with `Inventory:AddMoney` when the local copy's `OnCollected` runs (RE-P082).
2. **The slim live channel.**
   - It carries the hello, the server settings, the panel's numbers, marks and events. Snapshots and activity lines stay in each PC's own log.
   - Lines are batched, at most one message every few seconds (the interval is the builder's), with the numbering and gap count of today.
   - The hook keeps copying each string at once, as it does.

## Later

- **The settings menu,** once ReduxUI has shown what such a menu costs: TowerCoop's general and server settings in game.
- **The downed partner,** after the next test of 0.9.8's rescue and safe spot.
- **The log merge tool,** if the user wants every line of both PCs in one file.

## Tests

- **Each version:** `tc_tests` and the four `tc-sim` scenarios grow with every item, and the repo's checks pass (syntax, locals, luacheck, `check_mods_switch.py`, `md-tests`).
- **The next two-player run** (0.9.8 or 0.10.0, both PCs):
  - 0.9.7's and 0.9.8's own steps (the README's test steps);
  - a leave and rejoin with modifiers;
  - a jump on a pedestal in the Curses choice room;
  - Algos's fight with the weapon log on;
  - the guest shooting Algos alone: does his health fall?
  - a version mismatch on purpose.
- **0.11.0 runs** with one setting on at a time.

## Waiting on the user

- **A tether that doesn't fire:** when the host's request for the game's tether is still pending 10 s after every readable block cleared, the mover can:
  - go on waiting: no cut, but she can stay stranded;
  - move her at once with `K2_TeleportTo`: a cut, and the old request may still fire later;
  - force it by setting the partner's safe spot where he stands: she may land in mid-air or a hazard.

  RE-P085 found a clean cancel, so the second option leaves nothing behind: a request still pending 10 s after it was asked, with the room ready, is cancelled and replaced by `K2_TeleportTo` in the same step. My pick.

- **The menu mod:** its name, ReduxUI, and its F1 key (the UI lab session asked).
- **The shared log:** the slim live channel is my call; the user may prefer the merge tool.

## Left to the builder

- Setting names and defaults not given above.
- Log wording.
- How "who went first" is computed.
- The channel's batching interval.
- The order of items within a version.
