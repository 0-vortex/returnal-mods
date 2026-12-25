# TowerCoop

Version 0.1.0. **Untested: it has never run in game, and it ships switched off.** A helper for two players in the Tower of Sisyphus. The game makes the Tower for one player: its door refuses a session, and everything behind it works for the host alone (RE-P046 in [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor)). TowerCoop smooths over the worst of it:

- **(a) the tether off in the Tower**, so the game stops pulling the guest around and blacking out the screen;
- **(b) go to the host:** the guest is moved to the host after each elevator ride, at a new section, when the guest's room is gone, and after a fall, as soon as the host's room is loaded on the guest's PC. F3 does it by hand;
- **(c) the black screen fixed:** when the game's tether stops half-way, the camera is faded back in;
- **(d) the guest into Algos' arena** as the host gets there, before the fight;
- **(e) a panel on both screens** with both players' kills, and the host's score and multiplier.

**Both players install it.** It does not get you past the Tower's door: use another way in, such as the teleport points of [Tower of Sisyphus in Multiplayer](https://www.nexusmods.com/returnal/mods/60) (Nexus 60), as the community does now. It writes no score, no statistics and no save data.

## Before you play

- **Only the host takes the elevators.** A Tower elevator carries one rider, and a guest's ride runs on the host's PC with its effects on the host's character (RE-P047). The guest never needs to ride: TowerCoop brings the guest along.
- **Revive a downed partner before you ride.** The host gets a notice when the guest goes down. TowerCoop does not move a downed guest.
- **The guest has no score in the game.** The Tower's score is kept by a play mode that only the host's PC starts, for the host's character (RE-P050). The panel shows the guest's kills and "none" for the guest's score.
- **A section change still drops the guest for a moment.** The host's PC changes the section, the old one unloads under the guest, and the guest is moved to the host once the new section runs. The guest may take a fall's damage once.
- **Leaderboards:** a scored climb submits the host's score when it ends, as a solo climb does (RE-P029), and co-op needs the game online. TowerCoop does not change that: it never writes or hides a score.

## Install

On both PCs:

1. Set up UE4SS as in the [repo README](https://github.com/0-vortex/returnal-mods#set-up-ue4ss-for-returnal).
2. Copy the `TowerCoop` folder into `Returnal/Binaries/Win64/ue4ss/Mods/`.
3. Rename its `enabled.txt.off` to `enabled.txt`; that file makes UE4SS start it.
4. Start the game. `Win64/ue4ss/UE4SS.log` gets `[TowerCoop] 0.1.0 loaded`, and at the first spawn `[TowerCoop] started`.

Then start co-op as usual, get both players into the Tower, and type `towercoop` in the console: the first line says whether this PC is the host or the guest. To switch it off, rename the file back to `enabled.txt.off`. To uninstall, delete the folder.

## Keys and commands

- **F3** (guest): go to the host now, as soon as the host's room is loaded here. It works outside the Tower too. On the host it only says it is the guest's key. `go_key` and `go_modifier` in `settings.lua` change it.
- `towercoop` in the console: what TowerCoop sees (host or guest, the biome, the tether, what the follow waits for, the numbers) and its last eight events.
- `towercoop go`: the same as F3.
- `towercoop fadein`: fades the camera back in now, for a black screen the mod missed.
- `towercoop tether off`, `towercoop tether game`, `towercoop tether auto`: the tether's distances off, the game's own, or back to the setting (off in the Tower only), for this session.
- `towercoop panel on`, `towercoop panel off`: for this session.
- `towercoop reload`: reads `settings.lua` again (a new go key needs a restart).

The output goes to the console and to `UE4SS.log`, prefixed `[TowerCoop]`.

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
| `method` | `"self"` | guest | `"self"`: the guest's PC moves the guest. `"tether"`: it asks the game's tether instead (below) |
| `go_key`, `go_modifier` | `"F3"`, `"none"` | guest | Any name of UE4SS's `Key` table; `"shift"`, `"control"` or `"alt"` |
| `fade_fix` | `true` | both | The black-screen fix |
| `panel`, `panel_corner`, `panel_size` | `true`, `"upper-left"`, `10` | both | The panel and where it sits: `upper-left`, `upper-right`, `left`, `right`, `top-left`, `top-right`, `bottom-left`, `bottom-right` |
| `notices` | `true` | both | Short notices on screen when the mod moves you, gives up, or the partner goes down |

A value the mod can't use is named in `UE4SS.log`, and its default is used.

## How it works

All of this rests on the game's code and files as [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) read them (`research/reverse-engineering/priority/README.md`). Nothing of it has been seen in a co-op game yet.

- **Where you are.** The Tower is biome 13 or 14 (RE-076), asked of the biome manager every 250 ms with its state (2 is running, RE-079). Host or guest comes from `TouristMultiplayerStatics` (`IsMultiplayer`, `IsMultiplayerClient`), as Nexus 60 asks it; the other player is `TouristGameplayStatics:GetOtherPlayerCharacter`.
- **(a) The tether** (RE-242, RE-P046) runs on the host for the guest: past 130 m (100 m upwards) it pulls the guest to the host, with a fade to black. The mod writes the four distances of `DA_PlayerTetheringSettings.DefaultSettings` in memory, reads them back, and puts the game's own back outside the Tower; the asset on disk is never touched. With the distances raised the game also stops pulling the host back to a downed guest (`TooFarDowned`). The lockdown and teleport-pad tethers are not distance tethers and still work.
- **(b) Going to the host** runs on the guest's PC. Every PC keeps both players' room numbers (`PlayerCharacter:GetCurrentRoomIndex()`), and the host's surroundings load on the guest's PC by themselves, since the host's character is a streaming focus there (RE-P050). A follow starts when the host's room number changes, when the biome is running again after a load (a new section), when the guest's own room is no longer loaded on the guest's PC, after `fall_seconds` of falling, or at F3. It then waits until the host stands on the ground (not riding, not in the air), the guest is not down or riding, the game's tether is not moving the guest, the section runs, and `TouristGameplayStatics:IsRoomLoaded` says the host's room is shown here. Then the guest's PC moves its own character next to the host with `K2_TeleportTo`. That holds because the game takes the client's position by default (`tourist__social__client_authority`, RE-P050). 1.5 s later the mod checks the guest is still there; if not, it tries twice more, then says so. With `method = "tether"` it asks the game's tether instead (`ServerTetherToOtherPlayer`, reason 0, which the raised distances don't cancel), which elevator rides and boss fights block.
- **Why the guest's room going matters:** each room has its own kill height, and a player below it is put back on its own safe spot, which is in the room that is gone, so the guest falls again and takes the damage again (RE-P047). The mod moves the guest as soon as the room is gone.
- **(c) The black screen.** The tether's fade is the engine's camera fade, held at black from 0.6 s after `TeleportTriggered`; only `TeleportArrived` fades it back in. When the tether is disabled part-way (a section load does that) the screen stays black (RE-P046). The tether's state reaches the guest's PC (RE-P050), so the mod watches it there: any state after `TeleportTriggered` but the arrival fades the camera back in with `StartCameraFade` from black, once the biome runs (RE-P047). The go key does the same after its move.
- **(d) The boss room.** The boss room's name is `TT_Boss_06` in every section. Algos counts as a fight from the moment its room loads, which blocks the game's tether for the whole visit, but the fight itself starts only at the room's trigger (RE-P047), and nothing in the boss singles out the host (RE-P046). So the host entering `TT_Boss_06` moves the guest in after `boss_delay_ms`, by the mod's own move, which no fight blocks.
- **(e) The panel.** A kill reaches the killer's character on both PCs, so each PC counts both players' kills from the adrenaline component's kill handler (RE-P050). The score and multiplier are the host's play mode's (`GetCurrentScore()`, `GetCurrentScoreMultiplier()`, read only). The host's PC sends them to the guest's as one line, `TowerCoop1 n=… k=… s=… m=…`, with the engine's `ClientMessage`, a reliable call whose engine body only prints to the console (RE-P050): at most once a second, when they change, and every 5 s. The guest's console shows those lines. The panel is the game's own heading text widget, as SpeedrunKit's overlay; kills count from the Tower's entry or a new climb.
- **The downed notice.** On the host, when the guest's `DownedState` leaves 0 (RE-241).

## Testing with two players

Two PCs with the game, each with UE4SS and TowerCoop switched on, in one co-op session, and a way past the Tower's door. Each step says what to look for; `towercoop` on either PC shows what the mod sees.

1. **Start.** Both logs: `[TowerCoop] 0.1.0 loaded` and `started`. `towercoop` says `host` on one PC and `guest` on the other.
2. **(a)** In the Tower both logs say `tether off: all four at 9999999 (the game's: trigger 13000/10000, warning 10000/7500)`. The guest stays behind while the host walks 150 m off: no pull, no black screen. Out of the Tower: `the game's own again`.
3. **(b)** The host rides an elevator; the guest stays put. A second or two after the host arrives, the guest stands beside the host. The guest's log: `go to host the host changed rooms: … done …` and then `you are … m from the host`. If it says `did NOT hold`, the game put the guest back: try `method = "tether"` on the guest's PC, then `towercoop reload`.
4. **(d)** The host rides into the boss room: the guest should be beside the host before Algos starts, and both can hurt it.
5. **A section change.** The host takes the boss room's exit elevator. The guest drops, and once the next section runs (a few seconds) stands beside the host. Note any damage the guest took.
6. **(c)** If the guest's screen goes black and stays so, the guest's log shows `tether TeleportTriggered -> …: … fading it back in` and the screen comes back. If it stays black, type `towercoop fadein`.
7. **(e)** The panel, upper left on both screens: the host's shows `You` with score and multiplier and `Guest` with kills and `none`; the guest's the reverse, with the host's score. Each player kills something: both kill counts rise on both screens.
8. **F3** on the guest anywhere moves the guest to the host; on the host it says it is the guest's key.
9. **A downed guest:** the host gets the notice.

What to send back: the `[TowerCoop]` lines of both `UE4SS.log` files, `towercoop` from both PCs at the end, and a screenshot of each panel (to see whether it sits well in each HUD).

## Checks outside the game

From the repo's root, with Docker: `docker compose run --rm tc-tests` runs the tests of `Scripts/tc_core.lua` (the decisions, the line, the panel and the settings), and `docker compose run --rm tc-sim` runs the real `main.lua` on the repo's stand-in for UE4SS, once as the guest's PC, once as the host's and once alone, in a made-up Tower. They show TowerCoop's own mistakes, not how the game answers.

## Credits

Ideas from these mods, none of their code (`research/community-mods/notes.md` in returnal-save-editor):

- **yakuzadeso:** [Custom Tethering Settings](https://www.nexusmods.com/returnal/mods/48) (Nexus 48), the in-memory edit of the tether's four distances; [Tower of Sisyphus in Multiplayer](https://www.nexusmods.com/returnal/mods/60) (Nexus 60), the guest's own move to the host by a key, and the questions to `TouristMultiplayerStatics`; [Teleport Key](https://www.nexusmods.com/returnal/mods/47) (Nexus 47) and the advice that came with it: only the host takes the elevators, and a downed partner is revived first.
- **Str4ng3us:** [a Str4ng3 MOD](https://www.nexusmods.com/returnal/mods/111) (Nexus 111): an elevator ride seen as the movement mode none or flying, and the guest's PC asking the game's own tether.
- **greywater:** [Chronosis Coop Rejoin](https://www.nexusmods.com/returnal/mods/88) (Nexus 88), for rejoining a session; nothing of it is in 0.1.0.

Research and mod: the [returnal-save-editor](https://github.com/0-vortex/returnal-save-editor) project, 25 December 2026.

## Changes

- **0.1.0** (25 Dec 2026): first version. Untested, ships switched off.
