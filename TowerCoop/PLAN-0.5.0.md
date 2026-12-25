# TowerCoop 0.5.0: a real co-op Tower (step 3), the plan

**Built as TowerCoop 0.5.0 (25 Dec 2026)**, the user's go-ahead: the guest rides along (`ride_along`), the host holds the rooms (`hold_rooms`), and the follow is the fallback. The points under "Open" are for the first two-player test.

Written 25 Dec 2026 from RE-P046 to RE-P050 in returnal-save-editor (`research/reverse-engineering/priority/README.md`). Nothing here is built yet: it waits for the user's go-ahead and for the answers listed under "Open". Steps 1 and 2 are TowerCoop 0.1.0 to 0.2.1; 0.3.x adds the co-op key and the partner's loadout, and 0.4.0 keeps co-op climbs off the leaderboard.

## What "real co-op" needs, and what the game offers

| Need | What the game does now | What a mod can use |
|---|---|---|
| Both ride an elevator | A Tower elevator has no network leg: its ride runs only on the machine that ran the interact, which is the host for either player's ride, and moves one pawn (RE-P049, RE-P047) | Each PC's own copy of the elevator can run `SelectDestinationAndStreamRoom()`, then `ExecuteRoute(Controller, Pawn)`, for its own player (RE-P049) |
| Rooms loaded for both | Each PC keeps rooms near its own focus objects: both pawns, and its own elevators' two focus components, released 5 frames after a ride (RE-P049) | `LevelGenStreamingFocus:AddToStreamer()`, `TouristGameplayStatics:ModifyRoomActiveCountAtLocation(ctx, Location, bActivate)`; the host has to hold a room too (RE-095) |
| One score | One play mode, on the host's PC, bound to the host's character; the guest has none (RE-P050) | The play mode's handlers are reflected: `HandlePlayerKilledActor`, `HandlePlayerDamagedEnemy`, `HandlePlayerItemCollected` (RE-P049) |
| Section changes | The switch reaches the guest's PC, but moves no player (RE-P048) | A ride on the guest's own PC ends in the next section's boot layer, which the guest's PC has loaded |

## The plan: each PC rides its own copy (Lua, no DLL), as RE-P055 reads it

None of the elevator Blueprint's 108 functions tests authority, local control or co-op: every step runs on the PC that calls it, for that PC's copy and managers (RE-P055).

1. **The guest rides along.**
   - **When:** on the guest's PC, the host's pawn starts riding (movement mode none or flying) from the room the guest is in. TowerCoop's follow has already brought the guest there.
   - **Which elevator:** the guest's own copy of that room's elevator, matched by its `ElevatorRoomIndex`. Room indices are what the game itself passes between PCs. Only `TT_Reward_10` has two elevators; there, the one nearest the host is taken. The object name is no help, since 54 of the 63 Tower maps name it `BP_TimelessTowerElevator_2`.
   - **First check** that the destination is loaded there (`IsDestinationLoaded()`): `ExecuteRoute` tests only that its destination actor exists, and that exists only once the destination room is loaded on that PC.
   - **The ride:** `ExecuteRoute(GuestController, GuestPawn)` on that copy. On the guest's PC it:
     - adds its source to the streamer;
     - marks an optional destination as used;
     - spawns the ride player, which moves the guest's own pawn, as the server takes the client's position (RE-P050);
     - fires its start event;
     - for a section elevator, raises the guest's own `TTPhaseCount` (game-instance memory, not save data);
     - marks the room cleared there (minimap, counts, the run's own statistics);
     - shows that copy's reward. It pays nothing: the payout runs only from `Interact`.
   - **A section elevator** also gets `MarkPhaseAsComplete()` on the guest's copy, so the guest's phase flags keep up; only `Interact` sets them otherwise.
   - **The start elevator** makes the guest's PC begin a Tower of its own: `TT_Bottom_00`'s script calls `BeginTimelessTower()` there at the ride's end. That would be a second score, written to the guest's profile and submitted from the guest's account (RE-P055). The 0.4.x guard runs on both PCs and empties that play mode at once, so the guest has no score either.
   - **Fallback:** if the destination isn't loaded, the call fails, or the guest ends up elsewhere, the follow moves the guest to the host at the arrival, as 0.1.0 does. A copy's choice of destination reads that PC's own data and used marks, so it is not proven to match the host's; the follow covers that too.
2. **The host holds the rooms for the guest.** The guest's PC can only load a room the host's has loaded (RE-095). When the host's own ride starts, the host's PC holds both ends with `TouristGameplayStatics:ModifyRoomActiveCountAtLocation(…, true)`:
   - the source, where the host stood;
   - the destination, its copy's `GetDestinationActor()`.

   It lets them go with `false` once the guest's room index says the guest has arrived, or after 30 s.
3. **What that fixes:**
   - both arrive together, each by a ride of the game's own;
   - neither end unloads under the guest;
   - the guest's HUD phase follows the host's;
   - at a section change the guest arrives in the next section's boot layer with the host. The gate tethers of 0.2.x and the follow become the fallback.
4. **No C++ plugin.** Every call above is reflected. A native plugin would only be needed to hook native code that isn't reflected, should the Lua route fail.

## The score: the user's decision, and what it needs first

**Settled (25 Dec): no score at all in co-op** (the user's choice; `coop_scoring = "none"`, 0.4.1). So the choices A, B and C below are moot: a co-op climb has no play mode from the moment it has a partner, and the panel shows both players' kills. When step 3 gives the guest its own start-elevator ride, the guest's PC would get a play mode of its own, and the same guard empties it there.

**Built in 0.4.0** (RE-P054): `coop_scoring` "none" (no play mode in a climb begun in co-op) or "display" (the score shown, nothing sent); either way the play mode is emptied just before the end of a climb that had a partner. What follows is how it was decided.

**Decided (25 Dec): a modded co-op climb stays off the Tower's leaderboard.** That means neither the host's score nor a guest play mode's, because the board is for solo climbs. So the first piece of 0.4.0 is a stop on the submission, as narrow as it can be. It must not zero a score, as Str4ng3's mod does, and must write nothing else. From RE-P029, the chain is:

- the play mode's end (`0x1800cfe30`, slot `+0x268`, on any end of the climb) calls `CalculateScore(true)`, then the manager's submit (`0x1800fed40`);
- that calls `UTouristSocialManager::SubmitTimelessTowerScore` (`0x1804e2ef0`), which queues `SubmitArcadeScore`;
- the queued task calls Sony's `FLeaderboardInterface::SubmitScore`.

The profile's local best is written on every tick of the play mode (`0x1800ebef0`). A climb with no play mode has no score, no submission and no best, as a booted climb doesn't. Two ways are being weighed with priority RE:

1. **Unscored by the game's own state:** a co-op climb without a play mode, if Lua can leave the manager without one right after `BeginTimelessTower` (a UE4SS post-hook). It would cost the HUD's score, phase and room counters and the multiplier's decay for that climb.
2. **The submission alone stopped:** a native UE4SS hook on the narrowest exported function of the chain, if skipping it leaves nothing half-done. The climb keeps its play mode, its HUD and its local best.

Open with the user: whether a co-op climb should also leave the profile's local Tower best alone. Way 1 does that by itself; way 2 needs more.

The choices below were written before the decision. With the submission stopped, B becomes display-only: each player's own play mode counts for the panel, and nothing goes to the board. A stays against the rule. C remains the simple fallback.

Before the decision, the project's rule "never write or change a score" left three choices:

- **A. Feed the guest's events into the host's play mode** (RE-P049's route). One score for both, the multiplier still from the host's adrenaline, and the host's leaderboard submission then includes the guest's kills. This changes a score: against the rule.
- **B. Each player's own play mode, the game's.** The guest's ride of the start elevator, step 1 of the plan, would broadcast `OnElevatorTransitionComplete` on the guest's PC. `TT_Bottom_00`'s script then calls `BeginTimelessTower()` there too, as it does on the host's (RE-P050). The guest gets a play mode of its own, bound to the guest's character, counted and submitted by the game. The mod writes no score, but a co-op climb then sends two solo-looking submissions.
- **C. The host's score only, as now,** and a team line on the panel adding both players' kills. Display only.

My recommendation is B if two submissions are acceptable to the user, and otherwise C. B needs the start elevator's ride on the guest's PC, which step 1 gives anyway; to keep C with that ride, the guest's play mode would have to be prevented, which the mod can't do without changing what the game submits.

## Open

All four questions of 25 Dec are answered by RE-P055. Not read yet, and so for the first two-player session:

- what the ride's mist effect does to a pawn without authority (its invulnerability during the ride);
- whether `BP_ElevatorReward` replicates (the guest's copy shows its own);
- whether each PC's copy picks the same destination in every case;
- what the start elevator's `ResetStats()` on the guest's PC does to the host's copy of the guest's player state.

## The partner's own loadout after a rejoin (the user's item 3)

**Built in 0.3.1** from RE-P053:

- **What 0.3.1 does:** the host's PC keeps the partner's maximum health, proficiency and modifiers, and gives them back 2 s after a rejoin.
  - The calls are `ServerCollectArtefact`, `SetMaxHealth` and `SetLevel`; none writes a flag or a statistic.
  - Proficiency comes back at most one level under the maximum, because of the `MaxProficiency` trophy.
  - At most four parasites come back, because of `MaxParasites`.
- **Still open, with priority RE:**
  - the weapon: how its level and traits are made, and whether `CollectWeaponClass`'s pickup writes a statistic;
  - consumables: the fields of `GetPocketItemStack`, for `Server_CollectItem`;
  - obolites: what the partner's own game writes when `AddMoney` replicates.
- **A cleaner route** would be the game's full character snapshot (RE-168's persistent data). It is native only, so it would need the C++ plugin.

## Size

- Steps 1 to 3 of the plan: about a day to build, with the `tc-sim` scenarios extended. Then one or two two-player sessions to settle what the reading can't: whether the guest's copy rides when asked, and the four points under "Open".
- The score needs nothing more: no score at all in co-op is built (0.4.1), on both PCs.
