# TowerCoop

Version 0.9.7, on Nexus as [Redux Tower Co-Op](https://www.nexusmods.com/returnal/mods/113) (mod 113). **Partly tested: four two-player runs (25 and 26 Dec 2026) had the co-op key, the door and its gate tethers, the tether off, the follow at every room, section changes, the shared logs, the leaderboard stop, Algos shown and his doors opened on the guest's PC, and the Pylioid's portal kept harmless there working; 0.9.7's fixes have not run in game yet. It ships switched off.** A helper for two players in the Tower of Sisyphus. The game makes the Tower for one player: its door refuses a session, and everything behind it works for the host alone (RE-P046 in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)). TowerCoop smooths over the worst of it:

- **(a) the tether off in the Tower**, so the game stops pulling the guest around and blacking out the screen;
- **(b) go to the host:** the guest is moved to the host after each elevator ride, at a new section, when the guest's room is gone, and after a fall, as soon as the host's room is loaded on the guest's PC. F3 does it by hand;
- **(c) the black screen fixed:** when the game's tether stops half-way, the camera is faded back in, and a black an instant transition left behind is lifted once it has stopped;
- **(d) the guest into Algos' arena** as the host gets there, before the fight;
- **(e) a panel on both screens** with both players' kills (and, with `coop_scoring = "display"`, the host's score and multiplier);
- **the Tower's door opens in a session** (0.2.0), and both players can ride it;
- **the game's own gates** (0.2.0): a tether trigger at each of the Tower's three gates, as the story's co-op exits have, so the game brings the guest beside the gate before the next section is entered;
- **the co-op key** (0.3.0): F7 puts a Chronosis in front of you and opens its lobby screen, wherever you are. It is also the way back in for a partner who dropped;
- **the partner's loadout kept** (0.3.1 to 0.9.0): a partner who comes back gets their maximum health, proficiency, modifiers, gun, consumables and obolites back;
- **co-op climbs kept off the leaderboard** (0.4.0): a climb with a partner never sends its score;
- **riding together** (0.5.0): the host's PC keeps both rooms of the host's ride loaded until the guest is there, and with `ride_along` (off by default since 0.9.5) the guest's PC also rides its own copy of that elevator;
- **one log tells the whole run** (0.6.0): each PC's TowerCoop sends its events, snapshots and marks to the partner's log, and logs what it sees of the partner itself, so the log of whoever tests is enough ("Reading the logs", below).

**Both players install it.** It writes no score, no statistics and no save data. Its only files are its own logs, in its `logs` folder. By the game's own rules a guest's profile keeps almost nothing of a co-op climb: Algos's kill flags go when the session ends, and his kill counts only if the profile already had one ("What a guest's profile keeps", below).

**Light on both PCs** (0.9.6, 0.9.7): no search or lookup of the game's objects runs on a timer, and the poll and the mod's other waits run on the game thread. The actors the mod needs are noted when they begin play ("What the mod finds", below).

## Before you play

- **Both ride the door, together.** The door strips each rider's gear, as it does alone (`RemoveGear`, RE-P052). Its ride runs on the host's PC for either rider, so a guest's ride also clears the host's suspended cycle, as the host's own ride does, and nothing of the guest's (RE-P052). A guest who rides first waits in the door room; the Tower loads when they get there (`client_triggers`).
- **Only the host starts an elevator** (0.5.0). Since 0.9.1 the guest's PC shows no prompt on the Tower's elevators; a guest without 0.9.1 who presses one anyway leaves it stuck at "LOADING" for the host until the host's PC frees it, once that ride is over ("Riding together"). A guest who uses an elevator's prompt themselves rides on the host's PC, with that ride's effects on the host's character (RE-P047). The follow brings the guest after each of the host's rides. With `ride_along` on (off by default since 0.9.5), the guest just stands in the host's room, and when the host's ride starts the guest's PC rides its own copy of that elevator ("Riding together", below).
- **Use it on its own.** Other mods that change the tether or move the guest do the same jobs, and get in each other's way.
- **The Pylioid's portal is the host's** (0.9.3, 0.9.7). The host's portal carries the host, and the follow brings the guest after the trip, as after any of the host's rides. In the fourth run the guest's PC could remove none of its portals, as the engine refuses for an actor the host's PC sends; since 0.9.7 it reads each portal's role, leaves one that is the host's, and switches its collision and look off as it appears, as 0.9.6 did after a failed removal.
- **Revive a downed partner before you ride.** The host gets a notice when the guest goes down. In the Tower, a partner who has been down and still more than `down_rescue_m` (50 m) away for 3 s has the other player moved to them, and F3 does it at once (0.9.7, "The rescue", below). A guest who is down can press F3 to be moved to the host.
- **No score in co-op** (by design): with the default `coop_scoring = "none"` a co-op climb has no score at all, and the panel shows both players' kills only. The game keeps none for the guest anyway: the Tower's score belongs to a play mode that only the host's PC starts (RE-P050).
- **A section change may still drop the guest for a moment.** The gates' tether triggers should bring the guest beside the host before the section switches ("The gates", below). If they don't, the old section unloads under the guest, who is moved to the host once the new section runs and may take a fall's damage once.
- **Co-op climbs stay off the leaderboard**, which is for solo climbs. Since 0.4.0 a climb that had a partner at any point sends nothing when it ends. With the default `coop_scoring = "none"`, a climb that begins in co-op has no score at all: nothing on the HUD's score, multiplier, phase and room counters, no local best, none of the Tower's activity flags. See "Off the leaderboard" below. TowerCoop has to be on both PCs for this: each PC sends its own climb's score.

## Install

On both PCs:

1. Set up UE4SS as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal).
2. Copy the `TowerCoop` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`.
3. Rename its `enabled.txt.off` to `enabled.txt`; that file makes UE4SS start it.
4. Start the game. `Win64/ue4ss/UE4SS.log` gets `[TowerCoop] 0.9.7 loaded`, and at the first spawn `[TowerCoop] started`. The same lines go to a new file in `TowerCoop/logs/`, one per game session.

Then start co-op as usual, walk to the Tower's door together and ride it, and type `redux_coop` in the console: the first line says whether this PC is the host or the guest. If the door stays shut, that's a fault in TowerCoop: send your log ("Reading the logs", below). To switch it off, rename the file back to `enabled.txt.off`. To uninstall, delete the folder.

## Keys and commands

- **F3** (guest): go to the host now, as soon as the host's room is loaded here. It works outside the Tower too, and for a guest who is down. In the Tower, with a partner who is down, F3 on either PC moves you to them (0.9.7). On the host otherwise it only says so. `go_key` and `go_modifier` in `settings.lua` change it.
- `redux_coop` in the console: what TowerCoop sees (host or guest, the biome, the tether, what the follow waits for, the numbers) and its last eight events.
- `redux_coop go`: the same as F3.
- **F7** (either PC, alone): the co-op key (below). `redux_coop coop` does the same. `coop_key` and `coop_modifier` change it.
- **F8** (either PC): a mark. `MARK 1`, `MARK 2` and so on go into both PCs' logs, each with a snapshot of both players, and the partner gets a notice. `redux_coop mark <note>` does the same with a note, such as `redux_coop mark guest fell through the floor`. `mark_key` and `mark_modifier` change it.
- `redux_coop fadein`: fades the screen and the camera back in now, for a black screen the mod missed (0.9.3), and on the guest's PC releases a hold left on you; a hold on the host's PC or alone is the game's own and is left alone (0.9.6).
- `redux_coop lift` (host): restarts the elevators of your room, for one stuck at "LOADING" after the guest pressed it (0.9.1, below). The host's PC does it by itself once such a ride is over.
- `redux_coop gates`: what this PC sees of the door and the Tower's biome triggers: each trigger's gate, config, `CanBeTriggeredByClient`, box and tether trigger. The test plan asks for it at each gate.
- `redux_coop tether off`, `redux_coop tether game`, `redux_coop tether auto`: the tether's distances off, the game's own, or back to the setting (off in the Tower only), for this session.
- `redux_coop panel on`, `redux_coop panel off`: for this session.
- `redux_coop reload`: reads `settings.lua` again (a new go key needs a restart).

The output goes to the console, to `UE4SS.log`, prefixed `[TowerCoop]`, and to TowerCoop's own log file.

UE4SS's key binds fire even while the console is open, so keep TowerCoop's keys on keys you don't type with there. Until 0.6.4 the defaults were HOME and END, the console's cursor keys: editing `redux_coop mark …` opened a Chronosis or set a mark.

## Settings

[`settings.lua`](settings.lua), one line each. Each PC reads its own; the table says where a setting matters.

| Setting | Default | Where | What it does |
|---|---|---|---|
| `tether_off` | `true` | host | The tether's four distances at `tether_distance` in the Tower, the game's own outside it |
| `tether_distance` | `9999999` | host | In cm. The game's own are 13,000 and 10,000 (teleport), 10,000 and 7,500 (warning) |
| `follow` | `true` | guest | Go to the host by itself. With `false` only F3 does |
| `follow_delay_ms` | `1500` | guest | After the host's room change, so the host has stepped off the elevator |
| `boss_delay_ms` | `300` | guest | The same for the boss room |
| `follow_min_distance` | `2500` | guest | In cm: closer than this to the host, in the same room, nothing is done |
| `follow_timeout_s` | `30` | guest | Give up when the host's room does not load in this time |
| `fall_seconds` | `4` | guest | Falling this long counts as a fall |
| `down_rescue_m` | `50` | both | In m. In the Tower, a partner who has been down and still farther than this for 3 s has you moved to them, at most three times while they are down (0.9.7). `0` switches it off; F3 still works |
| `method` | `"self"` | guest | `"self"`: the guest's PC moves the guest. `"tether"`: it asks the game's tether instead (below) |
| `go_key`, `go_modifier` | `"F3"`, `"none"` | both | Any name of UE4SS's `Key` table; `"shift"`, `"control"` or `"alt"`. The host's moves the host only to a partner who is down |
| `fade_fix` | `true` | both | The black-screen fix |
| `panel`, `panel_corner`, `panel_size` | `true`, `"upper-left"`, `10` | both | The panel and where it sits: `upper-left`, `upper-right`, `left`, `right`, `top-left`, `top-right`, `bottom-left`, `bottom-right` |
| `notices` | `true` | both | Short notices on screen when the mod moves you, gives up, or the partner goes down |
| `door` | `true` | both | The Tower's door opens in a session, and both can ride it; alone it is the game's own |
| `gate_tether` | `true` | host | A tether trigger at each of the Tower's three gates (below) |
| `gate_margin` | `1000` | host | In cm: the tether trigger's boxes are the gate's grown by this on every side |
| `gate_wait_s` | `15` | host | A gate still waiting for the guest after this long is let go, and the guest is moved after the switch |
| `coop_key`, `coop_modifier` | `"F7"`, `"none"` | either | The co-op key; a key equal to the go key leaves it off |
| `coop_scoring` | `"none"` | both | `"none"`: a climb with a partner has no score at all from the moment the partner is there, and the panel shows kills only. `"display"`: its score shows and the local best is kept, but nothing is sent. Either way nothing goes to the leaderboard |
| `ride_along` | `false` | guest | When the host's elevator ride starts from the guest's room, the guest's PC rides its own copy of that elevator |
| `ride_near` | `1000` | both | In cm: how near its room's elevator the rider stood for a riding movement to count as a ride (below). 100 to 10000 |
| `ride_held` | `true` | guest | With `ride_along` on: in the Tower, the game holds the guest still and invulnerable during the guest's own rides, as it holds the host (below). Without it, nothing |
| `hold_rooms` | `true` | host | While the guest rides, the host's PC keeps the ride's two rooms loaded, until the guest is there or for 30 s |
| `keep_loadout` | `true` | host | A partner who comes back gets their maximum health, proficiency, modifiers, gun, consumables and obolites back (below) |
| `keep_weapon` | `true` | host | The gun is part of that; `false` leaves it out and keeps the rest |
| `share_log` | `true` | both | This PC's events, marks and snapshots go to the partner's log, and the partner's come here |
| `log_file` | `true` | both | TowerCoop's lines also go to a file of their own, `logs/towercoop-<date>_<time>.log`, one per game session |
| `snapshot_s` | `15` | both | A snapshot of both players every this many seconds, in co-op or in the Tower; 5 to 300 |
| `mark_key`, `mark_modifier` | `"F8"`, `"none"` | both | The mark key; a key equal to the go or co-op key leaves it off |
| `client_triggers` | `"door"` | host | Which Tower biome triggers count the guest: `"off"`, `"door"` (the door room's load trigger) or `"all"` (every load trigger, and the sections' enter triggers) |

A value the mod can't use is named in `UE4SS.log`, and its default is used.

## How it works

All of this rests on the game's code and files as [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) read them (`research/reverse-engineering/priority/README.md`). Three two-player runs have seen part of it work ("Changes", below).

- **Where you are.** The Tower is biome 13 or 14 (RE-076), asked of the biome manager every 250 ms with its state (2 is running, RE-079). Host or guest comes from `TouristMultiplayerStatics` (`IsMultiplayer`, `IsMultiplayerClient`), as Nexus 60 asks it; the other player is `TouristGameplayStatics:GetOtherPlayerCharacter`.
- **(a) The tether** (RE-242, RE-P046) runs on the host for the guest: past 130 m (100 m upwards) it pulls the guest to the host, with a fade to black. The mod writes the four distances of `DA_PlayerTetheringSettings.DefaultSettings` in memory, reads them back, and puts the game's own back outside the Tower; the asset on disk is never touched. With the distances raised the game also stops pulling the host back to a downed guest (`TooFarDowned`); the rescue does that job in the Tower since 0.9.7 (below). The lockdown and teleport-pad tethers are not distance tethers and still work.
- **(b) Going to the host** runs on the guest's PC. Every PC keeps both players' room numbers (`PlayerCharacter:GetCurrentRoomIndex()`), and the host's surroundings load on the guest's PC by themselves, since the host's character is a streaming focus there (RE-P050). A follow starts when the host's room number changes, when the biome is running again after a load (a new section), when the guest's own room is no longer loaded on the guest's PC, after `fall_seconds` of falling, or at F3. It then waits until the host stands on the ground (not riding, not in the air), the guest is not down or riding, the game's tether is not moving the guest, the section runs, and `TouristGameplayStatics:IsRoomLoaded` says the host's room is shown here. It also waits while the game moves the guest itself on his PC: a ride or an instant transition on any elevator copy there, or a cinematic (0.9.4, RE-P067); a move in the middle of one cuts its end. One that runs past 20 s is taken as a leftover and no longer waited for (0.9.6). Then the guest's PC moves its own character next to the host with `K2_TeleportTo`, and puts right what the game's transitions leave behind: the camera's floor collision, and the teleport's departure pose (`AM_TeleportStart`); any other montage is the player's own and plays on (0.9.6). That holds because the game takes the client's position by default (`tourist__social__client_authority`, RE-P050). 1.5 s later the mod checks the guest is still there; if not, it tries twice more, then says so. With `method = "tether"` it asks the game's tether instead (`ServerTetherToOtherPlayer`, reason 0, which the raised distances don't cancel), which elevator rides and boss fights block.
- **Why the guest's room going matters:** each room has its own kill height, and a player below it is put back on its own safe spot, which is in the room that is gone, so the guest falls again and takes the damage again (RE-P047). The mod moves the guest as soon as the room is gone.
- **(c) The black screen.** The tether's fade is the engine's camera fade, held at black from 0.6 s after `TeleportTriggered`; only `TeleportArrived` fades it back in. When the tether is disabled part-way (a section load does that) the screen stays black (RE-P046). The tether's state reaches the guest's PC (RE-P050), so the mod watches it there: any state after `TeleportTriggered` but the arrival fades the camera back in with `StartCameraFade`, once the biome runs (RE-P047). The go key does the same after its move. Since 0.6.4 the fade starts from the camera's own `FadeAmount`, and a screen that isn't faded is left alone, so a move on a clear screen no longer flashes black. With `method = "tether"`, the go key leaves the fading to the tether.
  - **The screen's own fade** (0.9.3, RE-P067) is an overlay apart from the camera's, with no getter: the mod marks it from the game's own `FadeOutScreen` and `FadeInScreen`. A Pylioid portal's instant transition blacks it and only its own last step lifts it. So on the guest's PC, a black raised while an instant transition ran, still there 8 s after nothing runs any more (the transition's own end always gets that time), is lifted with `FadeInScreen` (0.9.6). Only then: in a running section, the guest up, no game over, `fade_fix` on. A black of the game's own, such as a fall's, is left to the game, since `FadeInScreen` on a clear screen flashes it black. The mark goes at each load, a new pawn, the Tower's entry and exit, and after one try.
  - **A hold left on the guest** (ControlFlags 8, cinematic mode) is released the same way only while the mod's own flag can have made it (`ride_held` with `ride_along`) and not in a boss room. Without the flag the game holds a guest only for a cinematic of its own, which is left alone (0.9.6).
- **What a guest's profile keeps** (RE-P068 1c). A co-op client plays on a borrowed game state: Algos's `TTBossKilledP1` to `P3` flags and the phase flags land there and go when the session ends, and his kill statistic counts only toward an entry the profile already has. The trophy is written for the host only. So by the game's own rules a guest's profile keeps almost nothing of a co-op climb, and the mod writes none of it.
- **The rescue of a partner who is down** (0.9.7). In the fourth two-player run the guest went down 2 s after a follow, the game put the downed body back on a spot 717 m away in the room before, and neither player could reach the other: the climb ended. So in the Tower each PC moves its own character, when it is up, to a partner who is down (`DownedState` not 0), with the follow's move and its check 1.5 s later: once the partner has been down, still, and farther than `down_rescue_m` for 3 s (the game may still be moving them), at most three times while they are down, and at once with F3. It waits as the follow does: while either rides, the partner is in the air, a section loads, or the partner's room is not shown on this PC. A guest who is down is moved only by F3 (a try of the guest's own; the game takes the client's position), never by the follow's own reasons, so the two moves don't cross.
- **What the mod finds** (0.9.6, 0.9.7). The actors it needs (the Tower's elevators, its door and the door's condition, the biome triggers, the Pylioid's portal, Algos) are noted when they begin play, which the game runs on its game thread each time their room is shown or an actor is spawned (RE-P069), through UE4SS's own hook on every actor's begin play (`RegisterBeginPlayPostHook`), put in at the mod's load: each actor's class name says whether it is one the mod uses. Each note keeps the object's full name, and an object is used only while it still has it. No search or lookup of the game's objects runs on a timer. In this game UE4SS finds no object hash tables (its log: `Failed to find FUObjectHashTables::Get()`), so even a lookup by path (`StaticFindObject`) walks the object list, all of it for something not in memory: in the fourth run 0.9.6's look at every poll for the portal's and Algos's classes, while they were not loaded, made the polls take 40 to 80 ms, the guest's lag again. Since 0.9.7 a path not in memory is looked up at most every 30 s, and a lookup of 10 ms or more is logged once. In the third run the searches of every object, several a second, made the guest's game lag hard; none runs on a timer since 0.9.6. Actors that began play before the mod did (its reload in the middle of a run) are seen at their room's next showing; none is searched for. The construction watches of 0.2.0 to 0.9.5 are gone too: by the game's settings a streamed room's objects are built on the loading thread, so their callbacks could run Lua off the game thread, and one missed the Tower's door in the second run.
- **(d) The boss room.** The boss room's name is `TT_Boss_06` in every section. Algos counts as a fight from the moment its room loads, which blocks the game's tether for the whole visit, but the fight itself starts only at the room's trigger (RE-P047), and nothing in the boss singles out the host (RE-P046). So the host entering `TT_Boss_06` moves the guest in after `boss_delay_ms`, by the mod's own move, which no fight blocks. Every PC hides Algos at his begin play, and only his intro (for whoever walks through its trigger) or the host's behaviour tree shows him, so the guest's PC shows its copy once the fight has started on the host (`ShowBoss`, 0.9.4). His doors open on each PC from its own copy's death animation, or that copy's tick 8 s after the death; a `DeathTime` still at -1 says the guest's copy is not ticked. Either way the guest's PC looks 5 s after the death and opens them with the room script's `OpenLevelDoor` if they are still shut (0.9.7): in the fourth run all five copies were ticked, and all five still had them shut at 9 s, 0.9.6's look. Each fight is a fresh begin play, so later sections' fights get the same.
- **(e) The panel.** A kill reaches the killer's character on both PCs, so each PC counts both players' kills from the adrenaline component's kill handler (RE-P050), and with `coop_scoring = "none"` that is all the panel shows. With `"display"`, the score and multiplier are the host's play mode's (`GetCurrentScore()`, `GetCurrentScoreMultiplier()`, read only). The host's PC sends them to the guest's as one line, `TowerCoop1 n=… k=… s=… m=…`, with the engine's `ClientMessage`, a reliable call whose engine body only prints to the console (RE-P050): at most once a second, when they change, and every 5 s, and the guest's console shows those lines. The panel is the game's own heading text widget, as SpeedrunKit's overlay. Kills count from the Tower's entry, a climb's begin, or a new cycle after a game over, which the game state shows on both PCs (`CurrentGameState`, 0.6.4).
- **The downed notice.** On the host, when the guest's `DownedState` leaves 0 (RE-241).
- **The safe spot.** After each move the guest's safe spot, where a fall puts a player back, is set to where the guest landed (`SafeLocationComponent:SetSafeLocationAndRotationWithoutAuthority`, RE-P047), so a fall does not send the guest back to a room that is gone.

## The gates (0.2.0, step 2)

The story's co-op exits have three actors: a load trigger, an enter trigger, and a tether trigger that brings the straggler beside the gate before the next biome is entered (RE-P048). The Tower's gates have the first two only, and count only the host: the door room `AF_TimelessTower_00` (load and enter, transition `TT`), each boss room's load trigger (`TT2`, `TT3`), and each new section's boot layer's enter trigger (`TT2`, `TT3`). A section change reaches the guest's PC by itself, but it moves no player, so the old section unloads under the guest.

- **The door** (`door`, both PCs). Its `BPC_InteractConditionMultiplayer` blocks it whenever the session's state differs from its `RequiresMultiplayer` (RE-P049). In a session the mod sets that to true, and `AllowMultiplePlayers` on the door's node, so a second rider can start while the first is on the route. Both are put back when the session ends. Its ride is the game's own networked one, as everywhere outside the Tower.
- **Gate tethers** (`gate_tether`, host). At each of the three enter triggers the mod spawns the game's `BP_BiomeTransitionTetherTrigger` and links it through the enter trigger's `BiomeTransitionTetherTrigger`, as the story exits do (RE-P048, RE-P052).
  - **The order.** The enter trigger reads the link when it fires: if its tether trigger is busy moving a straggler, it waits for it, else it enters at once. So the host has to be in the tether trigger's box first. The section ride comes up from about 102 m below and ends inside the gate's box, 43 cm above its floor. The tether trigger's boxes are the gate's grown by `gate_margin` (10 m), so the ride is in them before it reaches the gate (RE-P052).
  - **The move.** When the first player enters the grown box, the game takes every other player outside it as the straggler, turns off their movement, waits for any cinematic or hookshot to end, and after 0.55 s teleports them to the trigger's landing spot. If the guest is in first, the host is the one moved. A section gate's landing spot is 2 m beside the ride's end, on the landing floor; the door room's is 2 m beside the host's own safe spot, kept up to date until the gate fires (RE-P052).
  - **The safety net.** The wait has no timeout of its own: a straggler held in a cinematic would hold the gate. A gate still waiting after `gate_wait_s` is let go with the enter trigger's own `OnPlayerTethered`, and the follow moves the guest once the section runs. Each tether trigger fires once, and goes with its gate.
  - **Only a waiting gate is let go** (0.6.2). The mod hooks the enter trigger's `FinalizeBiomeTransition_Internal`, which starts the wait, and `OnPlayerTethered`, which ends it. Letting go a gate that hasn't fired would start its section at once. When a tether trigger has to go while its gate waits, the gate is let go first; otherwise it would wait for ever, for example when the guest leaves the session in the middle. A gate that hasn't fired finds no tether trigger when it does, and goes on at once. A hook the game refuses is tried again at every spawn and every 10 s (0.6.4); this game has refused a Blueprint hook while its class was still loading. Until it is in, the gate counts as waiting once you stand in it while its tether trigger is busy. A busy tether alone is not a wait, so a gate that hasn't fired is never let go. A re-entry at the door doesn't restart the `gate_wait_s` count (0.6.4).
- **Client triggers** (`client_triggers`, host). `CanBeTriggeredByClient` lets the guest's pawn count at a trigger (RE-P048). With it, a load trigger counts its occupants: it loads at the first one in and unloads at the last one out, so one player leaving never unloads it under the other, and it never unloads once a transition has begun (RE-P052).
  - **`"door"`** sets it on the door room's load trigger: a guest who rides the door first loads the Tower there.
  - **`"all"`** also sets it on the boss rooms' load triggers and the sections' enter triggers, which start one transition only. A guest who enters a boss room's load trigger after the host then asks for the game's tether (reason 0), which waits through the fight and the ride.
  - **Never on the door room's enter trigger:** a guest walking in there first would switch both players to the Tower wherever the host is in the door room.

## The co-op key (0.3.0)

The game lets a partner connect to a host only while the host's player is in a Chronosis, the co-op machine. The game puts the partner at that Chronosis and gives them its client loadout. The lobby screen's host, join and invite choices are calls on that Chronosis, and do nothing without one (RE-P051, RE-247). So a key alone can't open co-op, but a Chronosis anywhere can.

- **What the key does:** it puts the game's own Chronosis (`BP_SocialLobbyDevice`) 6 m in front of you, on the floor, with its front toward you (its front is its own +Y side). A second later it uses it with the Chronosis's own `OnInteract`. The game then does what it does at any Chronosis (RE-P053):
  - it steps you 4 m to the front of it;
  - it cuts to its camera;
  - 0.3 s later it opens the lobby screen: host, join or invite from there.

  Closing the screen leaves you where you stand. When the partner arrives, the game puts both of you at the Chronosis's exit point, 2.5 m in front of it, and plays the arrival there.
- **A fresh Chronosis each press:**
  - The end of any Chronosis clears the game's pointer to the one in use, which would break a join under way (RE-P053). So while any Chronosis is in use (its `CurrentState` is Interacting or later), the key does nothing.
  - Otherwise the mod removes its previous Chronosis and puts a fresh one, which has no "used" mark. Its `ReuseGracePeriod` is raised too, so if you walk back to it, the game clears its mark when the partner leaves.
  - Before putting one, the key asks the social manager whether multiplayer is unlocked and whether a partner can join here, and says which is not. A Chronosis put where it shouldn't be would remove itself and clear the pointer too.
  - Offline, the first use only connects, so the key uses it again every 2 s, for 20 s, until it opens.
- **When it works:** whenever a Chronosis would. You need to be online, have multiplayer unlocked, not be hurt badly, not be in a daily challenge, and not be on the first visit to the Echoing Ruins, the game's Swamp (RE-244, RE-P053). Inside the Tower too, since a running biome counts as a place one can join (RE-247); that is untried.
- **Rejoining:** a partner who drops can't come back by the game's own means, because the host's game lets nobody in once its player has left the Chronosis. Press the key again on both PCs.
- **Not in co-op:** in a running co-op game every Chronosis is off, so the key only says so.

## The partner's loadout (0.3.1 to 0.9.0)

A partner who comes back is a new character with the Chronosis's client loadout, whatever they had: maximum health 3, proficiency 0, one consumable slot. After a drop the host's game keeps nothing of the old character (RE-P053). With `keep_loadout`, the host's PC keeps what the game drops, per partner name:

- **Kept while the partner plays:**
  - their maximum health and proficiency level, read every 2 s;
  - their modifiers (artifacts, parasites, malfunctions): each one by the name the inventory's own `HandleMetaModifierAdded` and `HandleMetaModifierRemoved` report.
- **Given back** 2 s after the same partner comes back, that is, after they left the session (their controller went away on the host) while the host's own character stayed the same. The mod tells this by the old objects going, which it looks for every 2 s, since an object's address comes back after a garbage collection (0.6.2):
  - each modifier with `Inventory:ServerCollectArtefact(Name)`;
  - the maximum health with `HealthComponent:SetMaxHealth`;
  - the proficiency with `ProficiencyComponent:SetLevel`.

  RE-P053 found none of these writing a flag or a statistic.
- **Nothing given back** (0.6.1) for a new character on the same connection, such as a respawn or a level load: the game keeps that loadout itself. After a new cycle or a reload, which also replace the host's own character, what was kept before is dropped, since it went with the old cycle.
- **Not counted twice** (0.6.2): a new character's modifiers are counted only once the mod has taken that character in, and 3 s after it. So the game giving a respawned character its loadout doesn't add to the count.
- **Two trophies steered around**, since the project never touches achievements:
  - the proficiency comes back at most one level under its maximum, because `OnRep_Level` reports the trophy `MaxProficiency`;
  - at most four parasites come back, because a count of exactly 5 reports `MaxParasites`;
  - a modifier the game can't say is a parasite or not is left out.
- **The consumables and the obolites** (0.8.0, RE-P060). Neither writes a statistic, a flag, an unlock or a trophy on either PC. The host's PC keeps them every 2 s with the rest, and gives them back after the modifiers, which can add pockets:
  - **The consumables** are kept pocket by pocket: each pocket's count, its item's class, and the pickup class the item keeps (`HMQInventoryItemComponent.SpawnerClass`). They come back 1 s after the rest, one `Server_CollectItem(PickupClass, ItemClass, nil)` per item, in rising pocket order, which fills pockets 0, 1, 2 in turn when the selected pocket is 0. A kind given before stacks onto its pocket. A new kind needs a pocket of its own, and the game drops the selected pocket's item for one that finds none, so kinds past the new character's pocket count are left out and named in the log. An empty pocket between two filled ones isn't kept. A pocket whose item or pickup class can't be read is left out, and the log names it once.
  - **The obolites** come back with `AddMoney` once the partner's save data has reached the host, since the host copies the saved keys over the inventory's when it comes (`Inventory.SaveData.UnlockedItems` filled tells it). After 30 s without it they are given anyway, and the log says the save data may still take them.
- **The gun** (0.9.0, RE-P060 1d). Kept every 2 s from its reflected fields: its class, `WeaponProficiencyLevel`, its traits from `TraitsRuntime` (type, slot, level, and locked while its unlock goal is above 0, as SpeedrunKit reads them in game) and its three stat block levels from `ReplicatedStatBlockLevels`. Given back right after the modifiers, through the developers' own weapon spawner, `BPC_DebugWeaponSpawner`, which the mod adds to the game state the first time:
  - the spawner's list is cleared and filled with the kept traits (`AddTrait(Type, Level, Slot)`; a locked trait at level 1 goes in as level 0, the list's "level 1, locked");
  - the stat block tweakables get the kept levels, with their override switched on just for the give;
  - the partner's character gets the gun's class with `CollectWeaponClass(Class, true)`, which destroys the default gun. Its set-up takes exactly the listed traits and rolls none, and fills the stat blocks the guest's PC takes. The class give runs no collect code, so no trait is registered in the partner's data;
  - at once, whatever happened, the list is cleared and the override put back, so no other gun takes them; all of it runs in one game-thread call, so no other gun sets itself up in between;
  - the gun's level is written back (`WeaponProficiencyLevel`, `OnRep_WeaponProficiencyLevel`, and marked for replication), since the give makes it the partner's proficiency; `TraitsFound` is set so a second set-up can't roll on top; and a locked trait above level 1, which the list can't hold, goes on with the gun's own `GiveTrait`.

  None of it writes a statistic, a flag, an unlock or a trophy (RE-P060 1d). A gun without traits isn't given, since an empty list lets the game roll fresh ones. The log line says the class, the level and the traits that came back. `keep_weapon = false` leaves the gun out.

  Not by the game's own restore, `SerializeWeaponData(Data, false)`: its struct holds the traits in a list, and UE4SS 4.0.0 turns a Lua table into a list inside a struct wrongly (the list stays empty and Lua's stack is left one value short, so the call would crash the game or run as a save; UE4SS fixed it after 4.0.0, commit 8a586eae30). That restore wouldn't send the stat blocks to the guest's PC either.
- **Not given back:** the door, boss and biome keys.

## Riding together (0.5.0, step 3)

A Tower elevator's ride runs only on the PC that runs it and moves one pawn. It has no network leg, and none of its Blueprint's 108 functions tests authority, local control or co-op (RE-P049, RE-P055). So each PC can ride its own copy.

- **The guest rides along:**
  - When the host's pawn starts riding from the room the guest stands in, the guest's PC takes its own copy of that room's elevator, matched by the room index the copy keeps (`ElevatorRoomIndex`).
  - **A ride, not a grapple** (0.6.1): the game shows a ride on the guest's PC only as the host's movement turning to none, flying or custom, and a grapple, a cinematic, a downing or a death look the same. So the host must have stood within `ride_near` (10 m) of that elevator just before, must not be down, and must still ride a moment later; only then does the guest's copy go. The moment is one poll when the host's movement is none, which is what the ride's mist effect sets at its first frame, and a second for flying or custom, which a grapple may use (0.6.4). The copy has to start before the host leaves the room, because any player's room change clears its destination (RE-P046). Right before the copy goes, the guest is checked again: a guest who went down, started a grapple or left the room in the meantime is not carried off (0.6.4). Each start turned down is logged with its reason and distance: if real rides are turned down, raise `ride_near`. The host's PC applies the same test before it holds rooms, and lets go at once of rooms held for a "ride" that was over within a second.
  - It waits up to 3 s more for that copy's destination to load, then rides it with `ExecuteRoute(GuestController, GuestPawn)`. That moves the guest's own pawn, as the game takes the client's position (RE-P050).
  - Where a room has two elevators (only `TT_Reward_10` does), it takes the one nearer the host.
- **What the ride does on the guest's PC** (RE-P055):
  - It marks the room cleared there (the minimap and the run's counts).
  - A section elevator raises the guest's own phase counter, so the guest's HUD phase keeps up. The mod also calls `MarkPhaseAsComplete()` for it, which otherwise only the elevator's prompt does. With `ride_along` off (the default) neither happens; with the default `coop_scoring = "none"` the HUD shows no phase counter anyway.
  - It shows that copy's obolite reward, but pays nothing: the payout runs only from the prompt.
- **Held during the ride** (`ride_held`, 0.5.1; only with `ride_along`):
  - A ride's mist effect holds its rider: movement and interact off, and cinematic mode, which makes the character invulnerable. It does that on the host or alone, but on a co-op client only when the game-instance flag `MEFClientPlrManipOn` is set, and nothing in the game sets it (RE-P055).
  - Without it, a guest riding their own copy would keep movement input while the ride moved them every frame, and could be hurt. So on the guest's PC, in the Tower, the mod sets that flag with the game's own `SetGameInstanceFlag`, and clears it outside.
  - The flag lives in the game instance's memory, not in the save. Whether the host's PC honours the invulnerability the guest's PC asks for was not read.
- **The start elevator** makes the guest's PC begin a Tower of its own, with its own score, written to the guest's profile and submitted from the guest's account (RE-P055). The leaderboard guard runs on both PCs and empties it at once (below), whatever `coop_scoring` says: `"display"` applies to the host's play mode only, and without the mod the guest has none (0.6.4).
- **The host holds both rooms:**
  - The guest's PC can only load a room the host's has loaded (RE-095), and the host's elevator lets go of both ends five frames after its own ride.
  - So when the host's ride starts with the guest there, the host's PC holds the room it left and the ride's destination with `TouristGameplayStatics:ModifyRoomActiveCountAtLocation`.
  - It lets them go once the guest stands in the room the host arrived in, or after 30 s. At a section change the holds go with the old section's rooms, without a call that would lower the new section's. Since 0.6.4 a section change is either a new biome number or the biome leaving Running, because sections 2 and 3 are both biome 14. When holding stops (the guest leaves the session, or `hold_rooms` is turned off), everything held is let go at once (0.6.2).
- **The guest's own press** (0.9.1, RE-P066, from the first test): a guest who presses a Tower elevator's prompt runs the whole ride on the host's PC, for the guest's pawn. The host's PC hides and holds the guest during it, but the guest's own PC keeps putting him back, so he doesn't arrive. The ride also uses up the room's reward (paid to the host, 0) and marks the room cleared on the host. And it leaves the host's elevator at state 2, "LOADING": the ride takes its destination off the streamer but keeps `DestinationSelected`, and only a room change would reset that. So:
  - the guest's PC switches each Tower elevator copy's prompt off on that PC only (`Interactable:SetLocalInteractionsEnabled(false)`, as each is noted at its begin play and every 2 s in the Tower, given back outside it). Nothing is sent, and the copy still rides along;
  - the host's PC watches its room's elevators. A ride that ends with the host still in that room was not the host's. One that held the guest's character on the host's PC (its effect sets `ControlFlags` 8 and cinematic mode on the character it carries, RE-P067) while the host's was not is the guest's, even if the host grapples meanwhile (0.9.6). Once it is over the host's PC restarts that elevator with its own `StartFast()`, as a player entering its room does, and shows a notice. `redux_coop lift` does the same by hand.
- **The fallback:** if the guest isn't in the host's room, is down, or the destination doesn't load in 3 s, the follow moves the guest to the host at the arrival, as before. The follow also covers a copy that chooses another destination.
- **Not read yet,** so for the first test: whether the host's PC honours a riding guest's invulnerability; whether the reward is shared; whether both PCs' copies always choose the same destination; what the start elevator's `ResetStats()` does on the guest's PC.

## Off the leaderboard (0.4.0)

Nothing in the game tests a climb for co-op: a scored climb's play mode, made by `BeginTimelessTower`, sends its score from its own end. The Tower manager's `EndTimelessTower` calls that end, at every way a climb ends: death, quitting to the menu, a restart (RE-P029, RE-P054). The manager reaches the play mode only through its reflected `PlayMode` property. So:

- **At the end:** the mod's callback runs just before the native `EndTimelessTower`. For a climb that had a partner at any point, it empties `PlayMode` there. The manager then skips the play mode's end: no final score, no submission, nothing half-sent, no record in the profile (RE-P054). A solo climb is the game's own, untouched.
- **With `coop_scoring = "none"` (the default):** a climb that begins in co-op has its `PlayMode` emptied right after `BeginTimelessTower`, and a climb a partner joins halfway loses it the moment the partner is there. From then on it never ticks: no score, multiplier or phase and room counters on the HUD, no local best, none of the tick's flags (`RapidAscent`, `HighScore`). What a half-joined climb wrote while it was solo stays. The climb itself goes on as usual: its sections, elevators and difficulty don't belong to the play mode.
- **With `coop_scoring = "display"`:** the host's score shows as usual, and the host's local best and the Tower's activity flags are written as in a solo climb, but nothing is sent at the end. The guest's PC keeps no play mode either way (0.6.4).
- **The handlers:** an emptied play mode stays bound to its kill, room and item handlers until the garbage collector frees it. Until then its room-clear handler could still set the Tower's flags `CleanRoom`, `CleanRoomMelee`, `QuickKill` and `BossSurviver` (RE-P054). So the mod asks for a garbage collection at once, a short hitch, and the log says whether the play mode is gone.
- **Both PCs** (RE-P054): each PC ends its own climb through `EndTimelessTower`, so the guard runs on both.
  - A co-op death while the partner lives ends nothing, and the partner can revive.
  - When the last living player dies, that player's PC ends the climb at once, and calls the end a second time later, which finds nothing left. The downed partner's PC ends it when the game over arrives from the host, a round trip later.
  - A guest's PC gets a play mode of its own from the start elevator's ride (0.5.0), which the guard empties at once, with `"display"` too (0.6.4).
  - **The collection.** After a play mode is emptied, the mod asks for a garbage collection. The engine runs it at its next world tick, so since 0.6.4 the log looks 1.5 s later for whether the play mode is gone. Before, it looked at once and always said it was still there.
  - Each PC logs its end once, and the partner's log gets it as a partner line (0.6.3). With the default `coop_scoring = "none"` the line is `leaderboard: a co-op climb ended, with no play mode left: nothing to send`.
- **Not covered:** closing the game in the middle of a climb was not read. Another mod that calls the play mode's `SubmitScore` by name during a co-op climb (a debug menu, say) sends its score past the guard: nothing in the game calls it on the Tower's play mode, and TowerCoop never does, so it logs such a call (0.9.6, RE-P054).

## Reading the logs (0.6.0)

Whoever tests reads their own log, and the partner's may never come back. So each PC's log carries both sides:

- **Where:** `TowerCoop/logs/towercoop-<date>_<time>.log`, one file per game session. The same lines are in `UE4SS.log` with `[TowerCoop]` in front. Each line starts with this PC's clock. The file's first line is the version and the settings.
- **This PC's own events:** plain lines, such as `go to host the host changed rooms: … done` or `ride: riding along with the host from room 3`. Every change the mod makes to the game is logged as it makes it (0.9.6): each move with what came with it, each value set and each one put back, each actor spawned or removed, each fade, release, give and hold, each prompt switched off and given back, the panel put on and taken off, each class it had to load. What it only reads, at every poll, is not logged line by line; its total is in the activity line.
- **`activity: …`** (0.9.6, 0.9.7): once a minute, what the mod ran: its polls and the time they took on the game thread (the average and the longest, in milliseconds), its hook callbacks, the actors that began play and the time their notes took, the actors noted, lookups by path, searches of every object, events, and lines sent to the partner. It goes to the partner's log too, so a lagging PC shows in either log.
- **`search: every object, for …`** (0.9.6): each search of every object in memory, with its reason. None runs on a timer: the co-op key's look for a Chronosis in use, and the room script, biome manager and engine only when the usual way to them failed, once.
- **`lookup: <path> took … ms`** (0.9.7): a lookup by path of 10 ms or more, once per path.
- **`rescue …`** (0.9.7): the rescue's moves to a partner who is down, as `go to host …` for the follow: `rescue more than 50 m apart: to your partner, who is down, at …: done: …`, `rescue by hand: …`, then `rescue: you are … m from your partner` or `the move did NOT hold`.
- **`seen: …`:** what this PC sees of the partner itself, whatever their PC sends. It logs their arrival (with their in-game name), a new character (a respawn or a level load), leaving, rides, rooms, moves over 30 m at once, falls longer than 2 s, and downed states. It works even when the partner has no TowerCoop.
- **`snapshot: …`:** every 15 s in co-op or in the Tower, and at every mark. It gives:
  - the biome and its state, and this PC's role;
  - for each player: room, movement, health, and up or `DOWN` (the tether state is this PC's own);
  - the distance between them, the rooms held, and whether the climb is co-op;
  - last, what the follow waits for and the last ride line, each cut to 50 characters so that the whole snapshot reaches the partner's log (0.6.2). Their full text is in the events and in `redux_coop`.
- **`partner <kind> <their time>: …`:** a line from the partner's TowerCoop. The kinds are:
  - `partner hello`: their version, role and settings;
  - `partner event`: one of their events;
  - `partner snap`: their snapshot;
  - `partner mark`: one of their marks.
  
  Their time is their clock. Set against this PC's time at the start of the line, it shows how far apart the two clocks are, give or take the network.
- **`MARK n`:** the mark key (F8) or `redux_coop mark <note>`. Write your notes against the numbers ("MARK 3: the guest fell through the floor after the ride"). The partner's log gets the same mark as `partner mark`.
- **`partner lines 12 to 14 did not arrive`:** the partner numbers its lines, so lost ones show.
- **`the partner shows no TowerCoop`:** nothing came from the partner's TowerCoop in 45 s (20 s before 0.9.7: after a rejoin the host's first lines came 25 s after the guest's PC saw the host). They don't run it, run a version before 0.6.0, or have `share_log` off. Only the `seen:` lines cover their side then. On a guest's PC it also warns that a host without TowerCoop sends their climb's score: **with a partner whose setup you don't know, be the host.**
- **The partner's lines** are sent three per poll at most, since the engine drops a connection whose reliable calls pile up. A burst arrives a second or two late but in order. Lines coming in are written at most 10 a poll, with at most 100 waiting; more is a fault or a flood, and is counted as `N partner lines dropped` (0.6.2).
- **What the files hold:** the players' in-game names, rooms, health, positions and TowerCoop's settings. Nothing from the save or the accounts. Strip the names before posting a log publicly.

## Testing with two players

Two PCs with the game, each with UE4SS and TowerCoop switched on, in one co-op session. Each step says what to look for; `redux_coop` on either PC shows what the mod sees. Usually only one tester's log comes back, so press F8 at each moment worth a note, and keep notes against the mark numbers.

1. **Start.** Both logs: `[TowerCoop] 0.9.7 loaded`, `hook AActor::BeginPlay (RegisterBeginPlayPostHook): true`, and `started: polling every 250 ms, on the game thread (ExecuteInGameThreadWithDelay)`. `redux_coop` says `host` on one PC and `guest` on the other, and its second line `found at begin play: …; the hook: on every actor's begin play`. Within a few seconds of the partner appearing, each log has `partner hello … TowerCoop 0.9.7 as …`. If it has `the partner shows no TowerCoop` instead, the partner's side is not in this log.
2. **(a)** In the Tower both logs say `tether off: all four at 9999999 (the game's: trigger 13000/10000, warning 10000/7500)`. The guest stays behind while the host walks 150 m off: no pull, no black screen. Out of the Tower: `the game's own again`.
3. **(b)** The host rides an elevator; the guest stays put. A second or two after the host arrives, the guest stands beside the host. The guest's log: `go to host the host changed rooms: … done …` and then `you are … m from the host`. If it says `did NOT hold`, the game put the guest back: try `method = "tether"` on the guest's PC, then `redux_coop reload`.
4. **(d)** The host rides into the boss room: the guest should be beside the host before Algos starts, and both can hurt it.
5. **A section change.** The host takes the boss room's exit elevator. The guest drops, and once the next section runs (a few seconds) stands beside the host. Note any damage the guest took.
6. **(c)** If the guest's screen goes black and stays so, the guest's log shows `tether TeleportTriggered -> …: … fading it back in` and the screen comes back. If it stays black, type `redux_coop fadein`.
7. **(e)** The panel, upper left on both screens: `CO-OP KILLS`, with `You` and `Guest` on the host's screen and `You` and `Host` on the guest's. Each player kills something: both counts rise on both screens. There's no score in a co-op climb.
8. **F3** on the guest anywhere moves the guest to the host; on the host, with the partner up, it says it moves the host only to a partner who is down.
9. **A downed guest (0.9.7):** the host gets the notice. With the guest down more than 50 m from the host (or put far away by the game), 3 s later the host stands beside the guest: the host's log has `rescue more than 50 m apart: to your partner, who is down, … done` and `rescue: you are … m from your partner`. Revive. Next time the guest goes down, press F3 on the host at once: `rescue by hand: …`. Once, let the downed guest press F3 instead: the guest's log has `go to host by hand: … done`, then `you are … m from the host` or `did NOT hold`. Note on both screens where the downed guest is afterwards: the revive works only where the host's PC has them.
10. **The door (0.2.0):** in a session the door's prompt is open on both PCs, and both can ride it, one right after the other. Each log: `the Tower's door: RequiresMultiplayer false -> true`.
11. **The gates (0.2.0):**
    - At each section change, the guest should appear 2 m beside the host's landing spot in the next section's boot layer before the section switches, and should not drop.
    - In the door room, the guest should appear beside the host when the host walks into the Tower's gate.
    - The host's log has `gate TT2 (section 2): a tether trigger linked` when the boss room's exit loads the next section. If a gate waits, the log shows `waited … s for the guest, let go`.
    - Also type `redux_coop gates` on the host in the door room and in each boot layer, and send the output: it shows each gate's box as the game has it.

12. **The co-op key (0.3.0):** alone, press F7. A Chronosis appears in front of you and its lobby screen opens. Host from there, and let the partner join with F7 on their PC (join, or accept the invite). Note where the partner appears. Then let the partner quit, press F7 on both PCs again, and check that they can rejoin. Also try once inside the Tower.

13. **The partner's loadout (0.3.1, 0.8.0):** let the partner collect a few artifacts, level their proficiency, pick up a gun with traits (an alt-fire, and a locked trait if one comes), fill two pockets and gather some obolites. Then quit, and rejoin with F7. The host's log has `loadout: Partner back: … modifiers, maximum health …, proficiency …, gun <class>, level … of …, … of … traits, stat blocks …, consumables … in 1 s, obolites … when their save data is in`, then `consumables back: …` and `obolites back: … added`. The partner should have the same gun (class, level, traits, alt-fire, and the stat blocks on its screen), the consumables in the same pockets, and the obolites. A line with `NOT given back` says why.

14. **Off the leaderboard (0.4.0):** test this with a short climb first, dying early, so that if the stop fails only a low score goes out. In co-op, start a climb at the bottom room's elevator. Both logs should say `leaderboard: a climb begun in co-op: no score at all; the play mode is gone`, and the HUD should show no score. Die or quit: each log says once that the co-op climb ended with nothing to send, the downed partner's a moment after the dying player's, and it also shows the partner's as a `partner event`. The Tower's leaderboard should show no new entry. A solo climb afterwards should score and post as usual.

15. **Riding together (0.5.0), with `ride_along = true` on the guest's PC only** (off by default since 0.9.5): stand together in a room, and let the host take the elevator. The guest should ride along on their own and arrive with the host. The guest's log says `ride: riding along with the host from room …`, and the host's says `ride: holding room … for the guest`, then `let go of the held rooms (the guest is there)`. Try the start elevator and a section elevator too: the guest's HUD phase should match the host's after a section change, and the guest should not drop. Note whether the guest takes damage during a ride.

16. **The logs (0.6.0):** press F8 once on each PC. Both logs have both marks, the PC's own as `MARK 1` and the partner's as `partner mark`, each with a snapshot. `redux_coop` shows `lines to the partner … sent … got (0 missing)`.

17. **No lag (0.9.6, 0.9.7):** the guest's game should run as smoothly in the Tower as alone, and each log's `activity:` lines should show polls of a few milliseconds at most on average for the whole run, with `0 searches` and a handful of lookups; a `lookup: … took … ms` line names a slow one. In the boss room, each log has `boss: noted at his begin play on this PC: …` for both PCs (the two names should end alike, `_LevelInstance_<n>_b<n>`). The guest's log has `boss: his health on this PC …` once the fight reaches his copy, `boss: Algos shown on this PC`, the host's `boss: Algos is dead on the host's PC`, his own `boss: Algos is dead on this PC (… DeathTime …)` and a line about his doors. Stay in the room 15 s after the kill, and send the log: those lines tell whether his copy of Algos gets the host's fight at all (RE-P068).

What to send back: the newest file in `TowerCoop/logs/` from your PC, `redux_coop` at the end, a screenshot of the panel (to see whether it sits well in the HUD), and your notes against the mark numbers. The partner's file adds detail if they can send it, but the partner lines in yours already carry their events and snapshots.

## Checks outside the game

From the repo's root, with Docker: `docker compose run --rm tc-tests` runs the tests of `Scripts/tc_core.lua` (the decisions, the line, the panel, the gates and the settings), and `docker compose run --rm tc-sim` runs the real `main.lua` on the repo's stand-in for UE4SS, once as the guest's PC, once as the host's, once alone, and once as the host's with the gate tethers and the door room's client triggers on, in a made-up Tower, with the lines both PCs send each other and the log file. Each run also counts every search of the game's objects, and fails on any but the one-offs (0.9.6), and every lookup by path of something not in memory, and fails on one again within 30 s (0.9.7). They show TowerCoop's own mistakes, not how the game answers.

## Credits

Ideas from these mods, none of their code (`research/community-mods/notes.md` in returnal-save-editor):

- **yakuzadeso:** [Custom Tethering Settings](https://www.nexusmods.com/returnal/mods/48) (Nexus 48), the in-memory edit of the tether's four distances; [Tower of Sisyphus in Multiplayer](https://www.nexusmods.com/returnal/mods/60) (Nexus 60), the guest's own move to the host by a key, and the questions to `TouristMultiplayerStatics`; [Teleport Key](https://www.nexusmods.com/returnal/mods/47) (Nexus 47) and the advice that came with it: only the host takes the elevators, and a downed partner is revived first.
- **Str4ng3us:** [a Str4ng3 MOD](https://www.nexusmods.com/returnal/mods/111) (Nexus 111): an elevator ride seen as the movement mode none or flying, and the guest's PC asking the game's own tether.
- **greywater:** [Chronosis Coop Rejoin](https://www.nexusmods.com/returnal/mods/88) (Nexus 88), for rejoining a session; nothing of it is in TowerCoop yet.

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project, 25 December 2026.

## Changes

- **0.9.7** (26 Dec 2026): from the fourth two-player run. Untested in game.
  - **The lag, again, and its cause:** in this game UE4SS finds no object hash tables, so each lookup by path walks the object list, all of it for something not in memory, and 0.9.6 looked at every poll for the Pylioid portal's and Algos's classes while they were not loaded: polls of 40 to 80 ms, on the host until Algos's class came and on the guest's PC whenever those rooms unloaded. Now every actor is noted at its begin play through UE4SS's own hook on every actor's (`RegisterBeginPlayPostHook`), which needs no class of the game's; a path not in memory is looked up at most every 30 s; the gate-wait hooks are tried again at most every 30 s; no boss is searched for; a lookup of 10 ms or more is logged. The activity line has the actors begun, their notes' time and the lookups.
  - **The poll on the game thread:** UE4SS 4.0.0 runs `ExecuteWithDelay`'s callback on its own thread, with no lock against the game thread's Lua, so every 250 ms some of the mod's Lua ran beside the game thread's hooks. The poll and every delay now wait with `ExecuteInGameThreadWithDelay`, as MegaDebug has since 0.4.3; the start line says which (`started: polling every 250 ms, on the game thread`).
  - **The show stopper, a guest down out of reach:** the guest went down 2 s after a follow into room 11, the game put the downed body back 717 m away in room 25, the guest's F3 was refused while down, the host's F3 was the guest's only, and the game's own pull to a downed partner is off with the tether's distances raised. Now, in the Tower, a partner down and still more than `down_rescue_m` (50 m) away for 3 s has the other player moved to them, at most three times while they are down; F3 does it at once on either PC; and a guest who is down can press F3 to be moved to the host ("The rescue").
  - **Algos's doors** are looked at 5 s after the death on the guest's PC even when his copy is ticked, and opened if still shut: all five ticked copies of the fourth run still had them shut at 9 s.
  - **The portal:** the guest's PC could remove none of the host's portals in the fourth run (the engine refuses for an actor another PC sends); it now reads the portal's role and switches the collision and look of the host's off without trying, and says so.
  - The partner's TowerCoop counts as missing after 45 s, not 20: after a rejoin the host's first lines came 25 s in.
- **0.9.6** (25 Dec 2026): from the third two-player run and a max code review. Untested in game.
  - **No search on a timer** (the guest's hard lag): the follow searched every object at every poll, and the guest's and host's PCs several more every 2 s. Now the actors are noted at their begin play, through hooks on four Blueprint functions (RE-P069; "What the mod finds"), and the construction watches are gone: they could run Lua on the loading thread, and one missed the door in the second run. The local controller comes from the game's pawn restart, not from UEHelpers' search.
  - The follow and the go key wait at most 20 s for a ride, transition or cinematic, so a leftover can't hold them off for ever. After a move only the teleport's departure pose is stopped, not the player's own swing or reload.
  - The 8 s lift: a black only when an instant transition raised it, counted from when nothing runs any more; a hold only when the mod's own flag can have made it, never in a boss room; only in a running section with the guest up; marks cleared at loads and after one try, and a failed fade-in says so. `redux_coop fadein` releases a hold on the guest's PC only.
  - Algos: each fight is a fresh record, so a later section's is shown and opened too. His doors by `DeathTime` (RE-P068 1d), and the log has his health and death values. The room script comes from his own level, not a search.
  - The Pylioid portal: only an object still a portal by its name is removed, one noted outside a guest's Tower is forgotten, and one that stays has its collision and look switched off.
  - The host's elevator restart: whose ride by the character it held, so a host's grapple no longer hides the guest's ride.
  - The partner's loadout: each kept class is checked by its name, or found or loaded again by its path, before it goes to the game; the pockets the new character holds are counted; kept obolites survive a second drop or a level load before the save data; the gun's stat blocks are read back for the log. A cached Blueprint class is checked by name too.
  - The README: the ride-along's default, what a guest's profile keeps (it doesn't keep Algos's flags; 0.9.5 said otherwise), the follow's waits and the screen's fade.
  - **The log shows what the mod does:** every change it makes to the game, as it makes it, and once a minute an activity line with its polls and their time, hook calls, begin-play notes, searches and lines sent, in both logs. Algos's full name at his begin play, with his room level's name, and his death on the host's PC also go to both logs (RE-P068 1e). A call of the play mode's `SubmitScore` by another mod during a co-op climb is logged (RE-P054).
  - From an independent review: the biome manager's fallback search runs once per controller, not every 30 s; a leftover ride, transition or cinematic is marked by its own object, so it holds no later move; kept obolites wait for a partner's next character on the same connection however late it comes, and are never given in a new world; a kept consumable whose class is gone takes no pocket; `redux_coop gates` shows a door condition that reads false as false.
- **0.9.5** (25 Dec 2026): `ride_along` off by default: in three two-player runs the guest's copy never had its destination loaded in time, and the follow carried him every time; with it off, the ride's hold on the guest (`ride_held`) is off too. The guest's PC opens Algos' doors 5 s after the death instead of 12, about when the host's open, since his never-started copy never plays the death animation that opens them (RE-P068 1b). The README said the game writes Algos's kill into the guest's profile; by RE-P068 1c it keeps almost nothing (corrected in 0.9.6).
- **0.9.4** (25 Dec 2026): from the third two-player run (RE-P068). Algos was invisible on the guest's PC and its death didn't open his doors: every PC hides the boss at its begin play, and only the intro, which plays for whoever walks through the room's trigger, shows it. Now the guest's PC shows its copy once the fight has started on the host (`ShowBoss`), and opens the doors 12 s after the death (`OpenLevelDoor`); both are local and write nothing. The guest's camera ended up under the map after some moves: the follow now waits until no ride, transition or cinematic runs on his PC, and after a move turns the camera's floor collision back on and stops a montage left playing, and the log says which it found. A leftover cinematic mode counts as a hold the 8 s lift releases.
- **0.9.3** (25 Dec 2026): from the second two-player run. A Pylioid portal left the guest's screen black and him held and invulnerable. Each PC has its own portal, and the guest's ran an instant transition on his PC, which the follow's move cut short. That skipped its last step: the fade-in of the screen's own overlay, which `StopCameraFade` can't lift, and the stop of the ride's hold, which the mod's `ride_held` turns on for the guest (RE-P067). Now the guest's PC removes its own Pylioid portals as they appear, and the fade-in also lifts the screen's fade (`FadeInScreen`, when the game's own fade-out was seen, or always with `redux_coop fadein`). A black screen or hold left 8 s with no ride or transition running on that PC is lifted by itself.
- **0.9.2** (25 Dec 2026): from the second two-player run: the host's PC never saw the Tower's door, so it stayed shut for co-op, while the guest's PC saw and opened its own. The watches miss the objects a streamed room brings in on some loads, so in a session the door's objects, and on the host the gates' triggers, are also looked for by name every 2 s, one kind at a time. Replaced in 0.9.6 by the begin-play hooks.
- **0.9.1** (25 Dec 2026): from the first two-player run. A guest's own press on a Tower elevator ran its ride on the host's PC and left that elevator stuck at "LOADING" for the host (RE-P066). Now the guest's PC switches the Tower elevators' prompts off on that PC, and the host's PC restarts an elevator once a guest's ride on it is over; `redux_coop lift` does it by hand. The run also had the co-op key, the door and its gate tether, the tether off, the follow, the shared logs and the leaderboard stop working.
- **0.9.0** (25 Dec 2026): the gun comes back too, through the developers' own weapon spawner with plain values, by RE-P060 1d: its traits, level and stat blocks, with nothing left behind for another gun. New setting `keep_weapon`. Untested.
- **0.8.0** (25 Dec 2026): a partner who comes back also gets their consumables and obolites back, by the paths RE-P060 found writing no statistic, flag, unlock or trophy on either PC: the consumables one item at a time in rising pocket order, the obolites once the partner's save data is in. Not the gun: UE4SS 4.0.0 can't hand its traits back to the game ("Not given back", above). Untested.
- **0.7.0** (25 Dec 2026): the console command is `redux_coop`, as the Nexus page is Redux Tower Co-Op. It was `towercoop`, which is gone. The folder, the log lines and the log files keep the name TowerCoop. Untested.
- **0.6.4** (25 Dec 2026): fixes from a max code review. Untested.
  - Gates: without the gate-wait hook, a busy tether alone never lets a gate go, which would start its section at once; you standing in the gate while it is busy counts as the wait. The hooks are tried again every 10 s. A re-entry at the door no longer restarts the wait count.
  - Riding along: the guest is checked again right before the copy goes. A ride with movement none counts after one poll, not a second, so the copy starts before the host's room change clears its destination.
  - Holds: a section change within biome 14 (sections 2 and 3) drops them as well.
  - The guest's own play mode (the start elevator's ride) is emptied with `coop_scoring = "display"` too.
  - The kills start again at each climb's begin and after a game over.
  - The tether: a `tether_distance` float32 can't hold exactly now counts as taken, and a tether found off already (a reload of the mods) is put back outside the Tower.
  - The garbage collection is looked at 1.5 s after it is asked for, so "the play mode is gone" can show.
  - A fractional `follow_timeout_s` no longer stops the poll.
  - The fade-in starts from the camera's own fade and leaves a clear screen alone: no black flash after a go-key move.
  - New default keys F7 (co-op) and F8 (mark): HOME and END are the console's cursor keys.
  - What is kept across a load (the Chronosis, the gates' tether triggers, the panel, the partner's objects) is checked by name too, since an address comes back after a garbage collection.
  - The partner's lines are no longer lost when this PC has no character for a moment.
- **0.6.3** (25 Dec 2026): each PC logs a co-op climb's end once, and sends it to the partner's log, so a one-sided log shows the guard reached on both PCs. RE-P054 now has how both PCs reach the end, which the README's leaderboard notes follow. Untested.
- **0.6.2** (25 Dec 2026): fixes from a second code review. Untested.
  - The gates: a gate waiting on its tether trigger is let go before that trigger goes, so a guest leaving the session in the middle no longer strands the host at the gate. Only a gate seen to wait is let go, which the hooks on `FinalizeBiomeTransition_Internal` and `OnPlayerTethered` tell.
  - The room holds are let go when holding stops: this PC not the host any more, or `hold_rooms` off.
  - The partner's loadout: a rejoin is told by the old objects going (the partner's controller, this PC's own character), not by addresses that come back after a garbage collection. A new character's modifiers are counted only after the mod took it in and 3 s more, so they aren't counted twice.
  - Snapshots: the fixed fields come first and the two notes last, cut to 50 characters, so the copy in the partner's log has every field.
  - The partner's lines: at most 10 written a poll and 100 waiting, so a flood can't swamp the log.
- **0.6.1** (25 Dec 2026): fixes from a code review. Untested.
  - Riding along: a ride is a riding movement at an elevator (`ride_near`), with the host up, still riding a second later. Before, a grapple, a cinematic or a downing in a room with an elevator could send the guest off alone, and made the host hold rooms.
  - The partner's loadout comes back only after a real rejoin (a new connection in the same world). Before, a respawn or a level load gave it again, and a new cycle could get the old one.
  - A biome that can't be read for a moment no longer drops the host's room holds without letting them go.
  - The ride hold (`MEFClientPlrManipOn`) is tried again every 2 s until it reads back.
  - The partner log: a line that can't be sent waits for the next poll instead of the whole queue being dropped, so the hello is never lost and the numbers show no false gaps. The partner's text loses control characters, so it can't forge lines in your log.
- **0.6.0** (25 Dec 2026): one log tells the whole run.
  - Each PC sends its events, marks and snapshots to the partner's log: the host's with `ClientMessage`, the guest's with the relay's `ServerSendGenericSignalFromClient` (RE-P047, RE-P050).
  - Each PC says hello with its version and settings, and warns when the partner shows no TowerCoop.
  - It logs what it sees of the partner itself, and a snapshot of both players every 15 s.
  - New: the mark key (then END, F8 since 0.6.4) and `redux_coop mark <note>`, TowerCoop's own log file per session, and the settings `share_log`, `log_file`, `snapshot_s`, `mark_key` and `mark_modifier`.
  - Untested.
- **0.5.1** (25 Dec 2026): in the Tower the guest's PC turns on the game's own hold on a client rider (`MEFClientPlrManipOn`, `ride_held`), so the guest is held still and invulnerable during their own rides as the host is (RE-P055, second pass). Untested.
- **0.5.0** (25 Dec 2026): step 3, riding together. The guest's PC rides its own copy of the host's elevator (`ride_along`), with `MarkPhaseAsComplete` for a section elevator. The host's PC holds the ride's two rooms until the guest is there (`hold_rooms`). The follow stays the fallback. Untested.
- **0.4.1** (25 Dec 2026): no score at all in co-op: a climb a partner joins halfway loses its play mode then too, the panel shows kills only, and the host sends no score line. Untested.
- **0.4.0** (25 Dec 2026): co-op climbs are kept off the leaderboard (`coop_scoring`, both PCs): the play mode is emptied before the end of any climb that had a partner, and with `"none"` right after a co-op begin, followed by a garbage collection (RE-P054). Untested.
- **0.3.2** (25 Dec 2026): the co-op key, from priority RE's answers:
  - the Chronosis now faces you (its front is +Y);
  - the key does nothing while any Chronosis is in use (`CurrentState`);
  - a fresh Chronosis each press, with the previous one removed only then;
  - it says why the game would refuse (multiplayer locked, a place one can't join);
  - offline, it keeps trying while the game connects.

  Untested.
- **0.3.1** (25 Dec 2026): the co-op key keeps one Chronosis per world and reuses it (its `ReuseGracePeriod` raised), never destroying one (RE-P053), and does nothing while the lobby screen is open. The partner's loadout is kept: maximum health, proficiency and modifiers come back at a rejoin, steering around two trophies. Untested.
- **0.3.0** (25 Dec 2026): the co-op key (then HOME, now F7; `redux_coop coop`): a spawned Chronosis, used at once, so co-op opens anywhere and a dropped partner can rejoin. Untested.
- **0.2.1** (25 Dec 2026): step 2 settled by RE-P052. Gate tethers are on, with RE's landing spots and a watchdog (`gate_wait_s`). `client_triggers` is `"door"` (the door room's load trigger), and `"all"` never includes the door room's enter trigger. Untested.
- **0.2.0** (25 Dec 2026): step 2, the Tower's own gates: the door opens in a session; gate tethers and client triggers, both off by default; `redux_coop gates`; the guest's safe spot follows each move; the boss room's name compared without case. Untested.
- **0.1.0** (25 Dec 2026): first version. Untested, ships switched off.
