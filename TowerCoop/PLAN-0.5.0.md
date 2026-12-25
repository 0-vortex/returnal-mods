# TowerCoop 0.5.0: a real co-op Tower (step 3), the plan

Written 25 Dec 2026 from RE-P046 to RE-P050 in returnal-save-editor (`research/reverse-engineering/priority/README.md`). Nothing here is built yet: it waits for the user's go-ahead and for the answers listed under "Open". Steps 1 and 2 are TowerCoop 0.1.0 to 0.2.1; 0.3.x adds the co-op key and the partner's loadout, and 0.4.0 keeps co-op climbs off the leaderboard.

## What "real co-op" needs, and what the game offers

| Need | What the game does now | What a mod can use |
|---|---|---|
| Both ride an elevator | A Tower elevator has no network leg: its ride runs only on the machine that ran the interact, which is the host for either player's ride, and moves one pawn (RE-P049, RE-P047) | Each PC's own copy of the elevator can run `SelectDestinationAndStreamRoom()`, then `ExecuteRoute(Controller, Pawn)`, for its own player (RE-P049) |
| Rooms loaded for both | Each PC keeps rooms near its own focus objects: both pawns, and its own elevators' two focus components, released 5 frames after a ride (RE-P049) | `LevelGenStreamingFocus:AddToStreamer()`, `TouristGameplayStatics:ModifyRoomActiveCountAtLocation(ctx, Location, bActivate)`; the host has to hold a room too (RE-095) |
| One score | One play mode, on the host's PC, bound to the host's character; the guest has none (RE-P050) | The play mode's handlers are reflected: `HandlePlayerKilledActor`, `HandlePlayerDamagedEnemy`, `HandlePlayerItemCollected` (RE-P049) |
| Section changes | The switch reaches the guest's PC, but moves no player (RE-P048) | A ride on the guest's own PC ends in the next section's boot layer, which the guest's PC has loaded |

## The plan: each PC rides its own copy (Lua, no DLL)

1. **The guest rides with the host.**
   - **When:** on the guest's PC, the host's pawn starts riding (movement mode none or flying) in the room the guest stands in. Before that, TowerCoop's follow has already brought the guest there.
   - **Which elevator:** the guest's PC picks its own copy of the room's elevator that is nearest to where the host stood. Each copy selects its destination by itself while its machine's own player is in its room (RE-P049).
   - **The ride:** the guest's PC calls `ExecuteRoute(GuestController, GuestPawn)` on that copy. The ride moves the guest's own pawn on the guest's PC, and the server takes the client's position (RE-P050).
   - **Result:** both arrive together, each by a ride of the game's own. The host's ride is untouched.
   - **Fallback:** if the call is refused or the guest doesn't move, TowerCoop's follow moves the guest at the arrival, as 0.1.0 does.
2. **What that also fixes.**
   - The guest's own ride holds both its ends on the guest's PC (its source and destination focus), so the rooms stay loaded under the guest.
   - A section elevator raises the guest's own `TTPhaseCount`, so the guest's HUD phase and `GetTimelessTowerPhase()` follow the host's (RE-P048).
   - The guest arrives in the next section's boot layer before the switch, so nothing unloads under it. The gate tethers of 0.2.0 then become a fallback.
3. **Rooms held for the late one.**
   - On the host: when the guest's ride starts (seen from the guest's pawn), hold the destination with `ModifyRoomActiveCountAtLocation(…, true)` until the guest has arrived, then release it with `false`.
   - On each PC: `AddToStreamer()` on the ride's destination focus again, if the elevator released it before that PC's player arrived.
4. **The score: the user's call** (below).
5. **A C++ plugin is not needed for this plan.** Every call above is reflected, so Lua reaches it. A UE4SS C++ mod is for hooking native code that isn't reflected: the exported functions of RE-P049 #14, such as the tether's block test, should the Lua route fail. The Tower elevator's own functions are Blueprint bytecode, with no native code to hook.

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

## Open (questions for priority RE, sent 25 Dec)

1. `ExecuteRouteInternal` run on a client's own copy, step by step, without authority: what "the reward" is and where it spawns, `SetRoomCleared`, the deterioration pause, the ride player, the listeners of `OnElevatorTransitionStart` and `OnElevatorTransitionComplete`, and what `TTPhaseCount` plus 1 and the `TTPhase…Complete` flags write (profile flags count as save data).
2. `ExecuteRoute` from Lua: its own tests (destination selected and loaded, the combat test), and what the instant transition does on a client.
3. Choice B: what `BeginTimelessTower()` on the guest's PC sets up, and what the guest's play mode writes during and at the end of a climb (the profile's best, Stats, flags, the submission).
4. Whether a level's elevator has the same object name on both PCs, so the guest's PC can match the host's elevator by name, not by distance.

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

- Steps 1 to 3 of the plan: about a day to build, with the `tc-sim` scenarios extended, and then one or two two-player sessions to settle what the reading can't, such as whether the guest's copy rides when asked.
- Choice B adds nothing to build. Choice A would be half a day, but needs the rule changed first.
