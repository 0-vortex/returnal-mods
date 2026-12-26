-- TowerCoop settings. Change a value, save, then restart the game or type `redux_coop reload` in the
-- console (the go key's change needs a restart). Both players use their own copy; each line says whose
-- PC it matters on. A value the mod can't use is named in UE4SS.log and its default is used instead.
return {
    -- (a) The tether, the game's pull of the guest to the host past 260 m in a straight line or 100 m in
    -- height (RE-P085). Host's PC: the game runs it there. In the Tower its four distances are set to
    -- tether_distance (cm); outside the Tower the game's own values go back: 13,000 and 10,000 to pull, 10,000
    -- and 7,500 to warn, the horizontal ones doubled by the game. false leaves the tether to the game everywhere.
    tether_off = true,
    tether_distance = 9999999,

    -- (b) Go to the host. Guest's PC. After the host changes rooms, after a new section is running, when
    -- the guest's own room is gone from the guest's PC, and after a fall, the guest is moved to the host
    -- once the host stands in a room the guest's PC has loaded.
    follow = true,
    follow_delay_ms = 1500,     -- after a room change, wait so the host has stepped off the elevator
    boss_delay_ms = 300,        -- (d) the same for the boss room: short, to be in before the fight starts
    follow_min_distance = 2500, -- cm: closer than 25 m to the host, in the same room, nothing is done
    follow_timeout_s = 30,      -- give up after this long when the host's room does not load
    fall_seconds = 4,           -- falling this long without landing counts as a fall
    -- Both PCs, in the Tower (0.9.7). The raised tether distances of (a) also switch off the game's own pull of
    -- the player who is up to a partner who is down. Instead, a partner who has been down, and still, farther
    -- than down_rescue_m (in m) for 3 s has you moved to them, at most 3 times while they are down. The go key
    -- moves you to a partner who is down at once, from either PC, and moves a guest who is down to the host.
    -- 0 switches the automatic move off (the go key still works).
    down_rescue_m = 50,
    -- "self": the guest's PC moves the guest, as Nexus 60's F5 does; the game takes the client's position
    -- (RE-P050). "tether": the guest's PC asks the game's tether instead (the game streams the room, fades
    -- and teleports), which boss fights and elevator rides block, so the boss room always uses "self".
    method = "self",
    go_key = "F3",              -- go to the host by hand (any name of UE4SS's Key table, such as F3 or F4)
    go_modifier = "none",       -- "none", "shift", "control" or "alt", held with go_key

    -- (c) Both PCs. The tether's fade to black is cleared when the tether stops without arriving.
    fade_fix = true,

    -- (e) Both PCs. A panel with both players' kills, and the host's score and multiplier (the game keeps
    -- none for the guest). The host's PC sends its numbers to the guest's. Read only: no score is written.
    panel = true,
    panel_corner = "upper-left", -- upper-left, upper-right, left, right, top-left, top-right, bottom-left, bottom-right
    panel_size = 10,

    notices = true, -- short notices on screen when the mod moves you or gives up

    -- Step 2, the Tower's own gates (README, "The gates").
    -- Both PCs: the Tower's door opens in a session (its "only one scout" condition is lifted, RE-P049),
    -- and both players can ride it at once. Alone, the door is the game's own again.
    door = true,
    -- Host's PC: a tether trigger of the game's own at each of the Tower's three gates (the door room's
    -- and the two sections' entries), as the story's co-op exits have one: when the host gets there, the
    -- game teleports the guest beside the gate before the next section is entered, so the old one never
    -- unloads under the guest (RE-P052).
    gate_tether = true,
    gate_margin = 1000,  -- cm: the tether trigger's box is the gate's grown by this on every side
    gate_wait_s = 15,    -- a gate still waiting for the guest after this long is let go (the guest is moved after)
    -- Host's PC: which of the Tower's triggers count the guest too (CanBeTriggeredByClient): "off",
    -- "door" (the door room's load trigger: a guest who rides the door first loads the Tower) or "all"
    -- (every load trigger, and the sections' enter triggers; never the door room's enter trigger).
    client_triggers = "door",

    -- 0.3.0, either PC, alone: the co-op key. It puts a Chronosis of the game's own in front of you and
    -- uses it, so the lobby screen opens wherever you are: host, join or invite from there. The partner
    -- appears at that Chronosis. It is also the way back in after a partner dropped (README, "The co-op key").
    -- UE4SS's key binds fire even while the console is open, so a key you type with there (HOME, END, a
    -- letter) would go off mid-command: function keys are safe.
    coop_key = "F7",       -- any name of UE4SS's Key table
    coop_modifier = "none", -- "none", "shift", "control" or "alt", held with coop_key

    -- 0.3.1 to 0.9.0, host's PC: a partner who comes back gets their maximum health, proficiency, modifiers
    -- (artifacts, parasites, malfunctions), gun, consumables and obolites back, instead of the game's client
    -- loadout. At most four parasites and one proficiency level under the maximum, so no trophy is reported
    -- (README). keep_weapon = false leaves the gun out and keeps the rest.
    keep_loadout = true,
    keep_weapon = true,

    -- 0.4.0, both PCs: a co-op climb never reaches the Tower's leaderboard, which is for solo climbs.
    -- How it is kept off (README, "Off the leaderboard"):
    -- "none": a climb started in co-op has no score at all, as a booted climb has none: no score or
    --   multiplier on the HUD, no local best, none of the Tower's activity flags, nothing sent;
    -- "display": the score shows during the climb, and the local best and the Tower's flags are written as
    --   in a solo climb, but nothing is sent when it ends.
    -- Either way a climb with a partner at any point sends nothing at its end. "display" is the default
    -- (0.10.0); with "none" the panel shows kills only.
    coop_scoring = "display",

    -- 0.5.0, step 3: riding together (README, "Riding together"). Off since 0.9.5: in three two-player runs
    -- the guest's copy never had its destination loaded in time, and the follow carried him every time.
    -- Guest's PC: when the host's elevator ride starts from the room the guest is in, the guest's PC rides
    -- its own copy of that elevator, so both arrive together. The follow stays the fallback.
    ride_along = false,
    -- Guest's PC: how near its room's elevator (in cm) the host stood just before a riding movement (none,
    -- flying or custom) for it to count as an elevator ride. A grapple, a cinematic or a fall switches the
    -- movement the same way. The log names the distance of each start it turns down: raise this if real
    -- rides are turned down. 100 to 10000.
    ride_near = 1000,
    -- Guest's PC, in the Tower, with ride_along on: during the guest's own rides the game holds the guest still
    -- and invulnerable, as it holds the host (its game-instance flag MEFClientPlrManipOn, RE-P055). Without it
    -- a guest keeps movement input during a ride and can be hurt.
    ride_held = true,
    -- Host's PC: while the guest rides, the host's PC holds the ride's two rooms, since the guest's PC
    -- can only load a room the host's has loaded. Let go when the guest arrives, or after 30 s.
    hold_rooms = true,

    -- 0.10.0, host's PC: in co-op an item pedestal draws a new item every time a player lands on its trigger.
    -- Once its item is there, the trigger is switched off (README, "How it works").
    pedestal_fix = true,
    pedestal_log = false,   -- each noted pedestal's state and item in the log, once a second

    -- 0.10.0, guest's PC: Algos's weapons (README, "How it works").
    boss_weapon_log = true,     -- in his fight, each weapon copy in the log as it changes (a line a second at most), and each gun's bursts at its end
    boss_weapon_fix = false,    -- shows the hidden copies and starts his tilt; not yet tried in game

    -- 0.10.0, both PCs, each for itself: the suit your partner is shown in on this PC.
    --   0: the default suit; 1: the default suit's "remote" look; 2: the remote look of the suit they wear (the
    --   game's own default); 3: the suit they wear, as they see it.
    -- It shows from the next time their character is made (a join or a respawn). No save is written.
    partner_suit = 2,

    -- 0.6.0, both PCs: testing from one side (README, "Reading the logs").
    share_log = true,       -- send this PC's events, marks, snapshots and activity to the partner's log (the hello always goes, and a partner showing no TowerCoop is warned of either way)
    log_file = true,        -- also write TowerCoop's lines to its own file, logs/towercoop-<date>.log in this folder
    snapshot_s = 15,        -- a snapshot of both players every this many seconds, in co-op or in the Tower
    mark_key = "F8",        -- press to put "MARK n" in both PCs' logs; `redux_coop mark <note>` adds a note
    mark_modifier = "none", -- "none", "shift", "control" or "alt", held with mark_key
}
