-- Tests for tc_core.lua. They use no UE4SS call. compose.yaml: docker compose run --rm tc-tests (from the
-- repo's root; tools/lua/tc-tests.lua runs them). Returns function(Core, Print) -> passed, failed.

return function(Core, Print)
    local Passed, Failed = 0, 0
    local function Check(Name, Ok, Detail)
        if Ok then
            Passed = Passed + 1
        else
            Failed = Failed + 1
            Print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
        end
    end

    -- Settings ------------------------------------------------------------------------------------------
    do
        local S, W = Core.Settings(nil)
        Check("settings: no file gives the defaults", S.tether_distance == 9999999 and S.go_key == "F3" and #W == 0)
        S, W = Core.Settings({ tether_off = false, method = "TETHER", go_key = "home", panel_corner = "Right" })
        Check("settings: good values kept, choices and keys case-insensitive", S.tether_off == false and S.method == "tether"
            and S.go_key == "HOME" and S.panel_corner == "right" and #W == 0, table.concat(W, "; "))
        S, W = Core.Settings({ tether_distance = 100, follow_timeout_s = 0 / 0, method = "fly", colour = "red", follow = "yes" })
        Check("settings: bad values fall back to the defaults", S.tether_distance == 9999999 and S.follow_timeout_s == 30
            and S.method == "self" and S.follow == true)
        Check("settings: one warning per bad or unknown value", #W == 5, table.concat(W, "; "))
        local Named = false
        for _, Line in ipairs(W) do if Line:find("unknown setting colour", 1, true) then Named = true end end
        Check("settings: an unknown name is named", Named)
        S, W = Core.Settings("nonsense")
        Check("settings: a file that returns no table", S.follow == true and #W == 1)
        S, W = Core.Settings({ go_key = "F3 F4" })
        Check("settings: a key name with a space is refused", S.go_key == "F3" and #W == 1)
    end

    -- Shipped settings.lua matches the defaults --------------------------------------------------------
    do
        local Chunk = loadfile("settings.lua")
        if Chunk then
            local Raw = Chunk()
            local S, W = Core.Settings(Raw)
            Check("settings.lua: no warnings", #W == 0, table.concat(W, "; "))
            local Differ = {}
            for Name, Value in pairs(Core.DEFAULTS) do
                if S[Name] ~= Value then Differ[#Differ + 1] = Name end
            end
            Check("settings.lua: every value is the default", #Differ == 0, table.concat(Differ, ", "))
            local Missing = {}
            for Name in pairs(Core.DEFAULTS) do
                if Raw[Name] == nil then Missing[#Missing + 1] = Name end
            end
            Check("settings.lua: lists every setting", #Missing == 0, table.concat(Missing, ", "))
        end
    end

    -- Places and numbers --------------------------------------------------------------------------------
    Check("tower: 13 and 14", Core.InTower(13) and Core.InTower(14) and not Core.InTower(1) and not Core.InTower(nil))
    Check("distance", math.abs(Core.Distance({ X = 0, Y = 0, Z = 0 }, { X = 300, Y = 400, Z = 0 }) - 500) < 1e-9)
    Check("distance: missing point", Core.Distance(nil, { X = 0, Y = 0, Z = 0 }) == nil
        and Core.Distance({ X = 0 / 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 0 }) == nil)
    Check("tether names: the numbers RE-P050 gives", Core.TetherName(0) == "Normal" and Core.TetherName(3) == "TeleportTriggered"
        and Core.TetherName(5.0) == "Disabled" and Core.TetherName(9) == nil and Core.TetherName(-1) == nil
        and Core.TetherName(nil) == nil and Core.TetherName(2.5) == nil)
    local Defaults = Core.Settings(nil)
    Check("tether wanted", Core.TetherWanted(true, Defaults, nil) == "off" and Core.TetherWanted(false, Defaults, nil) == "game"
        and Core.TetherWanted(false, Defaults, "off") == "off" and Core.TetherWanted(true, Defaults, "game") == "game")
    local NoTether = Core.Settings({ tether_off = false })
    Check("tether wanted: setting off", Core.TetherWanted(true, NoTether, nil) == "game")
    Check("boss room names: TT_Boss_06, any case", Core.IsBossRoomName("TT_Boss_06") and Core.IsBossRoomName("tt_boss_06")
        and not Core.IsBossRoomName("TT_Cavern_00") and not Core.IsBossRoomName("AF_Boss") and not Core.IsBossRoomName(nil))
    -- The gates (step 2).
    Check("gates: the three Tower gates", Core.TowerGate("TT", "BC_TimelessTower_p1") == "TT"
        and Core.TowerGate("TT2", "BC_TimelessTower_p2") == "TT2" and Core.TowerGate("TT3", "BC_TimelessTower_p3") == "TT3")
    Check("gates: not a story exit, nor a Tower id with another config", Core.TowerGate("AF2", "BC_Desert") == nil
        and Core.TowerGate("TT2", "BC_Desert") == nil and Core.TowerGate(nil, "BC_TimelessTower_p2") == nil
        and Core.TowerGate("TT2", nil) == nil)
    local Wanted = Core.ClientTriggerWanted
    Check("gates: client_triggers door is the door room's load trigger", Wanted("door", "TT", "load") and not Wanted("door", "TT", "enter")
        and not Wanted("door", "TT2", "load") and not Wanted("door", "TT2", "enter"))
    Check("gates: client_triggers all, never the door room's enter trigger", Wanted("all", "TT", "load") and not Wanted("all", "TT", "enter")
        and Wanted("all", "TT2", "load") and Wanted("all", "TT3", "enter"))
    Check("gates: client_triggers off, and no gate", not Wanted("off", "TT", "load") and not Wanted("all", nil, "load")
        and not Wanted("sometimes", "TT", "load"))
    local Grown = Core.GrowBox({ X = 500, Y = 2000, Z = 2000 }, 1000)
    Check("gates: a grown box", Grown.X == 1500 and Grown.Y == 3000 and Grown.Z == 3000)
    local Point = Core.ToLocal({ X = 100, Y = 100, Z = 0 }, 90, { X = 100, Y = 300, Z = 50 })
    Check("gates: a world point in a turned actor's space", math.abs(Point.X - 200) < 1e-9 and math.abs(Point.Y) < 1e-9
        and Point.Z == 50, string.format("%g %g %g", Point.X, Point.Y, Point.Z))
    Point = Core.ToLocal({ X = 0, Y = 0, Z = 0 }, 0, { X = 5, Y = -3, Z = 1 })
    Check("gates: no turn, no change", Point.X == 5 and Point.Y == -3 and Point.Z == 1)
    -- Riding together (0.5.0).
    Check("ride: a start is the first look at a ride", Core.RideStarted(false, Core.MOVE.FLYING) and Core.RideStarted(false, Core.MOVE.NONE)
        and not Core.RideStarted(true, Core.MOVE.FLYING) and not Core.RideStarted(false, Core.MOVE.WALKING)
        and not Core.RideStarted(false, nil))
    local Along, WhyNot = Core.RideAlong(2, { room = 2, mode = Core.MOVE.WALKING, downed = 0 })
    Check("ride: along from the same room", Along == true and WhyNot == nil)
    Along, WhyNot = Core.RideAlong(2, { room = 3, mode = Core.MOVE.WALKING, downed = 0 })
    Check("ride: not from another room", Along == false and WhyNot == "you are not in the host's room", WhyNot)
    Along, WhyNot = Core.RideAlong(2, { room = 2, mode = Core.MOVE.WALKING, downed = 5 })
    Check("ride: not while down", Along == false and WhyNot == "you are down", WhyNot)
    Along, WhyNot = Core.RideAlong(2, { room = 2, mode = Core.MOVE.FLYING, downed = 0 })
    Check("ride: not while riding already", Along == false and WhyNot == "you are riding already", WhyNot)
    Along = Core.RideAlong(nil, { room = 2, mode = Core.MOVE.WALKING, downed = 0 })
    Check("ride: not without the host's room", Along == false)
    -- One-sided testing (0.6.0).
    local LogLine = Core.EncodeLog(7, "event", "21:14:03", "go to host the host changed rooms:\n done")
    Check("log: a line for the partner", LogLine == "TowerCoopLog1 7 event 21:14:03 go to host the host changed rooms:  done", LogLine)
    local Decoded = Core.DecodeLog(LogLine)
    Check("log: read back", Decoded and Decoded.seq == 7 and Decoded.kind == "event" and Decoded.time == "21:14:03"
        and Decoded.text:find("changed rooms", 1, true))
    Check("log: anything else is not a line", Core.DecodeLog("TowerCoop1 n=1 k=1 s=1 m=1") == nil and Core.DecodeLog(nil) == nil
        and Core.DecodeLog("TowerCoopLog1 x event 21:14:03 hi") == nil and Core.DecodeLog("TowerCoopLog1 1 event 9:14:03 hi") == nil)
    local Long = Core.EncodeLog(1, "snap", "00:00:00", string.rep("x", 500))
    Check("log: a long text is cut", #Long < Core.LOG_TEXT_MAX + 40 and Long:sub(-3) == "..." and Core.DecodeLog(Long) ~= nil)
    local Hello = Core.ParseHello(Core.HelloText("0.6.0", "guest", Core.SettingsDigest(Core.Settings(nil))))
    Check("log: the hello", Hello and Hello.version == "0.6.0" and Hello.role == "guest" and Hello.digest:find("scoring=display", 1, true))
    Check("log: not a hello", Core.ParseHello("hello there") == nil)
    Check("the Tower stats show by default (0.10.0)", Core.Settings(nil).coop_scoring == "display")
    Check("the pedestals are kept from re-rolling, without their log, by default (0.10.0)",
        Core.Settings(nil).pedestal_fix == true and Core.Settings(nil).pedestal_log == false)
    Check("the partner's suit defaults to the game's own (0.10.0)", Core.Settings(nil).partner_suit == 2)
    do
        local S, W = Core.Settings({ partner_suit = 7 })
        Check("a suit out of range falls back to 2, with a warning", S.partner_suit == 2 and #W == 1)
        S, W = Core.Settings({ partner_suit = 1.5 })
        Check("a suit that isn't a whole number falls back to 2, with a warning", S.partner_suit == 2 and #W == 1)
    end
    Check("digest says scoring=display", Core.SettingsDigest(Core.Settings(nil)):find("scoring=display", 1, true) ~= nil)
    do -- The hello's settings: share_log and the 0.10.0 ones too, and the whole hello fits a partner line.
        local Digest = Core.SettingsDigest(Core.Settings(nil))
        Check("digest: share_log and the 0.10.0 settings", Digest:find(" share_log=on pedestals=on weapon_log=on weapon_fix=off suit=2", 1, true)
            ~= nil, Digest)
        Check("digest: each as it is set", Core.SettingsDigest(Core.Settings({ share_log = false, pedestal_fix = false, boss_weapon_log = false,
            boss_weapon_fix = true, partner_suit = 3 })):find(" share_log=off pedestals=off weapon_log=off weapon_fix=on suit=3", 1, true) ~= nil)
        local Line = Core.HelloText(Core.VERSION, "guest", Digest)
        local Sent = Core.DecodeLog(Core.EncodeLog(1, "hello", "21:00:00", Line))
        Check("the hello with the default settings is under 300 characters, and reaches the partner whole", #Line < 300
            and Sent ~= nil and Sent.text == Line, #Line)
    end
    local O = Core.MismatchOverrides()
    Check("mismatch: the follow, rescue, riding, holds, gate tethers, door and client triggers go off",
        O.follow == false and O.down_rescue_m == 0 and O.ride_along == false and O.hold_rooms == false
        and O.gate_tether == false and O.door == false and O.client_triggers == "off")
    Check("mismatch: the game's own tether comes back", O.tether_off == false)
    Check("mismatch: the leaderboard stop and the loadout are not touched", O.coop_scoring == nil and O.keep_loadout == nil)
    do -- Versions by their numbers; a host that checks none can't switch its side off, so its guest keeps its pull.
        Check("versions by their numbers: 0.9.9 is before 0.10.0", Core.VersionBefore("0.9.9", "0.10.0") == true
            and Core.VersionBefore("0.0.1", "0.10.0") == true and Core.VersionBefore("0.9", "0.10.0") == true)
        Check("versions: the same one is not before", Core.VersionBefore("0.10.0", "0.10.0") == false
            and Core.VersionBefore("0.10", "0.10.0") == false)
        Check("versions: a later one is not before", Core.VersionBefore("0.10.1", "0.10.0") == false
            and Core.VersionBefore("0.11.0", "0.10.0") == false and Core.VersionBefore("1.0.0", "0.10.0") == false)
        Check("versions: one that can't be read is neither", Core.VersionBefore("?", "0.10.0") == nil
            and Core.VersionBefore(nil, "0.10.0") == nil and Core.VersionBefore("", "0.10.0") == nil
            and Core.VersionBefore("0.10.0-dev", "0.10.0") == nil and Core.VersionBefore("0..1", "0.10.0") == nil)
        Check("mismatch: 0.10.0 is the first version that checks", Core.VERSION_CHECKED_SINCE == "0.10.0")
        Check("mismatch: a guest whose host is before 0.10.0, or can't be read, keeps its pull",
            Core.MismatchKeepsPull("guest", "0.9.9") == true and Core.MismatchKeepsPull("guest", "?") == true)
        Check("mismatch: not with a host that checks too", Core.MismatchKeepsPull("guest", "0.11.0") == false
            and Core.MismatchKeepsPull("guest", "0.10.1") == false)
        Check("mismatch: the host keeps the overrides with any guest", Core.MismatchKeepsPull("host", "0.9.9") == false
            and Core.MismatchKeepsPull(nil, "0.9.9") == false)
        local Pull = Core.MismatchOverrides(true)
        Check("mismatch: with the pull kept, the follow and the rescue are the settings', the rest off", Pull.follow == nil
            and Pull.down_rescue_m == nil and Pull.tether_off == false and Pull.door == false and Pull.ride_along == false
            and Pull.hold_rooms == false and Pull.gate_tether == false and Pull.client_triggers == "off")
    end
    local Snap = Core.SnapshotText({ biome = 13, state = 2, role = "guest",
        me = { room = 3, mode = 1, health = 2.5, maxHealth = 3, downed = 0, tether = "Normal" },
        partner = { room = 4, mode = 5, health = 3, maxHealth = 3, downed = 5 }, distance = 12345, follow = "waiting (room)", holds = 0, coop = true })
    Check("log: the snapshot", Snap:find("me: room 3 walking hp 2.50/3.00 up tether Normal", 1, true)
        and Snap:find("partner: room 4 flying hp 3.00/3.00 DOWN 5", 1, true) and Snap:find("apart 123 m", 1, true)
        and Snap:find("holds 0; climb co-op;", 1, true), Snap)
    -- 0.6.2: long notes are cut, and every field still fits the line sent to the partner.
    local LongSnap = Core.SnapshotText({ biome = 13, state = 2, role = "guest",
        me = { room = 11, mode = 1, health = 2.5, maxHealth = 3, downed = 0, tether = "TeleportTriggered" },
        partner = { room = 12, mode = 1, health = 3, maxHealth = 3, downed = 5 }, distance = 1234567,
        follow = "waiting (room): the host's room is not loaded here yet, and more words to make it long",
        ride = string.rep("the host may be riding from room 1, but no elevator of that room is here ", 3), holds = 2, coop = true })
    local Sent = Core.DecodeLog(Core.EncodeLog(9, "snap", "21:00:00", LongSnap))
    Check("a long snapshot fits, its fields whole", #LongSnap <= Core.LOG_TEXT_MAX and Sent and Sent.text == LongSnap
        and LongSnap:find("holds 2; climb co-op;", 1, true) ~= nil, #LongSnap)
    Check("log: no partner", Core.SnapshotText({}):find("partner: absent", 1, true) ~= nil)
    -- 0.6.1: a riding movement is a ride only at an elevator, with the rider up.
    Check("ride start: near the elevator", Core.RideAtElevator(600, 0, 1000) == true)
    local IsRide, NotRide = Core.RideAtElevator(2500, 0, 1000)
    Check("ride start: 25 m from it is not a ride", IsRide == false and NotRide:find("25 m from its room's elevator", 1, true) ~= nil, NotRide)
    Check("ride start: a downed host is not riding", select(2, Core.RideAtElevator(100, 5, 1000)) == "the host is down")
    Check("ride start: no elevator, no ride", Core.RideAtElevator(nil, 0, 1000) == false)
    local Forged = Core.DecodeLog("TowerCoopLog1 5 event 21:00:00 x\n21:00:01 MARK 9: forged")
    Check("a partner's line can't forge lines", Forged and Forged.text == "x 21:00:01 MARK 9: forged", Forged and Forged.text)
    -- 0.6.4.
    Check("in a box", Core.InBox({ X = 0, Y = 0, Z = 0 }, { X = 100, Y = 50, Z = 10 }, 0, { X = 90, Y = -40, Z = 5 }))
    Check("out of a box", not Core.InBox({ X = 0, Y = 0, Z = 0 }, { X = 100, Y = 50, Z = 10 }, 0, { X = 0, Y = 60, Z = 0 }))
    Check("in a box turned 90 degrees", Core.InBox({ X = 0, Y = 0, Z = 0 }, { X = 100, Y = 50, Z = 10 }, 90, { X = 0, Y = 90, Z = 0 })
        and not Core.InBox({ X = 0, Y = 0, Z = 0 }, { X = 100, Y = 50, Z = 10 }, 90, { X = 90, Y = 0, Z = 0 }))
    Check("a riding movement with movement off counts after one poll, flying after a second",
        Core.RideConfirmSeconds(0) == Core.RIDE_CONFIRM_NONE and Core.RideConfirmSeconds(5) == Core.RIDE_CONFIRM_SECONDS
        and Core.RideConfirmSeconds(6) == Core.RIDE_CONFIRM_SECONDS)
    -- The co-op key (0.3.0).
    local Ahead = Core.SpotAhead({ X = 100, Y = 0, Z = 500 }, 90, 600, 90)
    Check("coop: 6 m ahead at the feet", math.abs(Ahead.X - 100) < 1e-9 and math.abs(Ahead.Y - 600) < 1e-9 and Ahead.Z == 410,
        string.format("%g %g %g", Ahead.X, Ahead.Y, Ahead.Z))
    local Q = Core.YawQuat(180)
    Check("coop: a half turn's quaternion", math.abs(Q.Z - 1) < 1e-9 and math.abs(Q.W) < 1e-9 and Q.X == 0 and Q.Y == 0)
    Q = Core.YawQuat(0)
    Check("coop: no turn", Q.Z == 0 and Q.W == 1)
    Check("thousands", Core.Thousands(0) == "0" and Core.Thousands(999) == "999" and Core.Thousands(1000) == "1,000"
        and Core.Thousands(1234567) == "1,234,567" and Core.Thousands(-4500) == "-4,500" and Core.Thousands(nil) == "-",
        Core.Thousands(1234567))

    -- The follow ----------------------------------------------------------------------------------------
    local Set = Core.Settings(nil)
    local function P(X, Y, Z) return { X = X, Y = Y, Z = Z or 0 } end
    -- A world: the host and the guest, each { pos, room, mode, downed }; loaded rooms; boss rooms.
    local function World()
        return {
            now = 0, inTower = true, client = true, biome = 13, biomeState = Core.RUNNING, tether = "Normal",
            me = { pos = P(0, 0), room = 1, mode = Core.MOVE.WALKING, downed = 0 },
            host = { pos = P(100, 0), room = 1, mode = Core.MOVE.WALKING, downed = 0 },
            loaded = { [1] = true }, boss = {},
        }
    end
    local function Step(F, W, With)
        W.roomLoaded = function(R) return W.loaded[R] == true end
        W.roomIsBoss = function(R) return W.boss[R] == true end
        return Core.FollowStep(F, W, With or Set)
    end
    -- Polls every 0.25 s, as main.lua does, for Seconds.
    local function Run(F, W, Seconds, With)
        local Actions = {}
        local Until = W.now + Seconds
        while W.now < Until - 1e-9 do
            W.now = W.now + 0.25
            local A = Step(F, W, With)
            if A then Actions[#Actions + 1] = A end
        end
        return Actions
    end
    local function Kinds(Actions)
        local Out = {}
        for i, A in ipairs(Actions) do Out[i] = A.kind .. ":" .. A.reason end
        return table.concat(Out, ",")
    end

    do -- the host rides to room 2: nothing while it rides, then a teleport once room 2 is loaded here
        local F, W = Core.NewFollow(), World()
        Run(F, W, 1)
        Check("follow: nothing while together", F.armed == nil and F.verify == nil)
        W.host.room, W.host.mode, W.host.pos = -1, Core.MOVE.FLYING, P(5000, 0, 2000)
        local A = Run(F, W, 3)
        Check("follow: nothing while the host rides", #A == 0 and F.armed == nil, Kinds(A))
        W.host.room, W.host.mode, W.host.pos = 2, Core.MOVE.WALKING, P(20000, 0, 8000)
        A = Run(F, W, 3)
        Check("follow: armed by the host's room change, waiting for room 2", #A == 0 and F.armed and F.armed.reason == "room")
        local _, Note = Step(F, W)
        Check("follow: waits for the host's room", Note == "the host's room is not loaded here yet", Note)
        W.loaded[2] = true
        A = Run(F, W, 0.25)
        Check("follow: teleport once room 2 is loaded", #A == 1 and A[1].kind == "teleport" and A[1].reason == "room"
            and A[1].room == 2 and A[1].target.Z == 8000 + Core.LIFT, Kinds(A))
        W.me.pos, W.me.room = P(20000, 0, 8000), 2
        A = Run(F, W, 2)
        Check("follow: the teleport held", #A == 1 and A[1].kind == "held", Kinds(A))
        Check("follow: done counted", F.done == 1 and F.armed == nil and F.verify == nil)
    end

    do -- the settle delay: no teleport before follow_delay_ms
        local F, W = Core.NewFollow(), World()
        W.loaded[2] = true
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 2, P(20000, 0, 0)
        local A = Run(F, W, 1.25)
        Check("follow: waits follow_delay_ms first", #A == 0, Kinds(A))
        A = Run(F, W, 0.5)
        Check("follow: then moves", #A == 1 and A[1].kind == "teleport", Kinds(A))
    end

    do -- a boss room: the short delay
        local F, W = Core.NewFollow(), World()
        W.loaded[7] = true
        W.boss[7] = true
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 7, P(30000, 0, 0)
        local A = Run(F, W, 0.75)
        Check("follow: a boss room moves the guest within 0.75 s (boss_delay_ms and the polls)", #A == 1 and A[1].kind == "teleport" and A[1].reason == "boss", Kinds(A))
    end

    do -- the server puts the guest back: two more tries, then given up
        local F, W = Core.NewFollow(), World()
        W.loaded[2] = true
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 2, P(20000, 0, 0)
        local A = Run(F, W, 12)
        local Teleports, NotHeld, Last = 0, 0, nil
        for _, X in ipairs(A) do
            if X.kind == "teleport" then Teleports = Teleports + 1 end
            if X.kind == "not_held" then NotHeld = NotHeld + 1; Last = X end
        end
        Check("follow: three tries when the move does not hold", Teleports == Core.MAX_TRIES and NotHeld == Core.MAX_TRIES, Kinds(A))
        Check("follow: the last one says so", Last and Last.last == true and F.gaveUp == 1 and F.armed == nil)
    end

    do -- the host's room never loads: given up after follow_timeout_s
        local F, W = Core.NewFollow(), World()
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 3, P(20000, 0, 0)
        local A = Run(F, W, Set.follow_timeout_s + 1)
        Check("follow: given up when the room never loads", #A == 1 and A[1].kind == "give_up"
            and A[1].why == "the host's room is not loaded here yet", Kinds(A))
    end

    do -- blocks: downed, riding, the game's tether, loading
        local F, W = Core.NewFollow(), World()
        W.loaded[2] = true
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 2, P(20000, 0, 0)
        W.me.downed = 5
        local A = Run(F, W, 3)
        local _, Note = Step(F, W)
        Check("follow: not while you are down", #A == 0 and Note == "you are down: the go key moves you, or your partner comes to you", Note)
        W.me.downed, W.me.mode = 0, Core.MOVE.NONE
        _, Note = Step(F, W)
        Check("follow: not while you ride", Note == "you are riding", Note)
        W.me.mode, W.tether = Core.MOVE.WALKING, "TeleportTriggered"
        _, Note = Step(F, W)
        Check("follow: not while the game's tether moves you", Note == "the game's tether is moving you", Note)
        W.tether, W.biomeState = "Normal", 1
        _, Note = Step(F, W)
        Check("follow: not while the section loads", Note == "the section is still loading", Note)
        -- Back at Running is a new section: a follow of its own, with follow_delay_ms.
        W.biomeState, W.host.mode = Core.RUNNING, Core.MOVE.FALLING
        A = Run(F, W, 2)
        Check("follow: the section's follow armed and waiting", #A == 0 and F.armed and F.armed.reason == "section", Kinds(A))
        _, Note = Step(F, W)
        Check("follow: not while the host is in the air", Note == "the host is in the air", Note)
        W.host.mode = Core.MOVE.WALKING
        A = Run(F, W, 0.25)
        Check("follow: moves once nothing blocks", #A == 1 and A[1].kind == "teleport", Kinds(A))
    end

    do -- near the host already: nothing
        local F, W = Core.NewFollow(), World()
        W.loaded[2] = true
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 2, P(1000, 0, 0)
        W.me.room = 2
        local A = Run(F, W, 3)
        Check("follow: nothing when already near in the same room", #A == 1 and A[1].kind == "near", Kinds(A))
    end

    do -- the guest's own room gone from this machine: at once, no fall needed
        local F, W = Core.NewFollow(), World()
        W.loaded[2] = true
        W.host.room, W.host.pos = 2, P(20000, 0, 0)
        Run(F, W, 0.5)
        W.loaded[1] = false
        local A = Run(F, W, 0.25)
        Check("follow: the guest's room gone moves the guest at once", #A == 1 and A[1].kind == "teleport"
            and A[1].reason == "floor", Kinds(A))
        W.me.pos = P(20000, 0, 0)
        A = Run(F, W, 2)
        Check("follow: one floor follow per room", #A == 1 and A[1].kind == "held", Kinds(A))
        -- The room left behind going right after a move, with the guest's index not caught up yet: quiet.
        F, W = Core.NewFollow(), World()
        W.loaded[2] = true
        Run(F, W, 0.5)
        W.host.room, W.host.pos = 2, P(20000, 0, 0)
        A = Run(F, W, 2)
        Check("follow: the move before the quiet check", #A == 1 and A[1].kind == "teleport", Kinds(A))
        W.me.pos = P(20000, 0, 0) -- moved, but its room index still says 1
        W.loaded[1] = false
        A = Run(F, W, 2)
        Check("follow: no floor follow right after a move", #A == 1 and A[1].kind == "held", Kinds(A))
        -- Not when the host stands in the same room: that is the host's room going, the section's business.
        F, W = Core.NewFollow(), World()
        W.loaded[1] = false
        A = Run(F, W, 2)
        Check("follow: no floor follow when the host shares the room", #A == 0 and F.armed == nil, Kinds(A))
    end

    do -- a new section: the biome back at Running arms it; the host in a boot layer (no room) is fine
        local F, W = Core.NewFollow(), World()
        Run(F, W, 0.5)
        W.biomeState = 3
        Run(F, W, 1)
        W.biomeState = 1
        Run(F, W, 2)
        W.biomeState = Core.RUNNING
        W.host.room, W.host.pos = -1, P(-50000, 0, 100000)
        W.me.room, W.me.mode, W.me.pos = -1, Core.MOVE.FALLING, P(0, 0, -50000)
        local A = Run(F, W, 0.25)
        Check("follow: a new section moves the guest to the host in a boot layer, at once", #A == 1 and A[1].kind == "teleport"
            and A[1].reason == "section", Kinds(A))
    end

    do -- the first look at the Tower arms a section follow too (the guest arriving from a story biome)
        local F, W = Core.NewFollow(), World()
        W.inTower, W.biome = false, 1
        Run(F, W, 0.5)
        W.inTower, W.biome = true, 13
        W.host.room, W.host.pos = 1, P(50000, 0, 0)
        local A = Run(F, W, 0.5)
        Check("follow: entering the Tower moves the guest to the host", #A >= 1 and A[1].kind == "teleport"
            and A[1].reason == "section", Kinds(A))
    end

    do -- a fall: fall_seconds of falling
        local F, W = Core.NewFollow(), World()
        Run(F, W, 0.5)
        W.me.mode, W.me.room, W.me.pos = Core.MOVE.FALLING, -1, P(0, 0, -3000)
        local A = Run(F, W, Set.fall_seconds - 0.5)
        Check("follow: a short fall is left to the game", #A == 0, Kinds(A))
        A = Run(F, W, 1)
        Check("follow: a long fall moves the guest", #A == 1 and A[1].kind == "teleport" and A[1].reason == "fall", Kinds(A))
        W.me.mode = Core.MOVE.FALLING
        A = Run(F, W, Set.fall_seconds + 1)
        local Teleports = 0
        for _, X in ipairs(A) do if X.kind == "teleport" then Teleports = Teleports + 1 end end
        Check("follow: one fall, one follow (retries aside)", Teleports <= Core.MAX_TRIES - 1, Kinds(A))
    end

    do -- the key: no delay, works with follow = false, outside the Tower too; nothing right next to the host
        local Off = Core.Settings({ follow = false })
        local F, W = Core.NewFollow(), World()
        W.inTower, W.biome = false, 1
        W.host.pos = P(9000, 0, 0)
        Core.Arm(F, "key", W.now, Off, nil)
        W.roomLoaded = function() return true end
        W.roomIsBoss = function() return false end
        W.now = W.now + 0.25
        local A = Core.FollowStep(F, W, Off)
        Check("follow: the key moves at once, outside the Tower and with follow off", A and A.kind == "teleport" and A.reason == "key")
        F = Core.NewFollow()
        W.host.pos = P(100, 0, 0)
        Core.Arm(F, "key", W.now, Off, nil)
        W.now = W.now + 0.25
        A = Core.FollowStep(F, W, Off)
        Check("follow: the key does nothing right next to the host", A and A.kind == "near")
        F = Core.NewFollow()
        W.inTower, W.biome = true, 13
        W.host.room, W.host.pos = 1, P(20000, 0, 0)
        Run(F, W, 0.5, Off)
        W.host.room = 2
        local B = Run(F, W, 3, Off)
        Check("follow: with follow off a room change does nothing", #B == 0 and F.armed == nil, Kinds(B))
    end

    do -- not a client: nothing, and the state is cleared
        local F, W = Core.NewFollow(), World()
        W.client = false
        Core.Arm(F, "room", 0, Set, 2)
        local A = Run(F, W, 3)
        Check("follow: the host's PC never follows", #A == 0 and F.armed == nil)
    end

    -- The black screen ----------------------------------------------------------------------------------
    do
        local T = Core.NewFade()
        Check("fade: normal states", not Core.FadeStep(T, "Normal", 0) and not Core.FadeStep(T, "TryingToTeleport", 1))
        Check("fade: triggered", not Core.FadeStep(T, "TeleportTriggered", 2))
        Check("fade: arrived is the game's own fade-in", not Core.FadeStep(T, "TeleportArrived", 3))
        Core.FadeStep(T, "TeleportTriggered", 4)
        local Need, Seen = Core.FadeStep(T, "Disabled", 5)
        Check("fade: triggered then disabled", Need == true and Seen == "TeleportTriggered -> Disabled", Seen)
        Check("fade: once", not Core.FadeStep(T, "Disabled", 6) and T.count == 1)
        Core.FadeStep(T, "TeleportTriggered", 7)
        Need = Core.FadeStep(T, "Normal", 8)
        Check("fade: triggered then normal", Need == true and T.count == 2)
        Core.FadeStep(T, "TeleportTriggered", 10)
        Check("fade: unreadable for a moment", not Core.FadeStep(T, nil, 11))
        Need, Seen = Core.FadeStep(T, nil, 10 + Core.FADE_LOST_SECONDS)
        Check("fade: unreadable after triggered", Need == true and Seen == "TeleportTriggered -> unreadable", Seen)
        Check("fade: unreadable never fires twice", not Core.FadeStep(T, nil, 30))
    end

    -- The two players' numbers --------------------------------------------------------------------------
    do
        local Line = Core.Encode({ kills = 12, score = 34500, mult = 2.5 }, 7)
        Check("encode", Line == "TowerCoop1 n=7 k=12 s=34500 m=2.50", Line)
        local D = Core.Decode(Line)
        Check("decode", D and D.seq == 7 and D.kills == 12 and D.score == 34500 and math.abs(D.mult - 2.5) < 1e-9)
        Line = Core.Encode({}, 1)
        D = Core.Decode(Line)
        Check("encode and decode unknown values", Line == "TowerCoop1 n=1 k=- s=- m=-" and D and D.kills == nil
            and D.score == nil and D.mult == nil, Line)
        local Big = Core.Encode({ kills = 3, score = 2 ^ 40, mult = 1 }, 2)
        D = Core.Decode(Big)
        Check("a large score survives", D and D.score == math.tointeger(2 ^ 40), Big)
        local Bad = { "", "TowerCoop1", "TowerCoop1 n=1 k=1 s=1", "towercoop1 n=1 k=1 s=1 m=1", "TowerCoop1 n=1 k=1.5 s=1 m=1",
            "TowerCoop1 n=1 k=1 s=1 m=1 extra", "TowerCoop2 n=1 k=1 s=1 m=1", "TowerCoop1 n=1 k=99999999 s=1 m=1",
            "TowerCoop1 n=1 k=1 s=1 m=2000", "TowerCoop1 n=1 k=1 s=1 m=1.2.3", "TowerCoop1 n=x k=1 s=1 m=1",
            "Str4ng3:hello", string.rep("x", 200) }
        local Taken = {}
        for _, B in ipairs(Bad) do if Core.Decode(B) then Taken[#Taken + 1] = B end end
        Check("decode refuses anything else", #Taken == 0 and Core.Decode(nil) == nil and Core.Decode(5) == nil, table.concat(Taken, " | "))
        local Last = { at = nil, line = nil }
        Check("send: the first line", Core.ShouldSend(Last, 0, "a"))
        Last = { at = 0, line = "a" }
        Check("send: not twice a second", not Core.ShouldSend(Last, 0.5, "b"))
        Check("send: a change after a second", Core.ShouldSend(Last, 1, "b"))
        Check("send: no repeat before 5 s", not Core.ShouldSend(Last, 4, "a"))
        Check("send: a repeat every 5 s", Core.ShouldSend(Last, 5, "a"))
        Check("stats line ignores the sequence", Core.StatsLine({ kills = 1 }) == Core.StatsLine({ kills = 1 })
            and Core.StatsLine({ kills = 1 }) ~= Core.StatsLine({ kills = 2 }))
    end

    -- The panel -----------------------------------------------------------------------------------------
    do
        local function Lines(Text)
            local Out = {}
            for L in Text:gmatch("[^\n]+") do Out[#Out + 1] = L end
            return Out
        end
        -- The guest's screen: no score of its own; the host's from its line.
        local Text = Core.PanelText({ kills = 12, none = true }, { kills = 9, score = 28100, mult = 1.75, at = 10 }, 11, "Host")
        local L = Lines(Text)
        Check("panel: three lines", #L == 3, Text)
        Check("panel: the guest has no score", L[2] and L[2]:find("You", 1, true) == 1 and L[2]:find("12", 1, true)
            and L[2]:find("none", 1, true), L[2])
        Check("panel: the host's numbers", L[3] and L[3]:find("Host", 1, true) == 1 and L[3]:find("28,100", 1, true)
            and L[3]:find("x1.8", 1, true) and not L[3]:find("old", 1, true), L[3])
        Check("panel: columns line up", #L[1] == #L[2] and #L[2] == #L[3], Text)
        -- The host's screen.
        Text = Core.PanelText({ kills = 3, score = 34500, mult = 2.5 }, { kills = 4, none = true }, 0, "Guest")
        L = Lines(Text)
        Check("panel: the host's own", L[2]:find("34,500", 1, true) and L[2]:find("x2.5", 1, true), L[2])
        Check("panel: the guest on the host's screen", L[3]:find("Guest", 1, true) == 1 and L[3]:find("none", 1, true)
            and L[3]:find(" 4 ", 1, true), L[3])
        Text = Core.PanelText({ kills = 0, none = true }, { kills = 1, score = 5, at = 0 }, 20, "Host")
        Check("panel: an old line says how old", Text:find("(20 s old)", 1, true) ~= nil, Text)
        Text = Core.PanelText({ none = true }, { kills = 2, waiting = true }, 0, "Host")
        Check("panel: no line from the host yet", Text:find("no line from the host's PC yet", 1, true) ~= nil, Text)
        Text = Core.PanelText(nil, nil, 0)
        Check("panel: nothing known", #Lines(Text) == 3 and Text:find("Partner", 1, true) ~= nil, Text)
        -- No score at all in co-op (coop_scoring "none"): kills only.
        Text = Core.PanelText({ kills = 3, score = 500, mult = 2 }, { kills = 4, none = true }, 0, "Guest", true)
        L = Lines(Text)
        Check("panel: kills only", #L == 3 and L[1]:find("KILLS", 1, true) and not Text:find("SCORE", 1, true)
            and not Text:find("500", 1, true) and L[2]:find("^You%s+3$") and L[3]:find("^Guest%s+4$"), Text)
    end

    -- The partner's consumables and obolites (0.8.0) -----------------------------------------------------
    do
        local Stacks = { { index = 2, key = "Syringe", count = 1 }, { index = 0, key = "Resin", count = 3 },
            { index = 1, key = "Astronaut", count = 1 } }
        local Plan, Left = Core.PocketPlan(Stacks, 2)
        Check("pockets: rising order, no more kinds than pockets", #Plan == 2 and Plan[1].key == "Resin" and Plan[2].key == "Astronaut"
            and #Left == 1 and Left[1].key == "Syringe")
        Plan, Left = Core.PocketPlan({ { index = 0, key = "Resin", count = 2 }, { index = 1, key = "Resin", count = 1 },
            { index = 2, key = "Syringe", count = 1 } }, 2)
        Check("pockets: a kind given before stacks without a pocket of its own", #Plan == 3 and #Left == 0)
        Plan, Left = Core.PocketPlan({}, 3)
        Check("pockets: nothing kept", #Plan == 0 and #Left == 0)
        Plan, Left = Core.PocketPlan({ { index = 0, key = "Resin", count = 1 } }, nil)
        Check("pockets: no pocket count read, nothing given", #Plan == 0 and #Left == 1)
        -- What the new character holds already takes its pockets (0.9.6).
        Plan, Left = Core.PocketPlan({ { index = 0, key = "Resin", count = 1 }, { index = 1, key = "Syringe", count = 1 } }, 2, { "Cube" })
        Check("pockets: one held, one free pocket, one kept kind left out", #Plan == 1 and Plan[1].key == "Resin"
            and #Left == 1 and Left[1].key == "Syringe")
        Plan, Left = Core.PocketPlan({ { index = 0, key = "Cube", count = 2 }, { index = 1, key = "Resin", count = 1 } }, 2, { "Cube" })
        Check("pockets: a kept kind it holds stacks there", #Plan == 2 and #Left == 0)
        Plan, Left = Core.PocketPlan({ { index = 0, key = "Resin", count = 1 } }, 2, { "Cube", "Cube" })
        Check("pockets: two pockets of one held kind are two pockets", #Plan == 0 and #Left == 1)

        Check("obolites: what is missing", Core.MoneyToGive(350, 0) == 350 and Core.MoneyToGive(350, 100) == 250)
        Check("obolites: never negative", Core.MoneyToGive(100, 350) == 0 and Core.MoneyToGive(nil, 0) == 0
            and Core.MoneyToGive(0, 0) == 0 and Core.MoneyToGive(350, nil) == 350)

        -- The gun (0.9.0).
        local List, Later = Core.GunPlan({ { type = 7, slot = 0, level = 2, goal = 0 }, { type = 40, slot = 2, level = 1, goal = 300 },
            { type = 12, slot = 1, level = 3, goal = 150 }, { type = 9, slot = 1, level = 0, goal = 0 } })
        Check("gun: unlocked traits listed at their level", List[1].type == 7 and List[1].level == 2 and List[1].slot == 0)
        Check("gun: a locked level-1 trait listed at 0, its slot kept", List[2].type == 40 and List[2].level == 0 and List[2].slot == 2)
        Check("gun: a locked trait above level 1 left to GiveTrait", #Later == 1 and Later[1].type == 12 and Later[1].level == 3 and Later[1].slot == 1)
        Check("gun: a level of 0 counts as 1", List[3].type == 9 and List[3].level == 1 and #List == 3)
        List, Later = Core.GunPlan({})
        Check("gun: no traits, an empty list", #List == 0 and #Later == 0)
        local B = Core.BlockValues({ 3, 20, -1 })
        Check("gun: stat blocks clamped to 0..15", B[1] == 3 and B[2] == 15 and B[3] == 0)
        B = Core.BlockValues({ 4 })
        Check("gun: missing stat blocks are 0", B[1] == 4 and B[2] == 0 and B[3] == 0)
        Check("gun: no stat blocks kept, none given", Core.BlockValues({}) == nil and Core.BlockValues(nil) == nil)
        Check("gun: text", Core.GunText({ level = 12, traits = { { slot = 0 }, { slot = 2 } } }) == "level 12, 2 traits with an alt-fire"
            and Core.GunText(nil) == "none kept")
        local S = Core.Settings({ keep_weapon = false })
        Check("settings: keep_weapon", S.keep_weapon == false and Core.Settings(nil).keep_weapon == true)
        -- A guest's own elevator ride on the host (0.9.1; whose ride by the held characters, 0.9.6).
        local Lw, Go = Core.LiftStep(nil, true, false, false, 10)
        Check("lift: a ride seen holding neither character is the guest's", Lw ~= nil and Go == false)
        Lw, Go = Core.LiftStep(Lw, false, false, false, 11)
        Check("lift: not restarted the moment it is over", Lw ~= nil and Go == false)
        Lw, Go = Core.LiftStep(Lw, false, false, false, 12.1)
        Check("lift: restarted a second after it is over", Lw == nil and Go == true)
        Lw = Core.LiftStep(nil, true, false, true, 20)
        Lw = Core.LiftStep(Lw, false, false, false, 21)
        Lw, Go = Core.LiftStep(Lw, false, false, false, 23)
        Check("lift: a ride that held the host is the host's, left alone", Lw == nil and Go == false)
        Lw = Core.LiftStep(nil, true, true, false, 30)
        Lw = Core.LiftStep(Lw, true, false, true, 30.5)
        Lw = Core.LiftStep(Lw, false, false, false, 31)
        Go = select(2, Core.LiftStep(Lw, false, false, false, 33))
        Check("lift: a ride that held the guest stays the guest's, the host held later or not (0.9.6)", Go == true)
        Check("lift: no ride, nothing to do", select(2, Core.LiftStep(nil, false, false, false, 40)) == false)
        -- A screen left black (0.9.3), counted from when nothing runs any more (0.9.6).
        Check("screen: 8 s with nothing running is stuck", Core.ScreenStuck(10, 10, 18) and not Core.ScreenStuck(10, 10, 17.9))
        Check("screen: counted from when the ride ended, not from the black", not Core.ScreenStuck(10, 20, 27) and Core.ScreenStuck(10, 20, 28))
        Check("screen: never while something still runs", not Core.ScreenStuck(10, nil, 60))
        Check("screen: not faded, not stuck", not Core.ScreenStuck(nil, 10, 30))
        Check("busy: a leftover after 20 s", Core.BusyStale(10, 30) and not Core.BusyStale(10, 29.9) and not Core.BusyStale(nil, 99))
        -- The boss room's doors on the guest's PC (0.9.6).
        local Wait, Ticked = Core.DoorWait(-1)
        Check("doors: his copy not ticked (DeathTime -1), 5 s", Wait == 5 and Ticked == false)
        Wait, Ticked = Core.DoorWait(123.5)
        Check("doors: his copy ticked, looked at 5 s too (0.9.7: the ticked copies had them shut at 9 s)", Wait == 5 and Ticked == true)
        Check("doors: DeathTime unreadable counts as not ticked", Core.DoorWait(nil) == 5)
        -- The follow waits for the game's own moves (0.9.4); a function is asked only when a move is due (0.9.6).
        local Asked = 0
        local function Host() return { pos = { X = 0, Y = 0, Z = 0 }, room = -1 } end
        local Busy = Core.FollowBlock({ biomeState = Core.RUNNING, host = Host(), me = { pos = { X = 0, Y = 0, Z = 0 } },
            busy = function() Asked = Asked + 1 return true end }, "key")
        Check("follow: waits while the game moves the guest", Busy == "the game is moving you (a ride, a transition or a cinematic)" and Asked == 1, Busy)
        Check("follow: goes once it is over", Core.FollowBlock({ biomeState = Core.RUNNING, host = Host(), me = { pos = { X = 0, Y = 0, Z = 0 } },
            busy = function() return false end }, "key") == nil)
        Core.FollowBlock({ biomeState = 1, host = Host(), me = { pos = { X = 0, Y = 0, Z = 0 } }, busy = function() Asked = Asked + 1 return true end }, "key")
        Check("follow: not asked while an earlier reason waits", Asked == 1)
        -- held= in the digest is the hold as it applies: only with ride_along (0.9.6).
        Check("digest: held off without the ride-along", Core.SettingsDigest(Core.Settings(nil)):find("ride=off ride_near=%d+ held=off holds=on") ~= nil,
            Core.SettingsDigest(Core.Settings(nil)))
        Check("digest: held on with it", Core.SettingsDigest(Core.Settings({ ride_along = true })):find("ride=on ride_near=%d+ held=on") ~= nil)
        Check("digest: the rescue's distance (0.9.7)", Core.SettingsDigest(Core.Settings(nil)):find("follow=on rescue=50 ", 1, true) ~= nil
            and Core.SettingsDigest(Core.Settings({ down_rescue_m = 0 })):find("rescue=0 ", 1, true) ~= nil)
        Check("settings: down_rescue_m from 0 to 2000", Core.Settings({ down_rescue_m = -1 }).down_rescue_m == 50
            and Core.Settings({ down_rescue_m = 120 }).down_rescue_m == 120)
        Check("hello: 45 s before the partner's TowerCoop counts as missing (0.9.7)", Core.HELLO_WAIT_SECONDS == 45)
    end

    -- The rescue of a partner who is down (0.9.7) ----------------------------------------------------------
    do
        -- This PC's character (me) and the partner (host: the one the move goes to); the partner is down.
        local function DWorld()
            return { now = 0, inTower = true, partnerDown = true, biomeState = Core.RUNNING, tether = "Normal", whom = "your partner",
                me = { pos = P(0, 0), room = 11, mode = Core.MOVE.WALKING, downed = 0 },
                host = { pos = P(70000, 0), room = 25, mode = Core.MOVE.WALKING, downed = 5 },
                loaded = { [11] = true, [25] = true } }
        end
        local function DStep(R, W, With)
            W.roomLoaded = function(Room) return W.loaded[Room] == true end
            return Core.RescueStep(R, W, With or Set)
        end
        local function DRun(R, W, Seconds, With)
            local Actions, Note = {}, nil
            local Until = W.now + Seconds
            while W.now < Until - 1e-9 do
                W.now = W.now + 0.25
                local A, N = DStep(R, W, With)
                Note = N
                if A then Actions[#Actions + 1] = A end
            end
            return Actions, Note
        end
        local function DKinds(Actions)
            local Out = {}
            for i, A in ipairs(Actions) do Out[i] = A.kind end
            return table.concat(Out, ",")
        end

        local R, W = Core.NewRescue(), DWorld()
        local A, Note = DRun(R, W, 3) -- first seen at the first poll (0.25 s): 2.75 s still so far
        Check("rescue: a partner down 700 m away: a moment first, the game may still move them", #A == 0
            and Note == "a moment: the game may still be moving them", Note)
        A = DRun(R, W, 0.25)
        Check("rescue: then this PC's character goes to them, after 3 s", #A == 1 and A[1].kind == "teleport" and A[1].room == 25
            and A[1].target.X == 70000 and A[1].target.Z == Core.LIFT and A[1].key == false and A[1].tries == 1, DKinds(A))
        W.me.pos = P(70000, 100)
        A = DRun(R, W, 1.5)
        Check("rescue: the move held", #A == 1 and A[1].kind == "held" and R.done == 1, DKinds(A))
        A = DRun(R, W, 10)
        Check("rescue: next to them, nothing more", #A == 0, DKinds(A))

        -- Put back far again by the game, and again: at most MAX_TRIES automatic moves while they are down.
        R, W = Core.NewRescue(), DWorld()
        local Moves = 0
        for _ = 1, 5 do
            A = DRun(R, W, 5)
            for _, X in ipairs(A) do if X.kind == "teleport" then Moves = Moves + 1 end end
            W.me.pos = P(0, 0) -- back where it was: the move did not hold, or the body was moved away again
        end
        Note = select(2, DStep(R, W))
        Check("rescue: at most " .. Core.MAX_TRIES .. " moves while they are down", Moves == Core.MAX_TRIES
            and Note == "moved to them 3 times while they are down; the go key still works", Note)
        R.key = nil
        Core.RescueKey(R, W.now, Set)
        A = DRun(R, W, 0.25)
        Check("rescue: the go key still moves you after them", #A == 1 and A[1].kind == "teleport" and A[1].key == true, DKinds(A))
        A = DRun(R, W, 1.5)
        Check("rescue: a key move that did not hold says so, not as the last", #A == 1 and A[1].kind == "not_held" and A[1].last == false, DKinds(A))
        W.partnerDown = false
        DRun(R, W, 0.25)
        Check("rescue: up again, the count starts over", R.moves == 0 and R.key == nil and R.stillSince == nil)

        -- A body that moves (the game puts it back, or its own PC's go key) starts the wait again.
        R, W = Core.NewRescue(), DWorld()
        DRun(R, W, 2.5)
        W.host.pos = P(-50000, 0)
        A = DRun(R, W, 2.5)
        Check("rescue: a body that moved waits 3 s again", #A == 0, DKinds(A))
        A = DRun(R, W, 0.75)
        Check("rescue: and then goes", #A == 1 and A[1].kind == "teleport" and A[1].target.X == -50000, DKinds(A))

        -- Close by, or switched off: nothing on its own.
        R, W = Core.NewRescue(), DWorld()
        W.host.pos = P(4000, 0)
        A = DRun(R, W, 10)
        Check("rescue: 40 m away is left to the player", #A == 0, DKinds(A))
        W.host.pos = P(70000, 0)
        A = DRun(R, W, 10, Core.Settings({ down_rescue_m = 0 }))
        Check("rescue: down_rescue_m 0 switches the automatic move off", #A == 0, DKinds(A))
        Core.RescueKey(R, W.now, Set)
        A = DRun(R, W, 0.25, Core.Settings({ down_rescue_m = 0 }))
        Check("rescue: the go key works with it off", #A == 1 and A[1].kind == "teleport", DKinds(A))

        -- The go key next to them, and the go key that waits too long.
        R, W = Core.NewRescue(), DWorld()
        W.host.pos = P(200, 0)
        Core.RescueKey(R, W.now, Set)
        A = DRun(R, W, 0.25)
        Check("rescue: the go key next to them: already near", #A == 1 and A[1].kind == "near" and R.key == nil, DKinds(A))
        W.host.pos, W.loaded[25] = P(70000, 0), nil
        Core.RescueKey(R, W.now, Set)
        A, Note = DRun(R, W, 2)
        Check("rescue: waits while their room is not loaded here", #A == 0 and Note == "your partner's room is not loaded here yet", Note)
        A = DRun(R, W, Set.follow_timeout_s)
        Check("rescue: the go key gives up after follow_timeout_s, saying why", #A == 1 and A[1].kind == "give_up"
            and A[1].why == "your partner's room is not loaded here yet" and R.gaveUp == 1, DKinds(A))

        -- The blocks of the follow, in the partner's name; both down; outside the Tower.
        R, W = Core.NewRescue(), DWorld()
        W.me.downed = 2
        A, Note = DRun(R, W, 5)
        Check("rescue: not when you are down too", #A == 0 and Note == "you are down too", Note)
        W.me.downed, W.host.mode = 0, Core.MOVE.FALLING
        A, Note = DRun(R, W, 5)
        Check("rescue: not while they fall", #A == 0 and Note == "your partner is in the air", Note)
        W.host.mode, W.me.mode = Core.MOVE.WALKING, Core.MOVE.FLYING
        A, Note = DRun(R, W, 5)
        Check("rescue: not while you ride", #A == 0 and Note == "you are riding", Note)
        W.me.mode, W.inTower = Core.MOVE.WALKING, false
        A = DRun(R, W, 10)
        Check("rescue: only in the Tower (outside it the game's own tether pulls you to them)", #A == 0, DKinds(A))

        -- The guest who is down: the go key moves them (a try of their own), the follow's own reasons do not.
        local function Me(Downed) return { pos = P(0, 0), room = 25, mode = Core.MOVE.WALKING, downed = Downed } end
        local Base = { biomeState = Core.RUNNING, host = { pos = P(70000, 0), room = -1 }, me = Me(5) }
        Check("follow: a guest who is down is moved by the go key (0.9.7)", Core.FollowBlock(Base, "key") == nil)
        Check("follow: but not by a room change", Core.FollowBlock(Base, "room") == "you are down: the go key moves you, or your partner comes to you")
        Check("follow: the host's name in the follow's own waits", Core.FollowBlock({ biomeState = Core.RUNNING, me = Me(0) }, "key")
            == "the host's character is not here")
    end

    return Passed, Failed
end
