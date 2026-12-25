-- TowerCoop 0.9.5 (25 Dec 2026): a helper for two players in the Tower of Sisyphus. UNTESTED: it has
-- never run in game, and it ships switched off (enabled.txt.off). Both players install it. README.md says
-- how to switch it on, what each part does, and which findings each part rests on (RE-P046 and others in
-- returnal-save-editor; all read in the game's code and files, none tested in co-op).
--
-- Each part is a setting in settings.lua:
--   (a) the tether off in the Tower: DA_PlayerTetheringSettings' four distances set to 9,999,999 while the
--       biome is a Tower one, and the game's own values put back outside it (the in-memory data-asset edit
--       of Nexus 48);
--   (b) go to the host: on the guest's PC, after the host changes rooms, after a new section is running,
--       when the guest's own room is no longer loaded there, and after a fall, the guest's PC moves the guest
--       to the host as soon as the host stands in a room it has loaded (TouristGameplayStatics:IsRoomLoaded).
--       The game takes the client's position (RE-P050). By hand: F3 or `redux_coop go` (Nexus 60's F5 idea);
--   (c) the black screen: when the local player's tether leaves TeleportTriggered without arriving, the
--       camera fade is lifted (only TeleportArrived does that in the game, RE-P046, RE-P047);
--   (d) the boss room (TT_Boss_06): the host entering it moves the guest in after 300 ms, before the fight
--       starts at the room's trigger. The mod's move is not the game's tether, which the boss blocks;
--   (e) a panel on both screens with both players' kills, score and multiplier. Each PC counts both
--       players' kills; only the host's PC has a play mode, so the host's score and multiplier go to the
--       guest's PC as a line of text (the engine's ClientMessage). Read only: no score is ever written.
-- Step 2 (0.2.0, 0.2.1), the Tower's own gates:
--   the door: in a session its "only one scout" condition is lifted and both can ride it (RE-P049);
--   gate tethers (host): a BP_BiomeTransitionTetherTrigger of the game's own spawned at each of the three
--       gates and linked to its enter trigger, as the story's co-op exits have one: the game brings the
--       guest beside the gate before the next section is entered (RE-P048, RE-P052). A gate that waits
--       longer than gate_wait_s for its straggler is let go (OnPlayerTethered);
--   client triggers (host): CanBeTriggeredByClient on the door room's load trigger, or on more.
-- The co-op key (0.3.0, either PC, alone): a Chronosis of the game's own put in front of the player and
--   used at once (RE-P051), so the lobby screen opens anywhere; the partner appears at that Chronosis. A
--   fresh one each press, the previous one removed only while no Chronosis is in use (RE-P053): also the way
--   back in after a partner dropped.
-- The partner's loadout kept (0.3.1, host): maximum health, proficiency and modifiers given back at a rejoin.
-- Riding together (0.5.0, step 3): the guest's PC rides its own copy of the elevator the host's ride starts
--   from (ExecuteRoute, RE-P055), and the host's PC holds that ride's two rooms until the guest is there.
-- One-sided testing (0.6.0, both PCs): each PC's log tells the whole run, since the partner's may never
--   come back. Each PC sends its own events, marks and snapshots to the other's log (ClientMessage one way,
--   the ServerRelay signal the other), says hello with its version and settings (and warns when the partner
--   shows none), logs what it sees of the partner itself, takes a snapshot of both players every 15 s, puts
--   "MARK n" in both logs at the mark key, and writes its lines to its own file in logs/.
-- Off the leaderboard (0.4.0, both PCs): a climb that had a partner at any point sends no score when it ends,
--   since TimelessTowerManager.PlayMode is emptied just before the manager's end (RE-P054). With
--   coop_scoring "none", the user's choice (no score at all in co-op), a climb has no play mode from the
--   moment it has a partner, and the panel shows kills only.
--
-- Console: redux_coop [status|go|coop|mark <note>|fadein|gates|tether off|tether game|tether auto|panel on|panel off|reload].
-- No DLL, no pak, no save data; the only files it writes are its own logs, in its logs folder. Every game
-- call is in pcall.

local UEHelpers = require("UEHelpers")
local Core = require("tc_core")

local TAG = "[TowerCoop]"
local COMMAND = "redux_coop"
local POLL_MS = 250

local PATH = {
    tether = "/Game/Gameplay/Player/Data/DA_PlayerTetheringSettings.DA_PlayerTetheringSettings",
    helpers = "/Script/Returnal.Default__TouristHelperLibrary",
    statics = "/Script/Returnal.Default__TouristGameplayStatics",
    mp = "/Script/Returnal.Default__TouristMultiplayerStatics",
    hud = "/Script/Returnal.Default__TouristHUD",
    engineStatics = "/Script/Engine.Default__GameplayStatics",
    kismet = "/Script/Engine.Default__KismetSystemLibrary",
    widget = "/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C",
    widgetLib = "/Script/UMG.Default__WidgetBlueprintLibrary",
    layoutLib = "/Script/UMG.Default__WidgetLayoutLibrary",
    font = "/Game/UI/Fonts/SourceCodePro-SemiBold_Font.SourceCodePro-SemiBold_Font",
    screen = "/Script/HMQScreen.Default__HMQScreenBlueprintLibrary",
}
local HOOK = {
    restart = "/Script/Engine.PlayerController:ClientRestart",
    message = "/Script/Engine.PlayerController:ClientMessage",
    killed = "/Script/Returnal.AdrenalineComponent:OnEnemyKilled",
    towerBegin = "/Script/Returnal.TimelessTowerManager:BeginTimelessTower",
    towerEnd = "/Script/Returnal.TimelessTowerManager:EndTimelessTower",
}

-- The shipped values of the four distances (RE-242), used only to put the tether back when the game's
-- own could not be read before the mod changed them.
local TETHER_SHIPPED = { TriggerDistanceHorizontal = 13000, TriggerDistanceVertical = 10000,
    WarningDistanceHorizontal = 10000, WarningDistanceVertical = 7500 }

local Set, SetWarnings = Core.Settings(nil)
local G = { started = false, loop = 0, hooks = {}, pc = nil, other = nil, cdos = {}, role = nil, biome = nil,
    biomeState = nil, inTower = false, events = {}, once = {} }
local Tether = { asset = nil, assetAddress = nil, game = nil, ours = false, override = nil, checked = -1e9, last = "not checked yet" }
local Follow = Core.NewFollow()
local Fade = Core.NewFade()
local Stats = { kills = 0, otherKills = 0, mine = {}, partner = nil, sent = { at = nil, line = nil }, seq = 0, readAt = -1e9,
    modeAddress = nil, sendProblem = nil, received = 0 }
local Panel = { widget = nil, text = nil, at = -1e9 }
local Down = { partner = 0 }

-- Output and small helpers ---------------------------------------------------------------------------

local Log = { file = nil, path = nil, lines = 0 } -- TowerCoop's own log file (0.6.0)
local Share = nil -- set below: sends a line to the partner's log

-- Ar is the console's output device for one command: write to it only inside the command handler.
local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
    if Log.file and pcall(function()
        Log.file:write(os.date("%H:%M:%S") .. " " .. Message .. "\n")
        Log.file:flush()
    end) then
        Log.lines = Log.lines + 1
    end
end

-- A problem logged once per key, so a poll every 250 ms does not fill the log.
local function Once(Key, Message)
    if G.once[Key] then return end
    G.once[Key] = true
    Out(nil, Message)
end

-- The last events, for the status; each also goes to the partner's log (0.6.0).
local function Event(Message)
    Out(nil, Message)
    table.insert(G.events, 1, os.date("%H:%M:%S") .. ": " .. Message)
    if #G.events > 8 then G.events[9] = nil end
    if Share then Share("event", Message) end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function Attempt(F)
    local Ok, Value = pcall(F)
    if Ok then return Value end
    return nil
end

local function Same(A, B)
    if not (Valid(A) and Valid(B)) then return false end
    local AA, BA = Attempt(function() return A:GetAddress() end), Attempt(function() return B:GetAddress() end)
    return AA ~= nil and AA == BA
end

-- An object's full name. An object's address comes back after a garbage collection, and UE4SS then takes
-- an old wrapper for valid again once anything at that address is wrapped, so what the mod keeps across a
-- load is checked by its name as well (0.6.4).
local function NameOf(Object)
    if not Valid(Object) then return nil end
    return Attempt(function() return Object:GetFullName() end)
end

-- Object is still the one whose name was kept.
local function StillIs(Object, Name)
    return Name ~= nil and NameOf(Object) == Name
end

-- A text value from the game (FString, FText, FName or a hook parameter) as a Lua string, or nil.
local function TextOf(V)
    if V == nil then return nil end
    if type(V) == "string" then return V end
    local Inner = Attempt(function() return V:get() end)
    if Inner ~= nil and Inner ~= V then return TextOf(Inner) end
    local Text = Attempt(function() return V:ToString() end)
    return type(Text) == "string" and Text or nil
end

-- A class default object or other fixed object, found once and kept while valid.
local function Cdo(Path)
    local O = G.cdos[Path]
    if Valid(O) then return O end
    O = Attempt(function() return StaticFindObject(Path) end)
    if Valid(O) then
        G.cdos[Path] = O
        return O
    end
    return nil
end

local function Location(Actor)
    local L = Attempt(function() return Actor:K2_GetActorLocation() end)
    if L == nil then return nil end
    local P = Attempt(function() return { X = L.X, Y = L.Y, Z = L.Z } end)
    if not P or type(P.X) ~= "number" or type(P.Y) ~= "number" or type(P.Z) ~= "number" then return nil end
    return P
end

local function Fmt(P)
    if not P then return "?" end
    return string.format("(%.0f, %.0f, %.0f)", P.X, P.Y, P.Z)
end

-- The settings ----------------------------------------------------------------------------------------

-- The TowerCoop folder, from this file's own path, and the path separator it uses.
local function ModFolder()
    local Source = Attempt(function() return debug.getinfo(1, "S").source end)
    if type(Source) == "string" then
        Source = Source:gsub("^@", "")
        local Folder = Source:match("^(.*)[/\\][Ss]cripts[/\\][^/\\]+$")
        if Folder then return Folder, (Source:find("\\", 1, true) and "\\" or "/") end
    end
    for Entry in tostring(package.path):gmatch("[^;]+") do
        local Folder = Entry:match("^(.*[/\\]TowerCoop)[/\\][Ss]cripts[/\\]%?%.lua$")
        if Folder then return Folder, (Entry:find("\\", 1, true) and "\\" or "/") end
    end
    return nil, "/"
end

-- Reads settings.lua; without it, or with an error in it, the defaults (and the reason, logged).
local function LoadSettings(Ar)
    local Folder, Sep = ModFolder()
    local Raw, Problem = nil, nil
    if not Folder then
        Problem = "could not find the TowerCoop folder"
    else
        local Path = Folder .. Sep .. "settings.lua"
        local Chunk, Err = loadfile(Path)
        if not Chunk then
            Problem = "could not read " .. Path .. ": " .. tostring(Err)
        else
            local Ok, Result = pcall(Chunk)
            if Ok then Raw = Result else Problem = "error in " .. Path .. ": " .. tostring(Result) end
        end
    end
    Set, SetWarnings = Core.Settings(Raw)
    if Problem then Out(Ar, Problem .. "; the defaults are used") end
    for _, W in ipairs(SetWarnings) do Out(Ar, "settings.lua: " .. W) end
end

-- Who and where ---------------------------------------------------------------------------------------

local function IsLocal(PC)
    local L = Attempt(function() return PC:IsLocalController() end)
    if L == nil then L = Attempt(function() return PC:IsLocalPlayerController() end) end
    return L
end

-- This PC's own player controller. A host's game holds the guest's controller too, so the one UEHelpers
-- finds is checked, and the game's own GetLocalPlayerController asked.
local function LocalController()
    if Valid(G.pc) and IsLocal(G.pc) ~= false then return G.pc end
    G.pc = nil
    local Any = Attempt(function() return UEHelpers.GetPlayerController() end)
    if not Valid(Any) then return nil end
    local Statics = Cdo(PATH.statics)
    local Found = Statics and Attempt(function() return Statics:GetLocalPlayerController(Any, 0) end)
    if Valid(Found) and IsLocal(Found) ~= false then
        G.pc = Found
    elseif IsLocal(Any) ~= false then
        G.pc = Any
    else
        for _, C in ipairs(Attempt(function() return FindAllOf("PlayerController") end) or {}) do
            if Valid(C) and IsLocal(C) == true then
                G.pc = C
                break
            end
        end
    end
    return G.pc
end

-- The other player's character, or nil in single player.
local function OtherPlayer(PC, Pawn)
    if Valid(G.other) and not Same(G.other, Pawn) then return G.other end
    G.other = nil
    local Statics = Cdo(PATH.statics)
    local O = Statics and Attempt(function() return Statics:GetOtherPlayerCharacter(PC, Pawn) end)
    if Valid(O) and not Same(O, Pawn) then G.other = O end
    return G.other
end

-- "guest" (a co-op client), "host" (hosting co-op), "solo", or nil when it can't be told. Nexus 60 asks
-- TouristMultiplayerStatics the same two questions; the pawn's net role is the fallback.
local function ReadRole(PC, Pawn, Other)
    local MP = Cdo(PATH.mp)
    if MP then
        local Multi = Attempt(function() return MP:IsMultiplayer(PC) end)
        if Multi == false then return "solo" end
        if Multi == true then
            local Client = Attempt(function() return MP:IsMultiplayerClient(PC) end)
            if Client == true then return "guest" end
            if Client == false then return "host" end
        end
    end
    local Role = Attempt(function() return tonumber(Pawn.Role) end) -- ENetRole: 2 a client's own pawn, 3 authority
    if Role == 2 then return "guest" end
    if Role == 3 then return Other and "host" or "solo" end
    return nil
end

-- The biome (EBiome) and its state (EBiomeState), or nil.
local function ReadBiome(PC)
    local Manager = nil
    local Helpers = Cdo(PATH.helpers)
    if Helpers and PC then Manager = Attempt(function() return Helpers:GetBiomeManager(PC) end) end
    if not Valid(Manager) then
        if not Valid(G.biomeManager) and os.clock() - (G.biomeManagerLooked or -1e9) > 5 then
            G.biomeManagerLooked = os.clock()
            G.biomeManager = Attempt(function() return FindFirstOf("BiomeManager") end)
        end
        Manager = G.biomeManager
    end
    if not Valid(Manager) then return nil, nil end
    return Attempt(function() return tonumber(Manager:GetCurrentBiome()) end),
        Attempt(function() return tonumber(Manager:GetCurrentBiomeState()) end)
end

local function BiomeMap(PC)
    local Helpers = Cdo(PATH.helpers)
    local Map = Helpers and Attempt(function() return Helpers:GetCurrentBiomeMap(PC) end)
    return Valid(Map) and Map or nil
end

-- A character's place: location, room (the character's own room index, which every PC keeps for both
-- characters from the replicated one, RE-P050; the map's room bounds as the fallback), movement mode and
-- downed state.
local function PawnInfo(Pawn, Map, LastRoom)
    local Pos = Location(Pawn)
    local Room = Attempt(function() return tonumber(Pawn:GetCurrentRoomIndex()) end)
    if Room == nil and Pos and Map then
        Room = Attempt(function() return tonumber(Map:GetPositionRoomIndex(Pos, LastRoom or -1)) end)
    end
    return {
        pos = Pos,
        room = Room,
        mode = Attempt(function() return tonumber(Pawn.CharacterMovement.MovementMode) end),
        downed = Attempt(function() return tonumber(Pawn.DownedState) end),
    }
end

local function RoomName(Map, Room)
    if not Map then return nil end
    return TextOf(Attempt(function() return Map:GetRoomName(Room) end))
end

local function TetherComponent(PC)
    local C = Attempt(function() return PC.TetheringComponent end)
    return Valid(C) and C or nil
end

local function ReadTetherState(PC)
    local C = TetherComponent(PC)
    if not C then return nil end
    return Core.TetherName(Attempt(function() return tonumber(C:GetCurrentTetheringState()) end))
end

local function Notify(PC, Text)
    if not Set.notices then return end
    pcall(function() Cdo(PATH.hud):HUDShowOverlayNotification(PC, FText("TowerCoop: " .. Text), 3) end)
end

-- (a) The tether's distances ------------------------------------------------------------------------------

local function TetherAsset()
    if Valid(Tether.asset) then return Tether.asset end
    local A = Attempt(function() return StaticFindObject(PATH.tether) end)
    if Valid(A) then Tether.asset = A end
    return Tether.asset
end

local function ReadDistances(A)
    local Values = {}
    for _, Field in ipairs(Core.TETHER_FIELDS) do
        local V = Attempt(function() return tonumber(A.DefaultSettings[Field]) end)
        if V == nil then return nil end
        Values[Field] = V
    end
    return Values
end

-- The distances are float32: a value reads back as float32 rounds it (99999999 as 100000000).
local function Near(A, B)
    return math.abs(A - B) <= math.max(0.5, math.abs(B) * 1e-6)
end

local function AllAre(Values, Number)
    for _, Field in ipairs(Core.TETHER_FIELDS) do
        if not Near(Values[Field] or -1, Number) then return false end
    end
    return true
end

-- Writes the four distances and reads them back: true when all four took.
local function WriteDistances(A, Values)
    local Ok, Err = pcall(function()
        local S = A.DefaultSettings
        for _, Field in ipairs(Core.TETHER_FIELDS) do S[Field] = Values[Field] end
    end)
    if not Ok then return false, tostring(Err) end
    local Back = ReadDistances(A)
    if not Back then return false, "they could not be read back" end
    for _, Field in ipairs(Core.TETHER_FIELDS) do
        if not Near(Back[Field], Values[Field]) then
            return false, Field .. " reads " .. tostring(Back[Field])
        end
    end
    return true
end

local function DistanceText(V)
    if not V then return "?" end
    return string.format("trigger %g/%g, warning %g/%g", V.TriggerDistanceHorizontal, V.TriggerDistanceVertical,
        V.WarningDistanceHorizontal, V.WarningDistanceVertical)
end

-- Every 2 s: the distances the place wants, set if they differ (the asset may also be loaded anew).
local function TetherTick(Now, Force)
    if not Force and Now - Tether.checked < 2 then return end
    Tether.checked = Now
    local Want = Core.TetherWanted(G.inTower, Set, Tether.override)
    if Want == "game" and not Tether.ours then return end -- nothing of ours to undo: the asset is left alone
    local A = TetherAsset()
    if not A then
        Once("tether-asset", "the tether settings asset is not loaded yet; tried again every 2 s")
        return
    end
    local Address = Attempt(function() return A:GetAddress() end)
    local Values = ReadDistances(A)
    if not Values then
        Once("tether-read", "the tether distances could not be read, so they are left alone")
        return
    end
    if Want == "off" then
        if AllAre(Values, Set.tether_distance) then
            if not Tether.ours then
                -- Found off already, as after a reload of the mods in the Tower: still ours to put back, with
                -- the shipped values, since the game's own could not be read.
                Tether.ours = true
                Tether.last = "off: found at " .. Set.tether_distance .. " already (the shipped values go back outside the Tower)"
                Event("tether " .. Tether.last)
            end
            return
        end
        if Tether.assetAddress ~= Address or not Tether.game then Tether.game, Tether.assetAddress = Values, Address end
        local Off = {}
        for _, Field in ipairs(Core.TETHER_FIELDS) do Off[Field] = Set.tether_distance end
        local Ok, Why = WriteDistances(A, Off)
        Tether.ours = Ok or Tether.ours
        Tether.last = Ok and ("off: all four at " .. Set.tether_distance .. " (the game's: " .. DistanceText(Tether.game) .. ")")
            or ("NOT off: " .. tostring(Why))
        Event("tether " .. Tether.last)
    else
        local Game = Tether.game or TETHER_SHIPPED
        local Ok, Why = WriteDistances(A, Game)
        if Ok then Tether.ours = false end
        Tether.last = Ok and ("the game's own again: " .. DistanceText(Game) .. (Tether.game and "" or " (the shipped values)"))
            or ("NOT put back: " .. tostring(Why))
        Event("tether " .. Tether.last)
    end
end

-- (b) and (d) Going to the host ------------------------------------------------------------------------

local function StopMovement(Pawn)
    pcall(function() Pawn.CharacterMovement:StopMovementImmediately() end)
end

-- The fall puts a player back on its own safe spot (RE-P047), which can be in a room that is gone; after
-- a move it is the host's spot instead.
local function KeepSafeSpot(Pawn, Spot, Rot)
    pcall(function() Pawn.SafeLocationComponent:SetSafeLocationAndRotationWithoutAuthority(Spot, Rot) end)
end

-- After a move: what the game's own transitions can leave behind, put right (0.9.4, RE-P068): the camera's
-- floor collision, which a ride's or transition's start turns off and only its stop turns on, and a montage
-- left playing (a teleport's or a ride's start). The text says what was found, for the log.
local function AfterMove(Pawn)
    local Found = {}
    local ArmClass = Cdo("/Script/Engine.SpringArmComponent")
    local Arm = ArmClass and Attempt(function() return Pawn:GetComponentByClass(ArmClass) end) or nil
    if Valid(Arm) and Attempt(function() return Arm.bDoCollisionTest end) == false then
        pcall(function() Arm.bDoCollisionTest = true end)
        Found[#Found + 1] = "camera collision was off"
    end
    local Anim = Attempt(function() return Pawn.Mesh:GetAnimInstance() end)
    if Valid(Anim) and Attempt(function() return Anim:IsAnyMontagePlaying() end) == true then
        pcall(function() Anim:Montage_Stop(0.25, nil) end)
        Found[#Found + 1] = "a montage was playing"
    end
    local Requests = Attempt(function() return tonumber(Pawn.HealthComponent.InvulnerabilityRequests) end)
    if Requests and Requests > 0 then Found[#Found + 1] = "invulnerability requests " .. Requests end
    return #Found > 0 and (" (" .. table.concat(Found, ", ") .. ")") or ""
end

-- Moves this PC's own character to Target. K2_TeleportTo looks for a free spot itself; a few spots around
-- the host are tried, and last the plain move Nexus 60 uses.
local function TeleportSelf(Pawn, Target)
    local Rot = Attempt(function() return Pawn:K2_GetActorRotation() end) or { Pitch = 0, Yaw = 0, Roll = 0 }
    for _, O in ipairs({ { 0, 0, 0 }, { 150, 0, 0 }, { -150, 0, 0 }, { 0, 150, 0 }, { 0, -150, 0 }, { 0, 0, 100 } }) do
        local Spot = { X = Target.X + O[1], Y = Target.Y + O[2], Z = Target.Z + O[3] }
        if Attempt(function() return Pawn:K2_TeleportTo(Spot, Rot) end) == true then
            StopMovement(Pawn)
            KeepSafeSpot(Pawn, Spot, Rot)
            return true, "K2_TeleportTo" .. AfterMove(Pawn)
        end
    end
    local Ok, Err = pcall(function() Pawn:K2_SetActorLocationAndRotation(Target, Rot, false, {}, true) end)
    if Ok then
        StopMovement(Pawn)
        KeepSafeSpot(Pawn, Target, Rot)
        return true, "K2_SetActorLocationAndRotation" .. AfterMove(Pawn)
    end
    return false, "both teleport calls failed: " .. tostring(Err)
end

-- The game's own tether, asked for by the guest's PC, as Str4ng3us' mod does. With reason 0, which the
-- game's biome load trigger sends: a TooFar request dies at once with the distances raised (RE-P050).
local function AskTether(PC)
    local C = TetherComponent(PC)
    if not C then return false, "no tether component on this PC" end
    local Ok, Err = pcall(function() C:ServerTetherToOtherPlayer(Core.TETHER_REASON) end)
    return Ok, Ok and "the game's tether" or tostring(Err)
end

local REASONS = { room = "the host changed rooms", boss = "the host is in the boss room", section = "a new section",
    floor = "your room was gone", fall = "a fall", key = "by hand" }

local function FollowTick(Now, PC, Pawn, Other, TetherState)
    local S = { now = Now, inTower = G.inTower, client = G.role == "guest", biome = G.biome, biomeState = G.biomeState,
        tether = TetherState }
    if Core.FollowActive(Follow, S.inTower, S.client) then
        local Map = BiomeMap(PC)
        local Statics = Cdo(PATH.statics)
        S.me = Pawn and PawnInfo(Pawn, Map, G.myRoom) or nil
        S.host = Other and PawnInfo(Other, Map, Follow.hostRoom) or nil
        S.roomLoaded = function(Room)
            return Statics and Attempt(function() return Statics:IsRoomLoaded(PC, Room) end)
        end
        S.roomIsBoss = function(Room) return Core.IsBossRoomName(RoomName(Map, Room)) end
        S.busy = Fade.Busy() or (Pawn ~= nil and Attempt(function() return Pawn.bCinematicMode end) == true)
        if S.me then G.myRoom = S.me.room end
    end
    local Action, Waiting = Core.FollowStep(Follow, S, Set)
    G.waiting = Waiting
    if not Action then return end
    local Why = REASONS[Action.reason] or Action.reason
    if Action.kind == "teleport" then
        local Ok, How
        if Set.method == "tether" and Action.reason ~= "boss" then
            Ok, How = AskTether(PC)
        else
            Ok, How = TeleportSelf(Pawn, Action.target)
        end
        Follow.last = string.format("%s: to the host at %s, room %s (%s m away), try %d, %s: %s", Why, Fmt(Action.target),
            tostring(Action.room), Action.distance and string.format("%.0f", Action.distance / 100) or "?", Action.tries,
            Ok and "done" or "FAILED", tostring(How))
        Event("go to host " .. Follow.last)
        -- Every room change would be one notice too many; the other reasons get one.
        if Action.reason ~= "room" then
            Notify(PC, Ok and ("moved you to the host (" .. Why .. ")") or ("could not move you to the host: " .. tostring(How)))
        end
        -- A key move clears a black screen the mod missed; the tether's request is no move yet, and the
        -- tether fades itself.
        local Tethered = Set.method == "tether" and Action.reason ~= "boss"
        if Ok and Set.fade_fix and Action.reason == "key" and not Tethered then
            Fade.pending = Fade.pending or { since = Now, seen = "the go key" }
        end
    elseif Action.kind == "held" then
        Follow.last = Follow.last .. "; it held"
        Event(string.format("go to host (%s): you are %.0f m from the host", Why, (Action.distance or 0) / 100))
    elseif Action.kind == "not_held" then
        Follow.last = Follow.last .. string.format("; it did NOT hold (%s m from the host)",
            Action.distance and string.format("%.0f", Action.distance / 100) or "?")
        Event("go to host (" .. Why .. "): the move did NOT hold" .. (Action.last and "; given up (README: method)" or "; trying again"))
        if Action.last then Notify(PC, "the move to the host did not hold; see README, method") end
    elseif Action.kind == "near" then
        Follow.last = string.format("%s: already near the host (%.0f m)", Why, (Action.distance or 0) / 100)
    elseif Action.kind == "give_up" then
        Follow.last = string.format("%s: given up after %g s: %s", Why, Set.follow_timeout_s, tostring(Action.why))
        Event("go to host " .. Follow.last)
        Notify(PC, "could not move you to the host (" .. tostring(Action.why) .. "); " .. Set.go_key .. " tries again")
    end
end

-- (c) The black screen ------------------------------------------------------------------------------------

-- The tether's fade is the engine's camera fade, held when finished; a fade from where it stands to 0, or
-- StopCameraFade, lifts it (RE-P047). A screen that is not faded is left alone: a fade that starts at 1
-- would flash it black (0.6.4).
-- Fades this PC's view back in: the screen's own fade (FadeInScreen, RE-P067) when the mark says it is faded
-- or Force asks, and the camera's.
local function FadeIn(PC, Force)
    local Screen = (Force or Fade.screenAt) and Cdo(PATH.screen) or nil
    local Also = ""
    if Screen and pcall(function() Screen:FadeInScreen(PC, 0.5, 0, { R = 0, G = 0, B = 0, A = 1 }) end) then
        Fade.screenAt, Also = nil, ", FadeInScreen"
    end
    local Manager = Attempt(function() return PC.PlayerCameraManager end)
    if not Valid(Manager) then return Also ~= "", "no camera manager" .. Also end
    local Amount = Attempt(function() return tonumber(Manager.FadeAmount) end)
    if Amount ~= nil and Amount <= 0.01 then return true, "the camera was not faded" .. Also end
    if Amount ~= nil then
        if pcall(function() Manager:StartCameraFade(Amount, 0.0, 0.3, { R = 0, G = 0, B = 0, A = 1 }, false, false) end) then
            return true, string.format("StartCameraFade from %.2f", Amount) .. Also
        end
    end
    local Stopped, Err = pcall(function() Manager:StopCameraFade() end)
    return Stopped, (Stopped and "StopCameraFade" or tostring(Err)) .. Also
end

-- A ride or an instant transition running on this PC's copy of any Tower elevator (RE-P066, RE-P067).
function Fade.Busy()
    for _, E in ipairs(Attempt(function() return FindAllOf("BP_TimelessTowerElevator_C") end) or {}) do
        if Valid(Attempt(function() return E.RoutePlayer end)) or Attempt(function() return E.InstantTransitionActive end) == true then
            return true
        end
    end
    return false
end

-- The mist effect's hold left on this PC's own character, when its stop was skipped: on the guest's PC the mod
-- turns that hold on in the Tower (ride_held), so a skipped stop leaves him held, hidden and invulnerable. Lifted
-- as the elevator's own end does (RE-P067). Nil when nothing was held.
function Fade.Unhold(PC)
    local Pawn = Attempt(function() return PC.Pawn end)
    if not Valid(Pawn) then return nil end
    if Attempt(function() return tonumber(Pawn.ControlFlags) end) ~= 8 and Attempt(function() return Pawn.bCinematicMode end) ~= true then
        return nil
    end
    pcall(function() PC:SetCinematicMode(false, true, false, true, false) end)
    pcall(function() Pawn.ControlFlags = 0 end)
    pcall(function() Pawn.CharacterMovement:SetMovementMode(1, 0) end)
    return "the ride's hold released (cinematic mode off, ControlFlags 0, walking)"
end

-- A tether that left TeleportTriggered without arriving leaves the screen black: faded back in once the
-- biome runs again (a section load disables the tether part-way, RE-P046), or after 10 s at the latest.
local function FadeTick(Now, PC, TetherState)
    if not Set.fade_fix then
        Fade.pending = nil
        return
    end
    local Need, Seen = Core.FadeStep(Fade, TetherState, Now)
    if Need then
        Fade.pending = { since = Now, seen = Seen }
        Event("tether " .. tostring(Seen) .. ": the screen stays black in the game; fading it back in")
    end
    local P = Fade.pending
    if P and (G.biomeState == Core.RUNNING or Now - P.since > 10) then
        Fade.pending = nil
        local Ok, How = FadeIn(PC)
        local Released = (G.role == "guest" and not Fade.Busy()) and Fade.Unhold(PC) or nil
        Event("fade in (" .. tostring(P.seen) .. "): " .. (Ok and "done, " or "FAILED, ") .. tostring(How) .. (Released and ("; " .. Released) or ""))
    end
end

-- (e) The numbers and the panel ------------------------------------------------------------------------

local function TowerManager(PC)
    local GI = Attempt(function() return Cdo(PATH.engineStatics):GetGameInstance(PC) end)
    if not Valid(GI) then GI = Attempt(function() return UEHelpers.GetGameInstance() end) end
    if not Valid(GI) then return nil end
    local Manager = Attempt(function() return GI:GetTimelessTowerManager() end)
    return Valid(Manager) and Manager or nil
end

local function PlayMode(PC)
    local Manager = TowerManager(PC)
    if not Manager then return nil end
    local Mode = Attempt(function() return Manager:GetPlayMode() end)
    return Valid(Mode) and Mode or nil
end

-- The host's line goes to the guest's controller with the engine's ClientMessage, a reliable client call
-- whose engine body only prints to the console (RE-P050): it lands in the guest's console log too.
local function Send(Other, Text)
    local GuestPC = Attempt(function() return Other.Controller end)
    if not Valid(GuestPC) then return false, "the guest's controller is not here" end
    local Ok, Err = pcall(function() GuestPC:ClientMessage(Text, FName("TowerCoop"), 0) end)
    return Ok, Ok and nil or tostring(Err)
end

local function StatsTick(Now, PC, Other)
    if Now - Stats.readAt < 0.5 then return end
    Stats.readAt = Now
    local Mode = PlayMode(PC)
    local Address = Mode and Attempt(function() return Mode:GetAddress() end) or nil
    if Address ~= nil and Stats.modeAddress ~= nil and Address ~= Stats.modeAddress then
        Stats.kills, Stats.otherKills = 0, 0 -- a new climb: kills start again
        Event("a new play mode (a new climb): the kills start again from 0")
    end
    if Address ~= nil then Stats.modeAddress = Address end
    Stats.mine = {
        kills = Stats.kills,
        score = Mode and Attempt(function() return tonumber(Mode:GetCurrentScore()) end) or nil,
        mult = Mode and Attempt(function() return tonumber(Mode:GetCurrentScoreMultiplier()) end) or nil,
    }
    if G.role ~= "host" then return end -- the guest's PC has no score to send (RE-P050)
    if Set.coop_scoring == "none" then return end -- no score in co-op: both PCs count both players' kills
    local Line = Core.StatsLine(Stats.mine)
    if not Core.ShouldSend(Stats.sent, Now, Line) then return end
    local Ok, Why = Send(Other, Core.Encode(Stats.mine, Stats.seq + 1))
    Stats.sent = { at = Now, line = Ok and Line or Stats.sent.line }
    if Ok then
        Stats.seq = Stats.seq + 1
        Stats.sendProblem = nil
    elseif Why ~= Stats.sendProblem then
        Stats.sendProblem = Why
        Out(nil, "your numbers were not sent to the guest: " .. tostring(Why))
    end
end

local function RemovePanel()
    if StillIs(Panel.widget, Panel.name) then pcall(function() Panel.widget:RemoveFromParent() end) end
    Panel.widget, Panel.text, Panel.name = nil, nil, nil
end

-- The panel: the game's heading text widget on the viewport, as SpeedrunKit's overlay (RE-101), made again
-- when a load took it off. nil when the class or the player is not there.
local function EnsurePanel(PC)
    local W = Panel.widget
    if StillIs(W, Panel.name) and Attempt(function() return W:IsInViewport() end) == true then return W end
    RemovePanel()
    local Class, Lib = Cdo(PATH.widget), Cdo(PATH.widgetLib)
    if not (Class and Lib) then return nil end
    W = Attempt(function() return Lib:Create(PC, Class, PC) end)
    if not Valid(W) then return nil end
    local Text = Attempt(function() return W.TextWidget end)
    if Valid(Text) then pcall(function() Text.Justification = 0 end) end
    pcall(function() W:AddToViewport(1000) end)
    local Width, Height = 1920, 1080
    pcall(function()
        local Size = Cdo(PATH.layoutLib):GetViewportSize(PC)
        Width, Height = Size.X, Size.Y
    end)
    local Corner = Set.panel_corner
    local Right, Bottom = Corner:find("right", 1, true) ~= nil, Corner:find("bottom", 1, true) ~= nil
    local Upper = Corner:find("upper", 1, true) ~= nil -- a fifth of the way down, below the game's corner HUD
    local Middle = not Upper and Corner:find("-", 1, true) == nil
    pcall(function() W:SetAlignmentInViewport({ X = Right and 1 or 0, Y = Middle and 0.5 or (Bottom and 1 or 0) }) end)
    pcall(function() W:SetPositionInViewport({ X = Right and (Width - 16) or 16,
        Y = Middle and (Height / 2) or (Upper and (Height * 0.2)) or (Bottom and (Height - 16)) or 16 }, true) end)
    pcall(function() W:SetVisibility(3) end) -- HitTestInvisible: no input
    local Font = Cdo(PATH.font)
    if Font then pcall(function() W:SetFontFamily(Font) end) end
    pcall(function() W:SetFontSize(Set.panel_size) end)
    pcall(function() W:SetShadowOffset({ X = 2, Y = 2 }) end)
    pcall(function() W:SetShadowColorAndOpacity({ R = 0, G = 0, B = 0, A = 1 }) end)
    if Valid(Text) then pcall(function() Text:SetJustification(0) end) end
    Panel.widget, Panel.text, Panel.name = W, nil, NameOf(W)
    return W
end

local function PanelTick(Now, PC)
    if not (Set.panel and G.inTower and (G.role == "host" or G.role == "guest")) then
        if Panel.widget then RemovePanel() end
        return
    end
    if Now - Panel.at < 0.5 then return end
    Panel.at = Now
    local W = EnsurePanel(PC)
    if not W then return end
    local Mine, Partner
    if G.role == "host" then
        Mine = Stats.mine
        Partner = { kills = Stats.otherKills, none = true }
    else
        local Line = Stats.partner
        Mine = { kills = Stats.kills, none = true }
        Partner = Line and { kills = Line.kills or Stats.otherKills, score = Line.score, mult = Line.mult, at = Line.at }
            or { kills = Stats.otherKills, waiting = true }
    end
    local Text = Core.PanelText(Mine, Partner, Now, G.role == "host" and "Guest" or "Host", Set.coop_scoring == "none")
    if Text ~= Panel.text and pcall(function() W:SetText(FText(Text)) end) then Panel.text = Text end
end

-- The host is told when the partner goes down: a downed partner left behind breaks the Tower (RE-P046).
local function DownTick(PC, Other)
    if G.role ~= "host" or not G.inTower then
        Down.partner = 0
        return
    end
    local State = Other and Attempt(function() return tonumber(Other.DownedState) end) or 0
    if State ~= 0 and Down.partner == 0 then
        Event("your partner is down (state " .. tostring(State) .. ")")
        Notify(PC, "your partner is down: revive them before you take an elevator")
    end
    Down.partner = State or 0
end

-- Step 2: the door and the gates ----------------------------------------------------------------------
-- The classes are Blueprints, loaded on demand: each is loaded by its object path (as MegaDebug does) and
-- then watched with NotifyOnNewObject, which needs the class in memory; the instances already there are
-- found once. Every value the mod sets is put back when its setting or the session no longer wants it.

local CLASS = {
    condition = "/Game/Gameplay/Components/BPC_InteractConditionMultiplayer",
    door = "/Game/Gameplay/LevelDesign/BP_MistElevatorNode_Tower",
    enter = "/Game/Gameplay/Blueprints/BP_BiomeEnterTrigger",
    load = "/Game/Gameplay/Blueprints/BP_BiomeLoadUnloadTrigger",
    tether = "/Game/Gameplay/Blueprints/BP_BiomeTransitionTetherTrigger",
    portal = "/Game/Gameplay/Enemies/CrystalLizard/BP_TT_CrystalLizardPortal", -- the Pylioid's (0.9.3)
}
local BOX_CLASS = "/Script/Engine.BoxComponent"
local SECTION_RIDE = 2 -- E_TimelessTowerElevatorReturnMode BiomeTransition: a boss room's exit elevator (RE-P044)

local Gates = {
    seen = { condition = {}, door = {}, enter = {}, load = {}, portal = {} }, -- address -> object, from the watches
    watched = {},     -- kind -> true once watched
    changed = {},     -- "address:field" -> { object, field, original, gate } for every value the mod set
    tethers = {},     -- enter trigger address -> { actor, gate, at }
    waiting = {},     -- enter trigger address -> when its gate was first seen without a known landing
    landing = nil,    -- the section ride's destination, from the boss room's exit elevator
    landingRoom = nil,
    checked = -1e9,
}

local function ClassPath(Package)
    return Package .. "." .. Package:match("([^/]+)$") .. "_C"
end

-- A Blueprint class, loaded when it is not in memory yet; nil and why when it can't be.
local function ClassOf(Package)
    local Path = ClassPath(Package)
    local Class = Cdo(Path)
    if Class then return Class end
    local Why = nil
    for _, Asset in ipairs({ Package .. "." .. Package:match("([^/]+)$"), Path }) do
        local Ok, Err = pcall(LoadAsset, Asset)
        Class = Cdo(Path)
        if Class then return Class end
        Why = Why or (Ok and ("LoadAsset " .. Asset .. " found nothing") or tostring(Err))
    end
    return nil, Why
end

local function Note(Kind, Object)
    local Address = Attempt(function() return Object:GetAddress() end)
    if Address and not Attempt(function() return Object:GetFullName():find("Default__", 1, true) end) then
        Gates.seen[Kind][Address] = Object
    end
end

local HookGateWaits -- set below: hooks that see a gate wait on its tether trigger

-- Watches one class. Its construction callback only notes the object: it is read later, in the poll.
local function Watch(Kind)
    if Gates.watched[Kind] then return true end
    local Class, Why = ClassOf(CLASS[Kind])
    if not Class then
        Once("class:" .. Kind, CLASS[Kind] .. " could not be loaded (" .. tostring(Why) .. "); tried again at the next spawn")
        return false
    end
    local Ok, Err = pcall(NotifyOnNewObject, ClassPath(CLASS[Kind]), function(Made) Note(Kind, Made) end)
    if not Ok then
        Once("watch:" .. Kind, "NotifyOnNewObject " .. ClassPath(CLASS[Kind]) .. ": " .. tostring(Err))
        return false
    end
    Gates.watched[Kind] = true
    if Kind == "enter" and HookGateWaits then HookGateWaits() end
    for _, O in ipairs(Attempt(function() return FindAllOf(CLASS[Kind]:match("([^/]+)$") .. "_C") end) or {}) do
        Note(Kind, O)
    end
    return true
end

local function WatchAll()
    for _, Kind in ipairs({ "condition", "door", "enter", "load", "portal" }) do Watch(Kind) end
    if Gates.watched.enter and HookGateWaits then HookGateWaits() end -- a hook that failed is tried again
end

-- The watches miss the objects a streamed room brings in on some loads: in the second two-player run the
-- host's PC never saw the Tower's door, which stayed shut for co-op, while the guest's PC did. So in a session
-- one kind is also looked for by name at each gates tick (every 2 s), in turn: the door's two on both PCs,
-- the gates' triggers on the host's (0.9.2).
function Gates.Rescan()
    Gates.rescanAt = (Gates.rescanAt or 0) % 4 + 1
    local Kind = ({ "condition", "door", "enter", "load" })[Gates.rescanAt]
    if (Kind == "enter" or Kind == "load") and G.role ~= "host" then return end
    if not Gates.watched[Kind] then
        Watch(Kind)
        return
    end
    for _, O in ipairs(Attempt(function() return FindAllOf(CLASS[Kind]:match("([^/]+)$") .. "_C") end) or {}) do
        Note(Kind, O)
    end
end

-- Sets Object's Field to Value, keeping the original the first time, and says once whether it took.
local function SetKept(Object, Field, Value, What, Gate, Kind)
    local Address = Attempt(function() return Object:GetAddress() end)
    if not Address then return false end
    local Now = Attempt(function() return Object[Field] end)
    if Now == Value then return true end
    local Key = Address .. ":" .. Field
    if Gates.changed[Key] == nil then Gates.changed[Key] = { object = Object, field = Field, original = Now, gate = Gate, kind = Kind } end
    pcall(function() Object[Field] = Value end)
    local Back = Attempt(function() return Object[Field] end)
    Event(string.format("%s: %s %s -> %s%s", What, Field, tostring(Now), tostring(Value),
        Back == Value and "" or (" NOT taken, it reads " .. tostring(Back))))
    return Back == Value
end

-- Puts back every value the mod set for which Keep says no.
local function PutBack(Keep)
    for Key, C in pairs(Gates.changed) do
        if not Keep(C) then
            if Valid(C.object) then pcall(function() C.object[C.field] = C.original end) end
            Gates.changed[Key] = nil
        end
    end
end

local function Prune(List)
    for Address, O in pairs(List) do
        if not Valid(O) then List[Address] = nil end
    end
end

local function Vector(V)
    if V == nil then return nil end
    local P = Attempt(function() return { X = V.X, Y = V.Y, Z = V.Z } end)
    if not P or type(P.X) ~= "number" or type(P.Y) ~= "number" or type(P.Z) ~= "number" then return nil end
    return P
end

-- A trigger's gate ("TT", "TT2", "TT3") when it is one of the Tower's, its transition id and its config.
local function GateOf(Trigger)
    local Id = TextOf(Attempt(function() return Trigger.TransitionId end))
    local Config = Attempt(function() return Trigger.NextBiomeConfig end)
    local ConfigName = Valid(Config) and TextOf(Attempt(function() return Config:GetFName() end)) or nil
    return Core.TowerGate(Id, ConfigName), Id, ConfigName
end

-- A trigger's box: its world centre, half-extents and yaw.
local function BoxOf(Actor)
    local BoxClass = Cdo(BOX_CLASS)
    local Box = BoxClass and Attempt(function() return Actor:GetComponentByClass(BoxClass) end)
    if not Valid(Box) then return nil end
    local Rot = Attempt(function() return Box:K2_GetComponentRotation() end)
    local B = { center = Vector(Attempt(function() return Box:K2_GetComponentLocation() end)),
        extent = Vector(Attempt(function() return Box:GetScaledBoxExtent() end)),
        yaw = Rot and tonumber(Attempt(function() return Rot.Yaw end)) or 0 }
    if not (B.center and B.extent) then return nil end
    return B
end

-- The section ride's end: the boss room's exit elevator keeps its destination focus there once it has
-- selected it (RE-P049). Read on the host while the host is in a boss room: a search of the game's
-- objects, so at most every 10 s, and only until a destination away from the elevator itself is seen.
local function NoteLanding(PC, Pawn)
    local Room = Attempt(function() return tonumber(Pawn:GetCurrentRoomIndex()) end)
    if Room == nil or Room < 0 or Room == Gates.landingRoom then return end
    if Gates.landingLooked and os.clock() - Gates.landingLooked < 10 then return end
    if not Core.IsBossRoomName(RoomName(BiomeMap(PC), Room)) then return end
    Gates.landingLooked = os.clock()
    for _, E in ipairs(Attempt(function() return FindAllOf("BP_TimelessTowerElevator_C") end) or {}) do
        if Valid(E) and tonumber(Attempt(function() return E.TransitionMode end)) == SECTION_RIDE then
            local At = Vector(Attempt(function() return E.LevelGenStreamingFocus:K2_GetComponentLocation() end))
            local Here = Location(E)
            if At and Here and Core.Distance(At, Here) > 5000 then
                Gates.landing, Gates.landingRoom = At, Room
                Event("the section ride ends at " .. Fmt(At))
                return
            end
        end
    end
end

-- Where a straggler lands at a gate, in the world: two spots 2 m either side of a floor point (RE-P052).
-- A section gate's point is the section ride's end, which is on the landing floor inside the gate. The door
-- room's is the host's own safe spot, a floor spot the game trusts, kept up to date until the gate fires.
-- Without either, the bottom of the gate's box.
local function GateLanding(Gate, B, Pawn)
    local Point = nil
    if Gate == "TT" then
        Point = Vector(Attempt(function() return Pawn.SafeLocationComponent:GetSafeLocation() end))
    elseif Gates.landing and Core.Distance(Gates.landing, B.center) < 20000 then
        Point = Gates.landing
    end
    if not Point then Point = { X = B.center.X, Y = B.center.Y, Z = B.center.Z - B.extent.Z + 100 } end
    return { X = Point.X + 200, Y = Point.Y, Z = Point.Z }, { X = Point.X - 200, Y = Point.Y, Z = Point.Z }, Point
end

-- Spawns the game's tether trigger at an enter trigger and links it, as the story's co-op exits have one
-- placed (RE-P048): its two boxes are the gate's grown by gate_margin, so the host's ride, which comes up
-- from below, is in them before it reaches the gate (RE-P052).
local function SpawnGateTether(PC, Enter, Gate)
    local Class, Why = ClassOf(CLASS.tether)
    if not Class then return nil, Why end
    local B = BoxOf(Enter)
    if not B then return nil, "the gate's box could not be read" end
    local A, Z, Landing = GateLanding(Gate, B, Attempt(function() return PC.Pawn end))
    local First, Second = Core.ToLocal(B.center, B.yaw, A), Core.ToLocal(B.center, B.yaw, Z)
    local Half = math.rad(B.yaw) / 2
    local Transform = { Rotation = { X = 0, Y = 0, Z = math.sin(Half), W = math.cos(Half) }, Translation = B.center,
        Scale3D = { X = 1, Y = 1, Z = 1 } }
    local Statics = Cdo(PATH.engineStatics)
    local Ok, Actor = pcall(function() return Statics:BeginDeferredActorSpawnFromClass(PC, Class, Transform, 1, nil) end)
    if not Ok or not Valid(Actor) then return nil, "the spawn failed: " .. tostring(Actor) end
    pcall(function() Actor.TetherTeleportLocation = First end)
    pcall(function() Actor.TetherTeleportLocation2 = Second end)
    local Done, Err = pcall(function() Statics:FinishSpawningActor(Actor, Transform) end)
    if not Done then
        pcall(function() Actor:K2_DestroyActor() end)
        return nil, "finishing the spawn failed: " .. tostring(Err)
    end
    local Grown, Missing = Core.GrowBox(B.extent, Set.gate_margin), {}
    for _, Name in ipairs({ "TetherTrigger", "AllowedAreaTrigger" }) do
        local Box = Attempt(function() return Actor[Name] end)
        if Valid(Box) then
            pcall(function() Box:K2_SetRelativeLocation({ X = 0, Y = 0, Z = 0 }, false, {}, true) end)
            pcall(function() Box:SetBoxExtent(Grown, true) end)
        else
            Missing[#Missing + 1] = Name
        end
    end
    pcall(function() Actor.TetherTeleportLocation = First end) -- again, in case its BeginPlay set them
    pcall(function() Actor.TetherTeleportLocation2 = Second end)
    return Actor, nil, string.format("box %s grown to %s, landing beside %s%s", Fmt(B.extent), Fmt(Grown), Fmt(Landing),
        #Missing > 0 and (", NO component " .. table.concat(Missing, ", ")) or "")
end

local function EnsureGateTether(PC, Enter, Gate, Address)
    local Have = Gates.tethers[Address]
    if Have and StillIs(Have.actor, Have.actorName) and StillIs(Enter, Have.enterName) then return end
    if Valid(Attempt(function() return Enter.BiomeTransitionTetherTrigger end)) then return end -- one of its own
    if Gate ~= "TT" and not Gates.landing then -- wait a little for the section ride's end to be known
        Gates.waiting[Address] = Gates.waiting[Address] or os.clock()
        if os.clock() - Gates.waiting[Address] < 10 then return end
    end
    local Actor, Why, Detail = SpawnGateTether(PC, Enter, Gate)
    if not Actor then
        Once("gate:" .. Gate .. ":" .. tostring(Why), "gate " .. Gate .. ": no tether trigger: " .. tostring(Why))
        return
    end
    local Linked = pcall(function() Enter.BiomeTransitionTetherTrigger = Actor end)
        and Same(Attempt(function() return Enter.BiomeTransitionTetherTrigger end), Actor)
    if not Linked then
        pcall(function() Actor:K2_DestroyActor() end)
        Once("gate-link:" .. Gate, "gate " .. Gate .. ": the tether trigger could not be linked, so it was removed")
        return
    end
    Gates.tethers[Address] = { actor = Actor, actorName = NameOf(Actor), gate = Gate, enterName = NameOf(Enter), at = os.clock(),
        box = BoxOf(Enter), busySince = nil, released = false }
    Event("gate " .. Gate .. " (" .. Core.GATE_IDS[Gate] .. "): a tether trigger linked, " .. tostring(Detail))
end

local function Busy(Actor)
    local B = Attempt(function() return Actor.IsTetheringPlayer end)
    if type(B) ~= "boolean" then B = Attempt(function() return Actor:IsTetheringPlayer() end) end
    return B == true
end

-- A gate's wait (RE-P052): when its enter trigger fires, FinalizeBiomeTransition_Internal binds the enter
-- trigger's OnPlayerTethered to the tether trigger's broadcast and returns, if that tether trigger is busy
-- at that moment; OnPlayerTethered then carries on into the next section. Both are Blueprint functions,
-- whose hooks run after them: the first marks the gate as waiting, the second as done. Only a gate seen to
-- wait is let go: OnPlayerTethered on one that has not fired would start its section at once.
-- A hook that fails, as this game does while a Blueprint's class is still loading (SpeedrunKit R55), is tried
-- again at every spawn and every 10 s.
local GateHooks = { finalize = false, tethered = false, tried = -1e9 }
HookGateWaits = function()
    GateHooks.tried = os.clock()
    local Base = ClassPath(CLASS.enter)
    local function TetherOf(Context)
        local Enter = Attempt(function() return Context:get() end)
        local T = Gates.tethers[Attempt(function() return Enter:GetAddress() end) or ""]
        if T and StillIs(Enter, T.enterName) then return T end
        return nil
    end
    local function Try(Field, Name, Handler)
        if GateHooks[Field] then return end
        local Ok, Err = pcall(RegisterHook, Base .. ":" .. Name, Handler)
        GateHooks[Field] = Ok
        if Ok then
            Out(nil, "hook " .. Base .. ":" .. Name .. ": true")
        else
            Once("gate-hook:" .. Name .. ":" .. tostring(Err), "hook " .. Base .. ":" .. Name .. ": false (" .. tostring(Err)
                .. "); tried again every 10 s")
        end
    end
    Try("finalize", "FinalizeBiomeTransition_Internal", function(Context)
        pcall(function()
            local T = TetherOf(Context)
            -- The first call of a wait only: at the door every entry runs it again (RE-P052).
            if T and not T.released and not T.waiting and Valid(T.actor) and Busy(T.actor) then
                T.waiting, T.waitingSince = true, os.clock()
                Event("gate " .. T.gate .. ": the gate fired and waits for its tether trigger to bring the guest")
            end
        end)
    end)
    Try("tethered", "OnPlayerTethered", function(Context)
        pcall(function()
            local T = TetherOf(Context)
            if T then T.waiting = false end
        end)
    end)
end

local function ReleaseGate(T, Enter, Why)
    T.released, T.waiting = true, false
    local Ok = pcall(function() Enter:OnPlayerTethered() end)
    Event(string.format("gate %s: %s, let go%s", T.gate, Why, Ok and "" or " (OnPlayerTethered FAILED)"))
end

-- Each linked gate, on any PC that has one: the door room's landing follows the host's safe spot until the
-- gate fires; a gate that has waited gate_wait_s for its straggler (a cinematic or the hookshot holds the
-- wait, and it has no timeout, RE-P052) is let go with the enter trigger's own OnPlayerTethered, and the
-- follow moves the guest. Only a gate seen to wait is let go: one that has not fired would start its
-- section at once.
local function TendGates(Now, PC, Host)
    for Address, T in pairs(Gates.tethers) do
        local Enter = Gates.seen.enter[Address]
        local Ours = StillIs(Enter, T.enterName)
        local IsBusy = Busy(T.actor)
        if IsBusy then T.busySince = T.busySince or Now else T.busySince = nil end
        -- Done: the tether's broadcast carried the gate on (seen by OnPlayerTethered's hook, or else assumed
        -- once the tether is no longer busy).
        if T.waiting and not IsBusy and not GateHooks.tethered then T.waiting = false end
        -- Without the hook that sees the wait (0.6.4): the gate counts as waiting once this PC's player, whose
        -- entry fires it, stands in its box while its tether trigger is busy. A busy tether alone is no wait.
        if not GateHooks.finalize and IsBusy and not T.waiting and not T.released and T.box then
            local Mine = Location(Attempt(function() return PC.Pawn end))
            if Mine and Core.InBox(T.box.center, T.box.extent, T.box.yaw, Mine) then
                T.waiting, T.waitingSince = true, Now
                Event("gate " .. T.gate .. ": you are in the gate while its tether trigger is busy, taken as the gate waiting (its hook is not in)")
            end
        end
        if T.waiting and T.waitingSince and not T.released and Ours and Now - T.waitingSince >= Set.gate_wait_s then
            ReleaseGate(T, Enter, string.format("waited %.0f s for the guest", Now - T.waitingSince))
        end
        if Host and not IsBusy then
            if T.gate == "TT" and T.box then
                local A, Z = GateLanding(T.gate, T.box, Attempt(function() return PC.Pawn end))
                pcall(function() T.actor.TetherTeleportLocation = Core.ToLocal(T.box.center, T.box.yaw, A) end)
                pcall(function() T.actor.TetherTeleportLocation2 = Core.ToLocal(T.box.center, T.box.yaw, Z) end)
            end
        end
    end
end

-- Every 2 s. The door on both PCs; the gates on the host's, where the triggers act (RE-P048).
local function GatesTick(Now, PC)
    if Now - Gates.checked < 2 then return end
    Gates.checked = Now
    if Gates.watched.enter and not (GateHooks.finalize and GateHooks.tethered) and Now - GateHooks.tried >= 10 then HookGateWaits() end
    local InSession = G.role == "host" or G.role == "guest"
    for _, List in pairs(Gates.seen) do Prune(List) end
    if InSession then Gates.Rescan() end
    local Door = Set.door and InSession
    if Door then
        for _, C in pairs(Gates.seen.condition) do SetKept(C, "RequiresMultiplayer", true, "the Tower's door") end
        for _, D in pairs(Gates.seen.door) do SetKept(D, "AllowMultiplePlayers", true, "the Tower's door") end
    end
    local Host = G.role == "host"
    PutBack(function(C)
        if C.field == "RequiresMultiplayer" or C.field == "AllowMultiplePlayers" then return Door end
        if C.field == "CanBeTriggeredByClient" then return Host and Core.ClientTriggerWanted(Set.client_triggers, C.gate, C.kind) end
        return true
    end)
    for Address, T in pairs(Gates.tethers) do -- gone with its gate, or no longer wanted
        local Enter = Gates.seen.enter[Address]
        local Ours = StillIs(Enter, T.enterName) -- not another trigger at a reused address
        local Mine = StillIs(T.actor, T.actorName)
        if not Mine or not Ours or not (Host and Set.gate_tether) then
            -- A gate waiting on this tether is bound to its broadcast and has no timeout: it is let go first,
            -- or it would wait for ever. One that has not fired finds no tether when it does, and goes on at
            -- once.
            if T.waiting and not T.released and Ours then
                ReleaseGate(T, Enter, "its tether trigger goes while the gate waits")
            end
            if Ours and Same(Attempt(function() return Enter.BiomeTransitionTetherTrigger end), T.actor) then
                pcall(function() Enter.BiomeTransitionTetherTrigger = nil end)
            end
            if Mine then pcall(function() T.actor:K2_DestroyActor() end) end
            Gates.tethers[Address] = nil
        end
    end
    TendGates(Now, PC, Host) -- any role: a host who is one no more may have a gate waiting
    if not Host then return end
    local Pawn = Attempt(function() return PC.Pawn end)
    if Set.gate_tether and Valid(Pawn) and G.inTower then NoteLanding(PC, Pawn) end
    for Kind, List in pairs({ enter = Gates.seen.enter, load = Gates.seen.load }) do
        for Address, T in pairs(List) do
            local Gate = GateOf(T)
            if Gate then
                if Core.ClientTriggerWanted(Set.client_triggers, Gate, Kind) then
                    SetKept(T, "CanBeTriggeredByClient", true, "gate " .. Gate .. " " .. Kind .. " trigger", Gate, Kind)
                end
                if Kind == "enter" and Set.gate_tether then EnsureGateTether(PC, T, Gate, Address) end
            end
        end
    end
end

-- `redux_coop gates`: what this PC sees of the door and the Tower's triggers.
local function GatesStatus(Ar)
    Out(Ar, string.format("door: %s; gate tethers: %s; client triggers: %s; watched: %s", Set.door and "on" or "off",
        Set.gate_tether and "on" or "off", Set.client_triggers,
        (function() local W = {} for K in pairs(Gates.watched) do W[#W + 1] = K end table.sort(W) return table.concat(W, ", ") end)()))
    for _, C in pairs(Gates.seen.condition) do
        Out(Ar, "  the door's condition: RequiresMultiplayer " .. tostring(Attempt(function() return C.RequiresMultiplayer end)))
    end
    for _, D in pairs(Gates.seen.door) do
        Out(Ar, "  the door: AllowMultiplePlayers " .. tostring(Attempt(function() return D.AllowMultiplePlayers end)) ..
            " at " .. Fmt(Location(D)))
    end
    for Kind, List in pairs({ enter = Gates.seen.enter, load = Gates.seen.load }) do
        for Address, T in pairs(List) do
            local Gate, Id, Config = GateOf(T)
            if Gate or (Id and Id:find("^TT")) then
                local B = BoxOf(T)
                local Linked = Gates.tethers[Address]
                Out(Ar, string.format("  %s trigger %s (%s): CanBeTriggeredByClient %s, box at %s, half-extents %s, yaw %.0f%s",
                    Kind, tostring(Id), tostring(Config), tostring(Attempt(function() return T.CanBeTriggeredByClient end)),
                    B and Fmt(B.center) or "?", B and Fmt(B.extent) or "?", B and B.yaw or 0,
                    Linked and ("; tether trigger at " .. Fmt(Location(Linked.actor)) .. (Linked.waiting and ", the gate waits on it" or "")) or ""))
            end
        end
    end
    if Gates.landing then Out(Ar, "  the section ride ends at " .. Fmt(Gates.landing)) end
end

-- The co-op key (0.3.0 to 0.3.2) ----------------------------------------------------------------------
-- A host's game lets a partner connect only while its player is "in" a Chronosis (the social manager's
-- active lobby device, set from BeginInteraction to EndInteraction), puts the partner at that device and
-- gives them its client loadout (RE-P051, RE-247). The lobby screen's choices are calls on the device and do
-- nothing without one. So the key puts a fresh one 6 m ahead on the floor and uses it with its own
-- OnInteract a second later. The game then steps the player to the Chronosis's Scene_Start, about 4 m in
-- front of it, opens the lobby screen, and later plays the partner's arrival at its exit point, 2.5 m in
-- front. Its front is its own +Y (Scene_Start (-128, 376, 3), the exit (0, 250, 0)), so it is turned to
-- show that side to the player (RE-P053).
-- The EndPlay of any Chronosis clears the game's pointer to the one in use (RE-P053). So the key does
-- nothing while any Chronosis is in use (CurrentState 3 or more); then the mod's previous one can go, and
-- each press puts a fresh one, which has no "used" mark. Offline, OnInteract only starts connecting, so
-- it is called again every 2 s until the Chronosis is in use, for 20 s.

local CHRONOSIS = "/Game/Social/Gameplay/Lobby/BP_SocialLobbyDevice"
local SOCIAL = "/Script/Returnal.Default__TouristSocialManager"
local IN_USE = 3 -- ESocialLobbyDeviceState: 0 Inactive, 1 Disabled, 2 Active, 3 Interacting, 4 Entering, 5 Leaving, 6 Waiting
local REUSE_ALWAYS = 1e9 -- seconds: the used mark is cleared at every end of multiplayer (RE-P053)
local Coop = { device = nil, try = 0, last = "not used yet" }

local function DeviceState(Device)
    return Attempt(function() return tonumber(Device.CurrentState) end)
end

-- A Chronosis in use anywhere in the world, and its state; nil when none is.
local function ChronosisInUse()
    for _, D in ipairs(Attempt(function() return FindAllOf("BP_SocialLobbyDevice_C") end) or {}) do
        local State = Valid(D) and DeviceState(D) or nil
        if State and State >= IN_USE then return D, State end
    end
    return nil
end

-- Why the game would refuse a Chronosis here, from the social manager's own tests; nil when none fails
-- (or they can't be asked: OnInteract tests them again anyway).
local function CoopRefusal(PC)
    local Static = Cdo(SOCIAL)
    local M = Static and Attempt(function() return Static:GetSocialManager(PC) end)
    if not Valid(M) then return nil end
    if Attempt(function() return M:HasUnlockedMultiplayer() end) == false then
        return "multiplayer is not unlocked on this profile"
    end
    if Attempt(function() return M:InJoinableArea(false) end) == false then
        return "this is not a place a partner can join (the daily challenge, or a biome still loading)"
    end
    return nil
end

-- OnInteract, again every 2 s until the Chronosis is in use, for up to 20 s.
local function UseChronosis(PC, Device, Try, Tries)
    if Coop.try ~= Try or not StillIs(Device, Coop.deviceName) then return end
    local State = DeviceState(Device)
    if State and State >= IN_USE then
        Coop.last = "the Chronosis is in use (state " .. State .. "): host, join or invite from its lobby screen"
        Event("coop: " .. Coop.last)
        return
    end
    if Tries >= 10 then
        Coop.last = "the Chronosis did not open in 20 s: the game's own conditions do not hold (online, multiplayer unlocked, "
            .. "not hurt, not in a challenge, not the first visit to the Echoing Ruins; RE-244, RE-P053)"
        Event("coop: " .. Coop.last)
        Notify(PC, "the Chronosis did not open")
        return
    end
    pcall(function() Device:OnInteract(PC) end)
    ExecuteWithDelay(2000, function()
        ExecuteInGameThread(function() UseChronosis(PC, Device, Try, Tries + 1) end)
    end)
end

local function OpenCoop(Ar)
    local PC = G.pc
    local Pawn = Valid(PC) and Attempt(function() return PC.Pawn end) or nil
    if not Valid(Pawn) then
        Out(Ar, "coop: no character yet")
        return
    end
    if (G.role == "host" or G.role == "guest") and Valid(G.other) then
        Out(Ar, "coop: you are in co-op already, and the game keeps every Chronosis off in a co-op game (RE-244)")
        Notify(PC, "you are in co-op already")
        return
    end
    local InUse, State = ChronosisInUse()
    if InUse then
        Out(Ar, "coop: a Chronosis is in use (state " .. tostring(State) .. "); finish or close it first")
        return
    end
    local Refused = CoopRefusal(PC)
    if Refused then
        Out(Ar, "coop: " .. Refused)
        Notify(PC, Refused)
        return
    end
    local Here = Location(Pawn)
    if not Here then
        Out(Ar, "coop: your position could not be read")
        return
    end
    local Class, Why = ClassOf(CHRONOSIS)
    if not Class then
        Out(Ar, "coop: the Chronosis could not be loaded: " .. tostring(Why))
        return
    end
    -- No Chronosis is in use, so the mod's previous one can go without breaking a join (RE-P053).
    if StillIs(Coop.device, Coop.deviceName) then pcall(function() Coop.device:K2_DestroyActor() end) end
    Coop.device, Coop.deviceName = nil, nil
    local Rot = Attempt(function() return Pawn:K2_GetActorRotation() end)
    local Yaw = Rot and tonumber(Attempt(function() return Rot.Yaw end)) or 0
    local Feet = Attempt(function() return tonumber(Pawn.CapsuleComponent:GetScaledCapsuleHalfHeight()) end) or 90
    local Spot = Core.SpotAhead(Here, Yaw, 600, Feet)
    local Transform = { Rotation = Core.YawQuat(Yaw + 90), Translation = Spot, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local Statics = Cdo(PATH.engineStatics)
    local Ok, Device = pcall(function() return Statics:BeginDeferredActorSpawnFromClass(PC, Class, Transform, 1, nil) end)
    if not Ok or not Valid(Device) then
        Out(Ar, "coop: the Chronosis could not be spawned: " .. tostring(Device))
        return
    end
    pcall(function() Device.ReuseGracePeriod = REUSE_ALWAYS end)
    local Done, Err = pcall(function() Statics:FinishSpawningActor(Device, Transform) end)
    if not Done or not Valid(Device) then
        -- Not destroyed by the mod: one that should not be here destroys itself at begin play (RE-P053).
        Out(Ar, "coop: the Chronosis did not stay (" .. tostring(Err or "it removed itself") .. ")")
        return
    end
    Coop.device, Coop.deviceName = Device, NameOf(Device)
    Coop.try = Coop.try + 1
    Coop.last = "a Chronosis put at " .. Fmt(Spot)
    Event("coop: " .. Coop.last .. ", used in a second")
    Out(Ar, "coop: a Chronosis is in front of you; its lobby screen opens in a second")
    local Try = Coop.try
    ExecuteWithDelay(1000, function()
        ExecuteInGameThread(function() UseChronosis(PC, Device, Try, 0) end)
    end)
end

-- The partner's loadout kept (0.3.1, host) ----------------------------------------------------------------
-- A partner who comes back is a new character with the Chronosis's client loadout: maximum health 3,
-- proficiency 0, one consumable slot (RE-P053). The host's PC keeps, per partner name, the partner's
-- maximum health, proficiency level and modifiers (artifacts, parasites, malfunctions: each name as the
-- inventory's own added and removed handlers report it), and gives them back 2 s after the same partner's
-- new character appears. Every call is one RE-P053 found writing no flag and no statistic. Two trophies
-- are steered around: proficiency comes back at most one level under the maximum (OnRep_Level reports
-- MaxProficiency), and at most four parasites (a count of exactly 5 reports MaxParasites). Since 0.8.0 also
-- the consumables and the obolites, since 0.9.0 the gun (below).

local MAX_PARASITES = 4
local Keep = { snaps = {}, current = nil, last = "nothing kept yet" }
local KEEP_SETTLE_SECONDS = 3 -- after a new character, the game's own giving of its loadout is not counted

local function PlayerNameOf(Pawn)
    local PS = Attempt(function() return Pawn.PlayerState end)
    if not Valid(PS) then return nil end
    local Name = TextOf(Attempt(function() return PS:GetPlayerName() end))
    if Name == nil or Name == "" then return nil end
    return Name
end

local function MaxHealthOf(Pawn)
    local V = Attempt(function() return tonumber(Pawn.HealthComponent.MaxHealth) end)
    if V == nil then V = Attempt(function() return tonumber(Pawn.HealthComponent:GetMaxHealth()) end) end
    return V
end

-- The partner's consumables and obolites (0.8.0) ------------------------------------------------------------
-- RE-P060. A consumable is one Server_CollectItem(PickupClass, ItemClass, nil) per item, the pickup class
-- read from the item's HMQInventoryItemComponent.SpawnerClass, given in rising pocket order. The obolites
-- are AddMoney, once the partner's save data has reached the host, since it overwrites the keys when it
-- comes. Neither writes a statistic, a flag, an unlock or a trophy on either PC.
-- The gun (0.9.0, RE-P060 1d). Not by the game's own restore, SerializeWeaponData(Data, false): its struct
-- holds the traits in a list, and UE4SS 4.0.0 turns a Lua table into a list inside a struct wrongly (the list
-- stays empty and the Lua stack is left one value short, so the call crashes or runs as a save; fixed after
-- 4.0.0, in 8a586eae30). Instead, by the developers' own weapon spawner, BPC_DebugWeaponSpawner, with plain
-- values: on the game state, Clear(), AddTrait(Type, Level, Slot) for each kept trait, then the partner's
-- CollectWeaponClass(Class, true). The next gun that sets itself up takes exactly the listed traits and
-- rolls none, through FindTraits, which also fills the stat blocks the guest's PC takes. The class give runs
-- no collect code, so no trait is registered in the partner's data. Then the level is written back
-- (WeaponProficiencyLevel, OnRep_WeaponProficiencyLevel, marked dirty for replication), TraitsFound is set so
-- a second set-up can't roll on top, and a locked trait above level 1, which the list can't hold, goes on
-- with the gun's own GiveTrait. The three stat blocks come through the game's stat block tweakables, switched
-- on just for the give. All of it in one game-thread call, so no other gun sets itself up in between, and the
-- list is cleared and the override put back whatever happens. The gun is read from its reflected fields
-- every 2 s: class, WeaponProficiencyLevel, TraitsRuntime (RE-073's member names, as SpeedrunKit reads them
-- in game) and ReplicatedStatBlockLevels.

local ITEM_COMPONENT = "/Script/HMQGameEx.HMQInventoryItemComponent"
local POCKETS_COMPONENT = "/Script/Returnal.PocketsComponent"
local GUN_SPAWNER = "/Game/Gameplay/PlayerWeapons/BPC_DebugWeaponSpawner"
local TWEAK_CDO = "/Script/Returnal.Default__HMQTweakableBlueprintLibrary"
local PUSH_CDO = "/Script/Engine.Default__NetPushModelHelpers"
local STAT_OVERRIDE = "tourist__weapons__stat_blocks__override_stat_blocks"
local STAT_VALUE = "tourist__weapons__stat_blocks__stat_block_value_"
local LEVEL_REP_INDEX = 22 -- WeaponProficiencyLevel's replication index, as the Blueprint marks it (RE-P060 1d)
-- The member names of a TraitsRuntime entry (RE-073), as SpeedrunKit reads them in game.
local TRAIT_FIELDS = {
    type = "TraitType_7_998D77C74288F868908BB094AC1CCB1A",
    slot = "Slot_15_DB6BB1F34B25472F20A608947CA61696",
    level = "Level_10_D9E7A39B447E7DE780005CACAD5C037A",
    goal = "UnlockGoal_36_4F22F7454D7CC9107555F6888A15AFDB",
}

local function ShortClassName(Class)
    local Name = Attempt(function() return Class:GetFName():ToString() end) or NameOf(Class) or "?"
    return (Name:gsub("^.*[%./]", ""):gsub("_C$", ""))
end

-- The gun in a character's hand as plain data, { class, className, level, traits = { { type, slot, level,
-- goal } }, blocks = { levels } }, or nil and why. All reflected fields: no struct passes through UE4SS.
local function ReadGun(Pawn)
    local Gun = Attempt(function() return Pawn.CurrentGun end)
    if not Valid(Gun) then return nil, "no gun in hand" end
    local Class = Attempt(function() return Gun:GetClass() end)
    local Level = Attempt(function() return tonumber(Gun.WeaponProficiencyLevel) end)
    if not (Valid(Class) and Level) then return nil, "its class or level can't be read" end
    local Traits = {}
    local Ok, Err = pcall(function()
        local A = Gun.TraitsRuntime
        for i = 1, A:GetArrayNum() do
            local E = A[i]
            local T = { type = tonumber(E[TRAIT_FIELDS.type]), slot = tonumber(E[TRAIT_FIELDS.slot]),
                level = tonumber(E[TRAIT_FIELDS.level]), goal = tonumber(E[TRAIT_FIELDS.goal]) or 0 }
            if not (T.type and T.slot and T.level) then error("trait " .. i .. " has no type, slot or level") end
            Traits[i] = T
        end
    end)
    if not Ok then return nil, "its traits can't be read: " .. tostring(Err) end
    local Blocks = {}
    pcall(function()
        local A = Gun.ReplicatedStatBlockLevels
        for i = 1, A:GetArrayNum() do Blocks[i] = tonumber(A[i]) end
    end)
    return { class = Class, classPath = NameOf(Class), className = ShortClassName(Class), level = Level, traits = Traits, blocks = Blocks }
end

-- The developers' weapon spawner on the game state: the one there, or one added (RE-P060 1d).
local function GunSpawner(Other)
    local Class, Why = ClassOf(GUN_SPAWNER)
    if not Class then return nil, "its class can't be loaded: " .. tostring(Why) end
    local GameState = Attempt(function() return Cdo(PATH.engineStatics):GetGameState(Other) end)
    if not Valid(GameState) then return nil, "no game state" end
    local Spawner = Attempt(function() return GameState:GetComponentByClass(Class) end)
    if Valid(Spawner) then return Spawner end
    local Helpers = Cdo(PATH.helpers)
    local Added = Helpers and Attempt(function() return Helpers:AddInstanceComponentFromClass(Class, GameState) end)
    if Valid(Added) then return Added end
    Spawner = Attempt(function() return GameState:GetComponentByClass(Class) end)
    if Valid(Spawner) then return Spawner end
    return nil, "it couldn't be added to the game state"
end

-- The kept gun into the partner's hand; the text says how it went.
local function GiveGun(Other, Kept)
    local List, Later = Core.GunPlan(Kept.traits)
    if #List == 0 and #Later == 0 then
        -- An empty list lets the game roll fresh traits: a gun without traits isn't given.
        return "NOT given back (a gun without traits would roll fresh ones)"
    end
    if #List == 0 then
        return "NOT given back (only locked traits above level 1, which the spawner's list can't hold)"
    end
    local Spawner, Why = GunSpawner(Other)
    if not Spawner then return "NOT given back (the weapon spawner: " .. Why .. ")" end
    local Tweak, Blocks = Cdo(TWEAK_CDO), Core.BlockValues(Kept.blocks)
    local OverrideWas = nil
    if Tweak and Blocks then
        OverrideWas = Attempt(function() return Tweak:GetTweakableValueBool(FName(STAT_OVERRIDE), false, {}) end)
    end
    local Ok, Err = pcall(function()
        Spawner:Clear()
        for _, T in ipairs(List) do Spawner:AddTrait(T.type, T.level, T.slot) end
        if Tweak and Blocks then
            for i = 1, Core.STAT_BLOCKS do Tweak:SetTweakableValueInt(FName(STAT_VALUE .. i), Blocks[i], {}) end
            Tweak:SetTweakableValueBool(FName(STAT_OVERRIDE), true, {})
        end
        Other:CollectWeaponClass(Kept.class, true)
    end)
    -- Whatever happened: the list empty and the override as it was, so no other gun takes them.
    pcall(function() Spawner:Clear() end)
    if Tweak and Blocks then pcall(function() Tweak:SetTweakableValueBool(FName(STAT_OVERRIDE), OverrideWas == true, {}) end) end
    if not Ok then return "NOT given back (" .. tostring(Err) .. ")" end
    local Gun = Attempt(function() return Other.CurrentGun end)
    local GunClass = Valid(Gun) and NameOf(Attempt(function() return Gun:GetClass() end)) or nil
    if GunClass == nil or GunClass ~= Kept.classPath then
        return "NOT given back (the partner holds " .. tostring(GunClass) .. " after the give)"
    end
    pcall(function() Gun.WeaponProficiencyLevel = Kept.level end)
    pcall(function() Gun:OnRep_WeaponProficiencyLevel() end)
    local Push = Cdo(PUSH_CDO)
    if Push then pcall(function() Push:MarkPropertyDirtyFromRepIndex(Gun, LEVEL_REP_INDEX, FName("WeaponProficiencyLevel")) end) end
    pcall(function() Gun.TraitsFound = true end)
    local Failed = 0
    for _, T in ipairs(Later) do
        if not pcall(function() Gun:GiveTrait(T.type, T.level, T.slot, true, Other) end) then Failed = Failed + 1 end
    end
    local Level = Attempt(function() return tonumber(Gun.WeaponProficiencyLevel) end)
    local Count = Attempt(function() return tonumber(Gun.TraitsRuntime:GetArrayNum()) end)
    return string.format("%s, level %s of %d, %s of %d traits%s%s", Kept.className, tostring(Level), Kept.level, tostring(Count),
        #Kept.traits, Blocks and (", stat blocks " .. table.concat(Blocks, "/")) or "",
        Failed > 0 and (" (" .. Failed .. " locked traits NOT given)") or "")
end

local function PocketsOf(Pawn)
    local P = Attempt(function() return Pawn.PocketsComponent end)
    if Valid(P) then return P end
    local Class = Cdo(POCKETS_COMPONENT)
    P = Class and Attempt(function() return Pawn:GetComponentByClass(Class) end) or nil
    return Valid(P) and P or nil
end

-- The partner's pockets as plain data, { pockets = n, stacks = { { index, item, pickup, count, key, name } },
-- unread = { names } }, or nil and why. A pocket whose item or pickup class can't be read is left out and
-- named in unread; one whose count can't be read fails the whole read.
local function ReadPockets(Pawn)
    local P = PocketsOf(Pawn)
    if not P then return nil, "no pockets component" end
    local N = Attempt(function() return tonumber(P:GetPocketCount()) end)
    if not N then return nil, "GetPocketCount failed" end
    local ItemClass = Cdo(ITEM_COMPONENT)
    local Stacks, Unread = {}, {}
    for i = 0, N - 1 do
        local Count = Attempt(function() return tonumber(P:GetPocketItemStackCount(i)) end)
        if Count == nil then return nil, "pocket " .. i .. ": no count" end
        if Count > 0 then
            local Comp = Attempt(function() return P:GetPocketItem(i) end)
            local Item = Valid(Comp) and Attempt(function() return Comp:GetOwner() end) or nil
            local Class = Valid(Item) and Attempt(function() return Item:GetClass() end) or nil
            local Inv = (Valid(Item) and ItemClass) and Attempt(function() return Item:GetComponentByClass(ItemClass) end) or nil
            local Pickup = nil
            if Valid(Inv) then
                Pickup = Attempt(function() return Inv.SpawnerClass end)
                if not Valid(Pickup) then Pickup = Attempt(function() return Inv:GetSpawnerClass() end) end
            end
            if Valid(Class) and Valid(Pickup) then
                Stacks[#Stacks + 1] = { index = i, item = Class, pickup = Pickup, count = Count,
                    key = NameOf(Class) or ShortClassName(Class), name = ShortClassName(Class) }
            else
                Unread[#Unread + 1] = (Valid(Class) and ShortClassName(Class) or "an item") .. " in pocket " .. i
            end
        end
    end
    return { pockets = N, stacks = Stacks, unread = Unread }
end

local function ItemCount(Pockets)
    local N = 0
    for _, St in ipairs(Pockets and Pockets.stacks or {}) do N = N + St.count end
    return N
end

-- The obolites a character holds (key type Currency), or nil.
local function MoneyOf(Pawn)
    local Inv = Attempt(function() return Pawn.Inventory end)
    if not Valid(Inv) then return nil end
    local V = Attempt(function() return tonumber(Inv:GetKeyAmount(Core.CURRENCY)) end)
    if V == nil then V = Attempt(function() return tonumber(Inv.Keys[Core.CURRENCY + 1]) end) end
    return V
end

-- The partner's save data has reached the host: its unlocked items are in (RE-P060).
local function SaveDataIn(Pawn)
    local N = Attempt(function() return tonumber(Pawn.Inventory.SaveData.UnlockedItems:GetArrayNum()) end)
    return N ~= nil and N > 0
end

-- The kept consumables into the partner's pockets, in rising pocket order; the text says how it went.
local function GivePockets(Other, Kept)
    local P = PocketsOf(Other)
    local Count = P and Attempt(function() return tonumber(P:GetPocketCount()) end) or nil
    if not Count then return "NOT given back (the new character's pockets can't be read)" end
    local Selected = Attempt(function() return tonumber(P.PocketIndex) end)
    local Plan, Left = Core.PocketPlan(Kept.stacks, Count)
    local Given, Failed = 0, nil
    for _, St in ipairs(Plan) do
        for _ = 1, St.count do
            local Ok, Err = pcall(function() Other.Inventory:Server_CollectItem(St.pickup, St.item, nil) end)
            if not Ok then
                Failed = St.name .. ": " .. tostring(Err)
                break
            end
            Given = Given + 1
        end
        if Failed then break end
    end
    local LeftOut = {}
    for _, St in ipairs(Left) do LeftOut[#LeftOut + 1] = St.name .. " x" .. St.count end
    return string.format("%d of %d items into %d pockets%s%s%s", Given, ItemCount(Kept), Count,
        #LeftOut > 0 and (" (no pocket left for: " .. table.concat(LeftOut, ", ") .. ")") or "",
        Failed and (" (stopped at " .. Failed .. ")") or "",
        (Selected ~= nil and Selected ~= 0) and (" (the selected pocket was " .. Selected .. ", not 0: the order may differ)") or "")
end

-- The kept obolites, once the partner's save data is in (it overwrites the keys when it comes), or after
-- SAVE_DATA_WAIT_SECONDS anyway. Checked every 2 s by KeepTick.
local function MoneyTick(Now)
    local Due = Keep.money
    if not Due then return end
    if not StillIs(Due.pawnObj, Due.pawnName) then
        Keep.money = nil
        Event("loadout: " .. Due.name .. "'s obolites NOT given back: their character went first")
        return
    end
    local In = SaveDataIn(Due.pawnObj)
    if not In and Now - Due.since < Core.SAVE_DATA_WAIT_SECONDS then return end
    Keep.money = nil
    local Had = MoneyOf(Due.pawnObj)
    local N = Core.MoneyToGive(Due.amount, Had)
    if N <= 0 then
        Event(string.format("loadout: %s's obolites: nothing to add (kept %d, has %s)", Due.name, Due.amount, tostring(Had)))
        return
    end
    local Ok, Err = pcall(function() Due.pawnObj.Inventory:AddMoney(N) end)
    Event(string.format("loadout: %s's obolites %s: %d added (kept %d, had %s)%s", Due.name, Ok and "back" or "NOT given back", N,
        Due.amount, tostring(Had), not Ok and (" (" .. tostring(Err) .. ")")
            or (In and "" or " (their save data hadn't come in 30 s; if it comes now, it may take them again)")))
end

-- A modifier added to or removed from a character's inventory: counted for the partner on the host.
local function NoteModifier(Context, NameParam, Delta)
    if not (Set.keep_loadout and G.role == "host" and Keep.current) then return end
    -- Only the character the snapshot follows: a new character is counted once KeepTick has taken it in.
    local S = Keep.snaps[Keep.current]
    if not (S and StillIs(S.pawnObj, S.pawnName)) then return end
    local Owner = Attempt(function() return Context:get():GetOwner() end)
    if not Same(Owner, S.pawnObj) then return end
    local Name = TextOf(NameParam)
    if not Name then return end
    local N = (S.mods[Name] or 0) + Delta
    S.mods[Name] = N > 0 and N or nil
end

local function GiveBack(Other, S, Name, Now)
    local Old, Given, Skipped, Parasites = S.mods, 0, {}, 0
    S.mods = {} -- the inventory's handlers count the given-back ones in again
    local Statics = Cdo(PATH.statics)
    for Mod, Count in pairs(Old) do
        local Parasite = Statics and Attempt(function() return Statics:IsParasite(FName(Mod)) end)
        for _ = 1, Count do
            if Parasite == nil then
                Skipped[#Skipped + 1] = Mod .. " (not known whether a parasite)"
                break
            elseif Parasite == true and Parasites >= MAX_PARASITES then
                Skipped[#Skipped + 1] = Mod .. " (a fifth parasite reports a trophy)"
                break
            end
            if pcall(function() Other.Inventory:ServerCollectArtefact(FName(Mod)) end) then
                Given = Given + 1
                if Parasite == true then Parasites = Parasites + 1 end
            else
                Skipped[#Skipped + 1] = Mod .. " (the call failed)"
                break
            end
        end
    end
    local Health = S.maxHealth and pcall(function() Other.HealthComponent:SetMaxHealth(S.maxHealth) end)
    local LevelText = "not kept"
    if S.level and S.level > 0 then
        local Max = Attempt(function() return tonumber(Other.ProficiencyComponent:GetMaxLevel()) end)
        local Level = Max and math.min(S.level, Max - 1) or nil
        if Level and Level > 0 and pcall(function() Other.ProficiencyComponent:SetLevel(Level) end) then
            LevelText = tostring(Level) .. (Level < S.level and (" (it was " .. S.level .. "; the maximum would report a trophy)") or "")
        else
            LevelText = "NOT given back" .. (Max == nil and " (its maximum could not be read)" or "")
        end
    end
    -- RE-P060's order: the modifiers first (they can add pockets), then the gun, then the consumables.
    local GunText = "none kept"
    if not Set.keep_weapon then
        GunText = "left out (keep_weapon off)"
    elseif S.gun then
        GunText = GiveGun(Other, S.gun)
    end
    local Pockets = S.pockets
    local PocketText = "none kept"
    if Pockets and #Pockets.stacks > 0 then
        PocketText = ItemCount(Pockets) .. " in 1 s"
        local Pawn, PawnName = Other, NameOf(Other)
        ExecuteWithDelay(1000, function()
            ExecuteInGameThread(function()
                if not StillIs(Pawn, PawnName) then
                    Event("loadout: " .. Name .. "'s consumables NOT given back: their character went first")
                    return
                end
                Event("loadout: " .. Name .. "'s consumables back: " .. GivePockets(Pawn, Pockets))
            end)
        end)
    elseif Pockets then
        PocketText = "none in their pockets"
    end
    local MoneyText = "none kept"
    if S.money and S.money > 0 then
        Keep.money = { name = Name, pawnObj = Other, pawnName = NameOf(Other), amount = S.money, since = Now }
        MoneyText = S.money .. " when their save data is in"
    end
    Keep.last = string.format("%s back: %d modifiers%s, maximum health %s, proficiency %s, gun %s, consumables %s, obolites %s",
        Name, Given, #Skipped > 0 and (" (left out: " .. table.concat(Skipped, ", ") .. ")") or "",
        Health and tostring(S.maxHealth) or "NOT given back", LevelText, GunText, PocketText, MoneyText)
    Event("loadout: " .. Keep.last)
end

local function AddressOf(Object)
    if not Valid(Object) then return nil end
    return Attempt(function() return Object:GetAddress() end)
end

-- The objects a snapshot follows: the partner's character and controller, and this PC's own character.
local function Rebase(S, Other, ControllerObj, Pawn)
    S.pawnObj, S.controllerObj, S.hostObj = Other, ControllerObj, Pawn
    S.pawn, S.controller, S.host = AddressOf(Other), AddressOf(ControllerObj), AddressOf(Pawn)
    S.pawnName, S.controllerName, S.hostName = NameOf(Other), NameOf(ControllerObj), NameOf(Pawn)
    S.left, S.changed, S.newWorld, S.arrivedAt = false, false, false, nil
end

-- Every 2 s on the host: keep the partner's numbers, and tell a rejoin from a new character on the same
-- connection. An object's address comes back after a garbage collection, so the signs are the old objects
-- going, looked for every 2 s, partner or not (an address that differs counts too): the partner's
-- controller gone means they left the session; their character gone, a new one; this PC's own character
-- gone, a new world (a new cycle or a reload).
-- * a rejoin (left, the same world): the kept loadout is given back 2 s after the new character appears;
-- * a new character on the same connection (a respawn or a level load): nothing is given back;
-- * a new world: the game's own loadout stands, and what was counted goes with the old cycle.
-- After any new character the counting waits KEEP_SETTLE_SECONDS, so the game giving that character its
-- loadout is not counted on top.
local function KeepTick(Now, Pawn, Other)
    local Present = Set.keep_loadout and G.role == "host" and Valid(Other) and Valid(Pawn)
    if not Present then Keep.current = nil end
    if Now - (Keep.checked or -1e9) < 2 then return end
    Keep.checked = Now
    for Name, S in pairs(Keep.snaps) do
        if not S.left and S.controllerObj ~= nil and not StillIs(S.controllerObj, S.controllerName) then
            S.left = true
            Out(nil, "loadout: " .. Name .. " left the session; their next character gets the kept loadout back")
        end
        if not S.changed and S.pawnObj ~= nil and not StillIs(S.pawnObj, S.pawnName) then S.changed = true end
        if not S.newWorld and S.hostObj ~= nil and not StillIs(S.hostObj, S.hostName) then S.newWorld = true end
    end
    MoneyTick(Now)
    if not Present then return end
    local Name = PlayerNameOf(Other)
    local ControllerObj = Attempt(function() return Other.Controller end)
    local Address, Controller, Mine = AddressOf(Other), AddressOf(ControllerObj), AddressOf(Pawn)
    if not (Name and Address and Controller and Mine) then return end
    local S = Keep.snaps[Name]
    if S then
        S.left = S.left or Controller ~= S.controller or NameOf(ControllerObj) ~= S.controllerName
        S.newWorld = S.newWorld or Mine ~= S.host or NameOf(Pawn) ~= S.hostName
        S.changed = S.changed or S.left or Address ~= S.pawn or NameOf(Other) ~= S.pawnName
    end
    if S and S.changed then
        if S.left and not S.newWorld then
            Keep.current = nil -- not counted until given back
            S.arrivedAt = S.arrivedAt or Now
            if Now - S.arrivedAt < 2 then return end
            Rebase(S, Other, ControllerObj, Pawn)
            Keep.current = Name
            GiveBack(Other, S, Name, Now)
            return
        end
        if S.newWorld then S.mods = {} end
        Keep.last = Name .. " has a new character " .. (S.newWorld
            and "in a new world (a new cycle or a reload): the game's loadout stands, the count starts again"
            or "on the same connection (a respawn or a level load): nothing given back")
        Event("loadout: " .. Keep.last)
        Rebase(S, Other, ControllerObj, Pawn)
        S.settle = Now + KEEP_SETTLE_SECONDS
    end
    if not S then
        S = { mods = {} }
        Keep.snaps[Name] = S
        Rebase(S, Other, ControllerObj, Pawn)
    end
    if S.settle and Now < S.settle then
        Keep.current = nil
        return
    end
    S.settle = nil
    S.maxHealth = MaxHealthOf(Other) or S.maxHealth
    S.level = Attempt(function() return tonumber(Other.ProficiencyComponent:GetLevel()) end) or S.level
    if Set.keep_weapon then
        local Kept, GunWhy = ReadGun(Other)
        if Kept then
            S.gun = Kept
        elseif GunWhy ~= "no gun in hand" then
            Once("gun-read:" .. tostring(GunWhy):sub(1, 60), "loadout: the partner's gun can't be kept: " .. tostring(GunWhy))
        end
    end
    local Pockets, Why = ReadPockets(Other)
    if Pockets then
        S.pockets = Pockets
        if #Pockets.unread > 0 then
            local Names = table.concat(Pockets.unread, ", ")
            Once("pockets-unread:" .. Names:sub(1, 80), "loadout: can't keep " .. Names .. " (no pickup class read): not given back after a rejoin")
        end
    else
        Once("pockets-read:" .. tostring(Why):sub(1, 60), "loadout: the partner's consumables can't be kept: " .. tostring(Why))
    end
    S.money = MoneyOf(Other) or S.money
    Keep.current = Name
end

-- Riding together (0.5.0) ---------------------------------------------------------------------------------
-- A Tower elevator's ride runs only on the PC that runs it, for one pawn, and has no network leg. None of
-- its Blueprint's 108 functions tests authority, local control or co-op (RE-P049, RE-P055). So the guest's
-- PC can ride its own copy of the elevator the host's ride starts from: ExecuteRoute(Controller, Pawn)
-- moves the guest's own pawn, which the server takes as the client's position (RE-P050). It tests only
-- that its destination actor exists, which needs the destination room loaded on that PC, so
-- IsDestinationLoaded() is waited for first, up to 3 s. The copy is matched by its ElevatorRoomIndex,
-- the nearest one to the host where a room has two (only TT_Reward_10 does).
-- A section elevator also gets MarkPhaseAsComplete(), which only Interact calls otherwise. The ride pays
-- nothing (the reward's payout runs from Interact only), and the start elevator's Tower begin on the
-- guest's PC is met by the leaderboard guard below.
-- The host's PC holds its ride's two ends (TouristGameplayStatics:ModifyRoomActiveCountAtLocation), as
-- the base ride holds a room, since the guest's PC can only load what the host's has loaded (RE-095,
-- RE-P049). They are let go once the guest stands in the host's arrival room, after 30 s, or are dropped
-- with the section at a biome change.

local Ride = { hostRiding = false, hostFrom = nil, hostFromPos = nil, pending = nil, done = 0, missed = 0, held = false,
    heldTried = nil, myRiding = false, myRideSince = nil, myFrom = nil, myFromPos = nil, holds = {}, holdBiome = nil,
    last = "nothing yet" }


local function ModeOf(Pawn)
    return Attempt(function() return tonumber(Pawn.CharacterMovement.MovementMode) end)
end

local function RoomOf(Pawn)
    return Attempt(function() return tonumber(Pawn:GetCurrentRoomIndex()) end)
end
local function GuestNow(Pawn)
    return { room = RoomOf(Pawn), mode = ModeOf(Pawn), downed = Attempt(function() return tonumber(Pawn.DownedState) end) }
end

-- This PC's copies of a room's elevators, nearest to Pos first. A search of the game's objects, made once
-- per ride.
local function ElevatorsIn(Room, Pos)
    local List = {}
    for _, E in ipairs(Attempt(function() return FindAllOf("BP_TimelessTowerElevator_C") end) or {}) do
        if Valid(E) and tonumber(Attempt(function() return E.ElevatorRoomIndex end)) == Room then
            List[#List + 1] = { e = E, d = (Pos and Core.Distance(Location(E), Pos)) or 1e12 }
        end
    end
    table.sort(List, function(A, B) return A.d < B.d end)
    return List
end

local function RideNote(Text)
    Ride.last = Text
    Event("ride: " .. Text)
end

-- Tower elevators and the guest's own press (0.9.1, RE-P066) ----------------------------------------------------
-- A guest's press on a Tower elevator runs the whole ride on the host's PC for the guest's pawn, and leaves the
-- host's copy at state 2, LOADING: the ride takes its destination off the streamer but keeps DestinationSelected,
-- and only a room change would reset that. So:
-- * the guest's PC switches each Tower elevator copy's prompt off on that PC only, every 2 s in the Tower
--   (Interactable:SetLocalInteractionsEnabled(false); nothing is sent, and the copy still rides along);
-- * the host's PC takes a ride on an elevator of its room while the host isn't riding for the guest's, and once
--   it is over restarts that elevator with its own StartFast(), as a player entering its room does. The host
--   gets a notice. `redux_coop lift` restarts the room's elevators by hand.
local Lifts = { off = {}, bosses = {}, checked = -1e9, near = {}, nearRoom = nil, nearAt = -1e9, watch = {}, restarted = 0, last = "nothing yet",
    states = { [0] = "None", [1] = "Combat", [2] = "Loading", [3] = "Loaded", [4] = "NoDestination" } }

function Lifts.StateOf(E) return Attempt(function() return tonumber(E.State) end) end
function Lifts.Riding(E) return Valid(Attempt(function() return E.RoutePlayer end)) end

function Lifts.Restart(E, Why)
    local Before = Lifts.StateOf(E)
    local Ok, Err = pcall(function() E:StartFast() end)
    if Ok then Lifts.restarted = Lifts.restarted + 1 end
    Lifts.last = string.format("room %s elevator %s (state %s, %s): %s%s", tostring(Attempt(function() return E.ElevatorRoomIndex end)),
        Ok and "restarted" or "NOT restarted", tostring(Before), Lifts.states[Before] or "?", Why, Ok and "" or (": " .. tostring(Err)))
    Event("lift: " .. Lifts.last)
    return Ok
end

-- The guest's PC: no Tower elevator prompts while a guest in the Tower; given back after.
function Lifts.GuestTick(Now)
    if Now - Lifts.checked < 2 then return end
    Lifts.checked = Now
    if not (G.role == "guest" and G.inTower) then
        for Name, E in pairs(Lifts.off) do
            if StillIs(E, Name) then pcall(function() E.Interactable:SetLocalInteractionsEnabled(true) end) end
            Lifts.off[Name] = nil
        end
        return
    end
    Lifts.GuestCleanup(Now)
    Lifts.BossTick(Now)
    for _, E in ipairs(Attempt(function() return FindAllOf("BP_TimelessTowerElevator_C") end) or {}) do
        local Name = Valid(E) and NameOf(E) or nil
        local I = Name and Attempt(function() return E.Interactable end) or nil
        if Valid(I) and pcall(function() I:SetLocalInteractionsEnabled(false) end) then
            Lifts.off[Name] = E
        elseif Name then
            Once("lift-off", "lift: an elevator's prompt can't be switched off on this PC (no Interactable, or the call failed): the guest can still press it")
        end
    end
end

-- The Pylioid's portal on the guest's PC (0.9.3, RE-P067): each PC has its own, and the guest's runs an
-- instant transition for the guest on his PC, which the follow's moves can cut short, leaving his screen black
-- and the ride's hold on him. So the guest's PC removes its own portals as they appear: the host's portal
-- carries the host, and the follow brings the guest, as after any of the host's rides.
function Lifts.PortalTick()
    if not (G.role == "guest" and G.inTower) then return end
    for Address, O in pairs(Gates.seen.portal) do
        Gates.seen.portal[Address] = nil
        if Valid(O) and pcall(function() O:K2_DestroyActor() end) then
            Lifts.portals = (Lifts.portals or 0) + 1
            Event("lift: a Pylioid portal removed on this PC: the host's carries the host, and the follow brings you")
        end
    end
end

-- The guest's PC, every 2 s in the Tower: portals the watch missed, and a black screen or hold left behind.
function Lifts.GuestCleanup(Now)
    for _, O in ipairs(Attempt(function() return FindAllOf("BP_TT_CrystalLizardPortal_C") end) or {}) do
        local Address = Attempt(function() return O:GetAddress() end)
        if Address then Gates.seen.portal[Address] = O end
    end
    Lifts.PortalTick()
    local PC = G.pc
    if not Valid(PC) then return end
    local Held = Attempt(function() return tonumber(PC.Pawn.ControlFlags) end) == 8 or Attempt(function() return PC.Pawn.bCinematicMode end) == true
    Fade.heldAt = Held and (Fade.heldAt or Now) or nil
    local Since = Fade.screenAt
    if Fade.heldAt and (not Since or Fade.heldAt < Since) then Since = Fade.heldAt end
    if not Core.ScreenStuck(Since, Now, Fade.Busy()) then return end
    local Ok, How = FadeIn(PC, Fade.screenAt ~= nil)
    local Released = Fade.Unhold(PC)
    Fade.heldAt = nil
    Event(string.format("black screen or hold for %d s with no ride or transition running: lifted (%s%s)", math.floor(Now - Since),
        Ok and tostring(How) or ("fade FAILED: " .. tostring(How)), Released and ("; " .. Released) or ""))
end

-- Algos on the guest's PC (0.9.4, RE-P068): every PC hides the boss at its begin play, and only its intro, which
-- plays for whoever walks through the room's trigger, or the host's behaviour tree shows it. The guest, moved in
-- by the follow, gets neither, so his PC shows its copy once the fight has started on the host (its replicated
-- state changed, or its health dropped). The doors open on each PC from its own copy's death animation, which
-- his never-started copy doesn't play (RE-P068 1b), so 5 s after the death, about when the host's open, his PC
-- opens them with the room's own OpenLevelDoor. Both are local and write nothing.
function Lifts.BossTick(Now)
    for _, B in ipairs(Attempt(function() return FindAllOf("BP_TTBoss_C") end) or {}) do
        local Name = Valid(B) and NameOf(B) or nil
        if Name then
            local Rec = Lifts.bosses[Name] or {}
            Lifts.bosses[Name] = Rec
            local Alive = Attempt(function() return B.HealthComponent.bIsAlive end)
            local State = Attempt(function() return tonumber(B.BossState) end)
            local Health = Attempt(function() return tonumber(B.HealthComponent:GetHealth()) end)
            local Max = Attempt(function() return tonumber(B.HealthComponent:GetMaxHealth()) end)
            if Rec.first == nil then Rec.first = State end
            local Started = (State ~= nil and State ~= Rec.first) or (Health and Max and Health < Max)
            if Alive ~= false and not Rec.shown and Started then
                if pcall(function() B:ShowBoss() end) then
                    Rec.shown = true
                    Event("boss: Algos shown on this PC (state " .. tostring(State) .. "); his intro shows him only to whoever walks through its trigger")
                end
            elseif Alive == false then
                Rec.deadAt = Rec.deadAt or Now
                if not Rec.doors and Now - Rec.deadAt >= 5 then
                    Rec.doors = true
                    local Opened = 0
                    for _, L in ipairs(Attempt(function() return FindAllOf("TT_Boss_06_C") end) or {}) do
                        if pcall(function() L:OpenLevelDoor() end) then Opened = Opened + 1 end
                    end
                    Event("boss: the room's doors opened on this PC (" .. Opened .. " room script(s)), 5 s after the death")
                end
            end
        end
    end
end

-- The host's PC: an elevator of the host's room ridden while the host isn't riding is the guest's press.
function Lifts.HostTick(Now, Pawn)
    if not (G.role == "host" and G.inTower and Valid(Pawn)) then
        Lifts.watch, Lifts.near, Lifts.nearRoom = {}, {}, nil
        return
    end
    local Room = RoomOf(Pawn)
    if Room ~= Lifts.nearRoom then Lifts.watch = {} end
    if Room ~= Lifts.nearRoom or Now - Lifts.nearAt >= 2 then
        Lifts.near, Lifts.nearRoom, Lifts.nearAt = ElevatorsIn(Room, nil), Room, Now
    end
    local HostRiding = ModeOf(Pawn) == 0 or Ride.myRiding
    for _, N in ipairs(Lifts.near) do
        local Name = Valid(N.e) and NameOf(N.e) or nil
        if Name then
            local Go
            Lifts.watch[Name], Go = Core.LiftStep(Lifts.watch[Name], Lifts.Riding(N.e), HostRiding, Now)
            if Go and Lifts.Restart(N.e, "the guest's own ride on it is over") and Valid(G.pc) then
                Notify(G.pc, "the guest used an elevator: only the host should. It works again.")
            end
        end
    end
end

function Lifts.ByHand(Ar)
    local Pawn = Valid(G.pc) and Attempt(function() return G.pc.Pawn end) or nil
    if G.role ~= "host" or not Valid(Pawn) then
        Out(Ar, "lift: only the host's PC restarts its elevators (this PC: " .. tostring(G.role) .. ")")
        return
    end
    local Done = 0
    for _, N in ipairs(ElevatorsIn(RoomOf(Pawn), nil)) do
        if Lifts.Riding(N.e) then
            Out(Ar, "lift: an elevator here is still on a ride; try again once it is over")
        elseif Lifts.Restart(N.e, "by hand") then
            Done = Done + 1
        end
    end
    Out(Ar, "lift: " .. Done .. " elevator(s) of room " .. tostring(RoomOf(Pawn)) .. " restarted")
end

-- The guest's PC, at each poll in the Tower.
local function RideTick(Now, PC, Pawn, Other)
    if not (G.role == "guest" and G.inTower and Set.ride_along and Valid(Pawn) and Valid(Other)) then
        Ride.hostRiding, Ride.pending = false, nil
        return
    end
    local HostMode = ModeOf(Other)
    if Core.RideStarted(Ride.hostRiding, HostMode) then
        Ride.hostRiding = true
        local Go, WhyNot = Core.RideAlong(Ride.hostFrom, GuestNow(Pawn))
        if not Go then
            RideNote("the host may be riding from room " .. tostring(Ride.hostFrom) .. "; not along: " .. WhyNot .. " (the follow brings you)")
        else
            local Copy = ElevatorsIn(Ride.hostFrom, Ride.hostFromPos)[1]
            local IsRide, NotRide = Core.RideAtElevator(Copy and Copy.d,
                Attempt(function() return tonumber(Other.DownedState) end), Set.ride_near)
            if not Copy then
                Ride.missed = Ride.missed + 1
                RideNote("the host may be riding from room " .. tostring(Ride.hostFrom) .. ", but no elevator of that room is here (the follow brings you)")
            elseif not IsRide then
                RideNote("the host's movement in room " .. tostring(Ride.hostFrom) .. " is not an elevator ride (" .. NotRide .. "): not along")
            else
                -- Still riding a moment later (Core.RideConfirmSeconds), or it was not a ride: the copy goes then.
                local Confirm = Core.RideConfirmSeconds(HostMode)
                Ride.pending = { e = Copy.e, from = Ride.hostFrom, confirm = Confirm, after = Now + Confirm,
                    until_ = Now + Confirm + Core.RIDE_WAIT_SECONDS }
            end
        end
    elseif HostMode ~= nil and not Core.RIDING[HostMode] then
        Ride.hostRiding = false
        local Room = RoomOf(Other)
        if Room ~= nil and Room >= 0 then Ride.hostFrom, Ride.hostFromPos = Room, Location(Other) end
    end
    local P = Ride.pending
    if not P then return end
    if Now < P.after then
        if not Ride.hostRiding then
            Ride.pending = nil
            RideNote(string.format("the host's riding movement in room %s ended within %g s: not an elevator ride, not along",
                tostring(P.from), P.confirm))
        end
        return
    end
    if not Valid(P.e) or Now > P.until_ then
        Ride.pending = nil
        Ride.missed = Ride.missed + 1
        RideNote("the elevator's destination was not loaded here in time (the follow brings you)")
        return
    end
    if Attempt(function() return P.e:IsDestinationLoaded() end) ~= true then return end
    Ride.pending = nil
    -- The guest again, as now: down, riding (a grapple) or gone from the room since the host's ride began.
    local Still, WhyNow = Core.RideAlong(P.from, GuestNow(Pawn))
    if not Still then
        Ride.missed = Ride.missed + 1
        RideNote("not along after all: " .. WhyNow .. " (the follow brings you)")
        return
    end
    local Ok, Result = pcall(function() return P.e:ExecuteRoute(PC, Pawn) end)
    if not Ok or Result == false then
        Ride.missed = Ride.missed + 1
        RideNote("riding along FAILED (" .. tostring(Ok and "the elevator had no destination" or Result) .. "; the follow brings you)")
        return
    end
    local Section = tonumber(Attempt(function() return P.e.TransitionMode end)) == Core.SECTION_RIDE
    if Section then pcall(function() P.e:MarkPhaseAsComplete() end) end
    Ride.done = Ride.done + 1
    RideNote("riding along with the host from room " .. tostring(P.from) .. (Section and " (a section elevator)" or ""))
end

-- The mist effect of a ride manipulates the player (movement off, interact off, cinematic mode, which makes
-- the character invulnerable) on a host or alone, and on a multiplayer client only with the game-instance
-- flag MEFClientPlrManipOn, which nothing in the game sets (RE-P055, second pass). A guest's own copy then
-- moves the pawn every frame while the guest keeps movement input and can be hurt. So on the guest's PC,
-- in the Tower, the flag is on; elsewhere the mod puts it back off. It lives in the game instance's memory,
-- not in the save.
local HMQ_LIBRARY = "/Script/HMQGame.Default__HMQGameBlueprintLibrary"
-- A set that fails, or reads back otherwise, is tried again every 2 s.
local function HeldTick(Now, PC)
    local Want = Set.ride_along and Set.ride_held and G.role == "guest" and G.inTower
    if Want == Ride.held then
        Ride.heldTried = nil
        return
    end
    if Ride.heldTried and Now - Ride.heldTried < 2 then return end
    local Lib = Cdo(HMQ_LIBRARY)
    if not Lib then
        Once("hmq-library", "HMQGameBlueprintLibrary was not found, so the guest is not held still during rides")
        return
    end
    local Ok, Err = pcall(function() Lib:SetGameInstanceFlag(PC, FName("MEFClientPlrManipOn"), Want) end)
    local Reads = Attempt(function() return Lib:HasGameInstanceFlag(PC, FName("MEFClientPlrManipOn")) end)
    local Word = Want and "on" or "off"
    if Ok and (Reads == Want or Reads == nil) then
        Ride.held, Ride.heldTried = Want, nil
        Event("ride: the game's hold on the guest during rides " .. Word .. (Reads == nil and " (the flag could not be read back)" or ""))
    else
        Ride.heldTried = Now
        Once("held:" .. Word, "ride: the game's hold on the guest during rides could NOT be turned " .. Word .. " ("
            .. (Ok and ("the flag reads " .. tostring(Reads)) or tostring(Err)) .. "); tried again every 2 s")
    end
end

local function Hold(PC, At, On)
    return pcall(function() Cdo(PATH.statics):ModifyRoomActiveCountAtLocation(PC, At, On) end)
end

local function LetGo(PC, Index, Why)
    local H = Ride.holds[Index]
    if H.srcHeld then Hold(PC, H.src, false) end
    if H.dstHeld then Hold(PC, H.dst, false) end
    table.remove(Ride.holds, Index)
    Event("ride: let go of the held rooms (" .. Why .. ")")
end

-- The host's PC, at each poll in the Tower.
local function HoldTick(Now, PC, Pawn, Other)
    -- A new section: its holds went with the old one's rooms, and lowering them now would lower the new
    -- section's. That is a new biome number, or the biome leaving Running, since sections 2 and 3 are both
    -- biome 14; an unreadable biome (nil) is neither.
    if (G.biome ~= nil and G.biome ~= Ride.holdBiome) or (G.biomeState ~= nil and G.biomeState ~= Core.RUNNING) then
        if #Ride.holds > 0 then Out(nil, "ride: the held rooms went with the section (" .. #Ride.holds .. ")") end
        Ride.holds = {}
        if G.biome ~= nil then Ride.holdBiome = G.biome end
    end
    -- No longer holding (this PC is the host no more, as when the guest leaves the session, or hold_rooms is
    -- off): what is held is let go now. A moment without a character changes nothing.
    if not (G.role == "host" and G.inTower and Set.hold_rooms) then
        for i = #Ride.holds, 1, -1 do LetGo(PC, i, "no longer holding: " .. (Set.hold_rooms and "this PC is not the host" or "hold_rooms is off")) end
        return
    end
    if not Valid(Pawn) then return end
    local Mode = ModeOf(Pawn)
    if Core.RideStarted(Ride.myRiding, Mode) then
        Ride.myRiding, Ride.myRideSince = true, Now
        if Valid(Other) and Ride.myFromPos then
            local Copy = ElevatorsIn(Ride.myFrom, Ride.myFromPos)[1]
            local IsRide, NotRide = Core.RideAtElevator(Copy and Copy.d,
                Attempt(function() return tonumber(Pawn.DownedState) end), Set.ride_near)
            if not IsRide then
                Out(nil, "ride: no rooms held, this movement is not an elevator ride (" .. NotRide .. ")")
            else
                local Dest = Location(Attempt(function() return Copy.e:GetDestinationActor() end))
                local H = { at = Now, ride = Now, src = Ride.myFromPos, dst = Dest, arrival = nil }
                H.srcHeld = Hold(PC, H.src, true)
                H.dstHeld = Dest ~= nil and Hold(PC, Dest, true)
                Ride.holds[#Ride.holds + 1] = H
                Event(string.format("ride: holding room %s%s for the guest", tostring(Ride.myFrom), Dest and " and the destination" or ""))
            end
        end
    elseif Mode ~= nil and not Core.RIDING[Mode] then
        if Ride.myRiding then
            Ride.myRiding = false
            -- Over within a second: a grapple or the like at the elevator, not a ride; its holds go at once.
            local Short = Now - (Ride.myRideSince or Now) < Core.RIDE_CONFIRM_SECONDS
            local Arrival = RoomOf(Pawn)
            for _, H in ipairs(Ride.holds) do
                if Short and H.ride == Ride.myRideSince then H.notRide = true end
                H.arrival = H.arrival or Arrival
            end
        end
        local Room = RoomOf(Pawn)
        if Room ~= nil and Room >= 0 then Ride.myFrom, Ride.myFromPos = Room, Location(Pawn) end
    end
    for i = #Ride.holds, 1, -1 do
        local H = Ride.holds[i]
        local GuestMode = Valid(Other) and ModeOf(Other) or nil
        local Arrived = H.arrival ~= nil and Valid(Other) and RoomOf(Other) == H.arrival
            and not (GuestMode ~= nil and Core.RIDING[GuestMode])
        if H.notRide or Arrived or Now - H.at > Core.HOLD_SECONDS or not Valid(Other) then
            LetGo(PC, i, H.notRide and "not an elevator ride: it was over within a second"
                or (Arrived and "the guest is there" or "30 s, or the guest left"))
        end
    end
end

-- Off the leaderboard (0.4.0) ---------------------------------------------------------------------------
-- The user's decision: a modded co-op climb never reaches the Tower's leaderboard, which is for solo climbs.
-- Nothing in the game's own path tests for co-op. A scored climb's play mode is made by
-- BeginTimelessTower and submits its score from its own end, which the manager's EndTimelessTower calls.
-- That is so for every end: death, quit, restart, the biome-state route (RE-P029, RE-P054). The
-- manager reaches the play mode only through its reflected PlayMode property, for its tick and for its
-- end. So:
-- * just before EndTimelessTower (a native function: the hook's callback runs before it), a climb that had
--   a partner at any point has its PlayMode emptied. The end then skips the play mode's end: no final
--   score, no submit, nothing half-sent, no record;
-- * with coop_scoring "none", a climb that begins in co-op has its PlayMode emptied right after the begin.
--   It never ticks either: no score on the HUD, no local best, none of the tick's flags.
-- An emptied play mode is still bound to its handlers until it is collected (RE-P054), so a garbage
-- collection follows at once and the log says whether it is gone.

local Board = { coop = false, ended = false, emptied = 0, hooked = { begin = false, ["end"] = false }, last = "nothing kept off yet" }

local function CollectNow(Old, Why)
    ExecuteWithDelay(300, function()
        ExecuteInGameThread(function()
            pcall(function() Cdo(PATH.kismet):CollectGarbage() end)
            -- The call only asks for a collection, which the engine runs at its next world tick: looked at
            -- 1.5 s later.
            ExecuteWithDelay(1500, function()
                ExecuteInGameThread(function()
                    local Gone = not Valid(Old)
                    Board.last = Why .. (Gone and "; the play mode is gone" or "; the play mode is still there, and its handlers with it")
                    Event("leaderboard: " .. Board.last)
                end)
            end)
        end)
    end)
end

-- Empties the manager's PlayMode. true when it reads empty afterwards.
local function EmptyPlayMode(Manager, Why)
    local Old = Attempt(function() return Manager:GetPlayMode() end)
    if not Valid(Old) then return true end
    if not pcall(function() Manager.PlayMode = nil end) or Valid(Attempt(function() return Manager:GetPlayMode() end)) then
        pcall(function() Manager.PlayMode = CreateInvalidObject() end)
    end
    local Empty = not Valid(Attempt(function() return Manager:GetPlayMode() end))
    Board.emptied = Board.emptied + (Empty and 1 or 0)
    if Empty then
        CollectNow(Old, Why)
    else
        Board.last = Why .. ": the play mode could NOT be emptied"
        Event("leaderboard: " .. Board.last)
        Once("board-fail", "the leaderboard stop failed: this climb may still send its score when it ends")
    end
    return Empty
end

local function InCoopNow()
    return (G.role == "host" or G.role == "guest") and Valid(G.other)
end

-- Whether a co-op climb on this PC has no play mode at all: always on the guest's PC, whose play mode only
-- the ride-along's start elevator makes (RE-P050, RE-P055); on the host's with coop_scoring "none".
local function NoScoreHere()
    return Set.coop_scoring == "none" or G.role == "guest"
end

local function NoScoreWhy(Why)
    if G.role == "guest" then return "the guest's own play mode (the start elevator's ride): no score on the guest's PC" end
    return Why
end

local function RegisterBoardHooks()
    local function Mark(Key, Ok) if Ok then Board.hooked[Key] = true end end
    if not Board.hooked.begin then
        local Ok = pcall(RegisterHook, HOOK.towerBegin, function()
            -- Before the begin: a new climb, co-op or not from its first moment.
            Board.coop, Board.ended = InCoopNow(), false
            Stats.kills, Stats.otherKills, Stats.partner = 0, 0, nil
            Out(nil, "a new climb: the kills start again from 0")
            if Board.coop and NoScoreHere() then
                -- In case UE4SS gives no callback after it: the next game-thread turn, after the begin returns.
                ExecuteInGameThread(function()
                    local Manager = TowerManager(G.pc)
                    if Manager then EmptyPlayMode(Manager, NoScoreWhy("a climb begun in co-op: no score at all")) end
                end)
            end
        end, function(Context)
            if Board.coop and NoScoreHere() then
                pcall(EmptyPlayMode, Context:get(), NoScoreWhy("a climb begun in co-op: no score at all"))
            end
        end)
        Out(nil, "hook " .. HOOK.towerBegin .. ": " .. tostring(Ok))
        Mark("begin", Ok)
    end
    if not Board.hooked["end"] then
        -- Each PC ends its own climb here (RE-P054): the dying player's at once, and a second time later,
        -- which finds nothing left; the downed partner's when the game over arrives from the host, a round
        -- trip later. Each logs its end once, and the partner's log gets it as a partner line.
        local Ok = pcall(RegisterHook, HOOK.towerEnd, function(Context)
            if not Board.coop then return end
            local Manager = Attempt(function() return Context:get() end)
            local HadMode = Manager ~= nil and Valid(Attempt(function() return Manager:GetPlayMode() end))
            if Manager then EmptyPlayMode(Manager, "a co-op climb ended: nothing sent to the leaderboard") end
            if not HadMode then Event("leaderboard: a co-op climb ended, with no play mode left: nothing to send") end
            Board.coop, Board.ended = false, true
        end)
        Out(nil, "hook " .. HOOK.towerEnd .. ": " .. tostring(Ok))
        Mark("end", Ok)
    end
end

-- One-sided testing (0.6.0) -------------------------------------------------------------------------------
-- Whoever tests reads their own PC's log, and the partner may never send theirs. So each PC:
-- * sends its own events, marks and snapshots to the partner's log: the host's to the guest's with the
--   engine's ClientMessage (they show in the guest's console too), the guest's to the host's with the game's
--   ServerRelay:ServerSendGenericSignalFromClient, given no receiver, which does nothing on the host but reach
--   this mod's hook (RE-P047, RE-P050);
-- * says hello with its version and settings when the partner appears, and warns when nothing comes from the
--   partner's TowerCoop in 20 s: then their side is not logged, and a host without TowerCoop sends its score.
--   The partner is their player state, which lasts across respawns and level loads; a rejoin makes a new one;
-- * logs what it sees of the partner itself: rooms, rides, sudden moves, falls, downs, arrivals and leaves;
-- * logs a snapshot of both players every snapshot_s seconds, in co-op or in the Tower;
-- * at the mark key (or `redux_coop mark <note>`) puts "MARK n" and a snapshot in both logs.
-- Lines from the partner are logged as "partner <kind> <their time>: <text>", sightings as "seen: ...".

local Shared = { out = {}, inbox = {}, inboxSince = nil, seq = 0, sent = 0, got = 0, dropped = 0, missing = 0, lastSeq = nil,
    relay = nil, problem = nil, inDropped = 0, inDroppedLogged = 0 }
local SEND_PER_POLL = 3 -- the lines sent at one poll: the engine closes a connection whose reliable calls pile up
local Hello = { key = nil, psObj = nil, since = nil, got = nil, heard = false, sentAt = nil, warned = false, pending = nil, queued = false }
local Seen = { addr = nil, obj = nil, key = nil, room = nil, mode = nil, pos = nil, fallSince = nil, fallLogged = false, downed = 0 }
local HELLO_ANSWER_SECONDS = 5 -- a hello is answered when this PC's own went out longer ago than this
local Snap = { at = -1e9 }
local Marks = { n = 0 }

local function IsHello(Kind) return Kind == "hello" or Kind == "helloback" end

-- Queued for the partner, the oldest line dropped past 50 (never a hello).
Share = function(Kind, Text, First)
    if not Set.share_log then return end
    if #Shared.out >= 50 then
        local Drop = 1
        while Shared.out[Drop] and IsHello(Shared.out[Drop].kind) do Drop = Drop + 1 end
        if table.remove(Shared.out, Drop) then Shared.dropped = Shared.dropped + 1 end
    end
    table.insert(Shared.out, First and 1 or (#Shared.out + 1), { kind = Kind, text = Text, time = os.date("%H:%M:%S") })
end

-- The partner as a player: their player state's address, or nil until it is there.
local function PartnerKey(Other)
    local PS = Attempt(function() return Other.PlayerState end)
    if not Valid(PS) then return nil end
    return Attempt(function() return PS:GetAddress() end)
end

-- A log line from the partner's TowerCoop: noted down only, as it arrives in the middle of the game's
-- network work, and written out at a poll once the partner is registered here (a line can come before
-- their player state, or before this PC sees its role), or after 10 s regardless.
-- A partner sends 3 lines a poll at most: more is a fault or a flood, so at most INBOX_PER_POLL are written
-- at a poll, at most INBOX_MAX wait, and the rest are counted as dropped.
local INBOX_WAIT_SECONDS, INBOX_MAX, INBOX_PER_POLL = 10, 100, 10
local function HeardLog(Text)
    local D = Core.DecodeLog(Text)
    if not D then return false end
    if #Shared.inbox == 0 then Shared.inboxSince = os.clock() end
    if #Shared.inbox < INBOX_MAX then
        Shared.inbox[#Shared.inbox + 1] = D
    else
        Shared.inDropped = Shared.inDropped + 1
    end
    return true
end

local function SendLine(PC, Other, Line)
    if G.role == "host" then
        local GuestPC = Attempt(function() return Other.Controller end)
        if not Valid(GuestPC) then return false, "the guest's controller is not here" end
        local Ok, Err = pcall(function() GuestPC:ClientMessage(Line, FName("TowerCoop"), 0) end)
        return Ok, Ok and nil or tostring(Err)
    end
    if not Valid(Shared.relay) then
        Shared.relay = Attempt(function() return PC:GetServerRelay() end)
        if not Valid(Shared.relay) then Shared.relay = Attempt(function() return PC.ServerRelay end) end
    end
    if not Valid(Shared.relay) then return false, "no ServerRelay" end
    local Ok, Err = pcall(function() Shared.relay:ServerSendGenericSignalFromClient(nil, Line) end)
    if not Ok then Ok, Err = pcall(function() Shared.relay:ServerSendGenericSignalFromClient(CreateInvalidObject(), Line) end) end
    return Ok, Ok and nil or tostring(Err)
end

-- A line that could not be sent stays first in the queue for the next poll, and its number is used only
-- once it went out, so the partner sees no gap that isn't one.
local function FlushShared(PC, Other)
    if not ((G.role == "host" or G.role == "guest") and Valid(Other)) then
        Shared.dropped = Shared.dropped + #Shared.out -- nobody to send them to: counted
        Shared.out = {}
        Hello.queued = false -- a hello still to go is queued again when the partner is back
        return
    end
    for _ = 1, SEND_PER_POLL do
        local Item = Shared.out[1]
        if not Item then break end
        local Ok, Why = SendLine(PC, Other, Core.EncodeLog(Shared.seq + 1, Item.kind, Item.time, Item.text))
        if not Ok then
            if Why ~= Shared.problem then
                Shared.problem = Why
                Out(nil, "the partner's log gets nothing from this PC for now: " .. tostring(Why) .. " (kept, tried again)")
            end
            break
        end
        table.remove(Shared.out, 1)
        Shared.seq, Shared.sent = Shared.seq + 1, Shared.sent + 1
        if IsHello(Item.kind) then Hello.pending, Hello.queued = nil, false end
        if Shared.problem then
            Shared.problem = nil
            Out(nil, "the partner's log gets this PC's lines again")
        end
    end
end

-- The hello goes before anything else queued for the partner, and is queued again until it went out.
local function SendHello(Now, Kind)
    Share(Kind, Core.HelloText(Core.VERSION, G.role, Core.SettingsDigest(Set)), true)
    Hello.sentAt, Hello.pending, Hello.queued = Now, Kind, true
end

local function FlushInbox(Now, PC)
    if Shared.inDropped > Shared.inDroppedLogged then
        Out(nil, string.format("%d partner lines dropped: more than %d were waiting at once", Shared.inDropped - Shared.inDroppedLogged, INBOX_MAX))
        Shared.inDroppedLogged = Shared.inDropped
    end
    for _ = 1, INBOX_PER_POLL do
        local D = table.remove(Shared.inbox, 1)
        if not D then break end
        Shared.got = Shared.got + 1
        -- The partner numbers its lines: a gap is lines lost on the way, a step back a partner that started again.
        if Shared.lastSeq and D.seq > Shared.lastSeq + 1 then
            Shared.missing = Shared.missing + (D.seq - Shared.lastSeq - 1)
            Out(nil, string.format("partner lines %d to %d did not arrive", Shared.lastSeq + 1, D.seq - 1))
        elseif Shared.lastSeq and D.seq <= Shared.lastSeq then
            Out(nil, "the partner's line numbers start again at " .. D.seq .. ": their TowerCoop or game restarted")
        end
        Shared.lastSeq = D.seq
        Hello.heard = true
        if D.kind == "hello" or D.kind == "helloback" then
            local H = Core.ParseHello(D.text)
            Hello.got = H or { version = "?", role = "?", digest = D.text }
            Out(nil, string.format("partner hello %s: TowerCoop %s as %s; %s", D.time, Hello.got.version, Hello.got.role, Hello.got.digest))
            if H and H.version ~= Core.VERSION then
                Event("the partner runs TowerCoop " .. H.version .. ", this PC " .. Core.VERSION .. ": the two may not agree")
            end
            -- Their side saw a new partner and this one did not (a level load on one PC only): answered once.
            if D.kind == "hello" and Set.share_log and (Hello.sentAt == nil or Now - Hello.sentAt > HELLO_ANSWER_SECONDS) then
                SendHello(Now, "helloback")
            end
        else
            Out(nil, string.format("partner %s %s: %s", D.kind, D.time, D.text))
            if D.kind == "mark" then Notify(PC, "your partner set " .. (D.text:match("^(MARK %d+)") or "a mark")) end
        end
    end
end

-- The hello: once per partner, and a warning when nothing comes from their TowerCoop. A partner whose
-- player state isn't here yet is waited for.
local function HelloTick(Now, PC, Other)
    -- The partner's player state gone is a new partner next time, even at the same address.
    if Hello.psObj ~= nil and not StillIs(Hello.psObj, Hello.psName) then Hello.key, Hello.psObj, Hello.psName = nil, nil, nil end
    if not ((G.role == "host" or G.role == "guest") and Valid(Other)) then return false end
    local PS = Attempt(function() return Other.PlayerState end)
    local Key = PartnerKey(Other)
    if Key == nil then return false end
    if Key ~= Hello.key then
        Hello.key, Hello.psObj, Hello.psName, Hello.since, Hello.got, Hello.heard, Hello.sentAt, Hello.warned =
            Key, PS, NameOf(PS), Now, nil, false, nil, false
        Shared.lastSeq = nil
        if Set.share_log then SendHello(Now, "hello") end
    elseif Set.share_log and Hello.pending and not Hello.queued then
        SendHello(Now, Hello.pending) -- its queue was emptied while the partner was away a moment
    end
    if Set.share_log and not Hello.heard and not Hello.warned and Now - Hello.since >= Core.HELLO_WAIT_SECONDS then
        Hello.warned = true
        local Host = G.role == "guest"
        Event("the partner shows no TowerCoop (no line from it in " .. Core.HELLO_WAIT_SECONDS .. " s: none, a version before "
            .. "0.6.0, or share_log off): their side is not in this log"
            .. (Host and "; if the host runs no TowerCoop, their climb is NOT kept off the leaderboard" or ""))
        Notify(PC, Host and "the host shows no TowerCoop: their climb may reach the leaderboard" or "your partner shows no TowerCoop")
    end
    return true
end

-- What this PC sees of the partner, whatever their PC sends.
local function SeenTick(Now, Other)
    if not ((G.role == "host" or G.role == "guest") and Valid(Other)) then
        if Seen.addr then Out(nil, "seen: the partner is gone") end
        Seen.addr = nil
        return
    end
    local Addr = Attempt(function() return Other:GetAddress() end)
    local Room, Mode, Pos = RoomOf(Other), ModeOf(Other), Location(Other)
    local Downed = Attempt(function() return tonumber(Other.DownedState) end) or 0
    if Addr ~= Seen.addr or not StillIs(Seen.obj, Seen.objName) then
        local Key = PartnerKey(Other)
        local PSName = NameOf(Attempt(function() return Other.PlayerState end))
        if Key ~= nil and Key == Seen.key and PSName == Seen.psName then
            Out(nil, "seen: the partner has a new character (a respawn or a level load), room " .. tostring(Room))
        else
            Out(nil, string.format("seen: the partner is here (%s), room %s", tostring(PlayerNameOf(Other) or "no name"), tostring(Room)))
        end
        Seen.addr, Seen.obj, Seen.objName, Seen.key, Seen.psName, Seen.room, Seen.mode, Seen.pos, Seen.fallSince, Seen.fallLogged, Seen.downed =
            Addr, Other, NameOf(Other), Key, PSName, Room, Mode, Pos, nil, false, Downed
        return
    end
    if Seen.key == nil then Seen.key, Seen.psName = PartnerKey(Other), NameOf(Attempt(function() return Other.PlayerState end)) end
    local Riding, WasRiding = Mode ~= nil and Core.RIDING[Mode] == true, Seen.mode ~= nil and Core.RIDING[Seen.mode] == true
    if Riding and not WasRiding then Out(nil, "seen: the partner rides from room " .. tostring(Seen.room)) end
    if WasRiding and not Riding then Out(nil, "seen: the partner's ride ends in room " .. tostring(Room)) end
    if Room ~= Seen.room and not Riding then Out(nil, "seen: the partner is in room " .. tostring(Room)) end
    local Moved = Core.Distance(Seen.pos, Pos)
    if Moved and Moved > 3000 and not Riding and not WasRiding then
        Out(nil, string.format("seen: the partner moved %.0f m at once (a teleport, a tether or a respawn) to %s", Moved / 100, Fmt(Pos)))
    end
    if Mode == Core.MOVE.FALLING then
        Seen.fallSince = Seen.fallSince or Now
        if not Seen.fallLogged and Now - Seen.fallSince >= 2 then
            Seen.fallLogged = true
            Out(nil, "seen: the partner has been falling for 2 s at " .. Fmt(Pos))
        end
    else
        if Seen.fallLogged then Out(nil, string.format("seen: the partner's fall ended after %.1f s", Now - (Seen.fallSince or Now))) end
        Seen.fallSince, Seen.fallLogged = nil, false
    end
    if Downed ~= Seen.downed then Out(nil, "seen: the partner's downed state " .. tostring(Seen.downed) .. " -> " .. tostring(Downed)) end
    Seen.room, Seen.mode, Seen.pos, Seen.downed = Room, Mode, Pos, Downed
end

local function HealthOf(Pawn)
    local V = Attempt(function() return tonumber(Pawn.HealthComponent.Health) end)
    if V == nil then V = Attempt(function() return tonumber(Pawn.HealthComponent:GetHealth()) end) end
    return V
end

local function PlayerState(Pawn, TetherText)
    if not Valid(Pawn) then return nil end
    return { room = RoomOf(Pawn), mode = ModeOf(Pawn), health = HealthOf(Pawn), maxHealth = MaxHealthOf(Pawn),
        downed = Attempt(function() return tonumber(Pawn.DownedState) end), tether = TetherText }
end

local function SnapshotNow(PC, Pawn, Other)
    local Armed = Follow.armed
    return Core.SnapshotText({ biome = G.biome, state = G.biomeState, role = G.role,
        me = PlayerState(Pawn, G.tetherState), partner = PlayerState(Other, nil),
        distance = (Valid(Pawn) and Valid(Other)) and Core.Distance(Location(Pawn), Location(Other)) or nil,
        follow = Armed and ("waiting (" .. Armed.reason .. "): " .. tostring(G.waiting or Armed.waiting or "...")) or "idle",
        ride = Ride.last, holds = #Ride.holds, coop = Board.coop })
end

local function SnapTick(Now, PC, Pawn, Other)
    if not (G.inTower or ((G.role == "host" or G.role == "guest") and Valid(Other))) then return end
    if Now - Snap.at < Set.snapshot_s then return end
    Snap.at = Now
    local Text = SnapshotNow(PC, Pawn, Other)
    Out(nil, "snapshot: " .. Text)
    Share("snap", Text)
end

-- MARK n, in both logs, with a snapshot.
local function MarkNow(Ar, Comment)
    Marks.n = Marks.n + 1
    local Text = "MARK " .. Marks.n .. ((Comment and Comment ~= "") and (": " .. Comment) or "")
    Out(Ar, Text)
    Share("mark", Text)
    local PC = G.pc
    local Pawn = Valid(PC) and Attempt(function() return PC.Pawn end) or nil
    local Shot = SnapshotNow(PC, Pawn, G.other)
    Out(nil, "snapshot: " .. Shot)
    Share("snap", Shot)
    if Valid(PC) then Notify(PC, "mark " .. Marks.n) end
end

-- TowerCoop's own log, one file per game session, in its logs folder.
-- Opened at load (and closed) as log_file says; logs/ ships with the mod, and without it the file goes
-- in the TowerCoop folder itself.
local function SyncLog()
    if not Set.log_file then
        if Log.file then
            Out(nil, "log_file is off: this file ends here")
            pcall(function() Log.file:close() end)
            Log.file, Log.path = nil, nil
        end
        return
    end
    if Log.file then return end
    local Folder, Sep = ModFolder()
    if not Folder then
        print(TAG .. " its own log has no folder (the TowerCoop folder was not found); UE4SS.log has every line\n")
        return
    end
    local Name = "towercoop-" .. os.date("%Y-%m-%d_%H-%M-%S") .. ".log"
    local Err = nil
    for _, Path in ipairs({ Folder .. Sep .. "logs" .. Sep .. Name, Folder .. Sep .. Name }) do
        local F, Why = io.open(Path, "a")
        if F then
            Log.file, Log.path = F, Path
            break
        end
        Err = Why
    end
    if not Log.file then
        print(TAG .. " its own log could not be opened (" .. tostring(Err) .. "); UE4SS.log has every line\n")
        return
    end
    Out(nil, "TowerCoop " .. Core.VERSION .. " log, " .. os.date("%Y-%m-%d %H:%M:%S") .. "; " .. Core.SettingsDigest(Set))
end

-- The poll ------------------------------------------------------------------------------------------

local function Poll()
    local Now = os.clock()
    local PC = LocalController()
    local Biome, BiomeState = ReadBiome(PC)
    local WasInTower = G.inTower
    G.biome, G.biomeState = Biome, BiomeState
    -- An unreadable biome keeps the last answer, so a load in the middle of the Tower changes nothing.
    if Biome ~= nil then G.inTower = Core.InTower(Biome) end
    if G.inTower and not WasInTower then
        Stats.kills, Stats.otherKills, Stats.partner = 0, 0, nil
        Event("in the Tower (biome " .. tostring(Biome) .. ")")
    elseif WasInTower and not G.inTower then
        Event("out of the Tower (biome " .. tostring(Biome) .. ")")
    end
    -- A new cycle after a game over starts the kills again, on the guest's PC too, which begins no climb of
    -- its own; a restart keeps the Tower biome (RE-099).
    local GameState = PC and Attempt(function() return tonumber(Cdo(PATH.engineStatics):GetGameState(PC).CurrentGameState) end) or nil
    if GameState == Core.GAME_OVER or GameState == Core.RESTARTING then
        G.gameOver = true
    elseif GameState ~= nil and G.gameOver then
        G.gameOver = false
        if G.inTower then
            Stats.kills, Stats.otherKills, Stats.partner = 0, 0, nil
            Event("a new cycle after the game over: the kills start again from 0")
        end
    end
    TetherTick(Now, G.inTower ~= WasInTower)
    local Pawn = PC and Attempt(function() return PC.Pawn end) or nil
    if not Valid(Pawn) then Pawn = nil end
    -- The partner whether this PC has a character this poll or not (a respawn or a load in between).
    local Other = PC and OtherPlayer(PC, Pawn) or nil
    local Role = (PC and Pawn) and ReadRole(PC, Pawn, Other) or nil
    if Role ~= nil and Role ~= G.role then
        Event("this PC is " .. Role .. (Role == "guest" and " (the co-op client)" or (Role == "host" and " (hosting co-op)" or "")))
        G.role = Role
    end
    if not PC then return end
    local TetherState = ReadTetherState(PC)
    G.tetherState = TetherState
    FadeTick(Now, PC, TetherState)
    FollowTick(Now, PC, Pawn, Other, TetherState)
    RideTick(Now, PC, Pawn, Other)
    HeldTick(Now, PC)
    HoldTick(Now, PC, Pawn, Other)
    Lifts.GuestTick(Now)
    Lifts.PortalTick()
    Lifts.HostTick(Now, Pawn)
    -- An ended climb has no partner to gain until the next one begins (its play mode, if the begin's hook is not in).
    if Board.ended and Valid(PlayMode(PC)) then Board.ended = false end
    if G.inTower and InCoopNow() and not Board.ended then
        if not Board.coop and Valid(PlayMode(PC)) then Event("leaderboard: a partner in this climb: it will send nothing when it ends") end
        Board.coop = true
        -- No score at all in co-op: a climb a partner joins half-way loses its play mode from then on too.
        if NoScoreHere() and Valid(PlayMode(PC)) then
            EmptyPlayMode(TowerManager(PC), NoScoreWhy("a partner in this climb: no score from here"))
        end
        if not (Board.hooked["end"]) then Once("board-hooks", "the leaderboard stop is NOT in (its hook failed): this co-op climb may send its score") end
    end
    if G.inTower then StatsTick(Now, PC, Other) end
    PanelTick(Now, PC)
    DownTick(PC, Other)
    GatesTick(Now, PC)
    KeepTick(Now, Pawn, Other)
    local Partnered = HelloTick(Now, PC, Other)
    SeenTick(Now, Other)
    SnapTick(Now, PC, Pawn, Other)
    if (#Shared.inbox > 0 or Shared.inDropped > Shared.inDroppedLogged)
        and (Partnered or Now - (Shared.inboxSince or Now) > INBOX_WAIT_SECONDS) then
        FlushInbox(Now, PC)
    end
    FlushShared(PC, Other)
end

-- F on the game thread at the start of an engine tick when UE4SS offers that, as SpeedrunKit does.
local function AtTick(F)
    if EGameThreadMethod and EGameThreadMethod.EngineTick and pcall(ExecuteInGameThread, F, EGameThreadMethod.EngineTick) then return end
    ExecuteInGameThread(F)
end

local function Loop(Mine)
    ExecuteWithDelay(POLL_MS, function()
        AtTick(function()
            if G.loop ~= Mine then return end
            local Ok, Err = pcall(Poll)
            if not Ok then Once("poll:" .. tostring(Err), "the poll stopped on an error (logged once): " .. tostring(Err)) end
            Loop(Mine)
        end)
    end)
end

-- Hooks -------------------------------------------------------------------------------------------------

local function Hook(Path, Handler)
    if G.hooks[Path] then return true end
    local Ok, Err = pcall(RegisterHook, Path, function(Context, A, B, C)
        local Okay, Problem = pcall(Handler, Context, A, B, C)
        if not Okay then Once("hook:" .. Path, "hook " .. Path .. ": " .. tostring(Problem) .. " (logged once)") end
    end)
    Out(nil, "hook " .. Path .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    if Ok then G.hooks[Path] = true end
    return Ok
end

-- The host's line, on the guest's PC. It runs in the middle of the game's network work: it only notes
-- the numbers down.
local function Heard(Text)
    local P = Core.Decode(Text)
    if not P then return false end
    if Stats.partner and Stats.partner.seq and P.seq <= Stats.partner.seq and P.seq > 1 then return true end -- old or repeated
    P.at = os.clock()
    Stats.partner = P
    Stats.received = Stats.received + 1
    return true
end

local function RegisterGameHooks()
    -- Both players' kills: the adrenaline component's kill handler runs on both PCs for both characters,
    -- since the death reaches the killer's character everywhere (RE-P050; SpeedrunKit counts its own so
    -- too). Counted in the Tower only, from its entry or a new climb.
    Hook(HOOK.killed, function(Context)
        if not G.inTower then return end
        local PC = G.pc
        local Owner = Attempt(function() return Context:get():GetOwner() end)
        if Valid(PC) and Same(Owner, Attempt(function() return PC.Pawn end)) then
            Stats.kills = Stats.kills + 1
        elseif Valid(G.other) and Same(Owner, G.other) then
            Stats.otherKills = Stats.otherKills + 1
        end
    end)
    RegisterBoardHooks()
    -- The guest's log lines, on the host (0.6.0): a call from a client runs only on the host, so this needs no
    -- role, which may not be read yet when a rejoining guest's first line comes.
    Hook("/Script/Returnal.ServerRelay:ServerSendGenericSignalFromClient", function(Context, Receiver, Value)
        HeardLog(TextOf(Value))
    end)
    -- The partner's modifiers, as the inventory's own handlers report them (0.3.1).
    Hook("/Script/Returnal.Inventory:HandleMetaModifierAdded", function(Context, _, Name) NoteModifier(Context, Name, 1) end)
    Hook("/Script/Returnal.Inventory:HandleMetaModifierRemoved", function(Context, _, Name) NoteModifier(Context, Name, -1) end)
    -- The screen's own fade (0.9.3, RE-P067): the mark tells the fade-in to lift a black the camera's isn't.
    Hook("/Script/HMQScreen.HMQScreenBlueprintLibrary:FadeOutScreen", function() Fade.screenAt = os.clock() end)
    Hook("/Script/HMQScreen.HMQScreenBlueprintLibrary:FadeInScreen", function() Fade.screenAt = nil end)
end

-- The engine's classes are there from the start; ClientMessage carries the host's lines to the guest: the
-- score line, and since 0.6.0 its log lines.
Hook(HOOK.message, function(Context, S)
    local Text = TextOf(S)
    if HeardLog(Text) then return end -- only the host's TowerCoop sends these to a controller
    if G.role ~= "guest" then return end
    Heard(Text)
end)

-- The game's classes are not there yet when UE4SS starts the mod, so their hooks and the poll start at the
-- first pawn restart (ClientRestart), once.
local OkRestart, ErrRestart = pcall(RegisterHook, HOOK.restart, function()
    if G.started then
        ExecuteInGameThread(function() -- one that failed is tried again
            pcall(RegisterGameHooks)
            pcall(WatchAll)
        end)
        return
    end
    G.started = true
    ExecuteInGameThread(function()
        pcall(RegisterGameHooks)
        pcall(WatchAll)
        G.loop = G.loop + 1
        Loop(G.loop)
        Out(nil, "started: polling every " .. POLL_MS .. " ms")
    end)
end)
if not OkRestart then Out(nil, "hook ClientRestart failed, so nothing will start: " .. tostring(ErrRestart)) end

-- The go key and the console -------------------------------------------------------------------------

-- Arms the go-to-host by hand: the guest is moved as soon as the host's room is loaded here.
local function GoNow(Ar)
    local PC = G.pc
    if G.role ~= "guest" then
        Out(Ar, "go: only the guest goes to the host, and this PC is " .. tostring(G.role or "not known yet"))
        if Valid(PC) then Notify(PC, "only the guest goes to the host") end
        return
    end
    if not G.inTower then Out(Ar, "go: not in the Tower; the move is tried anyway") end
    Core.Arm(Follow, "key", os.clock(), Set, nil)
    Out(Ar, "go: you go to the host as soon as the host's room is loaded here (up to " .. Set.follow_timeout_s .. " s)")
end

local function Status(Ar)
    Out(Ar, string.format("%s, untested. This PC: %s. Biome %s (state %s): %s.", Core.VERSION, tostring(G.role or "not known yet"),
        tostring(G.biome), tostring(G.biomeState), G.inTower and "in the Tower" or "not in the Tower"))
    Out(Ar, "tether: " .. Tether.last .. (Tether.override and (" (redux_coop tether " .. Tether.override .. ")") or "")
        .. "; your tether state: " .. tostring(G.tetherState))
    local Armed = Follow.armed
    Out(Ar, "go to host: " .. (Set.follow and "on" or "off (the key still works)") .. ", method " .. Set.method .. ", key " ..
        (Set.go_modifier ~= "none" and (Set.go_modifier .. "+") or "") .. Set.go_key .. "; " ..
        (Armed and ("waiting (" .. Armed.reason .. "): " .. tostring(G.waiting or Armed.waiting or "...")) or "nothing waiting") ..
        string.format("; %d done, %d given up; last: %s", Follow.done, Follow.gaveUp, Follow.last))
    Out(Ar, string.format("black screen fix: %s, %d fade-ins; last %s", Set.fade_fix and "on" or "off", Fade.count, Fade.last))
    Out(Ar, string.format("co-op key %s%s: %s", Set.coop_modifier ~= "none" and (Set.coop_modifier .. "+") or "", Set.coop_key, Coop.last))
    local Kept = {}
    for Name, S in pairs(Keep.snaps) do
        local Mods = 0
        for _, N in pairs(S.mods) do Mods = Mods + N end
        Kept[#Kept + 1] = string.format("%s: max health %s, proficiency %s, %d modifiers, gun %s, %s, obolites %s", Name,
            tostring(S.maxHealth), tostring(S.level), Mods, S.gun and (S.gun.className .. " " .. Core.GunText(S.gun)) or "none kept",
            S.pockets and (ItemCount(S.pockets) .. " consumables in " .. S.pockets.pockets .. " pockets") or "consumables not kept",
            tostring(S.money))
    end
    Out(Ar, string.format("log: %s; lines to the partner %d sent (%d dropped), %d got (%d missing, %d dropped here); partner's TowerCoop: %s; %d marks",
        Log.path or "no file (UE4SS.log only)", Shared.sent, Shared.dropped, Shared.got, Shared.missing, Shared.inDropped,
        Hello.got and (Hello.got.version .. " as " .. Hello.got.role) or (Hello.key and "none heard yet" or "no partner"), Marks.n))
    if Valid(G.pc) then Out(Ar, "snapshot: " .. SnapshotNow(G.pc, Attempt(function() return G.pc.Pawn end), G.other)) end
    Out(Ar, string.format("riding together: %s (guest), rooms held: %s (host); %d rides along, %d missed; %d holds now; last: %s",
        Set.ride_along and "on" or "off", Set.hold_rooms and "on" or "off", Ride.done, Ride.missed, #Ride.holds, Ride.last))
    Out(Ar, string.format("leaderboard: co-op climbs kept off (coop_scoring %s, hooks %s/%s); this climb %s; %d play modes emptied; last: %s",
        Set.coop_scoring, Board.hooked.begin and "in" or "OUT", Board.hooked["end"] and "in" or "OUT",
        Board.ended and "ended" or (Board.coop and "had a partner" or "solo so far"), Board.emptied, Board.last))
    local LiftsOff = 0
    for _ in pairs(Lifts.off) do LiftsOff = LiftsOff + 1 end
    Out(Ar, string.format("lifts: prompts off on %d elevators here (guest); %d restarted (host); last: %s", LiftsOff, Lifts.restarted, Lifts.last))
    Out(Ar, "partner loadout: " .. (Set.keep_loadout and "kept" or "off") .. (#Kept > 0 and ("; " .. table.concat(Kept, "; ")) or "; nothing kept yet")
        .. "; last: " .. Keep.last)
    local P = Stats.partner
    Out(Ar, string.format("panel: %s; kills: you %d, partner %d; your play mode: score %s, x%s; %s%s",
        Set.panel and "on" or "off", Stats.kills, Stats.otherKills, tostring(Stats.mine.score), tostring(Stats.mine.mult),
        G.role == "guest" and (P and string.format("the host's line: score %s, x%s, %.0f s ago (%d received)", tostring(P.score),
            tostring(P.mult), os.clock() - P.at, Stats.received) or "no line from the host yet")
            or string.format("%d lines sent to the guest", Stats.seq), Stats.sendProblem and ("; sending: " .. Stats.sendProblem) or ""))
    for _, E in ipairs(G.events) do Out(Ar, "  " .. E) end
end

RegisterConsoleCommandHandler(COMMAND, function(FullCommand, Parameters, Ar)
    local Words = {}
    if type(Parameters) == "table" then
        for _, P in ipairs(Parameters) do Words[#Words + 1] = tostring(P):lower() end
    end
    if #Words == 0 and type(FullCommand) == "string" then
        for W in FullCommand:gmatch("%S+") do Words[#Words + 1] = W:lower() end
        table.remove(Words, 1)
    end
    local Word, Arg = Words[1] or "status", Words[2]
    local Ok, Err = pcall(function()
        if Word == "status" then
            Status(Ar)
        elseif Word == "go" then
            GoNow(Ar)
        elseif Word == "coop" then
            OpenCoop(Ar)
        elseif Word == "mark" then
            local Comment = type(FullCommand) == "string" and FullCommand:match("^%S+%s+%S+%s+(.+)$") or nil
            MarkNow(Ar, Comment)
        elseif Word == "gates" then
            GatesStatus(Ar)
        elseif Word == "fadein" then
            local PC = G.pc
            local Done, How = false, "no player controller"
            local Released = nil
            if Valid(PC) then
                Done, How = FadeIn(PC, true)
                if not Fade.Busy() then Released = Fade.Unhold(PC) end
            end
            Out(Ar, "fade in: " .. (Done and "done, " or "FAILED, ") .. tostring(How) .. (Released and ("; " .. Released) or ""))
        elseif Word == "tether" and (Arg == "off" or Arg == "game" or Arg == "auto") then
            Tether.override = Arg ~= "auto" and Arg or nil
            TetherTick(os.clock(), true)
            Out(Ar, "tether: " .. Tether.last .. (Tether.override and "" or " (auto: off in the Tower, the game's outside)"))
        elseif Word == "panel" and (Arg == "on" or Arg == "off") then
            Set.panel = Arg == "on"
            if not Set.panel then RemovePanel() end
            Out(Ar, "panel " .. Arg .. " for this session")
        elseif Word == "lift" then
            Lifts.ByHand(Ar)
        elseif Word == "reload" then
            LoadSettings(Ar)
            SyncLog()
            Tether.checked, Gates.checked = -1e9, -1e9
            RemovePanel()
            Out(Ar, "settings.lua read again (a new go key needs a restart)")
        else
            Out(Ar, "usage: " .. COMMAND .. " [status|go|coop|mark <note>|fadein|gates|lift|tether off|tether game|tether auto|panel on|panel off|reload]")
        end
    end)
    if not Ok then Out(Ar, COMMAND .. " " .. Word .. " failed: " .. tostring(Err)) end
    return true
end)

-- Start ------------------------------------------------------------------------------------------------

LoadSettings(nil)
SyncLog()

local function BindKey(What, Name, ModifierName, Action)
    local Ok, Err = pcall(function()
        local K = Key[Name]
        if K == nil then error("UE4SS has no key named " .. Name) end
        local Handler = function() ExecuteInGameThread(function() pcall(Action, nil) end) end
        local Modifier = ({ shift = "SHIFT", control = "CONTROL", alt = "ALT" })[ModifierName]
        if Modifier then
            RegisterKeyBind(K, { ModifierKey[Modifier] }, Handler)
        else
            RegisterKeyBind(K, Handler)
        end
    end)
    Out(nil, What .. " " .. (ModifierName ~= "none" and (ModifierName .. "+") or "") .. Name .. ": " ..
        tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
end
if Set.coop_key == Set.go_key and Set.coop_modifier == Set.go_modifier then
    Out(nil, "settings.lua: coop_key is go_key; the co-op key is left off (redux_coop coop still works)")
else
    BindKey("co-op key", Set.coop_key, Set.coop_modifier, OpenCoop)
end
BindKey("go key", Set.go_key, Set.go_modifier, GoNow)
if (Set.mark_key == Set.go_key and Set.mark_modifier == Set.go_modifier)
    or (Set.mark_key == Set.coop_key and Set.mark_modifier == Set.coop_modifier) then
    Out(nil, "settings.lua: mark_key is the go or co-op key; the mark key is left off (redux_coop mark still works)")
else
    BindKey("mark key", Set.mark_key, Set.mark_modifier, function() MarkNow(nil, nil) end)
end
Out(nil, Core.VERSION .. " loaded, untested: tether " .. (Set.tether_off and "off in the Tower" or "left to the game") ..
    ", go to host " .. (Set.follow and "on" or "by hand only") .. ", black screen fix " .. (Set.fade_fix and "on" or "off") ..
    ", panel " .. (Set.panel and "on" or "off") .. "; '" .. COMMAND .. "' for the status")
