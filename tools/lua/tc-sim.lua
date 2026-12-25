-- TowerCoop in a simulated co-op Tower (compose.yaml: docker compose run --rm tc-sim). The real main.lua and
-- tc_core.lua run on tools/lua/fake/ue4ss.lua's stand-in for UE4SS, once as the guest's PC, once as the
-- host's and once alone, each in a Lua process of its own. The game around them is made up here from the
-- findings main.lua relies on (README.md, "How it works"): a map whose rooms are 100 m slices, rooms loaded
-- or not, a tether state, a play mode with a score. What it checks is TowerCoop's own logic and the calls
-- it makes; how the game answers them is seen only in game. Exits 1 if any check fails.

local RealPrint = print
local Scenario = arg and arg[1]

if not Scenario then
    local Failed = {}
    for _, Name in ipairs({ "guest", "host", "solo" }) do
        local Ok = os.execute("lua5.4 /repo/tools/lua/tc-sim.lua " .. Name)
        if not Ok then Failed[#Failed + 1] = Name end
    end
    RealPrint(#Failed == 0 and "tc-sim: all scenarios passed" or ("tc-sim: FAILED in " .. table.concat(Failed, ", ")))
    os.exit(#Failed == 0 and 0 or 1)
end

package.path = "/repo/tools/lua/fake/?.lua;/repo/TowerCoop/Scripts/?.lua;" .. package.path
local Fake = require("ue4ss")

local Passed, Failed = 0, 0
local function Check(Name, Ok, Detail)
    if Ok then
        Passed = Passed + 1
    else
        Failed = Failed + 1
        RealPrint("FAIL " .. Scenario .. ": " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
    end
end
local function Logged(Pattern)
    for _, Line in ipairs(Fake.log) do
        if Line:find(Pattern, 1, true) then return Line end
    end
    return nil
end
local function Count(Pattern)
    local N = 0
    for _, Line in ipairs(Fake.log) do
        if Line:find(Pattern, 1, true) then N = N + 1 end
    end
    return N
end

-- Every fake object answers GetAddress, as UE4SS's do.
local Meta = getmetatable(Fake.PC)
local OldIndex = Meta.__index
Meta.__index = function(Object, Key)
    if Key == "GetAddress" then return function(Self) return tostring(rawget(Self, "__name")) .. "@" .. string.format("%p", Self) end end
    return OldIndex(Object, Key)
end

local function Param(V) return { get = function() return V end } end
local function Fire(Path, ...)
    local H = Fake.hooks[Path]
    if not H then error("no hook " .. Path) end
    H.pre(...)
end
local function Obj(ClassName, Fields, Methods, Path)
    local O = Fake.Class(ClassName, nil, Methods or {}).Make(nil, ClassName .. "_0")
    for K, V in pairs(Fields or {}) do O[K] = V end
    if Path then Fake.paths[Path] = O end
    return O
end

-- The world -------------------------------------------------------------------------------------------

local W = {
    multi = Scenario ~= "solo", client = Scenario == "guest", biome = 1, state = 2, tether = 0,
    loaded = { [0] = true, [1] = true }, score = nil, mult = nil, snapBack = false,
    fades = {}, notices = {}, signals = {}, messages = {}, tethers = {},
}

local function Movement(Mode)
    return Obj("CharacterMovementComponent", { MovementMode = Mode },
        { StopMovementImmediately = function(Self) Self.__stopped = (Self.__stopped or 0) + 1 end })
end
local PawnMethods = {
    K2_GetActorLocation = function(Self) return { X = Self.__pos.X, Y = Self.__pos.Y, Z = Self.__pos.Z } end,
    K2_GetActorRotation = function() return { Pitch = 0, Yaw = 90, Roll = 0 } end,
    K2_TeleportTo = function(Self, Spot)
        Self.__teleports = (Self.__teleports or 0) + 1
        if not W.snapBack then Self.__pos = { X = Spot.X, Y = Spot.Y, Z = Spot.Z } end
        return true
    end,
    K2_SetActorLocationAndRotation = function(Self, Spot) Self.__pos = { X = Spot.X, Y = Spot.Y, Z = Spot.Z } end,
    -- The game keeps it on every PC from the replicated index (RE-P050); here it follows the map.
    GetCurrentRoomIndex = function(Self) return W.RoomAt(Self.__pos) end,
}
local function Pawn(Name, Pos, Role)
    local P = Fake.Class("BP_PlayerCharacter_C", nil, PawnMethods).Make(nil, Name)
    P.__pos, P.CharacterMovement, P.DownedState, P.Role = Pos, Movement(1), 0, Role
    return P
end

local Me = Pawn("Me", { X = 500, Y = 0, Z = 0 }, W.client and 2 or 3)
local Other = Scenario ~= "solo" and Pawn("Other", { X = 15000, Y = 0, Z = 0 }, W.client and 1 or 3) or nil
W.other = Other

local Camera = Obj("PlayerCameraManager", nil, {
    StartCameraFade = function(_, From, To, Duration) W.fades[#W.fades + 1] = { From, To, Duration } end,
})
local Tether = Obj("PlayerTetheringComponent", nil, {
    GetCurrentTetheringState = function() return W.tether end,
    ServerTetherToOtherPlayer = function(_, Reason) W.tethers[#W.tethers + 1] = Reason end,
})
local PC = Fake.PC
rawget(PC, "__methods").IsLocalController = function() return true end
PC.Pawn, PC.PlayerCameraManager, PC.TetheringComponent = Me, Camera, Tether

-- On the host the guest's controller is there too, and UEHelpers may hand it out first.
local GuestPC = nil
if Scenario == "host" then
    GuestPC = Obj("BP_TouristPlayerController_C", { Pawn = Other }, {
        IsLocalController = function() return false end,
        ClientMessage = function(_, Text, Type) W.messages[#W.messages + 1] = { text = Text, type = Type } end,
    })
    Other.Controller = GuestPC
end
W.uehelpers = GuestPC or PC
package.loaded["UEHelpers"] = { GetPlayerController = function() return W.uehelpers end }

-- Rooms are 100 m slices along X, from 0 to 1 km; high above (riding) or far below (falling) is no room.
function W.RoomAt(Pos)
    if Pos.Z > 50000 or Pos.Z < -20000 then return -1 end
    local R = math.floor(Pos.X / 10000)
    if R < 0 or R > 9 then return -1 end
    return R
end
local Map = Obj("LevelGenMapIngame", nil, {
    GetPositionRoomIndex = function(_, Pos) return W.RoomAt(Pos) end,
    GetRoomName = function(_, R) return R == 7 and "TT_Boss_06" or ("TT_Room_" .. tostring(R)) end,
})
local Biomes = Obj("BiomeManager", nil, {
    GetCurrentBiome = function() return W.biome end,
    GetCurrentBiomeState = function() return W.state end,
})
Obj("TouristHelperLibrary", nil, {
    GetBiomeManager = function() return Biomes end,
    GetCurrentBiomeMap = function() return Map end,
}, "/Script/Returnal.Default__TouristHelperLibrary")
Obj("TouristGameplayStatics", nil, {
    GetLocalPlayerController = function() return PC end,
    GetOtherPlayerCharacter = function() return W.other end,
    IsRoomLoaded = function(_, _, Room) return W.loaded[Room] == true end,
}, "/Script/Returnal.Default__TouristGameplayStatics")
Obj("TouristMultiplayerStatics", nil, {
    IsMultiplayer = function() return W.multi end,
    IsMultiplayerClient = function() return W.client end,
}, "/Script/Returnal.Default__TouristMultiplayerStatics")
local Relay = Obj("ServerRelay", nil, {
    ServerSendGenericSignalFromClient = function(_, From, Text) W.signals[#W.signals + 1] = { from = From, text = Text } end,
})
Obj("ServerRelay", nil, { Get = function() return Relay end }, "/Script/Returnal.Default__ServerRelay")
Obj("TouristPlayerController", nil, { GetServerRelay = function() return Relay end })
Obj("TouristHUD", nil, {
    HUDShowOverlayNotification = function(_, _, Text) W.notices[#W.notices + 1] = Text:ToString() end,
}, "/Script/Returnal.Default__TouristHUD")
local Asset = Obj("PlayerTetheringSettings", { DefaultSettings = { TriggerDistanceHorizontal = 13000,
    TriggerDistanceVertical = 10000, WarningDistanceHorizontal = 10000, WarningDistanceVertical = 7500 } }, nil,
    "/Game/Gameplay/Player/Data/DA_PlayerTetheringSettings.DA_PlayerTetheringSettings")
local PlayMode = Obj("TimelessTowerPlayMode", nil, {
    GetCurrentScore = function() return W.score end,
    GetCurrentScoreMultiplier = function() return W.mult end,
})
local TowerManager = Obj("TimelessTowerManager", nil, { GetPlayMode = function() return W.playMode end })
local GameInstance = Obj("BP_TouristGameInstance_C", nil, { GetTimelessTowerManager = function() return TowerManager end })
rawget(Fake.paths["/Script/Engine.Default__GameplayStatics"], "__methods").GetGameInstance = function() return GameInstance end

local Panels = {}
local TextBlock = Fake.Class("TextBlock", nil, { SetJustification = function(Self, J) Self.Justification = J end })
Fake.Class("WBP_BorderHeadingText_C", "/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C", {
    IsInViewport = function(Self) return Self.__inViewport == true end,
    AddToViewport = function(Self) Self.__inViewport = true; Panels[#Panels + 1] = Self end,
    RemoveFromParent = function(Self) Self.__inViewport = false end,
    SetAlignmentInViewport = function(Self, A) Self.__align = A end,
    SetPositionInViewport = function(Self, P) Self.__at = P end,
    SetVisibility = function(Self, V) Self.Visibility = V end,
    SetFontFamily = function() end,
    SetFontSize = function(Self, N) Self.__size = N end,
    SetShadowOffset = function() end,
    SetShadowColorAndOpacity = function() end,
    SetText = function(Self, T) Self.__text = T:ToString() end,
}, function(Widget) Widget.TextWidget = TextBlock.Make(Widget) end)
Obj("WidgetLayoutLibrary", nil, { GetViewportSize = function() return { X = 1920, Y = 1080 } end }, "/Script/UMG.Default__WidgetLayoutLibrary")
Obj("Font", nil, nil, "/Game/UI/Fonts/SourceCodePro-SemiBold_Font.SourceCodePro-SemiBold_Font")

local function Panel()
    local Last = Panels[#Panels]
    if Last and Last.__inViewport then return Last end
    return nil
end
local function Distance(A, B) return math.sqrt((A.X - B.X) ^ 2 + (A.Y - B.Y) ^ 2 + (A.Z - B.Z) ^ 2) end
local function AllAt(N)
    for _, V in pairs(Asset.DefaultSettings) do if V ~= N then return false end end
    return true
end
local function Game()
    local D = Asset.DefaultSettings
    return D.TriggerDistanceHorizontal == 13000 and D.TriggerDistanceVertical == 10000
        and D.WarningDistanceHorizontal == 10000 and D.WarningDistanceVertical == 7500
end

-- The mod ---------------------------------------------------------------------------------------------

local Chunk, Err = loadfile("/repo/TowerCoop/Scripts/main.lua")
Check("main.lua loads", Chunk ~= nil, Err)
local Ok, RunErr = pcall(Chunk)
Check("main.lua runs", Ok, RunErr)
Check("loaded line", Logged("[TowerCoop] 0.1.0 loaded, untested") ~= nil, Fake.log[#Fake.log])
Check("settings.lua read without a warning", Logged("settings.lua:") == nil and Logged("the defaults are used") == nil)
Check("the go key", #Fake.keybinds == 1 and Fake.keybinds[1].key == "F3" and Logged("go key F3: true"))
Check("ClientMessage hooked at load", Fake.hooks["/Script/Engine.PlayerController:ClientMessage"] ~= nil)
Check("nothing polls before the first pawn restart", #Fake.queue == 0)

Fire("/Script/Engine.PlayerController:ClientRestart", Param(PC))
Fake.Run(0.1)
Check("started at the first pawn restart", Logged("started: polling every 250 ms") ~= nil)
Check("game hooks registered", Fake.hooks["/Script/Returnal.AdrenalineComponent:OnEnemyKilled"] ~= nil)

Fake.Run(1.5)
Check("role", Logged("this PC is " .. Scenario) ~= nil)
Check("outside the Tower the tether is the game's", Game())
Check("outside the Tower no panel", Panel() == nil)

-- Into the Tower.
W.biome = 13
Fake.Run(0.6)
Check("in the Tower: the tether's four distances at 9,999,999", AllAt(9999999), Asset.DefaultSettings.TriggerDistanceHorizontal)
Check("in the Tower: logged with the game's own values", Logged("tether off: all four at 9999999 (the game's: trigger 13000/10000, warning 10000/7500)") ~= nil)

if Scenario == "guest" then
    -- The guest arrives in the Tower biome away from the host: a section follow moves it after 1.5 s.
    Fake.Run(2.5)
    Check("entering the Tower moves the guest to the host", Distance(Me.__pos, Other.__pos) < 200,
        string.format("%.0f cm", Distance(Me.__pos, Other.__pos)))
    Check("that move stopped the guest's momentum", (Me.CharacterMovement.__stopped or 0) >= 1)
    Fake.Run(2)
    Check("and it held", Logged("you are 0 m from the host") ~= nil or Logged("go to host (a new section): you are") ~= nil)

    -- The host rides to room 2 (above the rooms while riding), which this PC has not loaded yet.
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 20000, Y = 0, Z = 60000 }, 5
    Fake.Run(2)
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 25000, Y = 0, Z = 8000 }, 1
    local Before = Me.__teleports or 0
    Fake.Run(3)
    Check("no move while the host's room is not loaded here", (Me.__teleports or 0) == Before)
    local Status = table.concat(Fake.Command("towercoop") or {}, "\n")
    Check("status says what the follow waits for", Status:find("the host's room is not loaded here yet", 1, true) ~= nil, Status)
    W.loaded[2] = true
    Fake.Run(0.5)
    Check("moved once room 2 is loaded", Distance(Me.__pos, Other.__pos) < 200)

    -- The host enters the boss room: in within 0.75 s.
    W.loaded[7] = true
    Other.__pos = { X = 75000, Y = 0, Z = 0 }
    Fake.Run(0.75)
    Check("into the boss room at once", Distance(Me.__pos, Other.__pos) < 200, string.format("%.0f cm", Distance(Me.__pos, Other.__pos)))
    Check("the boss room got a notice", W.notices[#W.notices] and W.notices[#W.notices]:find("boss room", 1, true) ~= nil,
        W.notices[#W.notices])

    -- The black screen: TeleportTriggered, then Disabled.
    W.tether = 3
    Fake.Run(1)
    W.tether = 5
    Fake.Run(0.5)
    Check("faded back in after TeleportTriggered then Disabled", #W.fades == 1 and W.fades[1][1] == 1 and W.fades[1][2] == 0,
        #W.fades)
    W.tether = 3
    Fake.Run(1)
    W.tether = 4
    Fake.Run(1)
    W.tether = 0
    Fake.Run(0.5)
    Check("an arrival is left to the game", #W.fades == 1)
    -- During a section load the fade waits for Running.
    W.tether = 3
    Fake.Run(1)
    W.tether, W.state = 5, 1
    Fake.Run(2)
    Check("no fade while the section loads", #W.fades == 1)
    W.state = 2
    Fake.Run(0.5)
    Check("the fade once the biome runs", #W.fades == 2)
    W.tether = 0

    -- The numbers: two kills of the guest's and one of the host's, both counted here; the guest has no
    -- play mode (RE-P050), and sends nothing.
    local Adrenaline = Obj("AdrenalineComponent", nil, { GetOwner = function() return Me end })
    local HostAdrenaline = Obj("AdrenalineComponent", nil, { GetOwner = function() return Other end })
    Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(Adrenaline))
    Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(Adrenaline))
    Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(HostAdrenaline))
    Fake.Run(2)
    Check("the guest's PC sends nothing", #W.signals == 0 and Logged("were not sent") == nil)
    local P = Panel()
    Check("before the host's line: its kills counted here", P and P.__text and P.__text:find("Host", 1, true)
        and P.__text:find("no line from the host's PC yet", 1, true), P and P.__text)
    -- The host's line arrives.
    Fire("/Script/Engine.PlayerController:ClientMessage", Param(PC), Param("TowerCoop1 n=3 k=4 s=900 m=1.20"), Param(FName("TowerCoop")))
    Fire("/Script/Engine.PlayerController:ClientMessage", Param(PC), Param("Some other console line"), Param(FName("None")))
    Fake.Run(0.6)
    P = Panel()
    Check("the panel is up in the Tower", P ~= nil)
    local Rows = {}
    for L in ((P and P.__text) or ""):gmatch("[^\n]+") do Rows[#Rows + 1] = L end
    Check("the guest's row: two kills, no score", Rows[2] and Rows[2]:find("^You%s+2%s+none") ~= nil, Rows[2])
    Check("the host's row: its line", Rows[3] and Rows[3]:find("^Host%s+4%s+900%s+x1.2") ~= nil, Rows[3])
    Check("the panel sits upper left", P and P.__at and P.__at.X == 16 and math.abs(P.__at.Y - 216) < 1e-6 and P.__align.X == 0)
    -- Nothing is ever written to the play mode.
    Check("the play mode is only read", rawget(PlayMode, "TotalScore") == nil)

    -- A long fall.
    Me.__pos, Me.CharacterMovement.MovementMode = { X = 75000, Y = 0, Z = -30000 }, 3
    Fake.Run(3)
    Check("a short fall is left alone", Me.__pos.Z == -30000)
    Fake.Run(2)
    Check("a long fall moves the guest", Distance(Me.__pos, Other.__pos) < 200)
    Me.CharacterMovement.MovementMode = 1

    -- The server puts the guest back: three tries, then a notice.
    W.snapBack = true
    W.loaded[8] = true
    Other.__pos = { X = 85000, Y = 0, Z = 0 }
    Fake.Run(12)
    Check("three tries when a move does not hold", Count("the move did NOT hold") == 3, Count("the move did NOT hold"))
    Check("a notice after the last", W.notices[#W.notices]:find("did not hold", 1, true) ~= nil, W.notices[#W.notices])
    W.snapBack = false

    -- The go key, and the game's tether as the method.
    Me.__pos = { X = 500, Y = 0, Z = 0 }
    Fake.keybinds[1].handler()
    Fake.Run(0.5)
    Check("the go key moves at once", Distance(Me.__pos, Other.__pos) < 200)
    Check("the go key also clears a black screen", #W.fades == 3)

    -- The tether by hand, then back to auto.
    local Lines = table.concat(Fake.Command("towercoop tether game") or {}, "\n")
    Check("towercoop tether game puts the game's values back", Game(), Lines)
    Fake.Command("towercoop tether auto")
    Check("towercoop tether auto: off again in the Tower", AllAt(9999999))
elseif Scenario == "host" then
    Check("the local controller, not the guest's", Logged("this PC is host") ~= nil)
    -- The host never moves anyone, however far apart.
    Other.__pos = { X = 95000, Y = 0, Z = 0 }
    Fake.Run(5)
    Check("the host's PC moves nobody", (Me.__teleports or 0) == 0 and (Other.__teleports or 0) == 0 and #W.tethers == 0)
    -- The host's numbers go to the guest's controller; the guest's kills are counted here.
    local Adrenaline = Obj("AdrenalineComponent", nil, { GetOwner = function() return Me end })
    local GuestAdrenaline = Obj("AdrenalineComponent", nil, { GetOwner = function() return Other end })
    Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(Adrenaline))
    for _ = 1, 3 do Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(GuestAdrenaline)) end
    W.playMode, W.score, W.mult = PlayMode, 4200, 2
    Fake.Run(2)
    local M = W.messages[#W.messages]
    Check("the host's line goes to the guest with ClientMessage", M and M.text:find("k=1 s=4200 m=2.00", 1, true) ~= nil, M and M.text)
    Check("no relay signal is sent from the host", #W.signals == 0)
    local Before = #W.messages
    Fake.Run(3)
    Check("no line again before 5 s without a change", #W.messages == Before, #W.messages - Before)
    Fake.Run(2.5)
    Check("a repeat after 5 s", #W.messages == Before + 1, #W.messages - Before)
    -- A line on the host's own ClientMessage is not taken as the partner's.
    Fire("/Script/Engine.PlayerController:ClientMessage", Param(PC), Param("TowerCoop1 n=9 k=9 s=999 m=9.00"), Param(FName("TowerCoop")))
    Fake.Run(0.6)
    local P = Panel()
    local Rows = {}
    for L in ((P and P.__text) or ""):gmatch("[^\n]+") do Rows[#Rows + 1] = L end
    Check("the host's row", Rows[2] and Rows[2]:find("^You%s+1%s+4,200%s+x2.0") ~= nil, Rows[2])
    Check("the guest's row on the host's screen: three kills, no score", Rows[3] and Rows[3]:find("^Guest%s+3%s+none") ~= nil, Rows[3])
    -- A downed partner.
    Other.DownedState = 5
    Fake.Run(0.5)
    Check("the host is told the partner is down", W.notices[#W.notices] and W.notices[#W.notices]:find("partner is down", 1, true) ~= nil,
        W.notices[#W.notices])
    local Notices = #W.notices
    Fake.Run(2)
    Check("once", #W.notices == Notices)
    -- The go key on the host.
    Fake.keybinds[1].handler()
    Fake.Run(0.3)
    Check("the go key on the host says it is the guest's", W.notices[#W.notices]:find("only the guest", 1, true) ~= nil)
    -- A new climb (another play mode): kills start again.
    W.playMode = Obj("TimelessTowerPlayMode", nil, { GetCurrentScore = function() return 0 end, GetCurrentScoreMultiplier = function() return 1 end })
    Fake.Run(1.5)
    Check("a new play mode starts the kills again", Logged("the kills start again from 0") ~= nil)
else -- solo
    Fake.Run(3)
    Check("alone: no panel", Panel() == nil)
    Check("alone: nothing sent", #W.signals == 0 and #W.messages == 0)
    Check("alone: nobody moved", (Me.__teleports or 0) == 0)
end

-- Out of the Tower again.
W.biome = 1
Fake.Run(0.6)
Check("out of the Tower: the game's distances back", Game(), Asset.DefaultSettings.TriggerDistanceHorizontal)
Check("out of the Tower: the panel goes", Panel() == nil)

local StatusLines = Fake.Command("towercoop") or {}
Check("status", #StatusLines >= 5 and StatusLines[1]:find("0.1.0, untested", 1, true) ~= nil, StatusLines[1])
Check("usage on a wrong word", (Fake.Command("towercoop fly") or {})[1]:find("usage", 1, true) ~= nil)
Check("no task error", Logged("TASK ERROR") == nil, Logged("TASK ERROR"))
Check("no poll error", Logged("the poll stopped on an error") == nil, Logged("the poll stopped on an error"))
Check("no hook error", Logged("(logged once)") == nil, Logged("(logged once)"))

RealPrint(string.format("tc-sim %s: %d passed, %d failed", Scenario, Passed, Failed))
os.exit(Failed == 0 and 0 or 1)
