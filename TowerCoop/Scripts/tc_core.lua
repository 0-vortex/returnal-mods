-- tc_core: TowerCoop's decisions without any UE4SS call, so they run and are tested outside the game
-- (Scripts/tc_tests.lua; compose.yaml: docker compose run --rm tc-tests). main.lua reads the game, hands
-- the values to these functions and does what they return. README.md, "How it works", gives the
-- findings each number comes from.

local Core = {}

Core.VERSION = "0.10.0"

-- The game's values this mod relies on. All read in the game's code or files, none tested in co-op yet.
Core.TOWER_BIOMES = { [13] = true, [14] = true } -- EBiome TimelessTower, TimelessTower_Open (RE-076)
Core.RUNNING = 2 -- EBiomeState: 0 Incomplete, 1 Booting, 2 Running, 3 Shutdown (RE-079)
Core.MOVE = { NONE = 0, WALKING = 1, NAVWALKING = 2, FALLING = 3, SWIMMING = 4, FLYING = 5, CUSTOM = 6 } -- EMovementMode
-- Carried by an elevator: the route moves the pawn with its movement mode set to none or flying (the
-- Tower notes of Str4ng3us' mod, Nexus 111), and custom is left alone too.
Core.RIDING = { [0] = true, [5] = true, [6] = true }
-- EPlayerTetheringState: Normal 0 to Disabled 5 (RE-P050).
Core.TETHER_STATES = { "Normal", "Warning", "TryingToTeleport", "TeleportTriggered", "TeleportArrived", "Disabled" }
-- EPlayerTetheringReason is a set of flags: Unknown 0, TooFar 1, TooFarDowned 2, RoomLockdown 4,
-- FromTeleportPad 8, RabbitHole 16 (RE-P050). With the distances raised a requested TooFar is dropped on
-- the next tick; 0, which the game's own biome load trigger sends, is not tested against the distance.
Core.TETHER_REASON = 0
-- The game's four tether distances in DA_PlayerTetheringSettings.DefaultSettings, in cm (RE-242).
Core.TETHER_FIELDS = { "TriggerDistanceHorizontal", "TriggerDistanceVertical", "WarningDistanceHorizontal",
    "WarningDistanceVertical" }

-- A teleport counts as held if, 1.5 s later, the guest is this close to where it went or to the host.
Core.VERIFY_SECONDS = 1.5
Core.HELD_DISTANCE = 3000 -- cm
Core.MAX_TRIES = 3        -- teleports for one follow, the first one included
Core.KEY_NEAR = 300       -- cm: the go key does nothing closer than this to the host
Core.LIFT = 50            -- cm above the host's location, so the guest does not land in the floor
-- After a move the room left behind unloads while the guest's room index is still one replication behind
-- (RE-P050): no floor follow for this long after one.
Core.FLOOR_QUIET_SECONDS = 3

-- Settings ------------------------------------------------------------------------------------------

Core.CORNERS = { "upper-left", "upper-right", "left", "right", "top-left", "top-right", "bottom-left", "bottom-right" }

Core.DEFAULTS = {
    tether_off = true,
    tether_distance = 9999999,
    follow = true,
    follow_delay_ms = 1500,
    boss_delay_ms = 300,
    follow_min_distance = 2500,
    follow_timeout_s = 30,
    fall_seconds = 4,
    down_rescue_m = 50,
    method = "self",
    go_key = "F3",
    go_modifier = "none",
    fade_fix = true,
    panel = true,
    panel_corner = "upper-left",
    panel_size = 10,
    notices = true,
    door = true,
    gate_tether = true,
    gate_margin = 1000,
    gate_wait_s = 15,
    client_triggers = "door",
    coop_key = "F7",
    coop_modifier = "none",
    keep_loadout = true,
    keep_weapon = true,
    coop_scoring = "display",
    ride_along = false,
    ride_near = 1000,
    ride_held = true,
    hold_rooms = true,
    pedestal_fix = true,
    pedestal_log = false,
    boss_weapon_log = true,
    boss_weapon_fix = false,
    partner_suit = 2,
    share_log = true,
    log_file = true,
    snapshot_s = 15,
    mark_key = "F8",
    mark_modifier = "none",
}

local SPECS = {
    tether_off = { kind = "boolean" },
    tether_distance = { kind = "number", min = 13000, max = 1e9 },
    follow = { kind = "boolean" },
    follow_delay_ms = { kind = "number", min = 0, max = 10000 },
    boss_delay_ms = { kind = "number", min = 0, max = 10000 },
    follow_min_distance = { kind = "number", min = 0, max = 100000 },
    follow_timeout_s = { kind = "number", min = 1, max = 600 },
    fall_seconds = { kind = "number", min = 1, max = 60 },
    down_rescue_m = { kind = "number", min = 0, max = 2000 },
    method = { kind = "choice", choices = { "self", "tether" } },
    go_key = { kind = "key" },
    go_modifier = { kind = "choice", choices = { "none", "shift", "control", "alt" } },
    fade_fix = { kind = "boolean" },
    panel = { kind = "boolean" },
    panel_corner = { kind = "choice", choices = Core.CORNERS },
    panel_size = { kind = "number", min = 6, max = 40 },
    notices = { kind = "boolean" },
    door = { kind = "boolean" },
    gate_tether = { kind = "boolean" },
    gate_margin = { kind = "number", min = 100, max = 10000 },
    gate_wait_s = { kind = "number", min = 5, max = 120 },
    client_triggers = { kind = "choice", choices = { "off", "door", "all" } },
    coop_key = { kind = "key" },
    coop_modifier = { kind = "choice", choices = { "none", "shift", "control", "alt" } },
    keep_loadout = { kind = "boolean" },
    keep_weapon = { kind = "boolean" },
    coop_scoring = { kind = "choice", choices = { "none", "display" } },
    ride_along = { kind = "boolean" },
    ride_near = { kind = "number", min = 100, max = 10000 },
    ride_held = { kind = "boolean" },
    hold_rooms = { kind = "boolean" },
    pedestal_fix = { kind = "boolean" },
    pedestal_log = { kind = "boolean" },
    boss_weapon_log = { kind = "boolean" },
    boss_weapon_fix = { kind = "boolean" },
    partner_suit = { kind = "number", min = 0, max = 3, whole = true },
    share_log = { kind = "boolean" },
    log_file = { kind = "boolean" },
    snapshot_s = { kind = "number", min = 5, max = 300 },
    mark_key = { kind = "key" },
    mark_modifier = { kind = "choice", choices = { "none", "shift", "control", "alt" } },
}

local function Has(List, Value)
    for _, Item in ipairs(List) do
        if Item == Value then return true end
    end
    return false
end

local function Finite(X)
    return type(X) == "number" and X == X and X ~= math.huge and X ~= -math.huge
end

-- settings.lua's table checked against the defaults: the settings to use and a list of warnings. A value
-- of the wrong kind or out of range, and a name the mod does not know, are warned about; a bad value
-- falls back to its default. Raw may be nil (no file): the defaults, no warning.
function Core.Settings(Raw)
    local S, Warnings = {}, {}
    for Name, Value in pairs(Core.DEFAULTS) do S[Name] = Value end
    if Raw == nil then return S, Warnings end
    if type(Raw) ~= "table" then
        Warnings[1] = "settings.lua must return a table; the defaults are used"
        return S, Warnings
    end
    local Names = {}
    for Name in pairs(Raw) do Names[#Names + 1] = tostring(Name) end
    table.sort(Names)
    for _, Name in ipairs(Names) do
        local Value, Spec = Raw[Name], SPECS[Name]
        if not Spec then
            Warnings[#Warnings + 1] = "unknown setting " .. Name .. "; ignored"
        else
            local Kind = Spec.kind
            local Good = false
            if Kind == "boolean" then
                Good = type(Value) == "boolean"
            elseif Kind == "number" then
                Good = Finite(Value) and Value >= Spec.min and Value <= Spec.max and (not Spec.whole or Value % 1 == 0)
            elseif Kind == "choice" then
                if type(Value) == "string" then Value = Value:lower() end
                Good = Has(Spec.choices, Value)
            elseif Kind == "key" then
                -- The key's name as UE4SS's Key table spells it (main.lua checks it is there).
                if type(Value) == "string" then Value = Value:upper() end
                Good = type(Value) == "string" and Value:match("^[%w_]+$") ~= nil
            end
            if Good then
                S[Name] = Value
            else
                local Range = ""
                if Kind == "number" then
                    Range = string.format(" (a %snumber from %g to %g)", Spec.whole and "whole " or "", Spec.min, Spec.max)
                elseif Kind == "choice" then
                    Range = " (one of " .. table.concat(Spec.choices, ", ") .. ")"
                elseif Kind == "boolean" then
                    Range = " (true or false)"
                end
                Warnings[#Warnings + 1] = string.format("%s = %s is not valid%s; the default %s is used",
                    Name, tostring(Raw[Name]), Range, tostring(Core.DEFAULTS[Name]))
            end
        end
    end
    return S, Warnings
end

-- Places and numbers ------------------------------------------------------------------------------

function Core.InTower(Biome)
    return Biome ~= nil and Core.TOWER_BIOMES[Biome] == true
end

-- The distance between two points { X, Y, Z } in cm; nil when either is missing.
function Core.Distance(A, B)
    if type(A) ~= "table" or type(B) ~= "table" then return nil end
    if not (Finite(A.X) and Finite(A.Y) and Finite(A.Z) and Finite(B.X) and Finite(B.Y) and Finite(B.Z)) then return nil end
    local DX, DY, DZ = A.X - B.X, A.Y - B.Y, A.Z - B.Z
    return math.sqrt(DX * DX + DY * DY + DZ * DZ)
end

-- Where the guest goes: the host's location, a little higher.
function Core.Target(HostPos)
    return { X = HostPos.X, Y = HostPos.Y, Z = HostPos.Z + Core.LIFT }
end

-- The tether state's name for its number (EPlayerTetheringState), or nil.
function Core.TetherName(Value)
    if math.type(Value) ~= "integer" and not (type(Value) == "number" and Value == math.floor(Value)) then return nil end
    return Core.TETHER_STATES[math.tointeger(Value) + 1]
end

-- Whether the tether distances should be ours ("off") or the game's ("game"). Override is the console's
-- choice for this session ("off", "game" or nil).
function Core.TetherWanted(InTower, Settings, Override)
    if Override then return Override end
    if InTower and Settings.tether_off then return "off" end
    return "game"
end

-- Is this room name the Tower's boss room? GetRoomName gives TT_Boss_06 in all three sections; the room's
-- own script compares it with a Blueprint string compare, which ignores case (RE-P050), so this does too.
function Core.IsBossRoomName(Name)
    return type(Name) == "string" and Name:lower():find("^tt_boss") ~= nil
end

-- The gates (step 2) ------------------------------------------------------------------------------------
-- The Tower's biome triggers (RE-P048): AF_TimelessTower_00 has a load and an enter trigger for
-- BC_TimelessTower_p1 (transition id TT), each boss room TT_Boss_06_Phase1/2/3 a load trigger for the
-- next section (TT2, TT3), and the boot layers TT_Cavern_00_BootLayer_Phase2/3 an enter trigger (TT2,
-- TT3). A trigger is one of them when its transition id is one of the three and its config is a Tower one.

Core.GATE_IDS = { TT = "the door room", TT2 = "section 2", TT3 = "section 3" }

-- The gate's id ("TT", "TT2", "TT3") for a trigger's transition id and config name, or nil.
function Core.TowerGate(TransitionId, ConfigName)
    if type(TransitionId) ~= "string" or not Core.GATE_IDS[TransitionId] then return nil end
    if type(ConfigName) ~= "string" or not ConfigName:find("BC_TimelessTower", 1, true) then return nil end
    return TransitionId
end

-- Whether client_triggers wants CanBeTriggeredByClient on a Tower trigger (Kind "load" or "enter").
-- "door": the door room's load trigger, so a guest who rides the door first loads the Tower (RE-P052).
-- "all": every load trigger, which count their occupants with the flag and so never unload under the
-- other player, and the boot layers' enter triggers, which start one transition only (RE-P052). Never the
-- door room's enter trigger: a guest walking in first would switch both to the Tower with the host
-- anywhere in the door room, and the gate tether would then move the host.
function Core.ClientTriggerWanted(Setting, Gate, Kind)
    if Gate == nil or Setting == "off" then return false end
    if Setting == "door" then return Gate == "TT" and Kind == "load" end
    if Setting == "all" then return Kind == "load" or (Kind == "enter" and Gate ~= "TT") end
    return false
end

-- Whether Point is inside a box at Center with half-extents Extent, turned by Yaw degrees about Z.
function Core.InBox(Center, Extent, Yaw, Point)
    if not (Center and Extent and Point) then return false end
    local L = Core.ToLocal(Center, Yaw, Point)
    return math.abs(L.X) <= Extent.X and math.abs(L.Y) <= Extent.Y and math.abs(L.Z) <= Extent.Z
end

-- A box's half-extents grown by Margin on every side.
function Core.GrowBox(Extent, Margin)
    return { X = Extent.X + Margin, Y = Extent.Y + Margin, Z = Extent.Z + Margin }
end

-- Riding together (0.5.0) ---------------------------------------------------------------------------

Core.RIDE_WAIT_SECONDS = 3  -- how long the guest's copy may take to have its destination loaded
Core.RIDE_CONFIRM_SECONDS = 1 -- a ride lasts seconds; a grapple, a cinematic or a fall into none much less
Core.RIDE_CONFIRM_NONE = 0.25 -- movement none: the ride's own first frame, so one poll (below)
Core.HOLD_SECONDS = 30      -- the most the host holds a ride's two ends for the guest
Core.SECTION_RIDE = 2       -- E_TimelessTowerElevatorReturnMode BiomeTransition (RE-P044)

-- How long a riding movement has to last to count as a ride. The ride's mist effect turns the rider's
-- movement off (none) at its first frame, and the ride moves the pawn only slowly at first, while the
-- guest's copy has to start before the host leaves the room (a player's room change clears the copy's
-- destination, RE-P046). So none counts after one poll; flying and custom, which a grapple may use, after
-- a second.
function Core.RideConfirmSeconds(Mode)
    if Mode == Core.MOVE.NONE then return Core.RIDE_CONFIRM_NONE end
    return Core.RIDE_CONFIRM_SECONDS
end

-- The game's state (EGameState): a game over and the restart that follows it (RE-P054).
Core.GAME_OVER, Core.RESTARTING = 3, 4

-- A player's ride just started: it rides now and did not at the last look.
function Core.RideStarted(WasRiding, Mode)
    return not WasRiding and Mode ~= nil and Core.RIDING[Mode] == true
end

-- Whether a riding movement that just started (none, flying or custom) is an elevator ride: the rider stood
-- within Near cm of an elevator of its room just before, and is not down. A grapple, a cinematic, a death
-- or a downing switch the movement mode the same way. Distance is from the rider's last spot on the ground
-- to the nearest elevator of that room, nil when none is there. Returns true, or false and why not.
function Core.RideAtElevator(Distance, Downed, Near)
    if Downed ~= nil and Downed ~= 0 then return false, "the host is down" end
    if Distance == nil then return false, "no elevator of that room is here" end
    if Distance > Near then
        return false, string.format("the host stood %.0f m from its room's elevator, more than ride_near (%.0f m): "
            .. "a grapple, a cinematic or a fall", Distance / 100, Near / 100)
    end
    return true
end

-- Whether the guest's PC should ride along with the host's ride that just started from room From.
-- Returns true, or false and why not.
function Core.RideAlong(From, Me)
    if From == nil or From < 0 then return false, "the host's room was not known" end
    if not Me then return false, "no character of yours" end
    if Me.downed ~= nil and Me.downed ~= 0 then return false, "you are down" end
    if Me.mode ~= nil and Core.RIDING[Me.mode] then return false, "you are riding already" end
    if Me.room ~= From then return false, "you are not in the host's room" end
    return true
end

-- One-sided testing (0.6.0) -------------------------------------------------------------------------
-- The log of the PC of whoever tests has to tell the whole run, since the partner's log may never come
-- back. So each PC sends its own events, marks and snapshots to the other's log as lines of text:
-- "TowerCoopLog1 <seq> <kind> <HH:MM:SS> <text>", the time being the sender's clock.

Core.LOG_MESSAGE = "TowerCoopLog1"
Core.LOG_TEXT_MAX = 300
-- After the partner appears, how long to wait for their TowerCoop's hello: after a rejoin the host's first lines
-- came 25 s after the guest's PC saw the host (0.9.7; 20 before).
Core.HELLO_WAIT_SECONDS = 45

function Core.EncodeLog(Seq, Kind, Time, Text)
    local Clean = tostring(Text):gsub("%c", " ")
    if #Clean > Core.LOG_TEXT_MAX then Clean = Clean:sub(1, Core.LOG_TEXT_MAX - 3) .. "..." end
    return string.format("%s %d %s %s %s", Core.LOG_MESSAGE, Seq, Kind, Time, Clean)
end

-- A line from the partner's TowerCoop, or nil for anything else.
function Core.DecodeLog(Line)
    if type(Line) ~= "string" or #Line > Core.LOG_TEXT_MAX + 60 then return nil end
    local Seq, Kind, Time, Text = Line:match("^" .. Core.LOG_MESSAGE .. " (%d+) (%a+) (%d%d:%d%d:%d%d) (.*)$")
    if not Seq then return nil end
    -- The sender strips them too, but a line comes from another PC: a newline in it would forge log lines.
    return { seq = math.tointeger(tonumber(Seq)), kind = Kind, time = Time, text = (Text:gsub("%c", " ")) }
end

-- The hello's text and back: "TowerCoop <version> as <role>; <settings>".
function Core.HelloText(Version, Role, Digest)
    return string.format("TowerCoop %s as %s; %s", Version, tostring(Role), Digest)
end
function Core.ParseHello(Text)
    if type(Text) ~= "string" then return nil end
    local Version, Role, Digest = Text:match("^TowerCoop (%S+) as (%a+); (.*)$")
    if not Version then return nil end
    return { version = Version, role = Role, digest = Digest }
end

-- The first version whose TowerCoop checks the partner's (0.10.0). One before it checks nothing, so it keeps its own
-- side on whatever the versions are.
Core.VERSION_CHECKED_SINCE = "0.10.0"

-- A version's numbers ("0.10.0" -> { 0, 10, 0 }), or nil when it is no dotted list of whole numbers.
local function VersionNumbers(V)
    if type(V) ~= "string" or V == "" then return nil end
    local Numbers = {}
    for Part in (V .. "."):gmatch("([^%.]*)%.") do
        if not Part:match("^%d+$") then return nil end
        Numbers[#Numbers + 1] = tonumber(Part)
    end
    return Numbers
end

-- Whether version A comes before version B, by their numbers: 0.9.9 is before 0.10.0. A missing number counts as 0.
-- nil when either can't be read.
function Core.VersionBefore(A, B)
    local NA, NB = VersionNumbers(A), VersionNumbers(B)
    if not (NA and NB) then return nil end
    for i = 1, math.max(#NA, #NB) do
        local X, Y = NA[i] or 0, NB[i] or 0
        if X ~= Y then return X < Y end
    end
    return false
end

-- Whether this PC keeps its follow, its rescue and F3 while the versions differ (0.10.0): on the guest's PC, with a
-- host before Core.VERSION_CHECKED_SINCE or one whose version can't be read. Such a host can't switch its own side
-- off, so it keeps the game's tether off: without them the guest would have no pull at all. The host's PC keeps
-- every override with an older guest, and the game's own tether comes back.
function Core.MismatchKeepsPull(Role, Their)
    return Role == "guest" and Core.VersionBefore(Their, Core.VERSION_CHECKED_SINCE) ~= false
end

-- The settings forced while the partner runs another version (0.10.0): the co-op parts off, and the game's own
-- tether and door rule back. The leaderboard stop and the loadout are not among them. With KeepPull
-- (Core.MismatchKeepsPull) the follow and the rescue stay as the settings say.
function Core.MismatchOverrides(KeepPull)
    local O = { follow = false, down_rescue_m = 0, ride_along = false, hold_rooms = false, gate_tether = false,
        door = false, client_triggers = "off", tether_off = false }
    if KeepPull then O.follow, O.down_rescue_m = nil, nil end
    return O
end

local function OnOff(B) return B and "on" or "off" end

-- The settings that matter for reading a log, on one line. held= is the hold as it applies: only with ride_along.
-- Since 0.10.0 also share_log (whether the partner's lines come) and the 0.10.0 settings: pedestals= is
-- pedestal_fix, weapon_log= and weapon_fix= boss_weapon_log and boss_weapon_fix, suit= partner_suit. With the
-- defaults the whole hello stays under 300 characters, the most a partner line carries (Core.LOG_TEXT_MAX).
function Core.SettingsDigest(S)
    return string.format("follow=%s rescue=%g ride=%s ride_near=%g held=%s holds=%s tether_off=%s fade=%s gates=%s client_triggers=%s door=%s "
        .. "scoring=%s keep_loadout=%s keep_weapon=%s method=%s share_log=%s pedestals=%s weapon_log=%s weapon_fix=%s suit=%s",
        OnOff(S.follow), S.down_rescue_m, OnOff(S.ride_along), S.ride_near,
        OnOff(S.ride_along and S.ride_held), OnOff(S.hold_rooms),
        OnOff(S.tether_off), OnOff(S.fade_fix), OnOff(S.gate_tether), tostring(S.client_triggers), OnOff(S.door),
        tostring(S.coop_scoring), OnOff(S.keep_loadout), OnOff(S.keep_weapon), tostring(S.method),
        OnOff(S.share_log), OnOff(S.pedestal_fix), OnOff(S.boss_weapon_log), OnOff(S.boss_weapon_fix), tostring(S.partner_suit))
end

local MODE_NAMES = { [0] = "none", [1] = "walking", [2] = "navwalking", [3] = "falling", [4] = "swimming", [5] = "flying", [6] = "custom" }

-- A player for a snapshot: "room 3 walking hp 2.5/3 up" (P: { room, mode, health, maxHealth, downed, tether }).
function Core.PlayerText(P)
    if not P then return "absent" end
    local Hp = (P.health and P.maxHealth) and string.format("%.2f/%.2f", P.health, P.maxHealth) or "-"
    local Parts = { "room " .. tostring(P.room == nil and "-" or P.room), MODE_NAMES[P.mode] or tostring(P.mode or "-"), "hp " .. Hp,
        (P.downed and P.downed ~= 0) and ("DOWN " .. P.downed) or "up" }
    if P.tether then Parts[#Parts + 1] = "tether " .. P.tether end
    return table.concat(Parts, " ")
end

Core.SNAP_NOTE_MAX = 50 -- each free-text note in a snapshot; the whole line has to fit LOG_TEXT_MAX

local function Cut(Text, Max)
    Text = tostring(Text)
    if #Text <= Max then return Text end
    return Text:sub(1, Max - 3) .. "..."
end

-- The snapshot line (V: { biome, state, role, me, partner, distance, follow, ride, holds, coop }). The fixed
-- fields come first and the two notes last, each cut to SNAP_NOTE_MAX, so the copy sent to the partner
-- (cut at LOG_TEXT_MAX) keeps every field; the notes' full text is in the events and the status.
function Core.SnapshotText(V)
    return string.format("biome %s state %s, %s; me: %s; partner: %s; apart %s m; holds %s; climb %s; follow: %s; ride: %s",
        tostring(V.biome or "-"), tostring(V.state or "-"), tostring(V.role or "role ?"), Core.PlayerText(V.me), Core.PlayerText(V.partner),
        V.distance and string.format("%.0f", V.distance / 100) or "-", tostring(V.holds or 0), V.coop and "co-op" or "solo so far",
        Cut(V.follow or "-", Core.SNAP_NOTE_MAX), Cut(V.ride or "-", Core.SNAP_NOTE_MAX))
end

-- The co-op key (0.3.0) ------------------------------------------------------------------------------

-- A spot Distance cm ahead of a player at Pos facing Yaw degrees, Drop cm lower (to its feet).
function Core.SpotAhead(Pos, Yaw, Distance, Drop)
    local A = math.rad(Yaw or 0)
    return { X = Pos.X + Distance * math.cos(A), Y = Pos.Y + Distance * math.sin(A), Z = Pos.Z - (Drop or 0) }
end

-- The quaternion of a turn by Yaw degrees about Z, as an FTransform's Rotation wants it.
function Core.YawQuat(Yaw)
    local Half = math.rad(Yaw or 0) / 2
    return { X = 0, Y = 0, Z = math.sin(Half), W = math.cos(Half) }
end

-- A world point in the space of an actor at Center turned by Yaw degrees (the tether trigger's teleport
-- points are in its own space, RE-P048).
function Core.ToLocal(Center, Yaw, Point)
    local A = -math.rad(Yaw or 0)
    local DX, DY = Point.X - Center.X, Point.Y - Center.Y
    return { X = DX * math.cos(A) - DY * math.sin(A), Y = DX * math.sin(A) + DY * math.cos(A), Z = Point.Z - Center.Z }
end

-- The follow (guest only) --------------------------------------------------------------------------
-- After the host changes rooms (an elevator ride), enters the boss room, after a new section is running,
-- when the guest's own room is gone from this machine, after a fall, or at the go key: wait until the
-- host stands on the ground in a room this machine has loaded, then move the guest there. Reasons:
-- "room", "boss", "section", "floor", "fall", "key".

function Core.NewFollow()
    return { armed = nil, verify = nil, hostRoom = nil, biome = nil, biomeState = nil, fallSince = nil,
        fallArmed = false, floorRoom = nil, lastMove = nil, done = 0, gaveUp = 0, last = "nothing yet" }
end

-- The reasons that go ahead with the host in no room of the map, as in a section's boot layer: the
-- biome is running then, so its boot layers are in.
local ANY_ROOM = { section = true, floor = true, fall = true, key = true, down = true }

-- Arms a follow for Reason at Now; a newer one replaces the one waiting, and a check still to come.
-- Only a room change waits for the host to step off (follow_delay_ms), and a boss room a little
-- (boss_delay_ms); the rest go as soon as nothing blocks.
function Core.Arm(F, Reason, Now, Settings, Room)
    local DelayMs = 0
    if Reason == "room" then
        DelayMs = Settings.follow_delay_ms
    elseif Reason == "boss" then
        DelayMs = Settings.boss_delay_ms
    end
    F.armed = { reason = Reason, at = Now + DelayMs / 1000, deadline = Now + Settings.follow_timeout_s,
        tries = 0, room = Room, waiting = nil }
    F.verify = nil
end

-- Why the armed follow has to wait, or nil when the guest can be moved now. S as for Core.FollowStep.
-- S.host is the one the move goes to: the host for the follow, the partner who is down for the rescue (S.whom
-- names them). Down, the guest is moved only by the go key (0.9.7): an automatic move of a downed body could cross
-- the partner's rescue coming the other way, and the partner's TowerCoop comes to them when they are far.
function Core.FollowBlock(S, Reason)
    local Host, Me, Whom = S.host, S.me, S.whom or "the host"
    if S.biomeState ~= Core.RUNNING then return "the section is still loading" end
    if not Host or not Host.pos then return Whom .. "'s character is not here" end
    if not Me or not Me.pos then return "no character of yours" end
    if Me.downed ~= nil and Me.downed ~= 0 then
        if Reason == "down" then return "you are down too" end
        if Reason ~= "key" then return "you are down: the go key moves you, or your partner comes to you" end
    end
    if Host.mode ~= nil and Core.RIDING[Host.mode] then return Whom .. " is riding" end
    if Host.mode == Core.MOVE.FALLING then return Whom .. " is in the air" end
    if Me.mode ~= nil and Core.RIDING[Me.mode] then return "you are riding" end
    if S.tether == "TryingToTeleport" or S.tether == "TeleportTriggered" or S.tether == "TeleportArrived" then
        return "the game's tether is moving you"
    end
    -- A ride, an instant transition or a cinematic on this PC moves the guest itself; a move in the middle of
    -- one cuts its end, which leaves the screen, the camera or a hold behind (0.9.4, RE-P067, RE-P068). A
    -- function is asked only here, when a move is due (0.9.6); main.lua's stops waiting after BUSY_STALE_SECONDS.
    local Busy = S.busy
    if type(Busy) == "function" then Busy = Busy() end
    if Busy then return "the game is moving you (a ride, a transition or a cinematic)" end
    local Room = Host.room
    if Room ~= nil and Room >= 0 then
        local Loaded = S.roomLoaded and S.roomLoaded(Room)
        if Loaded ~= true then return Whom .. "'s room is not loaded here yet" end
    elseif not ANY_ROOM[Reason] then
        return Whom .. "'s room is not known"
    end
    return nil
end

-- The rescue of a partner who is down (0.9.7) --------------------------------------------------------------
-- In the Tower the mod's tether distances switch off the game's own pull of the player who is up to a partner who
-- is down (its tether's TooFarDowned, RE-P050). In the fourth two-player run the guest went down 2 s after a
-- follow, the game put the downed body back on a spot 717 m away in the room before, and neither could reach the
-- other: the climb ended. So each PC moves its own character, when it is up, to the partner who is down: once they
-- have been down, still, and farther than down_rescue_m for RESCUE_SECONDS (the game may still be moving them), at
-- most MAX_TRIES times while they are down; and by the go key at once while they are down.
Core.RESCUE_SECONDS = 3
Core.RESCUE_STILL = 500 -- cm: a downed body that moves more than this between polls starts the wait again

function Core.NewRescue()
    return { moves = 0, done = 0, gaveUp = 0, key = nil, verify = nil, stillSince = nil, lastPos = nil }
end

-- The go key's ask, while the partner is down: tried until Settings.follow_timeout_s.
function Core.RescueKey(R, Now, Settings)
    R.key = { deadline = Now + Settings.follow_timeout_s, waiting = nil }
end

-- One poll. S as for FollowBlock (S.host the partner, S.whom "your partner"), with S.partnerDown. Returns the
-- action or nil, and what it waits for. Kinds: teleport, held, not_held, near (the go key, already there), give_up.
function Core.RescueStep(R, S, Settings)
    local Me, Partner = S.me, S.host
    if R.verify then
        local V = R.verify
        if S.now < V.at then return nil, "checking the last move" end
        R.verify = nil
        local Distance = Me and Partner and Core.Distance(Me.pos, Partner.pos)
        if Distance and Distance <= Core.HELD_DISTANCE then
            R.done = R.done + 1
            return { kind = "held", distance = Distance, key = V.key }
        end
        return { kind = "not_held", distance = Distance, key = V.key, last = not V.key and R.moves >= Core.MAX_TRIES }
    end
    if not (S.inTower and S.partnerDown) then
        R.moves, R.key, R.stillSince, R.lastPos = 0, nil, nil, nil
        return nil
    end
    local Distance = Me and Partner and Core.Distance(Me.pos, Partner.pos)
    if Partner and Partner.pos then
        if R.lastPos and (Core.Distance(R.lastPos, Partner.pos) or 0) > Core.RESCUE_STILL then R.stillSince = nil end
        R.lastPos = Partner.pos
    end
    if R.key then
        if Distance and Distance < Core.KEY_NEAR then
            R.key = nil
            return { kind = "near", distance = Distance, key = true }
        end
        if S.now >= R.key.deadline then
            local Why = R.key.waiting or "it timed out"
            R.key = nil
            R.gaveUp = R.gaveUp + 1
            return { kind = "give_up", why = Why, key = true }
        end
    else
        if not (Settings.down_rescue_m > 0 and Distance and Distance > Settings.down_rescue_m * 100) then
            R.stillSince = nil
            return nil
        end
        R.stillSince = R.stillSince or S.now
        if R.moves >= Core.MAX_TRIES then
            return nil, "moved to them " .. R.moves .. " times while they are down; the go key still works"
        end
        if S.now - R.stillSince < Core.RESCUE_SECONDS then return nil, "a moment: the game may still be moving them" end
    end
    local Why = Core.FollowBlock(S, "down")
    if Why then
        if R.key then R.key.waiting = Why end
        return nil, Why
    end
    local Key = R.key ~= nil
    R.key, R.stillSince = nil, nil
    if not Key then R.moves = R.moves + 1 end
    R.verify = { at = S.now + Core.VERIFY_SECONDS, key = Key }
    return { kind = "teleport", target = Core.Target(Partner.pos), room = Partner.room, distance = Distance, key = Key,
        tries = R.moves }
end

-- One step, at each poll on the guest's machine. S is what main.lua read this poll:
--   now (seconds), inTower, client (this machine is a co-op client), biome, biomeState, tether (the state's
--   name or nil), me and host ({ pos = {X,Y,Z}, room, mode, downed }, or nil), roomLoaded(room) and
--   roomIsBoss(room) and busy() (asked only when needed).
-- Returns nil, or an action { kind = ..., reason = ... } and a note on what the follow waits for:
--   teleport (with target, room, distance, tries), held, not_held (distance, tries), near (the guest is
--   there already), give_up (why).
-- Whether FollowStep has anything to do this poll; main.lua reads the two characters only then.
function Core.FollowActive(F, InTower, Client)
    if not Client then return false end
    if InTower then return true end
    return (F.armed ~= nil and F.armed.reason == "key") or (F.verify ~= nil and F.verify.reason == "key")
end

function Core.FollowStep(F, S, Settings)
    -- Outside the Tower only the go key works: no room change, section or fall arms a follow there.
    if not Core.FollowActive(F, S.inTower, S.client) then
        F.armed, F.verify, F.hostRoom, F.fallSince, F.fallArmed = nil, nil, nil, nil, false
        F.biome, F.biomeState = S.biome, S.biomeState
        return nil
    end
    local Host, Me = S.host, S.me
    if S.inTower then
        -- A new section: another Tower biome, or the biome back at Running. Room numbers start again with it.
        local NewSection = (F.biome ~= nil and S.biome ~= nil and S.biome ~= F.biome)
            or (S.biomeState == Core.RUNNING and F.biomeState ~= nil and F.biomeState ~= Core.RUNNING)
        if S.biome ~= nil then F.biome = S.biome end
        if S.biomeState ~= nil then F.biomeState = S.biomeState end
        if NewSection then
            F.hostRoom = nil
            if Settings.follow then Core.Arm(F, "section", S.now, Settings, nil) end
        end
        -- The host's room. Between rooms (riding) it is unknown, and that is not a change.
        if Host and Host.room ~= nil and Host.room >= 0 then
            if F.hostRoom ~= nil and Host.room ~= F.hostRoom and Settings.follow then
                local Boss = S.roomIsBoss and S.roomIsBoss(Host.room) == true
                Core.Arm(F, Boss and "boss" or "room", S.now, Settings, Host.room)
            end
            F.hostRoom = Host.room
        end
        -- The floor: the guest's own room no longer loaded on this machine (the room under the guest has
        -- gone). The game would drop the guest below the room's kill height and put it back on a safe spot
        -- in the room that is gone, again and again (RE-P047), so this goes at once. Once per room.
        local Quiet = F.verify ~= nil or (F.lastMove ~= nil and S.now - F.lastMove < Core.FLOOR_QUIET_SECONDS)
        if Me and Me.room ~= nil and Me.room >= 0 and not Quiet and not (Host and Host.room == Me.room) then
            if Me.room ~= F.floorRoom and S.roomLoaded and S.roomLoaded(Me.room) == false then
                F.floorRoom = Me.room
                if Settings.follow then Core.Arm(F, "floor", S.now, Settings, nil) end
            end
        end
        if Me and Me.room ~= F.floorRoom then F.floorRoom = nil end
        -- A fall: falling for fall_seconds without a break, once per fall.
        if Me and Me.mode == Core.MOVE.FALLING then
            F.fallSince = F.fallSince or S.now
            if not F.fallArmed and S.now - F.fallSince >= Settings.fall_seconds then
                F.fallArmed = true
                if Settings.follow then Core.Arm(F, "fall", S.now, Settings, nil) end
            end
        else
            F.fallSince, F.fallArmed = nil, false
        end
    end
    -- The last teleport: did it hold?
    if F.verify then
        local V = F.verify
        if S.now < V.at then return nil, "checking the last teleport" end
        F.verify = nil
        local ToTarget = Me and Core.Distance(Me.pos, V.target)
        local ToHost = Me and Host and Core.Distance(Me.pos, Host.pos)
        local Limit = math.max(Core.HELD_DISTANCE, Settings.follow_min_distance)
        if (ToTarget and ToTarget <= Limit) or (ToHost and ToHost <= Limit) then
            F.done = F.done + 1
            return { kind = "held", reason = V.reason, distance = ToHost or ToTarget }
        end
        if V.tries < Core.MAX_TRIES and F.armed == nil then
            F.armed = { reason = V.reason, at = S.now, deadline = S.now + Settings.follow_timeout_s, tries = V.tries,
                room = V.room, waiting = nil }
        elseif F.armed == nil then
            F.gaveUp = F.gaveUp + 1
        end
        return { kind = "not_held", reason = V.reason, distance = ToHost or ToTarget, tries = V.tries,
            last = V.tries >= Core.MAX_TRIES }
    end
    local A = F.armed
    if not A then return nil end
    if S.now >= A.deadline then
        F.armed = nil
        F.gaveUp = F.gaveUp + 1
        return { kind = "give_up", reason = A.reason, why = A.waiting or "it timed out" }
    end
    if S.now < A.at then
        A.waiting = "a moment for the host to step off"
        return nil, A.waiting
    end
    local Why = Core.FollowBlock(S, A.reason)
    if Why then
        A.waiting = Why
        return nil, Why
    end
    local Distance = Core.Distance(Me.pos, Host.pos)
    if A.reason == "key" then
        if Distance and Distance < Core.KEY_NEAR then
            F.armed = nil
            return { kind = "near", reason = A.reason, distance = Distance }
        end
    elseif A.reason ~= "fall" and A.reason ~= "floor" and Distance and Distance < Settings.follow_min_distance
        and (Me.room == Host.room or Host.room == nil or Host.room < 0) then
        F.armed = nil
        return { kind = "near", reason = A.reason, distance = Distance }
    end
    F.armed = nil
    F.lastMove = S.now
    local Tries = A.tries + 1
    local Target = Core.Target(Host.pos)
    F.verify = { at = S.now + Core.VERIFY_SECONDS, reason = A.reason, tries = Tries, room = Host.room, target = Target }
    return { kind = "teleport", reason = A.reason, target = Target, room = Host.room, distance = Distance, tries = Tries }
end

-- The black screen (RE-P046): 0.6 s into TeleportTriggered the camera fades to black, and only
-- TeleportArrived fades it back in. Any other state after TeleportTriggered leaves it black, and so does
-- losing the component in the middle (it goes when the pawn does). FadeStep returns true once when the
-- camera has to be faded back in, and the transition it saw.

Core.FADE_LOST_SECONDS = 3 -- the state unreadable this long after TeleportTriggered counts as left

function Core.NewFade()
    return { prev = nil, triggeredAt = nil, count = 0, last = "-" }
end

function Core.FadeStep(T, State, Now)
    if State == nil then
        if T.prev == "TeleportTriggered" and T.triggeredAt and Now - T.triggeredAt >= Core.FADE_LOST_SECONDS then
            T.prev, T.triggeredAt = nil, nil
            T.count = T.count + 1
            T.last = "TeleportTriggered -> unreadable"
            return true, T.last
        end
        return false
    end
    local Prev = T.prev
    T.prev = State
    if State == "TeleportTriggered" then
        T.triggeredAt = Now
        return false
    end
    if Prev == "TeleportTriggered" and State ~= "TeleportArrived" then
        T.triggeredAt = nil
        T.count = T.count + 1
        T.last = Prev .. " -> " .. State
        return true, T.last
    end
    return false
end

-- The two players' numbers --------------------------------------------------------------------------
-- Only the host's PC has a play mode, bound to the host (RE-P050): the guest has no score of its own in
-- the game. Each PC counts both players' kills itself, since a kill reaches the killer's character on
-- both PCs. The host's PC sends its score and multiplier to the guest's as one line of text:
-- "TowerCoop1 n=<seq> k=<kills> s=<score> m=<mult>", with "-" for a value not known.

Core.MESSAGE = "TowerCoop1"
Core.SEND_MIN_SECONDS = 1  -- at most one line a second
Core.SEND_EVERY_SECONDS = 5 -- and one every 5 s while nothing changes, so the partner sees the line is live
Core.STALE_SECONDS = 12     -- the partner's line counts as old after this

local function Whole(X)
    if not Finite(X) then return nil end
    return math.floor(X + 0.5)
end

function Core.Encode(Stats, Seq)
    local function Num(X, Fmt)
        if not Finite(X) then return "-" end
        return string.format(Fmt, X)
    end
    return string.format("%s n=%d k=%s s=%s m=%s", Core.MESSAGE, Seq, Num(Whole(Stats.kills), "%d"),
        Num(Whole(Stats.score), "%d"), Num(Stats.mult, "%.2f"))
end

-- The partner's numbers from a line, or nil for any line that is not exactly one of ours.
function Core.Decode(Text)
    if type(Text) ~= "string" or #Text > 120 then return nil end
    local Seq, K, S, M = Text:match("^" .. Core.MESSAGE .. " n=(%d+) k=([%d%-]+) s=([%d%-]+) m=([%d%.%-]+)$")
    if not Seq then return nil end
    local function Int(V, Max)
        if V == "-" then return nil, true end
        if not V:match("^%d+$") then return nil, false end
        local N = math.tointeger(tonumber(V))
        if N == nil or N > Max then return nil, false end
        return N, true
    end
    local Kills, OkK = Int(K, 10000000)
    local Score, OkS = Int(S, 1000000000000000)
    local Mult, OkM = nil, true
    if M ~= "-" then
        Mult = M:match("^%d+%.?%d*$") and tonumber(M) or nil
        OkM = Mult ~= nil and Mult <= 1000
    end
    local N = math.tointeger(tonumber(Seq))
    if not (OkK and OkS and OkM and N) then return nil end
    return { seq = N, kills = Kills, score = Score, mult = Mult }
end

-- Whether to send now: the line changed (no faster than SEND_MIN_SECONDS), or SEND_EVERY_SECONDS passed.
function Core.ShouldSend(Last, Now, Line)
    if Last.at ~= nil and Now - Last.at < Core.SEND_MIN_SECONDS then return false end
    if Line ~= Last.line then return true end
    return Last.at == nil or Now - Last.at >= Core.SEND_EVERY_SECONDS
end

-- The numbers without the sequence, to tell a change from a repeat.
function Core.StatsLine(Stats)
    return Core.Encode(Stats, 0)
end

-- 1234567 -> "1,234,567"; "-" for no value.
function Core.Thousands(N)
    N = Whole(N)
    if N == nil then return "-" end
    local Text = tostring(math.abs(N))
    local Out = Text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if Out:sub(1, 1) == "," then Out = Out:sub(2) end
    return (N < 0 and "-" or "") .. Out
end

local function Mult(X)
    if not Finite(X) then return "x-" end
    return string.format("x%.1f", X)
end

-- The panel's three lines. Mine and Partner: { kills, score, mult, none, at, waiting }: none says the
-- game keeps no score for that player (the guest), at is when a line from the other PC came, waiting
-- that none has come yet. PartnerLabel is "Host" or "Guest". Now is the clock the times are in.
-- KillsOnly (coop_scoring "none": no score at all in co-op) leaves out the score and the multiplier.
function Core.PanelText(Mine, Partner, Now, PartnerLabel, KillsOnly)
    if KillsOnly then
        local function Kills(P) return (P and P.kills ~= nil) and tostring(P.kills) or "-" end
        return table.concat({ string.format("%-8s %6s", "CO-OP", "KILLS"),
            string.format("%-8s %6s", "You", Kills(Mine)),
            string.format("%-8s %6s", PartnerLabel or "Partner", Kills(Partner)) }, "\n")
    end
    local function Row(Label, P)
        local Score, M = Core.Thousands(P.score), Mult(P.mult)
        if P.none then Score, M = "none", "-" end
        local Note = ""
        if P.waiting then
            Note = "  (no line from the host's PC yet)"
        elseif P.at and Now - P.at > Core.STALE_SECONDS then
            Note = string.format("  (%d s old)", math.floor(Now - P.at))
        end
        return string.format("%-8s %6s %11s %6s%s", Label, P.kills ~= nil and tostring(P.kills) or "-", Score, M, Note)
    end
    return table.concat({ string.format("%-8s %6s %11s %6s", "CO-OP", "KILLS", "SCORE", "MULT"), Row("You", Mine or {}),
        Row(PartnerLabel or "Partner", Partner or {}) }, "\n")
end

-- The partner's consumables and obolites (0.8.0, host) -----------------------------------------------------
-- RE-P060: the consumables go back by one Server_CollectItem per item in rising pocket order, the obolites
-- by AddMoney once the partner's save data has reached the host. These are the plain-data side of it.

Core.CURRENCY = 5                -- EInventoryKeyType Currency, the obolites (RE-P039)
Core.SAVE_DATA_WAIT_SECONDS = 30 -- the obolites wait this long for the partner's save data, then go anyway

-- The partner's gun (0.9.0, host) -----------------------------------------------------------------------------
-- RE-P060 1d: the gun goes back through the developers' own weapon spawner, with plain values. Its list,
-- AddTrait(Type, Level, Slot), takes a level of 0 or less as "level 1, locked", and can't hold a locked trait
-- above level 1; those go on afterwards with the gun's own GiveTrait. A trait is locked while its unlock
-- goal is above 0 (RE-073, as SpeedrunKit reads it in game). The three stat blocks go back through the game's
-- stat block tweakables, levels 0 to 15.

Core.STAT_BLOCKS = 3
Core.STAT_BLOCK_MAX = 15

-- The spawner's list and the traits for GiveTrait, from a kept gun's traits ({ type, slot, level, goal }).
function Core.GunPlan(Traits)
    local List, Later = {}, {}
    for _, T in ipairs(Traits or {}) do
        local Locked = (tonumber(T.goal) or 0) > 0
        local Level = math.max(math.floor(tonumber(T.level) or 1), 1)
        if Locked and Level > 1 then
            Later[#Later + 1] = { type = T.type, slot = T.slot, level = Level }
        else
            List[#List + 1] = { type = T.type, slot = T.slot, level = Locked and 0 or Level }
        end
    end
    return List, Later
end

-- The three stat block levels to give a gun, from what was kept: whole, 0 to 15, missing ones 0. Nil when
-- nothing was kept, so the gun keeps the game's own.
function Core.BlockValues(Blocks)
    if not Blocks or #Blocks == 0 then return nil end
    local Out = {}
    for i = 1, Core.STAT_BLOCKS do
        local V = math.floor(tonumber(Blocks[i]) or 0)
        Out[i] = math.min(math.max(V, 0), Core.STAT_BLOCK_MAX)
    end
    return Out
end

-- "level 12, 3 traits with an alt-fire": a kept gun for the log; main.lua puts its class name first.
function Core.GunText(G)
    if not G then return "none kept" end
    local Alt = false
    for _, T in ipairs(G.traits or {}) do
        if T.slot == 2 then Alt = true end
    end
    local N = #(G.traits or {})
    return string.format("level %d, %d trait%s%s", G.level, N, N == 1 and "" or "s", Alt and " with an alt-fire" or "")
end

-- A Tower elevator of the host's room, each poll (0.9.1, RE-P066). A guest's own press runs the whole ride on
-- the host's PC and leaves the elevator at state 2, LOADING; once it is over (RoutePlayer empty) and a moment
-- more, the elevator is restarted. Whose ride (0.9.6): the ride's effect holds the character it carries on the
-- host's PC (RE-P067). GuestHeld: the guest's was held while the host's was not, at any poll of the ride, which
-- makes it the guest's whatever else is seen (a grapple of the host's no longer counts). HostHeld: the host's
-- was held. A ride seen with neither is the guest's too, as it ended with the host still in that room (a room
-- change clears the records). Returns the new record and whether to restart now.
Core.LIFT_SETTLE_SECONDS = 1

function Core.LiftStep(W, Riding, GuestHeld, HostHeld, Now)
    if Riding then
        W = W or { since = Now }
        if GuestHeld then W.guest = true end
        if HostHeld then W.host = true end
        W.over = nil
        return W, false
    end
    if not W then return nil, false end
    W.over = W.over or Now
    if Now - W.over < Core.LIFT_SETTLE_SECONDS then return W, false end
    return nil, W.guest == true or not W.host
end

-- The screen's own fade (0.9.3, RE-P067): a Pylioid portal's instant transition and a fall black the viewport
-- with FadeOutScreen, and only their own last step fades it in. A black (from Since) that has gone on for
-- SCREEN_STUCK_SECONDS since nothing runs on this PC any more (Quiet, when that was first seen) is one whose end
-- was skipped: the ride's or transition's own last steps always get that time (0.9.6).
Core.SCREEN_STUCK_SECONDS = 8

function Core.ScreenStuck(Since, Quiet, Now)
    return Since ~= nil and Quiet ~= nil and Now - math.max(Since, Quiet) >= Core.SCREEN_STUCK_SECONDS
end

-- A ride, a transition or a cinematic that has gone on this long on the guest's PC is taken as a leftover whose
-- end was skipped (a transition whose destination never shows waits for ever, RE-P067): the follow, the go
-- key and the fade-in wait for it no more (0.9.6).
Core.BUSY_STALE_SECONDS = 20

function Core.BusyStale(Since, Now)
    return Since ~= nil and Now - Since >= Core.BUSY_STALE_SECONDS
end

-- When the guest's PC opens the boss room's doors after Algos's death, and whether his copy there is ticked (a
-- DeathTime still at -1 says it is not), for the log. Ticked or not, nothing opens them on a guest's PC: its room
-- script is bound to the level's own Algos, which the engine removes there (RE-P071), so in the fourth two-player
-- run all five ticked copies still had them shut at 9 s. They open BOSS_DOORS_SECONDS after the death, about when
-- the host's do (0.9.7).
Core.BOSS_DOORS_SECONDS = 5

function Core.DoorWait(DeathTime)
    local T = tonumber(DeathTime)
    local Ticked = T ~= nil and T ~= -1
    return Core.BOSS_DOORS_SECONDS, Ticked
end

-- The stacks to give back, in rising pocket order, to a character with Pockets pockets, of which Held (a
-- list of item class names, one per pocket in use) are taken already (0.9.6). A kind already there or given
-- stacks onto its pocket. A new kind needs a pocket of its own, and one that finds none makes the game drop
-- the selected pocket's item as a pickup (RE-P060), so kinds past the free pockets stay out. A stack is
-- { index = pocket, key = the item class's name, count = items, ... }. Returns the plan and the left-out.
function Core.PocketPlan(Stacks, Pockets, Held)
    local Sorted = {}
    for i, St in ipairs(Stacks or {}) do Sorted[i] = St end
    table.sort(Sorted, function(A, B) return A.index < B.index end)
    local Plan, Left, Kinds, Used = {}, {}, {}, 0
    for _, Key in ipairs(Held or {}) do Kinds[Key], Used = true, Used + 1 end
    for _, St in ipairs(Sorted) do
        if Kinds[St.key] then
            Plan[#Plan + 1] = St
        elseif Used < (tonumber(Pockets) or 0) then
            Kinds[St.key], Used = true, Used + 1
            Plan[#Plan + 1] = St
        else
            Left[#Left + 1] = St
        end
    end
    return Plan, Left
end

-- The obolites to add so the partner has what was kept: never negative.
function Core.MoneyToGive(Kept, Now)
    Kept = tonumber(Kept)
    if not Kept or Kept <= 0 then return 0 end
    local N = math.floor(Kept - math.max(tonumber(Now) or 0, 0))
    return N > 0 and N or 0
end

return Core
