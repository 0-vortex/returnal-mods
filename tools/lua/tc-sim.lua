-- TowerCoop in a simulated co-op Tower (compose.yaml: docker compose run --rm tc-sim). The real main.lua and
-- tc_core.lua run on tools/lua/fake/ue4ss.lua's stand-in for UE4SS, once as the guest's PC, once as the
-- host's, once alone, and once as the host's at the Tower's gates with client_triggers "all" (a copy of the
-- folder in /tmp with that setting changed), each in a Lua process of its own. The game around them is made up here from the
-- findings main.lua relies on (README.md, "How it works"): a map whose rooms are 100 m slices, rooms loaded
-- or not, a tether state, a play mode with a score. What it checks is TowerCoop's own logic and the calls
-- it makes; how the game answers them is seen only in game. Exits 1 if any check fails.

local RealPrint = print
local Scenario = arg and arg[1]

if not Scenario then
    local Failed = {}
    for _, Name in ipairs({ "guest", "host", "solo", "gates" }) do
        local Ok = os.execute("lua5.4 /repo/tools/lua/tc-sim.lua " .. Name)
        if not Ok then Failed[#Failed + 1] = Name end
    end
    RealPrint(#Failed == 0 and "tc-sim: all scenarios passed" or ("tc-sim: FAILED in " .. table.concat(Failed, ", ")))
    os.exit(#Failed == 0 and 0 or 1)
end

-- Each scenario runs on its own copy of the folder, so a setting can be changed for it.
local Root = "/tmp/tc-" .. Scenario
assert(os.execute("rm -rf " .. Root .. " && cp -r /repo/TowerCoop " .. Root))
local function EditSettings(From, To)
    local F = assert(io.open(Root .. "/settings.lua", "rb"))
    local Text = F:read("a")
    F:close()
    local New, N = Text:gsub(From, To)
    assert(N == 1, "settings.lua has no " .. From)
    F = assert(io.open(Root .. "/settings.lua", "wb"))
    F:write(New)
    F:close()
end
if Scenario == "gates" then
    EditSettings('client_triggers = "door"', 'client_triggers = "all"')
end
-- The guest's and the host's first scoring checks are of coop_scoring "none"; each switches to "display" after.
if Scenario == "guest" or Scenario == "host" then EditSettings('coop_scoring = "display"', 'coop_scoring = "none"') end
package.path = "/repo/tools/lua/fake/?.lua;" .. Root .. "/Scripts/?.lua;" .. package.path
local Fake = require("ue4ss")
local CoreSim = dofile(Root .. "/Scripts/tc_core.lua")
local Version = CoreSim.VERSION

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

-- Every fake object answers GetAddress, as UE4SS's do. One made with CountReads keeps its fields apart, so that each
-- read of a field, and each method looked up on it, is counted in its __reads: what the mod reads of it (0.10.0). One
-- with __throw[key] set errs at that key, as a property the game can't read; its raw field has to be cleared first.
local Meta = getmetatable(Fake.PC)
local OldIndex = Meta.__index
Meta.__index = function(Object, Key)
    local Reads = rawget(Object, "__reads")
    if Reads then Reads[Key] = (Reads[Key] or 0) + 1 end
    local Throw = rawget(Object, "__throw")
    if Throw and Throw[Key] then error("the game can't read " .. tostring(Key) .. " here", 2) end
    if Key == "GetAddress" then
        return function(Self) return rawget(Self, "__address") or (tostring(rawget(Self, "__name")) .. "@" .. string.format("%p", Self)) end
    end
    local Fields = rawget(Object, "__fields")
    if Fields and Fields[Key] ~= nil then return Fields[Key] end
    return OldIndex(Object, Key)
end
Meta.__newindex = function(Object, Key, Value)
    local Fields = rawget(Object, "__fields")
    if Fields then Fields[Key] = Value else rawset(Object, Key, Value) end
end
local function CountReads(O)
    rawset(O, "__fields", {})
    rawset(O, "__reads", {})
    return O
end
local function Reads(O) return rawget(O, "__reads") end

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
    fades = {}, notices = {}, signals = {}, messages = {}, tethers = {}, holds = {},
    relayDown = Scenario == "guest", flagFailures = 0,
}

-- TowerCoop's log lines for the partner (0.6.0) among the lines sent (W.messages or W.signals), and the rest.
local function LogLines(List)
    local Out = {}
    for _, M in ipairs(List) do
        local D = CoreSim.DecodeLog(M.text)
        if D then Out[#Out + 1] = D end
    end
    return Out
end
local function OtherLines(List)
    local Out = {}
    for _, M in ipairs(List) do
        if not CoreSim.DecodeLog(M.text) then Out[#Out + 1] = M end
    end
    return Out
end
local function AnyLine(Lines, Kind, Text)
    for _, D in ipairs(Lines) do
        if D.kind == Kind and D.text:find(Text, 1, true) then return D end
    end
    return nil
end
local function Numbered(Lines)
    for i, D in ipairs(Lines) do
        if D.seq ~= i then return false, "line " .. i .. " is numbered " .. tostring(D.seq) end
    end
    return #Lines > 0, #Lines
end
local function LogFiles()
    local Files = {}
    local P = io.popen("ls " .. Root .. "/logs 2>/dev/null")
    if P then
        for Name in P:lines() do
            if Name:match("^towercoop%-.*%.log$") then Files[#Files + 1] = Root .. "/logs/" .. Name end
        end
        P:close()
    end
    return Files
end
local function FileText(Path)
    local F = Path and io.open(Path, "rb")
    if not F then return "" end
    local Text = F:read("a")
    F:close()
    return Text
end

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
    -- The engine's own getter of the Controller property.
    GetController = function(Self) return Self.Controller end,
}
local function Pawn(Name, Pos, Role)
    local P = Fake.Class("BP_PlayerCharacter_C", nil, PawnMethods).Make(nil, Name)
    P.__pos, P.CharacterMovement, P.DownedState, P.Role = Pos, Movement(1), 0, Role
    P.SafeLocationComponent = Fake.Class("SafeLocationComponent", nil, {
        GetSafeLocation = function(Self) return Self.__safe end,
        SetSafeLocationAndRotationWithoutAuthority = function(Self, L) Self.__safe = { X = L.X, Y = L.Y, Z = L.Z } end,
        -- The host's own setter, on the host's copy (RE-P073).
        SetSafeLocationAndRotation = function(Self, L)
            Self.__safe, Self.__hostSet = { X = L.X, Y = L.Y, Z = L.Z }, (Self.__hostSet or 0) + 1
        end,
    }).Make(P)
    P.SafeLocationComponent.__safe = { X = Pos.X, Y = Pos.Y, Z = Pos.Z }
    P.CapsuleComponent = Fake.Class("CapsuleComponent", nil, { GetScaledCapsuleHalfHeight = function() return 90 end }).Make(P)
    -- A player state of its own: a new one is a new player (a rejoin), as in game.
    P.PlayerState = Fake.Class("TouristPlayerState", nil, { GetPlayerName = function() return Name == "Me" and "Me" or "Partner" end }).Make(P)
    return P
end

local Me = Pawn("Me", { X = 500, Y = 0, Z = 0 }, W.client and 2 or 3)
local Other = Scenario ~= "solo" and Pawn("Other", { X = 15000, Y = 0, Z = 0 }, W.client and 1 or 3) or nil
W.other = Other

-- The camera's fade amount, as the engine keeps it: the tether's blackout sets it to 1 here, a fade or
-- StopCameraFade takes it where they go.
local Camera = Obj("PlayerCameraManager", { FadeAmount = 0 }, {
    StartCameraFade = function(Self, From, To, Duration)
        W.fades[#W.fades + 1] = { From, To, Duration }
        Self.FadeAmount = To
    end,
    StopCameraFade = function(Self) Self.FadeAmount = 0 end,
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
-- UEHelpers is asked only for the engine (0.9.6): its GetPlayerController searches every object.
local World = Obj("World")
local Engine0 = Obj("GameEngine", { GameViewport = Obj("GameViewportClient", { World = World }) })
package.loaded["UEHelpers"] = {
    GetEngine = function() return Engine0 end,
    GetPlayerController = function() error("UEHelpers.GetPlayerController searches every object: not to be called") end,
}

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
    IsParasite = function(_, Name) return Name:ToString():find("^Parasite") ~= nil end,
    ModifyRoomActiveCountAtLocation = function(_, _, At, On) W.holds[#W.holds + 1] = { at = { X = At.X, Y = At.Y, Z = At.Z }, on = On } end,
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
rawget(PC, "__methods").GetServerRelay = function() if W.relayDown then return nil end return Relay end
Obj("TouristHUD", nil, {
    HUDShowOverlayNotification = function(_, _, Text) W.notices[#W.notices + 1] = Text:ToString() end,
}, "/Script/Returnal.Default__TouristHUD")
-- The four distances are float32 fields in the game: a value is kept as float32 rounds it (0.6.4).
local Distances = { TriggerDistanceHorizontal = 13000, TriggerDistanceVertical = 10000, WarningDistanceHorizontal = 10000,
    WarningDistanceVertical = 7500 }
local DefaultSettings = setmetatable({}, {
    __index = Distances,
    __newindex = function(_, K, V) Distances[K] = string.unpack("f", string.pack("f", V)) end,
    __pairs = function() return next, Distances, nil end,
})
local Asset = Obj("PlayerTetheringSettings", { DefaultSettings = DefaultSettings }, nil,
    "/Game/Gameplay/Player/Data/DA_PlayerTetheringSettings.DA_PlayerTetheringSettings")
local PlayMode = Obj("TimelessTowerPlayMode", nil, {
    GetCurrentScore = function() return W.score end,
    GetCurrentScoreMultiplier = function() return W.mult end,
})
local TowerManager = Obj("TimelessTowerManager", nil, { GetPlayMode = function(Self) return rawget(Self, "PlayMode") end })
-- The garbage collection: a play mode the manager no longer holds goes (RE-P054).
W.playModes = {}
W.console = {} -- the console commands run through KismetSystemLibrary
W.cvars = {} -- what they set; nothing while W.consoleIgnored is set
Obj("KismetSystemLibrary", nil, {
    ExecuteConsoleCommand = function(_, _, Command)
        W.console[#W.console + 1] = Command
        local Name, Value = Command:match("^(%S+) (%S+)$")
        if Name and not W.consoleIgnored then W.cvars[Name] = tonumber(Value) end
    end,
    -- 0 for a variable it doesn't know, as the engine's getter gives.
    GetConsoleVariableIntValue = function(_, Name) return W.cvars[Name] or 0 end,
    CollectGarbage = function()
        -- Only asked for: the engine collects at its next world tick (0.6.4).
        ExecuteWithDelay(50, function()
            for _, M in ipairs(W.playModes) do
                if rawget(TowerManager, "PlayMode") ~= M then rawset(M, "__alive", false) end
            end
        end)
    end,
}, "/Script/Engine.Default__KismetSystemLibrary")
-- A climb's begin and end, as the game runs them: the hooks' callbacks around the native bodies.
local function BeginClimb()
    local H = Fake.hooks["/Script/Returnal.TimelessTowerManager:BeginTimelessTower"]
    H.pre(Param(TowerManager))
    local Mode = Fake.Class("TimelessTowerPlayMode", nil, {
        GetCurrentScore = function() return W.score end,
        GetCurrentScoreMultiplier = function() return W.mult end,
    }).Make(nil)
    W.playModes[#W.playModes + 1] = Mode
    TowerManager.PlayMode = Mode
    if H.post then H.post(Param(TowerManager)) end
    return Mode
end
local function EndClimb()
    W.submitted = false
    Fake.hooks["/Script/Returnal.TimelessTowerManager:EndTimelessTower"].pre(Param(TowerManager))
    local Mode = rawget(TowerManager, "PlayMode")
    if Mode and rawget(Mode, "__alive") ~= false then W.submitted = true end -- the play mode's end submits
    TowerManager.PlayMode = nil
end
local GameInstance = Obj("BP_TouristGameInstance_C", nil, { GetTimelessTowerManager = function() return TowerManager end })
rawget(Fake.paths["/Script/Engine.Default__GameplayStatics"], "__methods").GetGameInstance = function() return GameInstance end

-- Step 2's classes: the door's condition and node, the two biome triggers, the tether trigger, a box, and
-- the boss room's exit elevator.
local GAME = "/Game/Gameplay/"
local BoxMethods = {
    K2_GetComponentLocation = function(Self) return Self.__at end,
    K2_GetComponentRotation = function(Self) return { Pitch = 0, Yaw = Self.__yaw or 0, Roll = 0 } end,
    GetScaledBoxExtent = function(Self) return Self.__extent end,
    SetBoxExtent = function(Self, E) Self.__extent = { X = E.X, Y = E.Y, Z = E.Z } end,
    K2_SetRelativeLocation = function(Self, L) Self.__relative = L end,
}
local BoxClass = Fake.Class("BoxComponent", "/Script/Engine.BoxComponent", BoxMethods)
local function Trigger(ClassName, Path)
    return Fake.Class(ClassName, Path, {
        GetComponentByClass = function(Self, Class) return Class == BoxClass and Self.__box or nil end,
        K2_GetActorLocation = function(Self) return Self.__box.__at end,
        OnPlayerTethered = function(Self) Self.__released = (Self.__released or 0) + 1 end,
    })
end
local EnterClass = Trigger("BP_BiomeEnterTrigger_C", GAME .. "Blueprints/BP_BiomeEnterTrigger.BP_BiomeEnterTrigger_C")
local LoadClass = Trigger("BP_BiomeLoadUnloadTrigger_C", GAME .. "Blueprints/BP_BiomeLoadUnloadTrigger.BP_BiomeLoadUnloadTrigger_C")
local Spawned = {}
Fake.Class("BP_BiomeTransitionTetherTrigger_C",
    GAME .. "Blueprints/BP_BiomeTransitionTetherTrigger.BP_BiomeTransitionTetherTrigger_C", {
        K2_DestroyActor = function(Self) rawset(Self, "__alive", false) end,
        K2_GetActorLocation = function(Self) return Self.__at end,
    }, function(A)
        A.TetherTrigger = BoxClass.Make(A, "TetherTrigger")
        A.AllowedAreaTrigger = BoxClass.Make(A, "AllowedAreaTrigger")
        A.TetherTrigger.__extent = { X = 50, Y = 50, Z = 50 }
        A.AllowedAreaTrigger.__extent = { X = 50, Y = 50, Z = 50 }
        Spawned[#Spawned + 1] = A
    end)
local ConditionClass = Fake.Class("BPC_InteractConditionMultiplayer_C",
    GAME .. "Components/BPC_InteractConditionMultiplayer.BPC_InteractConditionMultiplayer_C", {})
-- The Pylioid's portal (RE-P067), loaded from the start as the game loads it with its enemy.
local PortalClass = Fake.Class("BP_TT_CrystalLizardPortal_C", GAME .. "Enemies/CrystalLizard/BP_TT_CrystalLizardPortal.BP_TT_CrystalLizardPortal_C",
    { K2_DestroyActor = function(Self) rawset(Self, "__alive", false) end })
local DoorClass = Fake.Class("BP_MistElevatorNode_Tower_C", GAME .. "LevelDesign/BP_MistElevatorNode_Tower.BP_MistElevatorNode_Tower_C",
    { K2_GetActorLocation = function() return { X = -27000, Y = -6000, Z = 107000 } end })
local ElevatorClass = Fake.Class("BP_TimelessTowerElevator_C", nil, {
    K2_GetActorLocation = function(Self) return Self.__at or { X = 76000, Y = 0, Z = 0 } end,
    IsDestinationLoaded = function(Self) return Self.__loaded ~= false end,
    -- The ride on this PC: the pawn it is given rides (RE-P055).
    ExecuteRoute = function(Self, Who, What)
        Self.__rodeBy = What
        What.CharacterMovement.MovementMode = 5
        return true
    end,
    MarkPhaseAsComplete = function(Self) Self.__phaseMarked = (Self.__phaseMarked or 0) + 1 end,
    -- RE-P066: StartFast restarts it; a ride leaves RoutePlayer set until it is over.
    StartFast = function(Self) Self.__started, Self.State = (Self.__started or 0) + 1, 3 end,
    GetDestinationActor = function(Self) return Self.__dest end,
})
-- Begin play (RE-P069): UE4SS's hook on every actor's (RegisterBeginPlayPostHook), which the mod puts in at its
-- load (0.9.7). The elevators' and the door's base node and the triggers' base are their classes' parents, as in game.
local NodeClass = Fake.Class("BP_MistElevatorNode_C", nil, {})
local TriggerClass = Fake.Class("BP_BaseTrigger_C", nil, {})
rawset(ElevatorClass, "__super", NodeClass)
rawset(DoorClass, "__super", NodeClass)
rawset(EnterClass, "__super", TriggerClass)
rawset(LoadClass, "__super", TriggerClass)
local BossClass = Fake.Class("BP_TTBoss_C", nil, {
    ShowBoss = function(Self) Self.__shown = (Self.__shown or 0) + 1 end,
    GetOuter = function(Self) return rawget(Self, "__outer") end,
})
-- Algos's weapons (RE-P077): Blueprint classes below the game's gun and beam bases, each with its super's chain.
local function WeaponClass(ClassName, Super, Full)
    local Class = Fake.Class(ClassName, nil, {
        GetOwner = function(Self) return Self.__owner end,
        SetActorHiddenInGame = function(Self, H) Self.bHidden = H end,
    })
    rawset(Class, "__methods", { GetSuperStruct = function() return Super end })
    rawset(Class, "__full", Full)
    return Class
end
local GunBaseClass = WeaponClass("BPW_GunEnemyWeapon_C", nil,
    "BlueprintGeneratedClass /Game/Gameplay/Enemies/00_Shared/Weapons/BPW_GunEnemyWeapon.BPW_GunEnemyWeapon_C")
local SHOOT = "/Game/Gameplay/Enemies/00_Shared/Weapons/BPW_GunEnemyWeapon.BPW_GunEnemyWeapon_C:ShootBurst"
-- The object's begin play: every callback of the hook, as UE4SS calls them (one that errs is logged).
local function BeginPlay(O)
    for _, F in ipairs(Fake.beginPlay) do
        local Ok, Err = pcall(F, Param(O))
        if not Ok then Fake.log[#Fake.log + 1] = "BEGIN PLAY ERROR: " .. tostring(Err) end
    end
    return #Fake.beginPlay > 0
end
local function Elevator(Room, At, Mode)
    local E = ElevatorClass.Make(nil)
    E.ElevatorRoomIndex, E.__at, E.TransitionMode, E.State = Room, At, Mode or 0, 3
    E.Interactable = Obj("InteractableComponent", nil, { SetLocalInteractionsEnabled = function(Self, V) Self.__local = V end })
    BeginPlay(E)
    return E
end
-- An item pedestal with its 40 m trigger (RE-P081); __overlaps is what the mod last set on that trigger. With Counted
-- the mod's reads of it are counted (CountReads).
local PedestalClass = Fake.Class("BP_ItemBox_CursesL_C", nil, {})
local function Pedestal(HasItem, Counted)
    local P = PedestalClass.Make(nil)
    if Counted then CountReads(P) end
    P.Box_Trigger = Obj("BoxComponent", nil, { SetGenerateOverlapEvents = function(Self, On) Self.__overlaps = On end })
    P.ItemSpawned, P.ItemCollected = HasItem, false
    if HasItem then P.SpawnedItem = Obj("BP_Col_Parasite_C") end
    BeginPlay(P)
    return P
end
local Engine = Fake.paths["/Script/Engine.Default__GameplayStatics"]
-- The game's state (EGameState, RE-P054): Game 2, GameOver 3, Restarting 4.
local GameState = Obj("BP_GameState_C", { CurrentGameState = 2 })
rawget(Engine, "__methods").GetGameState = function() return GameState end
rawget(Engine, "__methods").BeginDeferredActorSpawnFromClass = function(_, _, Class, Transform)
    local A = Class.Make(nil)
    A.__at, A.__rot = Transform.Translation, Transform.Rotation
    A.__deferred = true
    return A
end
rawget(Engine, "__methods").FinishSpawningActor = function(_, A) A.__deferred = false end
-- A trigger of a Tower map, as its level loading makes it.
local function MakeTrigger(Class, Id, Config, At, Extent, Yaw, Address, Name)
    local T = Class.Make(nil)
    if Address then rawset(T, "__address", Address) end
    if Name then rawset(T, "__name", Name) end
    T.TransitionId, T.CanBeTriggeredByClient = FName(Id), false
    T.NextBiomeConfig = Fake.Class("BiomeConfig", nil, {}).Make(nil, Config)
    T.__box = BoxClass.Make(T)
    T.__box.__at, T.__box.__extent, T.__box.__yaw = At, Extent, Yaw
    BeginPlay(T)
    return T
end
rawset(EnterClass, "__path", GAME .. "Blueprints/BP_BiomeEnterTrigger.BP_BiomeEnterTrigger_C")
rawset(LoadClass, "__path", GAME .. "Blueprints/BP_BiomeLoadUnloadTrigger.BP_BiomeLoadUnloadTrigger_C")
-- The Tower's door and its condition, its own component (RE-P069).
local function MakeDoor()
    local C = ConditionClass.Make(nil)
    C.RequiresMultiplayer = false
    local D = DoorClass.Make(nil)
    D.AllowMultiplePlayers, D.BPC_InteractConditionMultiplayer = false, C
    BeginPlay(D)
    return C, D
end

-- The Chronosis and the social manager (RE-P051).
local Devices = {}
-- OnInteract puts the Chronosis in use (Interacting, 3), unless the game is offline: then it only starts
-- connecting (RE-P053).
Fake.Class("BP_SocialLobbyDevice_C", "/Game/Social/Gameplay/Lobby/BP_SocialLobbyDevice.BP_SocialLobbyDevice_C", {
    OnInteract = function(Self, Who)
        Self.__usedBy, Self.__uses = Who, (Self.__uses or 0) + 1
        if not W.offline then Self.CurrentState = 3 end
    end,
    K2_DestroyActor = function(Self) rawset(Self, "__alive", false) end,
}, function(D)
    D.CurrentState = 2
    Devices[#Devices + 1] = D
end)
W.unlocked, W.joinable = true, true
local Social = Fake.Class("TouristSocialManager", nil, {
    HasUnlockedMultiplayer = function() return W.unlocked end,
    InJoinableArea = function() return W.joinable end,
}).Make(nil, "TouristSocialManager_0")
Obj("TouristSocialManager", nil, { GetSocialManager = function() return Social end }, "/Script/Returnal.Default__TouristSocialManager")

-- The game instance's flags (HMQGameBlueprintLibrary).
W.flags = {}
Obj("HMQGameBlueprintLibrary", nil, {
    SetGameInstanceFlag = function(_, _, Name, On)
        if W.flagFailures > 0 then
            W.flagFailures = W.flagFailures - 1
            error("the game instance is not ready")
        end
        W.flags[Name:ToString()] = On
    end,
    HasGameInstanceFlag = function(_, _, Name) return W.flags[Name:ToString()] == true end,
}, "/Script/HMQGame.Default__HMQGameBlueprintLibrary")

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

-- A hook the game refuses while W.refuse[path] is set (0.6.4); in the gates scenario the gate-wait hook,
-- at first.
W.refuse = {}
W.hookTakes = {} -- path -> the seconds a RegisterHook of it takes here: UE4SS looks the function up by its path
local ENTER_HOOK = GAME .. "Blueprints/BP_BiomeEnterTrigger.BP_BiomeEnterTrigger_C:FinalizeBiomeTransition_Internal"
local END_HOOK = "/Script/Returnal.TimelessTowerManager:EndTimelessTower" -- the leaderboard stop's end
local FakeRegisterHook = RegisterHook
rawset(_G, "RegisterHook", function(Path, ...)
    if W.refuse[Path] then error("UFunction::Func: 0x0, the class is still loading", 0) end
    if W.hookTakes[Path] then Fake.now = Fake.now + W.hookTakes[Path] end
    return FakeRegisterHook(Path, ...)
end)
-- In the gates scenario the leaderboard stop's end hook is refused too, until a pawn restart late in it (0.10.0).
if Scenario == "gates" then W.refuse[ENTER_HOOK], W.refuse[END_HOOK] = true, true end
local Chunk, Err = loadfile(Root .. "/Scripts/main.lua")
Check("main.lua loads", Chunk ~= nil, Err)
local Ok, RunErr = pcall(Chunk)
Check("main.lua runs", Ok, RunErr)
Check("loaded line", Logged("[TowerCoop] " .. Version .. " loaded, partly tested") ~= nil, Fake.log[#Fake.log])
Check("settings.lua read without a warning", Logged("settings.lua:") == nil and Logged("the defaults are used") == nil)
Check("riding along is off by default (0.9.5)", Logged("ride=off") ~= nil)
local function KeyOf(Name)
    for _, K in ipairs(Fake.keybinds) do if K.key == Name then return K end end
    return nil
end
Check("the go key", KeyOf("F3") ~= nil and Logged("go key F3: true") ~= nil)
Check("the co-op key", KeyOf("F7") ~= nil and Logged("co-op key F7: true") ~= nil)
Check("the mark key", KeyOf("F8") ~= nil and Logged("mark key F8: true") ~= nil)
Check("its own log file, in logs/", #LogFiles() == 1 and FileText(LogFiles()[1]):find("TowerCoop " .. Version .. " log, ", 1, true) ~= nil,
    #LogFiles())
Check("ClientMessage hooked at load", Fake.hooks["/Script/Engine.PlayerController:ClientMessage"] ~= nil)
Check("nothing polls before the first pawn restart", #Fake.queue == 0)
-- Before the first pawn restart there is no controller: a reload sets no suit, says nothing of one, and does not err
-- (the plan's Review Focus 5).
local Early = table.concat(Fake.Command("redux_coop reload") or {}, "\n")
Check("a reload before the first pawn restart sets no suit, says nothing of one, and does not err",
    Logged("suit:") == nil and #W.console == 0 and Early:find("settings.lua read again", 1, true) ~= nil
    and Early:find("failed", 1, true) == nil, Early)

-- The door's room is shown before the first pawn restart: its begin play comes before any hook of the mod's.
local Condition, DoorNode = MakeDoor()
-- On the host's PC the restart reported can be the guest's controller: not taken (0.9.6), and the poll finds
-- the local one through the viewport's world. Alone, the first restart reported is also one that is not this PC's,
-- and the viewport's world errs at its first look (the final review's M1): the start goes on all the same.
local FirstRestart = Scenario == "host" and GuestPC or PC
if Scenario == "solo" then
    FirstRestart = Obj("BP_TouristPlayerController_C", nil, { IsLocalController = function() return false end })
    local Errs = 1
    rawget(World, "__methods").IsValid = function(Self)
        if Errs > 0 then
            Errs = Errs - 1
            error("the world is not ready")
        end
        return rawget(Self, "__alive") ~= false
    end
end
Fire("/Script/Engine.PlayerController:ClientRestart", Param(FirstRestart))
Fake.Run(0.1)
Check("started at the first pawn restart, polling on the game thread (0.9.7)",
    Logged("started: polling every 250 ms, on the game thread (ExecuteInGameThreadWithDelay)") ~= nil, Logged("started: polling"))
if Scenario == "solo" then
    Check("an error in the start's look for the controller does not stop the poll from starting, and is logged (M1)",
        Logged("started: polling") ~= nil and Logged("TASK ERROR") == nil
        and Logged("start: the look for this PC's controller failed (") ~= nil, Logged("TASK ERROR") or Logged("start: "))
end
Check("game hooks registered", Fake.hooks["/Script/Returnal.AdrenalineComponent:OnEnemyKilled"] ~= nil)
Check("no construction watch any more (0.9.6)", next(Fake.notify) == nil)
Fake.Run(0.3)
Check("the hook on every actor's begin play is in from the mod's load (0.9.7)", #Fake.beginPlay == 1
    and Logged("hook AActor::BeginPlay (RegisterBeginPlayPostHook): true") ~= nil, Logged("hook AActor::BeginPlay"))
local function SearchNames(From)
    local Names = {}
    for i = (From or 0) + 1, #Fake.searches do Names[#Names + 1] = Fake.searches[i].name end
    return table.concat(Names, ", ")
end
Check("no search of the game's objects at the start (0.9.7)", SearchNames() == "", SearchNames())
Check("the door that began play is noted through it", Logged("BEGIN PLAY ERROR") == nil, Logged("BEGIN PLAY ERROR"))
local SearchesAtStart = #Fake.searches
Fake.Run(2.2)
Check("role", Logged("this PC is " .. (Scenario == "gates" and "host" or Scenario)) ~= nil)
if Scenario == "guest" or Scenario == "host" then
    -- The partner's suit (0.10.0, RE-P080): a console variable on this PC.
    Check("the partner's suit is set at start", W.console[#W.console] == "Returnal.Player.RemotePlayerSuitType 2"
        and Logged("suit: the partner is shown in suit 2") ~= nil, W.console[#W.console])
    EditSettings("partner_suit = 2", "partner_suit = 3")
    Fake.Command("redux_coop reload")
    Check("and again at reload", W.console[#W.console] == "Returnal.Player.RemotePlayerSuitType 3"
        and Logged("suit: the partner is shown in suit 3") ~= nil, W.console[#W.console])
    W.consoleIgnored = true
    EditSettings("partner_suit = 3", "partner_suit = 1")
    Fake.Command("redux_coop reload")
    Check("a set the console ignores is logged as not set",
        Logged("suit: the partner's suit was NOT set: the variable reads 3") ~= nil
        and Logged("suit: the partner is shown in suit 1") == nil, Logged("suit: the partner's suit"))
    W.consoleIgnored = nil
    EditSettings("partner_suit = 1", "partner_suit = 0")
    Fake.Command("redux_coop reload")
    Check("suit 0 is logged as one that can't be confirmed",
        Logged("(0 can't be confirmed: the getter gives 0 for an unknown name)") ~= nil, Logged("suit: the partner is shown in suit 0"))
    EditSettings("partner_suit = 0", "partner_suit = 2")
    Fake.Command("redux_coop reload")
end
if Scenario == "guest" then
    -- The relay was not there for the guest's first lines: they were kept, not lost.
    Check("a failed send keeps the lines", Logged("the partner's log gets nothing from this PC for now: no ServerRelay (kept, tried again)") ~= nil
        and #W.signals == 0)
    W.relayDown = false
end
if Scenario == "solo" then
    Check("alone the door stays the game's", Condition.RequiresMultiplayer == false and DoorNode.AllowMultiplePlayers == false)
else
    Check("in a session the door's condition is lifted", Condition.RequiresMultiplayer == true, tostring(Condition.RequiresMultiplayer))
    Check("and both can ride it", DoorNode.AllowMultiplePlayers == true)
    -- A door a streamed room shows later: noted at its begin play and opened within a gates tick (0.9.6); shown
    -- again, noted again, harmlessly.
    local LaterCondition, LaterDoor = MakeDoor()
    Fake.Run(2.5)
    Check("a door shown later is noted at its begin play and opened", LaterCondition.RequiresMultiplayer == true
        and LaterDoor.AllowMultiplePlayers == true, tostring(LaterCondition.RequiresMultiplayer))
    BeginPlay(LaterDoor)
    Fake.Run(2.5)
    Check("its begin play again changes nothing", Count("the Tower's door: AllowMultiplePlayers false -> true") == 2)
end
Check("outside the Tower the tether is the game's", Game())
Check("outside the Tower no panel", Panel() == nil)

-- Into the Tower. The guest's first try at the ride hold fails.
W.flagFailures = 1
W.biome = 13
Fake.Run(0.6)
Check("in the Tower: the tether's four distances at 9,999,999", AllAt(9999999), Asset.DefaultSettings.TriggerDistanceHorizontal)
Check("in the Tower: logged with the game's own values", Logged("tether off: all four at 9999999 (the game's: trigger 13000/10000, warning 10000/7500)") ~= nil)

if Scenario == "guest" then
    -- The guest arrives in the Tower biome away from the host: a section follow moves it after 1.5 s.
    Fake.Run(2.5)
    Check("with the shipped settings the guest is not held during rides (ride_along off, 0.9.5)", W.flags.MEFClientPlrManipOn ~= true
        and Logged("ride: the game's hold on the guest during rides on") == nil)
    Check("entering the Tower moves the guest to the host", Distance(Me.__pos, Other.__pos) < 200,
        string.format("%.0f cm", Distance(Me.__pos, Other.__pos)))
    Check("that move stopped the guest's momentum", (Me.CharacterMovement.__stopped or 0) >= 1)
    Check("and put the guest's safe spot where it landed", Distance(Me.SafeLocationComponent.__safe, Other.__pos) < 200)
    Fake.Run(2)
    Check("and it held", Logged("you are 0 m from the host") ~= nil or Logged("go to host (a new section): you are") ~= nil)
    local P2 = Pedestal(true)
    Fake.Run(0.5)
    Check("the guest's PC never touches a pedestal", P2.Box_Trigger.__overlaps == nil)

    -- The host rides to room 2 (above the rooms while riding), which this PC has not loaded yet.
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 20000, Y = 0, Z = 60000 }, 5
    Fake.Run(2)
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 25000, Y = 0, Z = 8000 }, 1
    local Before = Me.__teleports or 0
    Fake.Run(3)
    Check("no move while the host's room is not loaded here", (Me.__teleports or 0) == Before)
    local Status = table.concat(Fake.Command("redux_coop") or {}, "\n")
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
    W.tether, Camera.FadeAmount = 3, 1 -- the game fades to black
    Fake.Run(1)
    W.tether = 5
    Fake.Run(0.5)
    Check("faded back in after TeleportTriggered then Disabled", #W.fades == 1 and W.fades[1][1] == 1 and W.fades[1][2] == 0,
        #W.fades)
    W.tether, Camera.FadeAmount = 3, 1 -- the game fades to black
    Fake.Run(1)
    W.tether, Camera.FadeAmount = 4, 0 -- the game fades back in itself
    Fake.Run(1)
    W.tether = 0
    Fake.Run(0.5)
    Check("an arrival is left to the game", #W.fades == 1)
    -- During a section load the fade waits for Running.
    W.tether, Camera.FadeAmount = 3, 1 -- the game fades to black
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
    Check("the guest's PC sends no numbers, only its log lines", #OtherLines(W.signals) == 0 and Logged("were not sent") == nil)
    local P = Panel()
    local function RowsOf(W2)
        local Out2 = {}
        for L in ((W2 and W2.__text) or ""):gmatch("[^\n]+") do Out2[#Out2 + 1] = L end
        return Out2
    end
    local Rows = RowsOf(P)
    -- No score at all in co-op (coop_scoring "none"): kills only, counted on this PC.
    Check("the panel is up in the Tower", P ~= nil)
    Check("no score: the panel shows kills only", Rows[1] and Rows[1]:find("KILLS", 1, true) and not (P.__text):find("SCORE", 1, true), P and P.__text)
    Check("no score: the guest's kills and the host's, counted here", Rows[2] and Rows[2]:find("^You%s+2$") ~= nil
        and Rows[3] and Rows[3]:find("^Host%s+1$") ~= nil, P and P.__text)
    -- With coop_scoring "display": the host's line.
    EditSettings('coop_scoring = "none"', 'coop_scoring = "display"')
    Fake.Command("redux_coop reload")
    Fake.Run(0.6)
    P = Panel()
    Check("display: before the host's line, its kills counted here", P and P.__text and P.__text:find("Host", 1, true)
        and P.__text:find("no line from the host's PC yet", 1, true), P and P.__text)
    Fire("/Script/Engine.PlayerController:ClientMessage", Param(PC), Param("TowerCoop1 n=3 k=4 s=900 m=1.20"), Param(FName("TowerCoop")))
    Fire("/Script/Engine.PlayerController:ClientMessage", Param(PC), Param("Some other console line"), Param(FName("None")))
    Fake.Run(0.6)
    P = Panel()
    Rows = RowsOf(P)
    Check("display: the guest's row: two kills, no score", Rows[2] and Rows[2]:find("^You%s+2%s+none") ~= nil, Rows[2])
    Check("display: the host's row: its line", Rows[3] and Rows[3]:find("^Host%s+4%s+900%s+x1.2") ~= nil, Rows[3])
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
    local NoticesBefore = #W.notices
    Fake.Run(12)
    Check("three tries when a move does not hold", Count("the move did NOT hold") == 3, Count("the move did NOT hold"))
    local HoldNotice = nil
    for i = NoticesBefore + 1, #W.notices do
        if W.notices[i]:find("did not hold", 1, true) then HoldNotice = W.notices[i] end
    end
    Check("a notice after the last", HoldNotice ~= nil, W.notices[#W.notices])
    W.snapBack = false

    -- The go key, on a black screen the mod missed.
    Me.__pos, Camera.FadeAmount = { X = 500, Y = 0, Z = 0 }, 1
    KeyOf("F3").handler()
    Fake.Run(0.5)
    Check("the go key moves at once", Distance(Me.__pos, Other.__pos) < 200)
    Check("the go key also clears a black screen", #W.fades == 3 and W.fades[3][1] == 1)
    -- On a clear screen a go-key move fades nothing: a fade from black would flash it (0.6.4).
    Me.__pos = { X = 500, Y = 0, Z = 0 }
    KeyOf("F3").handler()
    Fake.Run(0.5)
    Check("a go-key move on a clear screen fades nothing", Distance(Me.__pos, Other.__pos) < 200 and #W.fades == 3, #W.fades)

    -- Nothing so far searched the game's objects: every elevator, door and trigger came from its begin play (0.9.6).
    Check("no search of the game's objects in the guest's Tower so far (0.9.6)", #Fake.searches == SearchesAtStart,
        SearchNames(SearchesAtStart))
    -- Riding together (0.5.0), switched on from here: the host's ride starts in the guest's room, so the guest's PC
    -- rides its copy. The first try at the ride's hold fails (W.flagFailures, set at the Tower's entry).
    EditSettings("ride_along = false", "ride_along = true")
    Fake.Command("redux_coop reload")
    Fake.Run(2.5)
    Check("ride_along on: the guest is held still during its own rides", W.flags.MEFClientPlrManipOn == true)
    Check("after a failed first try, tried again", Logged("could NOT be turned on (") ~= nil
        and Logged("ride: the game's hold on the guest during rides on") ~= nil)
    W.loaded[2], W.loaded[3], W.loaded[5], W.loaded[7] = true, true, true, true
    local E2 = Elevator(2, { X = 25600, Y = 0, Z = 0 })
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 25000, Y = 0, Z = 0 }, 1
    Me.__pos, Me.CharacterMovement.MovementMode = { X = 25500, Y = 0, Z = 0 }, 1
    Fake.Run(2)
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(0.5)
    Check("not along in the first second: it could still be a grapple", E2.__rodeBy == nil)
    Fake.Run(1)
    Check("the guest rides its own copy of the host's elevator", E2.__rodeBy == Me and Logged("riding along with the host from room 2") ~= nil)
    Check("the guest's PC switches a Tower elevator's prompt off as it is noted, on this PC only (0.9.1, 0.9.6)", E2.Interactable.__local == false)
    -- The Pylioid's portal on the guest's PC (0.9.3, RE-P067): removed as it appears, before it opens; noted at its
    -- begin play like every actor (0.9.7).
    local Portal = PortalClass.Make(nil)
    BeginPlay(Portal)
    Fake.Run(0.3)
    Check("the guest's PC removes a Pylioid portal at the next poll after its begin play (0.9.3)", Portal:IsValid() == false
        and Logged("a Pylioid portal removed on this PC") ~= nil)
    -- One the engine does not remove: its collision and look go instead (0.9.6).
    local Stuck = PortalClass.Make(nil)
    rawget(Stuck, "__methods").K2_DestroyActor = function() end
    rawget(Stuck, "__methods").SetActorEnableCollision = function(Self, On) Self.__collision = On end
    rawget(Stuck, "__methods").SetActorHiddenInGame = function(Self, Hidden) Self.__hidden = Hidden end
    BeginPlay(Stuck)
    Fake.Run(0.3)
    Check("a portal still there after its removal can't be entered or seen", Stuck.__collision == false and Stuck.__hidden == true
        and Logged("a Pylioid portal still there after its removal on this PC (role nil); its collision and look are off") ~= nil,
        Logged("a Pylioid portal still"))
    Fake.Run(2)
    Check("and is not tried again", Count("a Pylioid portal still there") == 1)
    -- A role the engine refuses a removal for (1 or 2; RE-P072 expects 3 on the guest's own portal): not asked, made
    -- harmless, and the role logged.
    rawget(Stuck, "__methods").K2_DestroyActor = function(Self) Self.__destroyAsked = true end
    local Refused = PortalClass.Make(nil)
    Refused.Role = 1
    BeginPlay(Refused)
    Fake.Run(0.3)
    Check("a portal with role 1: no removal asked, its collision and look off, its role logged",
        Refused.__destroyAsked == nil and Refused.__collision == false and Refused.__hidden == true
        and Logged("a Pylioid portal with role 1 here, which the engine does not let this PC remove; its collision and look are off") ~= nil,
        Logged("a Pylioid portal with role"))
    -- The guest's own portal (role 3) being destroyed, which UE4SS's IsValid still calls valid: removed, by the engine's
    -- own IsActorBeingDestroyed (0.9.8; 0.9.6's check misreported every removal of the fourth run).
    rawget(Stuck, "__methods").K2_DestroyActor = function(Self) Self.__going = true end
    rawget(Stuck, "__methods").IsActorBeingDestroyed = function(Self) return Self.__going == true end
    local Going = PortalClass.Make(nil)
    Going.Role = 3
    BeginPlay(Going)
    Fake.Run(0.3)
    Check("the guest's own portal being destroyed counts as removed", Going.__going == true and Going.__collision == nil
        and Logged("a Pylioid portal removed on this PC (role 3)") ~= nil, Logged("a Pylioid portal removed"))
    -- A screen left black by an instant transition whose end was skipped, and the ride's hold left on (ride_held
    -- is on here): lifted 8 s after nothing runs any more (0.9.6).
    W.screenIn = 0
    Obj("HMQScreenBlueprintLibrary", nil, { FadeInScreen = function() W.screenIn = W.screenIn + 1 end },
        "/Script/HMQScreen.Default__HMQScreenBlueprintLibrary")
    rawget(PC, "__methods").SetCinematicMode = function(_, On) W.cinematic = On end
    E2.InstantTransitionActive = true
    Fire("/Script/HMQScreen.HMQScreenBlueprintLibrary:FadeOutScreen")
    Me.ControlFlags = 8
    Fake.Run(10)
    Check("not lifted while the transition still runs", W.screenIn == 0 and Me.ControlFlags == 8
        and Logged("the screen fades out (an instant transition)") ~= nil)
    E2.InstantTransitionActive = false -- dropped without its fade-in
    Fake.Run(6)
    Check("nor in the first seconds after it, the transition's own end's time", W.screenIn == 0 and Me.ControlFlags == 8)
    Fake.Run(5)
    Check("a black screen 8 s after its transition stopped is faded in (FadeInScreen)", W.screenIn == 1, W.screenIn)
    Check("and the ride's hold released", Me.ControlFlags == 0 and W.cinematic == false
        and Logged("black screen after an instant transition for ") ~= nil)
    -- A black of the game's own (a fall, a cinematic: no transition running) is left to the game.
    Fire("/Script/HMQScreen.HMQScreenBlueprintLibrary:FadeOutScreen")
    Fake.Run(16)
    Check("a black no transition raised is the game's to lift", W.screenIn == 1, W.screenIn)
    Fire("/Script/HMQScreen.HMQScreenBlueprintLibrary:FadeInScreen")
    -- Algos on the guest's PC (0.9.4, RE-P068): shown once the host's fight starts; the doors 5 s after the death
    -- (0.9.5, 0.9.7).
    Me.__pos, Other.__pos = { X = 75500, Y = 0, Z = 0 }, { X = 75000, Y = 0, Z = 0 }
    local BossHealth = Obj("HealthComponent", { bIsAlive = true, __hp = 1000 }, {
        GetHealth = function(Self) return Self.__hp end, GetMaxHealth = function() return 1000 end })
    local RoomScript = Fake.Class("TT_Boss_06_C", nil, {
        OpenLevelDoor = function(Self) Self.__opened = (Self.__opened or 0) + 1; Self.__tick = true end,
        IsActorTickEnabled = function(Self) return Self.__tick == true end,
    }).Make(nil)
    local Level = Obj("Level", { LevelScriptActor = RoomScript })
    local Boss = BossClass.Make(Level, "BP_TTBoss_2")
    Boss.HealthComponent, Boss.BossState, Boss.DeathTime, Boss.WasBossEverFullyAlive = BossHealth, 0, -1, false
    BeginPlay(Boss)
    -- His weapons (RE-P077), a beam weapon first: its class chain has no BPW_GunEnemyWeapon_C. What the mod reads of it
    -- is counted from here, its begin play's own reads aside (0.10.0).
    local Beam = CountReads(WeaponClass("BPW_TTBoss_CentralBeam_C",
        WeaponClass("BPW_BeamEnemyWeapon_C", nil, "BlueprintGeneratedClass /Game/x/BPW_BeamEnemyWeapon.BPW_BeamEnemyWeapon_C")).Make(nil))
    Beam.bHidden = false
    BeginPlay(Beam)
    rawset(Beam, "__reads", {})
    -- A copy is named by its class and what its own name adds, so two copies of one class are told apart (0.10.0).
    local BeamLabel = rawget(Beam, "__name")
    Fake.Run(2.5)
    Check("Algos stays hidden until the host's fight starts", Boss.__shown == nil)
    Check("before his fight nothing of his weapons is read or logged (0.10.0)", next(Reads(Beam)) == nil
        and Logged("boss weapon:") == nil, next(Reads(Beam)) or Logged("boss weapon:"))
    Check("his full name, with his level's package, goes to both logs (RE-P068 1e)",
        AnyLine(LogLines(W.signals), "event", "boss: noted at his begin play on this PC: BP_TTBoss_C ") ~= nil)
    Boss.BossState = 1
    Fake.Run(2.5)
    Check("the guest's PC shows Algos once the fight starts", Boss.__shown == 1 and Logged("boss: Algos shown on this PC") ~= nil)
    Check("at his fight's start a copy is logged once, by its class and its own name; with no gun class in its chain, that is logged once",
        Logged("boss weapon: " .. BeamLabel .. " owner nil parent nil hidden false firing nil/nil seed nil") ~= nil
        and Count("no BPW_GunEnemyWeapon_C in the class chain") == 1 and Fake.hooks[SHOOT] == nil, Logged("boss weapon:"))
    -- A gun weapon begins play in the fight. Its hook's lookup by path takes 25 ms here: logged, as a slow lookup is.
    local Gun = WeaponClass("BPW_TTBoss_GunWeapon_C", GunBaseClass).Make(nil)
    Gun.__owner, Gun.bHidden, Gun.bIsFiring = nil, true, false
    local GunLabel = rawget(Gun, "__name")
    W.hookTakes[SHOOT] = 0.025
    BeginPlay(Gun)
    Fake.Run(0.5)
    W.hookTakes[SHOOT] = nil
    Check("Algos's weapon is logged on the guest's PC as it changes (0.10.0)",
        Logged("boss weapon: " .. GunLabel .. " owner nil parent nil hidden true") ~= nil, Logged("boss weapon: BPW_TTBoss_GunWeapon_C"))
    Check("ShootBurst is hooked by the path in the gun weapon's class chain", Fake.hooks[SHOOT] ~= nil)
    Check("its hook's lookup of 10 ms or more is logged, and the hook's ids kept (0.10.0)",
        Logged("lookup: " .. SHOOT .. " took 25 ms") ~= nil and Logged("hook " .. SHOOT .. ": true (ids ") ~= nil, Logged("hook " .. SHOOT))
    Fake.Run(2.5)
    Check("once", Boss.__shown == 1)
    Check("an unchanged weapon is not logged again", Count("boss weapon: " .. GunLabel) == 1)
    Gun.bIsFiring = true
    Fake.Run(0.5)
    Check("a change is logged again", Count("boss weapon: " .. GunLabel) == 2)
    -- At a poll of his fight only a copy's three flags are read; its owner, parent and seed every 2 s (0.10.0).
    rawset(Beam, "__reads", {})
    Fake.Run(4)
    local R = Reads(Beam)
    Check("in his fight a poll reads a copy's three flags, its owner, parent and seed every 2 s, its class never again (0.10.0)",
        (R.bHidden or 0) >= 15 and (R.bHidden or 0) <= 17 and R.bIsFiring == R.bHidden and R.bLocalIsFiring == R.bHidden
        and (R.GetOwner or 0) >= 1 and (R.GetOwner or 0) <= 2 and (R.FiringSeed or 0) <= 2 and (R.GetFullName or 0) <= 2
        and R.GetClass == nil, string.format("flags %s/%s/%s, owner %s, seed %s, full name %s, class %s", tostring(R.bHidden),
            tostring(R.bIsFiring), tostring(R.bLocalIsFiring), tostring(R.GetOwner), tostring(R.FiringSeed), tostring(R.GetFullName),
            tostring(R.GetClass)))
    -- A copy that changes at every poll: a line a second at most, with the changes in between counted (0.10.0).
    local WeaponLines0 = Count("boss weapon: " .. GunLabel)
    for _ = 1, 8 do
        Gun.bIsFiring = not Gun.bIsFiring
        Fake.Run(0.25)
    end
    Fake.Run(1)
    local WeaponLines = Count("boss weapon: " .. GunLabel) - WeaponLines0
    Check("a copy that changes at every poll: a line a second at most, with the changes it skipped (0.10.0)",
        WeaponLines >= 2 and WeaponLines <= 4 and Count(" changes skipped)") >= 1, WeaponLines)
    if Fake.hooks[SHOOT] then
        Fire(SHOOT, Param(Gun))
        Fire(SHOOT, Param(Gun))
        Fire(SHOOT, Param(Obj("BPW_SomeEnemyGun_C"))) -- another enemy's gun: not counted
    end
    Check("without boss_weapon_fix a hidden copy stays hidden", Gun.bHidden == true)
    local Tilt = Obj("BP_TTBoss_TiltComponent_C", nil, { Start = function(Self) Self.__started = (Self.__started or 0) + 1 end })
    Boss.BP_TTBoss_TiltComponent = Tilt
    Fake.Run(2.5)
    Check("nor is his tilt component started", Tilt.__started == nil)
    EditSettings("boss_weapon_fix = false", "boss_weapon_fix = true")
    Fake.Command("redux_coop reload")
    Fake.Run(2.5)
    Check("with boss_weapon_fix a hidden copy is shown once", Gun.bHidden == false
        and Logged("boss weapon: " .. GunLabel .. " shown on this PC") ~= nil)
    Gun.bHidden = true
    Fake.Run(2.5)
    Check("and not a second time", Gun.bHidden == true and Count("boss weapon: " .. GunLabel .. " shown on this PC") == 1)
    Check("and his tilt component started once", Tilt.__started == 1 and Count("boss weapon: his tilt component started") == 1,
        Tilt.__started)
    EditSettings("boss_weapon_fix = true", "boss_weapon_fix = false")
    Fake.Command("redux_coop reload")
    BossHealth.__hp = 400
    Fake.Run(2.5)
    Check("his health falling here is logged once (RE-P068 1d)", Count("boss: his health on this PC 400 of 1000") == 1)
    BossHealth.bIsAlive = false
    Fake.Run(4.5)
    Check("at the fight's end, each gun weapon's bursts", Count("boss weapon: " .. GunLabel .. " fired 2 bursts") == 1
        and Logged(BeamLabel .. " fired") == nil and Logged("BPW_SomeEnemyGun_C fired") == nil,
        Logged(" bursts"))
    rawset(Beam, "__reads", {})
    Check("the doors wait 5 s, as the host's do", RoomScript.__opened == nil)
    Check("the death is logged with what says whether his copy is ticked",
        Logged("boss: Algos is dead on this PC (health 400 of 1000, WasBossEverFullyAlive false, DeathTime -1)") ~= nil)
    Fake.Run(4.5)
    Check("then open on the guest's PC: his copy is not ticked (DeathTime -1)", RoomScript.__opened == 1
        and Logged("boss: the room's doors opened on this PC, 5 s after the death (DeathTime -1: his copy does not tick)") ~= nil,
        Logged("boss: the room's doors"))
    Check("after his fight nothing of his weapons is read (0.10.0)", next(Reads(Beam)) == nil, next(Reads(Beam)))
    Fake.Run(4)
    Check("and only once", RoomScript.__opened == 1)
    -- His room shown again (a later section's fight): a fresh begin play, shown and opened again (0.9.6).
    Boss.BossState, BossHealth.bIsAlive, BossHealth.__hp, RoomScript.__tick = 0, true, 1000, false
    BeginPlay(Boss)
    Fake.Run(2.5)
    Check("a later fight starts hidden too", Boss.__shown == 1)
    Boss.BossState = 1
    Fake.Run(2.5)
    Check("and is shown at its start", Boss.__shown == 2)
    BossHealth.bIsAlive = false
    Fake.Run(9)
    Check("and its doors open", RoomScript.__opened == 2)
    -- A copy that is ticked (DeathTime set) whose doors the game opens itself within the 5 s: the mod only looks.
    Boss.BossState, BossHealth.bIsAlive, RoomScript.__tick = 0, true, false
    BeginPlay(Boss)
    Fake.Run(2.5)
    Boss.BossState = 1
    Fake.Run(2.5)
    BossHealth.bIsAlive, Boss.DeathTime = false, 812.5
    Fake.Run(2)
    RoomScript.__tick = true -- the game's own OpenLevelDoor
    Fake.Run(8)
    Check("doors open already (the room script ticks): not opened twice", RoomScript.__opened == 2
        and Logged("boss: the room's doors were open already on this PC (its room script ticks)") ~= nil)
    -- Ticked, but the doors still shut 5 s after the death, as all five fights of the fourth two-player run had them
    -- at 9 s: opened then (0.9.7).
    Boss.BossState, BossHealth.bIsAlive, RoomScript.__tick, Boss.DeathTime = 0, true, false, -1
    BeginPlay(Boss)
    Fake.Run(2.5)
    Boss.BossState = 1
    Fake.Run(2.5)
    BossHealth.bIsAlive, Boss.DeathTime = false, 912.5
    Fake.Run(4)
    Check("a ticked copy's shut doors: not before 5 s", RoomScript.__opened == 2, RoomScript.__opened)
    Fake.Run(5)
    Check("then opened", RoomScript.__opened == 3
        and Logged("5 s after the death (DeathTime 912.5: his copy ticks)") ~= nil, RoomScript.__opened)
    Check("no search of the game's objects through all of it (0.9.6)", #Fake.searches == SearchesAtStart, SearchNames(SearchesAtStart))
    Check("once a minute, what the mod ran, in this log and the host's (0.9.6)", Logged("activity: ") ~= nil
        and Logged("ms each on average") ~= nil and AnyLine(LogLines(W.signals), "activity", "hook calls") ~= nil, Logged("activity: "))
    -- A boss whose begin play this PC's mod did not see (its mods reloaded in the middle of a run): not searched for
    -- (0.9.7), only noted at his next begin play.
    rawset(Boss, "__alive", false)
    local Missed = BossClass.Make(Level, "BP_TTBoss_3")
    Missed.HealthComponent, Missed.BossState, Missed.DeathTime = Obj("HealthComponent", { bIsAlive = true }, {
        GetHealth = function() return 900 end, GetMaxHealth = function() return 1000 end }), 1, -1
    Fake.Run(6)
    Check("a boss whose begin play was not seen is not searched for (0.9.7)", Missed.__shown == nil
        and SearchNames(SearchesAtStart) == "", SearchNames(SearchesAtStart))
    BeginPlay(Missed)
    Fake.Run(4.5)
    Check("and is shown once his begin play comes", Missed.__shown == 1)
    -- A move in the middle of the game's own transition waits; after a move the camera and the teleport's
    -- departure pose are put right, and a montage of the player's own plays on (0.9.6).
    local ArmClass = Fake.Class("SpringArmComponent", "/Script/Engine.SpringArmComponent", {})
    local Arm = ArmClass.Make(Me)
    Arm.bDoCollisionTest = false
    W.montageStops = {}
    W.montage = Obj("AnimMontage", nil, { GetFName = function() return FName("AM_TeleportStart") end })
    local Anim = Obj("AnimInstance", nil, { GetCurrentActiveMontage = function() return W.montage end,
        Montage_Stop = function(_, _, M) W.montageStops[#W.montageStops + 1] = M end })
    rawget(Me, "__methods").GetComponentByClass = function(Self, C) return (C == ArmClass and Self == Me) and Arm or nil end
    Me.Mesh = Obj("SkeletalMeshComponent", nil, { GetAnimInstance = function() return Anim end })
    E2.InstantTransitionActive = true
    Me.__pos, Me.CharacterMovement.MovementMode = { X = Other.__pos.X + 6000, Y = Other.__pos.Y, Z = Other.__pos.Z }, 1
    Other.CharacterMovement.MovementMode = 1
    KeyOf("F3").handler()
    Fake.Run(1.5)
    Check("the follow waits while the game's own transition runs (0.9.4)", Distance(Me.__pos, Other.__pos) > 5000
        and (table.concat(Fake.Command("redux_coop") or {}, "\n")):find("the game is moving you", 1, true) ~= nil)
    E2.InstantTransitionActive = false
    Fake.Run(1.5)
    Check("and moves once it is over", Distance(Me.__pos, Other.__pos) < 600, Distance(Me.__pos, Other.__pos))
    Check("after the move the camera's floor collision is on again and the departure pose stopped", Arm.bDoCollisionTest == true
        and #W.montageStops == 1 and W.montageStops[1] == W.montage
        and Logged("(camera collision was off, AM_TeleportStart stopped)") ~= nil)
    W.montage = Obj("AnimMontage", nil, { GetFName = function() return FName("AM_melee2_0_slash") end })
    Me.__pos = { X = Other.__pos.X + 6000, Y = Other.__pos.Y, Z = Other.__pos.Z }
    KeyOf("F3").handler()
    Fake.Run(1)
    Check("a montage of the player's own plays on, named in the log", #W.montageStops == 1
        and Logged("montage AM_melee2_0_slash left to play") ~= nil)
    -- A transition that never ends (its destination never shows, RE-P067) holds the follow off 20 s, then no more.
    E2.InstantTransitionActive = true
    Me.__pos = { X = Other.__pos.X + 6000, Y = Other.__pos.Y, Z = Other.__pos.Z }
    KeyOf("F3").handler()
    Fake.Run(15)
    Check("a transition still running after 15 s still holds the follow", Distance(Me.__pos, Other.__pos) > 5000)
    Fake.Run(7)
    Check("after 20 s it is taken as a leftover and the follow goes (0.9.6)", Distance(Me.__pos, Other.__pos) < 600
        and Logged("an instant transition has run on this PC for 20 s: taken as a leftover, waited for no more until it stops") ~= nil,
        Distance(Me.__pos, Other.__pos))
    -- The same leftover holds no later move: it is marked by its object until it is seen stopped (0.9.6).
    Me.__pos = { X = Other.__pos.X + 6000, Y = Other.__pos.Y, Z = Other.__pos.Z }
    KeyOf("F3").handler()
    Fake.Run(1.5)
    Check("a leftover holds no later move", Distance(Me.__pos, Other.__pos) < 600, Distance(Me.__pos, Other.__pos))
    E2.InstantTransitionActive = false
    -- A cinematic mode left on: the follow's own wait counts it, and the lift's checks (which leave the
    -- cinematic out) don't start that count again (0.9.6).
    Me.bCinematicMode = true
    Me.__pos = { X = Other.__pos.X + 6000, Y = Other.__pos.Y, Z = Other.__pos.Z }
    KeyOf("F3").handler()
    Fake.Run(15)
    Check("a cinematic still on after 15 s still holds the follow", Distance(Me.__pos, Other.__pos) > 5000)
    Fake.Run(7)
    Check("after 20 s it no longer does", Distance(Me.__pos, Other.__pos) < 600
        and Logged("a cinematic has run on this PC for 20 s: taken as a leftover, waited for no more until it stops") ~= nil,
        Distance(Me.__pos, Other.__pos))
    Me.bCinematicMode = nil
    Check("an ordinary elevator gets no phase mark", E2.__phaseMarked == nil)
    -- Both arrive; then the host rides again while the guest is elsewhere.
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 35000, Y = 0, Z = 0 }, 1
    Me.__pos, Me.CharacterMovement.MovementMode = { X = 25500, Y = 0, Z = 0 }, 1
    local E3 = Elevator(3, { X = 35600, Y = 0, Z = 0 })
    Fake.Run(1)
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    Check("not along from another room", E3.__rodeBy == nil and Logged("not along: you are not in the host's room") ~= nil)
    -- The destination not loaded here in time: the follow is left to do it.
    Other.CharacterMovement.MovementMode = 1
    Me.__pos = { X = 35500, Y = 0, Z = 0 }
    Fake.Run(1)
    E3.__loaded = false
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(5)
    Check("not along when the destination is not loaded in 3 s", E3.__rodeBy == nil
        and Logged("the elevator's destination was not loaded here in time") ~= nil)
    -- A section elevator also gets its phase mark; of two in a room, the nearer one to the host.
    Other.__pos, Other.CharacterMovement.MovementMode = { X = 75000, Y = 0, Z = 0 }, 1
    Me.__pos, Me.CharacterMovement.MovementMode = { X = 75500, Y = 0, Z = 0 }, 1
    local Far = Elevator(7, { X = 79000, Y = 0, Z = 0 }, 2)
    local Near = Elevator(7, { X = 75200, Y = 0, Z = 0 }, 2)
    Fake.Run(1.5)
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    Check("of two elevators in a room, the one nearer the host", Near.__rodeBy == Me and Far.__rodeBy == nil)
    Check("a section elevator gets MarkPhaseAsComplete", Near.__phaseMarked == 1)
    Other.CharacterMovement.MovementMode, Me.CharacterMovement.MovementMode = 1, 1
    Fake.Run(1)
    -- What only looks like a ride (0.6.1): the host's movement switches to flying for half a second at the
    -- elevator (a grapple), or 25 m from it, or the host is down; the guest stays put each time.
    local E5 = Elevator(5, { X = 55500, Y = 0, Z = 0 })
    Other.__pos, Me.__pos = { X = 55000, Y = 0, Z = 0 }, { X = 55300, Y = 0, Z = 0 }
    Fake.Run(2)
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(0.5)
    Other.CharacterMovement.MovementMode = 1
    Fake.Run(1.5)
    Check("a half-second flight at the elevator is no ride", E5.__rodeBy == nil
        and Logged("the host's riding movement in room 5 ended within 1 s: not an elevator ride, not along") ~= nil)
    Other.__pos = { X = 58000, Y = 0, Z = 0 }
    Fake.Run(1)
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    Check("a riding movement 25 m from the elevator is no ride", E5.__rodeBy == nil
        and Logged("the host stood 25 m from its room's elevator, more than ride_near (10 m)") ~= nil)
    Other.CharacterMovement.MovementMode = 1
    Other.__pos = { X = 55000, Y = 0, Z = 0 }
    Fake.Run(1)
    Other.DownedState, Other.CharacterMovement.MovementMode = 5, 0
    Fake.Run(1.5)
    Check("a downed host is not riding", E5.__rodeBy == nil and Logged("is not an elevator ride (the host is down)") ~= nil)
    Other.DownedState, Other.CharacterMovement.MovementMode = 0, 1
    Fake.Run(1)
    -- A ride with movement off (none), as the ride's mist effect sets it, goes after one poll (0.6.4).
    Other.CharacterMovement.MovementMode = 0
    Fake.Run(0.6)
    Check("a ride with movement off goes after one poll", E5.__rodeBy == Me)
    Other.CharacterMovement.MovementMode, Me.CharacterMovement.MovementMode = 1, 1
    Fake.Run(1)
    -- Downed while the copy waits: not carried off after all (0.6.4).
    local E6 = Elevator(6, { X = 65500, Y = 0, Z = 0 })
    Other.__pos, Me.__pos = { X = 65000, Y = 0, Z = 0 }, { X = 65300, Y = 0, Z = 0 }
    Fake.Run(2)
    Other.CharacterMovement.MovementMode = 5
    Fake.Run(0.5)
    Me.DownedState = 5
    Fake.Run(1.5)
    Check("a guest downed before the copy goes is not carried off", E6.__rodeBy == nil
        and Logged("not along after all: you are down") ~= nil)
    Me.DownedState, Other.CharacterMovement.MovementMode = 0, 1
    Fake.Run(1)
    -- Down, the guest is moved only by the go key (0.9.7): the host's room change waits, F3 moves the guest.
    Me.DownedState = 5
    Fake.Run(0.5)
    Other.__pos = { X = 55000, Y = 0, Z = 0 }
    Fake.Run(3)
    local DownStatus = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("down, a room change of the host waits", Distance(Me.__pos, Other.__pos) > 5000
        and DownStatus:find("you are down: the go key moves you, or your partner comes to you", 1, true) ~= nil, DownStatus)
    KeyOf("F3").handler()
    Fake.Run(0.5)
    Check("down, the go key moves the guest to the host", Distance(Me.__pos, Other.__pos) < 200, Distance(Me.__pos, Other.__pos))
    Fake.Run(2)
    Check("and checks it held", Logged("go to host (by hand): you are 0 m from the host") ~= nil, Logged("go to host (by hand)"))
    Me.DownedState = 0
    Fake.Run(1)

    -- One-sided testing (0.6.0). The guest's lines go to the host's log with the relay; the host has shown
    -- no TowerCoop in 45 s (0.9.7), then its lines come with ClientMessage.
    local Sent = LogLines(W.signals)
    Check("the relay back: the kept lines go", Logged("the partner's log gets this PC's lines again") ~= nil)
    Check("the guest's first line to the host: its hello", Sent[1] and Sent[1].kind == "hello"
        and Sent[1].text:find("TowerCoop " .. Version .. " as guest; follow=on", 1, true) ~= nil, Sent[1] and Sent[1].text)
    Check("the guest's events go to the host's log", AnyLine(Sent, "event", "go to host") ~= nil)
    Check("and its snapshots", AnyLine(Sent, "snap", "partner: room") ~= nil)
    Check("numbered with no gap", Numbered(Sent))
    Check("no TowerCoop heard from the host in 45 s: a warning, with the leaderboard",
        Logged("the partner shows no TowerCoop (no line from it in 45 s") ~= nil
        and Logged("if the host runs no TowerCoop, their climb is NOT kept off the leaderboard") ~= nil)
    Check("what the guest saw of the host, in its own log", Logged("seen: the partner is here") ~= nil
        and Logged("seen: the partner rides from room") ~= nil and Logged("seen: the partner moved") ~= nil)
    Check("a snapshot of both players", Logged("snapshot: biome 13 state 2, guest; me: room ") ~= nil, Logged("snapshot:"))
    local function FromHost(Seq, Kind, Text)
        Fire("/Script/Engine.PlayerController:ClientMessage", Param(PC),
            Param(CoreSim.EncodeLog(Seq, Kind, "21:00:0" .. Seq, Text)), Param(FName("TowerCoop")))
    end
    FromHost(1, "hello", CoreSim.HelloText(Version, "host", "follow=on scoring=none"))
    FromHost(2, "event", "a partner in this climb: no score from here")
    FromHost(5, "mark", "MARK 1: the boss")
    Fake.Run(0.3)
    Check("the host's hello, logged here", Logged("partner hello 21:00:01: TowerCoop " .. Version .. " as host; follow=on scoring=none") ~= nil)
    Check("the host's event, logged here", Logged("partner event 21:00:02: a partner in this climb: no score from here") ~= nil)
    Check("lines lost on the way, logged", Logged("partner lines 3 to 4 did not arrive") ~= nil)
    local MarkNote = false
    for _, N in ipairs(W.notices) do if N:find("your partner set MARK 1", 1, true) then MarkNote = true end end
    Check("the host's mark, logged and shown", Logged("partner mark 21:00:05: MARK 1: the boss") ~= nil and MarkNote)
    -- The mark key, then a mark with a note.
    KeyOf("F8").handler()
    Fake.Run(0.6)
    Fake.Command("redux_coop mark the guest fell through the floor")
    Fake.Run(1)
    Sent = LogLines(W.signals)
    Check("the mark key: MARK 1 here", Logged("[TowerCoop] MARK 1") ~= nil)
    Check("and in the host's log, with a snapshot", AnyLine(Sent, "mark", "MARK 1") ~= nil and Sent[#Sent].kind == "snap", Sent[#Sent] and Sent[#Sent].kind)
    Check("a mark with a note", Logged("[TowerCoop] MARK 2: the guest fell through the floor") ~= nil
        and AnyLine(Sent, "mark", "MARK 2: the guest fell through the floor") ~= nil)
    Check("still numbered with no gap", Numbered(Sent))
    local File = FileText(LogFiles()[1])
    Check("the log file has the run: the hello, the partner's lines, the marks", File:find("partner hello 21:00:01", 1, true) ~= nil
        and File:find("MARK 2: the guest fell through the floor", 1, true) ~= nil and File:find("seen: the partner", 1, true) ~= nil)

    -- The guest's own play mode, from the start elevator's ride, goes at once even with coop_scoring
    -- "display" (set above): without the mod the guest has none (0.6.4).
    BeginClimb()
    Check("the guest's own play mode goes at once, display or not", rawget(TowerManager, "PlayMode") == nil)
    Fake.Run(2.5)
    Check("and the log says so", Logged("the guest's own play mode (the start elevator's ride): no score on the guest's PC") ~= nil)

    -- The tether by hand, then back to auto.
    local Lines = table.concat(Fake.Command("redux_coop tether game") or {}, "\n")
    Check("redux_coop tether game puts the game's values back", Game(), Lines)
    Fake.Command("redux_coop tether auto")
    Check("redux_coop tether auto: off again in the Tower", AllAt(9999999))

    -- A partner on another version that checks versions too (one after 0.10.0): the co-op parts are off until both run
    -- the same one (0.10.0).
    local EM = Elevator(9, { X = 95600, Y = 0, Z = 0 })
    Fake.Run(2.5)
    Check("before it, the prompt is off on this PC", EM.Interactable.__local == false)
    local Later = "99.0.0"
    FromHost(6, "hello", CoreSim.HelloText(Later, "host", "follow=on"))
    Fake.Run(2.5)
    Check("a partner on another version switches the co-op parts off (0.10.0)", Logged("the partner runs TowerCoop " .. Later
        .. ", this PC " .. Version .. ": the co-op parts are off until both run the same version") ~= nil)
    Check("and says so on screen", W.notices[#W.notices]:find("TowerCoop versions differ (yours " .. Version
        .. ", partner's " .. Later .. "): co-op parts off", 1, true) ~= nil, W.notices[#W.notices])
    Check("and the game's own tether is back in the Tower", Game())
    local Go = (Fake.Command("redux_coop go") or {})[1]
    Check("F3 then says why", Go ~= nil and Go:find("go: the versions differ (yours " .. Version .. ", partner's " .. Later .. ")", 1, true) ~= nil, Go)
    Check("the elevator prompts are the game's again", EM.Interactable.__local == true)
    local Said = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("the status names both versions", Said:match("versions: [^\n]*") == "versions: this PC " .. Version .. ", partner "
        .. Later .. "; co-op parts off", Said:match("versions: [^\n]*"))
    Fake.Command("redux_coop reload")
    Fake.Run(2.5)
    Check("a reload keeps them off", Game() and EM.Interactable.__local == true)
    -- The partner away: on again. Back with no new hello (the same player): off again.
    W.other = nil
    rawset(Other, "__alive", false)
    Fake.Run(2.5)
    Check("the partner gone: the co-op parts are on again", AllAt(9999999) and EM.Interactable.__local == false)
    local GoneSaid = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("and the status says the partner is gone, not their version with the parts on (M9)",
        GoneSaid:match("versions: [^\n]*") == "versions: this PC " .. Version .. ", partner gone (they ran " .. Later .. "); co-op parts on",
        tostring(GoneSaid:match("versions: [^\n]*")))
    W.other = Other
    rawset(Other, "__alive", true)
    Fake.Run(2.5)
    Check("the same partner back: off again", Game() and EM.Interactable.__local == true)
    FromHost(7, "hello", CoreSim.HelloText(Version, "host", "follow=on scoring=none"))
    Fake.Run(2.5)
    Check("a hello with this version switches them on again",
        Logged("the partner runs TowerCoop " .. Version .. " too: the co-op parts are on again") ~= nil)
    Check("the tether off and the prompts off again", AllAt(9999999) and EM.Interactable.__local == false)
    -- A host before 0.10.0 checks no version and keeps the game's tether off: this PC keeps its follow, its rescue and
    -- F3, or the guest would have no pull at all (0.10.0, the final review's I2).
    FromHost(8, "hello", CoreSim.HelloText("0.9.9", "host", "follow=on"))
    Fake.Run(2.5)
    Check("a host before 0.10.0: the co-op parts off, but the follow, the rescue and F3 stay, and the log says why",
        Logged("the partner runs TowerCoop 0.9.9, this PC " .. Version .. ": the co-op parts are off until both run the same "
            .. "version; the follow, the rescue and F3 stay on: a host before 0.10.0 checks no version") ~= nil, Logged("the partner runs TowerCoop 0.9.9"))
    Check("and the notice", W.notices[#W.notices]:find("partner's 0.9.9): co-op parts off, your follow kept", 1, true) ~= nil,
        W.notices[#W.notices])
    Check("the other parts are off as before", Game() and EM.Interactable.__local == true)
    local Kept = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("the status: the follow and the rescue as the settings say", Kept:find("go to host: on", 1, true) ~= nil
        and Kept:find("rescue of a partner who is down: more than 50 m apart", 1, true) ~= nil
        and Kept:find("versions: this PC " .. Version .. ", partner 0.9.9; co-op parts off, but the follow, the rescue and F3 kept", 1, true) ~= nil,
        tostring(Kept:match("go to host: [^;]*")) .. " | " .. tostring(Kept:match("rescue of a partner who is down: [^;]*")) .. " | "
            .. tostring(Kept:match("versions: [^\n]*")))
    Me.__pos = { X = 500, Y = 0, Z = 0 }
    local KeyGo = (Fake.Command("redux_coop go") or {})[1]
    Fake.Run(0.5)
    Check("and F3 still moves the guest to the host", KeyGo ~= nil and KeyGo:find("go: you go to the host", 1, true) ~= nil
        and Distance(Me.__pos, Other.__pos) < 200, KeyGo)
    FromHost(9, "hello", "not a hello")
    Fake.Run(2.5)
    Check("a hello that can't be read counts as another version", Game()
        and Logged("the partner runs TowerCoop ?, this PC " .. Version) ~= nil)
    Check("and, as it may come from a host before 0.10.0, keeps the follow, the rescue and F3", Logged("the partner runs TowerCoop ?, this PC "
        .. Version .. ": the co-op parts are off until both run the same version; the follow, the rescue and F3 stay on") ~= nil)
    -- share_log off keeps the log lines back, never the hello or its answer: the versions are checked either way.
    FromHost(10, "hello", CoreSim.HelloText(Version, "host", "follow=on scoring=none"))
    Fake.Run(2.5)
    EditSettings("share_log = true", "share_log = false")
    Fake.Command("redux_coop reload")
    local SentBefore = #LogLines(W.signals)
    local function SentSince(Kind)
        local Now = LogLines(W.signals)
        for i = SentBefore + 1, #Now do
            if Now[i].kind == Kind then return Now[i] end
        end
        return nil
    end
    Other.PlayerState = Fake.Class("TouristPlayerState", nil, { GetPlayerName = function() return "Partner" end }).Make(Other)
    Fake.Command("redux_coop mark not for the partner")
    Fake.Run(2.5)
    Check("share_log off: this PC's hello still goes to the partner", SentSince("hello") ~= nil)
    Check("and no log line does", SentSince("mark") == nil and SentSince("snap") == nil and SentSince("event") == nil)
    -- Nothing from this new partner's TowerCoop: the warning comes with share_log off too, a safety part as the hello
    -- is (0.10.0, the final review's I3).
    local Warned = Count("the partner shows no TowerCoop") -- this partner was seen at the 2.5 s above's first poll
    Fake.Run(40)
    Check("share_log off: the warning waits its 45 s", Count("the partner shows no TowerCoop") == Warned)
    Fake.Run(4)
    Check("share_log off: a partner who shows no TowerCoop is still warned of, with the leaderboard",
        Count("the partner shows no TowerCoop") == Warned + 1 and Count("their climb is NOT kept off the leaderboard") == Warned + 1,
        Count("the partner shows no TowerCoop") - Warned)
    Fake.Run(6)
    FromHost(1, "hello", CoreSim.HelloText(Later, "host", "follow=on"))
    Fake.Run(2.5)
    Check("share_log off: a mismatched hello still switches the co-op parts off", Game() and EM.Interactable.__local == true)
    Check("and is answered", SentSince("helloback") ~= nil)
    EditSettings("share_log = false", "share_log = true")
    Fake.Command("redux_coop reload")
    -- A fight that ends by leaving the Tower (the copy noted late above, Missed, is shown and alive): its bursts are
    -- logged all the same (0.10.0).
    for _ = 1, 3 do Fire(SHOOT, Param(Gun)) end
    Fake.Run(0.5)
    Check("in the fight, no bursts line yet", Count("boss weapon: " .. GunLabel .. " fired 3 bursts") == 0)
    W.biome = 1
    Fake.Run(0.6)
    Check("a fight that ends by leaving the Tower still logs its bursts (0.10.0)",
        Count("boss weapon: " .. GunLabel .. " fired 3 bursts") == 1, Logged(" fired 3 bursts"))
elseif Scenario == "host" then
    Check("the local controller, not the guest's", Logged("this PC is host") ~= nil)
    -- The Tower's pedestals (0.10.0, RE-P081): once one's item is there, its trigger draws no new one.
    local Ped = Pedestal(false)
    Fake.Run(0.5)
    Check("a pedestal with no item yet is left alone (0.10.0)", Ped.Box_Trigger.__overlaps == nil)
    Ped.ItemSpawned, Ped.SpawnedItem = true, Obj("BP_Col_Parasite_C")
    Fake.Run(0.5)
    Check("once its item is there, its trigger stops re-rolling", Ped.Box_Trigger.__overlaps == false
        and Logged("pedestal: BP_ItemBox_CursesL_C") ~= nil)
    Check("and the item is named", Logged("keeps its item (BP_Col_Parasite_C): its trigger no longer re-rolls on a landing") ~= nil,
        Logged("pedestal:"))
    Fake.Run(2)
    Check("once", Count("its trigger no longer re-rolls") == 1)
    Check("no pedestal lines by default", Logged(" spawned true collected false item ") == nil)
    local PedStatus = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("status: the pedestals", PedStatus:find("pedestals: 1 noted, 1 kept their item", 1, true) ~= nil, PedStatus)
    -- Its begin play again (its room shown again, or a new one under the same name): looked at afresh.
    Ped.Box_Trigger.__overlaps = nil
    BeginPlay(Ped)
    Fake.Run(0.5)
    Check("a pedestal that begins play again is switched off again", Ped.Box_Trigger.__overlaps == false)
    EditSettings("pedestal_fix = true", "pedestal_fix = false")
    EditSettings("pedestal_log = false", "pedestal_log = true")
    Fake.Command("redux_coop reload")
    local Left = Pedestal(true)
    Fake.Run(0.5)
    Check("pedestal_fix off: the pedestal is the game's", Left.Box_Trigger.__overlaps == nil)
    EditSettings("pedestal_fix = false", "pedestal_fix = true")
    Fake.Command("redux_coop reload")
    local Lines0 = Count(" spawned true collected false item BP_Col_Parasite_C ")
    Fake.Run(3)
    local Lines = Count(" spawned true collected false item BP_Col_Parasite_C ") - Lines0
    Check("pedestal_log: each noted pedestal once a second", Lines >= 4 and Lines <= 8, Lines)
    EditSettings("pedestal_log = true", "pedestal_log = false")
    Fake.Command("redux_coop reload")
    -- The log alone, to see what the game does with a pedestal left as it is.
    EditSettings("pedestal_fix = true", "pedestal_fix = false")
    EditSettings("pedestal_log = false", "pedestal_log = true")
    Fake.Command("redux_coop reload")
    local Watched = Pedestal(true)
    local Own = Watched:GetFullName() .. " spawned true"
    Fake.Run(3)
    Check("pedestal_log with pedestal_fix off: a line a second", Count(Own) >= 2 and Count(Own) <= 4, Count(Own))
    Check("and the trigger is untouched", Watched.Box_Trigger.__overlaps == nil)
    EditSettings("pedestal_fix = false", "pedestal_fix = true")
    EditSettings("pedestal_log = true", "pedestal_log = false")
    Fake.Command("redux_coop reload")
    -- A loot draw that gave nothing: ItemSpawned is set all the same (RE-P081), and the overlap must stay.
    local Empty = Pedestal(false)
    Empty.ItemSpawned = true
    Fake.Run(2)
    Check("a pedestal that spawned no item keeps its trigger", Empty.Box_Trigger.__overlaps == nil)
    -- Algos's weapons are logged on the guest's PC only (RE-P077): the host's copies are the deciding ones.
    local HostBoss = BossClass.Make(nil)
    HostBoss.HealthComponent = Obj("HealthComponent", { bIsAlive = true })
    BeginPlay(HostBoss)
    local HostGun = WeaponClass("BPW_TTBoss_GunWeapon_C", GunBaseClass).Make(nil)
    HostGun.bHidden = true
    BeginPlay(HostGun)
    Fake.Run(2.5)
    Check("no boss weapon lines on the host's PC, and no ShootBurst hook", Count("boss weapon:") == 0 and Fake.hooks[SHOOT] == nil)
    Check("and says so once", Count(Empty:GetFullName() .. " spawned no item: its trigger is left on") == 1,
        Count("spawned no item"))
    Empty.SpawnedItem = Obj("BP_Col_Parasite_C")
    Fake.Run(0.5)
    Check("once it has one, its trigger stops re-rolling", Empty.Box_Trigger.__overlaps == false)
    -- A pedestal switched off is read no more while pedestal_log is off, and a trigger that can't be switched off is
    -- said once per pedestal (0.10.0, the final review's M4).
    local Quiet = Pedestal(true, true)
    Fake.Run(0.5)
    rawset(Quiet, "__reads", {})
    Fake.Run(2)
    Check("an off pedestal's ItemSpawned is not read again while pedestal_log is off (M4)", Reads(Quiet).ItemSpawned == nil
        and Quiet.Box_Trigger.__overlaps == false, Reads(Quiet).ItemSpawned)
    local function Stubborn()
        local P = Pedestal(true)
        P.Box_Trigger = Obj("BoxComponent", nil, { SetGenerateOverlapEvents = function() error("the trigger refuses") end })
        return P
    end
    local Stuck1, Stuck2 = Stubborn(), Stubborn()
    Fake.Run(1)
    Check("a trigger that can't be switched off is said once per pedestal (M4)",
        Count(Stuck1:GetFullName() .. "'s trigger could not be switched off") == 1
        and Count(Stuck2:GetFullName() .. "'s trigger could not be switched off") == 1, Count("'s trigger could not be switched off"))
    rawset(Stuck1, "__alive", false)
    rawset(Stuck2, "__alive", false)
    -- One-sided testing (0.6.0): the guest's lines come with the relay, a different version pointed out.
    local function FromGuest(Seq, Kind, Text)
        Fire("/Script/Returnal.ServerRelay:ServerSendGenericSignalFromClient", Param(Relay), Param(nil),
            Param(CoreSim.EncodeLog(Seq, Kind, "21:00:0" .. Seq, Text)))
    end
    FromGuest(1, "hello", CoreSim.HelloText(Version, "guest", "follow=on"))
    FromGuest(2, "event", "go to host: the host changed rooms")
    Fire("/Script/Returnal.ServerRelay:ServerSendGenericSignalFromClient", Param(Relay), Param(nil), Param("UpdateCheckpointForRemotePlayer"))
    Fake.Run(0.3)
    Check("the guest's hello, logged on the host",
        Logged("partner hello 21:00:01: TowerCoop " .. Version .. " as guest; follow=on") ~= nil)
    Check("the same version: nothing switched off", Logged("the co-op parts are off") == nil)
    Check("the guest's event, logged on the host", Logged("partner event 21:00:02: go to host: the host changed rooms") ~= nil)
    Check("the game's own signals are left alone", Logged("UpdateCheckpointForRemotePlayer") == nil)
    local HostSent = LogLines(W.messages)
    Check("the host's first line to the guest: its hello", HostSent[1] and HostSent[1].kind == "hello"
        and HostSent[1].text:find("TowerCoop " .. Version .. " as host", 1, true) ~= nil, HostSent[1] and HostSent[1].text)
    -- The host never moves anyone, however far apart.
    Other.__pos = { X = 95000, Y = 0, Z = 0 }
    Fake.Run(5)
    Check("the host's PC moves nobody", (Me.__teleports or 0) == 0 and (Other.__teleports or 0) == 0 and #W.tethers == 0)
    -- The guest lands beside the host by a jump (a follow): the host's PC sets the guest's safe spot on its own copy,
    -- the one the game uses (0.9.8, RE-P073). A jump that ends far from the host sets nothing.
    Check("a jump far from the host sets no safe spot", (Other.SafeLocationComponent.__hostSet or 0) == 0)
    Other.__pos = { X = 650, Y = 0, Z = 50 }
    Fake.Run(0.5)
    Check("a partner who lands beside the host gets their safe spot there, on the host's PC (0.9.8)",
        (Other.SafeLocationComponent.__hostSet or 0) == 1 and Distance(Other.SafeLocationComponent.__safe, Other.__pos) < 1
        and Logged("safe spot: the partner landed 2 m from you; their safe spot on this PC, the game's, set to") ~= nil, Logged("safe spot:"))
    Other.__pos = { X = 95000, Y = 0, Z = 0 }
    Fake.Run(0.5)
    Check("and only then", (Other.SafeLocationComponent.__hostSet or 0) == 1)
    -- The host's numbers go to the guest's controller; the guest's kills are counted here.
    local Adrenaline = Obj("AdrenalineComponent", nil, { GetOwner = function() return Me end })
    local GuestAdrenaline = Obj("AdrenalineComponent", nil, { GetOwner = function() return Other end })
    Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(Adrenaline))
    for _ = 1, 3 do Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(GuestAdrenaline)) end
    -- No score at all in co-op (coop_scoring "none"): a climb with a partner loses its play mode, sends no line.
    TowerManager.PlayMode, W.score, W.mult = PlayMode, 4200, 2
    W.playModes[#W.playModes + 1] = PlayMode
    Fake.Run(2.5)
    Check("no score: a climb a partner is in loses its play mode", rawget(TowerManager, "PlayMode") == nil
        and Logged("a partner in this climb: no score from here") ~= nil)
    Check("no score: no numbers to the guest", #OtherLines(W.messages) == 0, #OtherLines(W.messages))
    local P0 = Panel()
    Check("no score: kills only on the host's panel", P0 and P0.__text:find("^CO%-OP%s+KILLS\nYou%s+1\nGuest%s+3$") ~= nil, P0 and P0.__text)
    -- With coop_scoring "display": the host's numbers go to the guest's controller.
    EditSettings('coop_scoring = "none"', 'coop_scoring = "display"')
    Fake.Command("redux_coop reload")
    rawset(PlayMode, "__alive", true)
    TowerManager.PlayMode = PlayMode
    Fake.Run(2)
    local Numbers = OtherLines(W.messages)
    local M = Numbers[#Numbers]
    Check("the host's line goes to the guest with ClientMessage", M and M.text:find("k=1 s=4200 m=2.00", 1, true) ~= nil, M and M.text)
    Check("no relay signal is sent from the host", #W.signals == 0)
    local Before = #OtherLines(W.messages)
    Fake.Run(3)
    Check("no line again before 5 s without a change", #OtherLines(W.messages) == Before, #OtherLines(W.messages) - Before)
    Fake.Run(2.5)
    Check("a repeat after 5 s", #OtherLines(W.messages) == Before + 1, #OtherLines(W.messages) - Before)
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
    Check("and that past 50 m TowerCoop moves the host to them (0.9.7)",
        W.notices[#W.notices]:find("more than 50 m away, you are moved to them", 1, true) ~= nil, W.notices[#W.notices])
    local Notices = #W.notices
    Fake.Run(2)
    Check("once", #W.notices == Notices)
    -- The rescue (0.9.7): the guest is down 945 m away in room 9, which this PC has not loaded; the host is moved to
    -- them once it is, 3 s after they were first seen down and still.
    local Teleports0 = Me.__teleports or 0
    Fake.Run(2)
    local RescueStatus = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("the rescue waits while the partner's room is not loaded here", (Me.__teleports or 0) == Teleports0
        and RescueStatus:find("waiting: your partner's room is not loaded here yet", 1, true) ~= nil, RescueStatus)
    W.loaded[9] = true
    Fake.Run(0.5)
    Check("the host's PC moves the host to a partner who is down more than 50 m away", (Me.__teleports or 0) == Teleports0 + 1
        and Distance(Me.__pos, Other.__pos) < 200 and Logged("rescue more than 50 m apart: to your partner, who is down") ~= nil,
        Logged("rescue "))
    Fake.Run(2)
    Check("and checks it held", Logged("rescue: you are 0 m from your partner") ~= nil, Logged("rescue: "))
    -- 30 m from them is left to the host; the go key goes at once.
    Other.__pos = { X = 92000, Y = 0, Z = 0 }
    Fake.Run(5)
    Check("30 m from a partner who is down is left to the host", (Me.__teleports or 0) == Teleports0 + 1)
    KeyOf("F3").handler()
    Fake.Run(0.5)
    Check("the go key on the host moves the host to a partner who is down", (Me.__teleports or 0) == Teleports0 + 2
        and Distance(Me.__pos, Other.__pos) < 200 and Logged("rescue by hand: to your partner, who is down") ~= nil, Logged("rescue by hand"))
    -- Revived; back where they were.
    Other.DownedState = 0
    Me.__pos, Other.__pos = { X = 500, Y = 0, Z = 0 }, { X = 95000, Y = 0, Z = 0 }
    Fake.Run(2)
    -- The co-op key while in co-op: the game keeps every Chronosis off then.
    KeyOf("F7").handler()
    Fake.Run(1.5)
    Check("the co-op key in co-op only says so", #Devices == 0 and W.notices[#W.notices]:find("in co-op already", 1, true) ~= nil,
        W.notices[#W.notices])
    -- The go key on the host, the partner up.
    KeyOf("F3").handler()
    Fake.Run(0.3)
    Check("the go key on the host, the partner up, says what it does", W.notices[#W.notices]:find("the host's go key moves the host only to a partner who is down", 1, true) ~= nil,
        W.notices[#W.notices])
    -- The partner's gun (0.9.0), by RE-P060 1d: TraitsRuntime entries with RE-073's member names, the stat
    -- blocks in ReplicatedStatBlockLevels, the developers' weapon spawner on the game state, the stat block
    -- tweakables, and CollectWeaponClass, whose set-up takes the spawner's list and rolls none (a fresh roll
    -- when the list is empty) at the character's proficiency.
    local TF = { type = "TraitType_7_998D77C74288F868908BB094AC1CCB1A", slot = "Slot_15_DB6BB1F34B25472F20A608947CA61696",
        level = "Level_10_D9E7A39B447E7DE780005CACAD5C037A", goal = "UnlockGoal_36_4F22F7454D7CC9107555F6888A15AFDB" }
    local function Entry(T) return { [TF.type] = T.type, [TF.slot] = T.slot, [TF.level] = T.level, [TF.goal] = T.goal } end
    local function GunClass(Name)
        return Fake.Class(Name, nil, {
            OnRep_WeaponProficiencyLevel = function(Self) Self.__onRep = (Self.__onRep or 0) + 1 end,
            GiveTrait = function(Self, Type, Level, Slot, Locked, Player)
                if Player == nil then error("GiveTrait without its player") end
                local Items = rawget(Self.TraitsRuntime, "items")
                Items[#Items + 1] = Entry({ type = Type, slot = Slot, level = Level, goal = Locked and 150 or 0 })
            end,
        })
    end
    local Hollowseeker, Pistol = GunClass("BP_Gun_Hollowseeker_C"), GunClass("BP_Gun_Pistol_C")
    local function Gun(Class, Level, Traits, Blocks)
        local G = Class.Make(nil)
        local Entries = {}
        for i, T in ipairs(Traits) do Entries[i] = Entry(T) end
        G.WeaponProficiencyLevel, G.TraitsRuntime, G.ReplicatedStatBlockLevels, G.TraitsFound = Level, Fake.Array(Entries), Fake.Array(Blocks), false
        return G
    end
    W.tweaks = {}
    Obj("HMQTweakableBlueprintLibrary", nil, {
        SetTweakableValueBool = function(_, Name, V) W.tweaks[Name:ToString()] = V end,
        SetTweakableValueInt = function(_, Name, V) W.tweaks[Name:ToString()] = V end,
        GetTweakableValueBool = function(_, Name, Default) local V = W.tweaks[Name:ToString()]; if V == nil then return Default end; return V end,
    }, "/Script/Returnal.Default__HMQTweakableBlueprintLibrary")
    Obj("NetPushModelHelpers", nil, {
        MarkPropertyDirtyFromRepIndex = function(_, O, Index, Name) O.__dirty = Index .. " " .. Name:ToString() end,
    }, "/Script/Engine.Default__NetPushModelHelpers")
    local SpawnerClass = Fake.Class("BPC_DebugWeaponSpawner_C", GAME .. "PlayerWeapons/BPC_DebugWeaponSpawner.BPC_DebugWeaponSpawner_C", {
        Clear = function(Self) Self.__list = {} end,
        AddTrait = function(Self, Type, Level, Slot) Self.__list[#Self.__list + 1] = { type = Type, level = Level, slot = Slot } end,
    })
    rawget(GameState, "__methods").GetComponentByClass = function(Self, C) return C == SpawnerClass and Self.__spawner or nil end
    rawget(Fake.paths["/Script/Returnal.Default__TouristHelperLibrary"], "__methods").AddInstanceComponentFromClass = function(_, C, Owner)
        if C ~= SpawnerClass then error("not the spawner") end
        Owner.__spawner = SpawnerClass.Make(Owner)
        Owner.__spawner.__list, W.spawnersAdded = {}, (W.spawnersAdded or 0) + 1
        return Owner.__spawner
    end
    rawget(Other, "__methods").CollectWeaponClass = function(Self, Class, Destroy)
        local List = GameState.__spawner and GameState.__spawner.__list or {}
        local Traits = {}
        for i, T in ipairs(List) do Traits[i] = { type = T.type, slot = T.slot, level = T.level <= 0 and 1 or T.level, goal = T.level <= 0 and 150 or 0 } end
        if #List == 0 then Traits = { { type = 99, slot = 0, level = 1, goal = 0 } } end
        local Blocks = W.tweaks["tourist__weapons__stat_blocks__override_stat_blocks"] and {
            W.tweaks["tourist__weapons__stat_blocks__stat_block_value_1"], W.tweaks["tourist__weapons__stat_blocks__stat_block_value_2"],
            W.tweaks["tourist__weapons__stat_blocks__stat_block_value_3"] } or { 1, 1, 1 }
        if Destroy and Self.CurrentGun then rawset(Self.CurrentGun, "__alive", false) end
        Self.CurrentGun = Gun(Class, Self.ProficiencyComponent.__level, Traits, Blocks)
        Self.__gunGiven, W.listAtGive = (Self.__gunGiven or 0) + 1, #List
    end
    local KeptTraits = { { type = 7, slot = 0, level = 2, goal = 0 }, { type = 40, slot = 2, level = 1, goal = 300 }, { type = 12, slot = 1, level = 3, goal = 150 } }

    -- The partner's pockets and obolites (0.8.0), as RE-P060 read them. A consumable is an item actor with a
    -- pocket item component and the HMQ item component that keeps its pickup class; Server_CollectItem
    -- places it by RE-P060's rule. The obolites are key type 5.
    local ItemComponent = Fake.Class("HMQInventoryItemComponent", "/Script/HMQGameEx.HMQInventoryItemComponent", {})
    local PocketItem = Fake.Class("PocketItemComponent", nil, { GetOwner = function(Self) return Self.__owner end })
    local function ItemClass(Name)
        return Fake.Class(Name, nil, { GetComponentByClass = function(Self, C) return C == ItemComponent and Self.__inv or nil end })
    end
    local Resin, Syringe, Cube = ItemClass("BP_Consumable_Resin_C"), ItemClass("BP_Consumable_Syringe_C"), ItemClass("BP_Consumable_Cube_C")
    local Pickup = { [Resin] = Fake.Class("BP_Pickup_Resin_C"), [Syringe] = Fake.Class("BP_Pickup_Syringe_C"), [Cube] = Fake.Class("BP_Pickup_Cube_C") }
    local function NewItem(Class, PickupClass)
        local A = Class.Make(nil)
        A.__inv = ItemComponent.Make(A)
        A.__inv.SpawnerClass = PickupClass
        local C = PocketItem.Make(A)
        C.__owner = A
        return C
    end
    local PocketsClass = Fake.Class("PocketsComponent", "/Script/Returnal.PocketsComponent", {
        GetPocketCount = function(Self) return #Self.__pockets end,
        GetPocketItemStackCount = function(Self, i) return #Self.__pockets[i + 1] end,
        GetPocketItem = function(Self, i) return Self.__pockets[i + 1][1] end,
    })
    local function Pockets(Who, N, Fill)
        Who.PocketsComponent = PocketsClass.Make(Who)
        Who.PocketsComponent.PocketIndex, Who.PocketsComponent.__pockets = 0, {}
        for i = 1, N do Who.PocketsComponent.__pockets[i] = {} end
        for i, Stack in ipairs(Fill or {}) do
            for _ = 1, Stack[2] do table.insert(Who.PocketsComponent.__pockets[i], NewItem(Stack[1], Pickup[Stack[1]])) end
        end
    end
    -- RE-P060's placement: the selected pocket when empty, else the first that is free or holds the same kind,
    -- else the selected pocket, whose item is dropped (counted here as a drop).
    local function Place(Who, Item)
        local All = Who.PocketsComponent.__pockets
        local Kind = Item.__owner:GetClass()
        local Sel = All[Who.PocketsComponent.PocketIndex + 1]
        local Into = (#Sel == 0) and Sel or nil
        for _, Pocket in ipairs(All) do
            if not Into and (#Pocket == 0 or Pocket[1].__owner:GetClass() == Kind) then Into = Pocket end
        end
        if not Into then
            Into, Who.__dropped = Sel, (Who.__dropped or 0) + #Sel
            for k in pairs(Sel) do Sel[k] = nil end
        end
        Into[#Into + 1] = Item
    end
    local function PocketText(Who)
        local Parts = {}
        for i, Pocket in ipairs(Who.PocketsComponent.__pockets) do
            Parts[i] = (#Pocket > 0) and (rawget(Pocket[1].__owner:GetClass(), "__name") .. " x" .. #Pocket) or "empty"
        end
        return table.concat(Parts, ", ")
    end

    -- The partner's loadout: modifiers counted as the inventory reports them, max health and proficiency read.
    local function Loadout(Who, Level, Max, Health)
        Who.HealthComponent = Fake.Class("HealthComponent", nil, {
            SetMaxHealth = function(Self, V) Self.MaxHealth, Self.__set = V, V end,
            GetMaxHealth = function(Self) return Self.MaxHealth end,
        }).Make(Who)
        Who.HealthComponent.MaxHealth = Health
        Who.ProficiencyComponent = Fake.Class("ProficiencyComponent", nil, {
            GetLevel = function(Self) return Self.__level end,
            GetMaxLevel = function() return Max end,
            SetLevel = function(Self, N) Self.__level, Self.__set = N, N end,
        }).Make(Who)
        Who.ProficiencyComponent.__level = Level
        Who.Inventory = Fake.Class("Inventory", nil, {
            GetOwner = function() return Who end,
            ServerCollectArtefact = function(Self, Name) Self.__given = Self.__given or {}; table.insert(Self.__given, Name:ToString()) end,
            GetKeyAmount = function(Self, Type) return Type == 5 and Self.__money or 0 end,
            AddMoney = function(Self, N) Self.__money, Self.__added = (Self.__money or 0) + N, (Self.__added or 0) + N end,
            Server_CollectItem = function(Self, PickupClass, ItemClassObj, Third)
                if Third ~= nil then error("Server_CollectItem's third argument is not nil") end
                Place(Who, NewItem(ItemClassObj, PickupClass))
                Self.__items = (Self.__items or 0) + 1
            end,
        }).Make(Who)
        Who.Inventory.SaveData = { UnlockedItems = Fake.Array({ "BP_Gun_Pistol_C" }) }
    end
    Loadout(Other, 15, 15, 4.5)
    Other.CurrentGun = Gun(Hollowseeker, 12, KeptTraits, { 3, 5, 4 })
    Pockets(Other, 3, { { Resin, 3 }, { Syringe, 1 }, { Cube, 1 } })
    Other.Inventory.__money = 350
    Fake.Run(2.5)
    local function Added(Who, Name) Fire("/Script/Returnal.Inventory:HandleMetaModifierAdded", Param(Who.Inventory), Param(nil), Param(FName(Name))) end
    for _, Name in ipairs({ "Artefact_A", "Artefact_B", "Artefact_B", "Parasite_1", "Parasite_2", "Parasite_3", "Parasite_4", "Parasite_5", "Curse_X" }) do
        Added(Other, Name)
    end
    Fire("/Script/Returnal.Inventory:HandleMetaModifierRemoved", Param(Other.Inventory), Param(nil), Param(FName("Curse_X")))
    Added(Me, "Artefact_Mine") -- the host's own: not the partner's
    Fake.Run(2.5)
    local Status = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("the partner's loadout is kept", Status:find("Partner: max health 4.5, proficiency 15, 8 modifiers", 1, true) ~= nil, Status)
    Check("their gun, consumables and obolites are kept", Status:find("8 modifiers, gun BP_Gun_Hollowseeker level 12, 3 traits with an alt-fire, "
        .. "5 consumables in 3 pockets, obolites 350", 1, true) ~= nil, Status)
    -- The leave signals (0.10.0, the final review's M2): a controller that can't be read is no leave, so a removal while
    -- the partner plays counts, whether the getter can't be called or the Controller property can't be read.
    local function Removed(Who, Name) Fire("/Script/Returnal.Inventory:HandleMetaModifierRemoved", Param(Who.Inventory), Param(nil), Param(FName(Name))) end
    local function ModsKept()
        return (table.concat(Fake.Command("redux_coop") or {}, "\n")):match("Partner: max health [^,]*, proficiency [^,]*, (%d+) modifiers")
    end
    rawset(Other, "GetController", function() error("GetController can't be called here") end)
    Removed(Other, "Artefact_A")
    rawset(Other, "GetController", nil)
    Check("a controller its getter can't give is no leave: a removal while the partner plays counts (M2)", ModsKept() == "7", ModsKept())
    Added(Other, "Artefact_A")
    rawset(Other, "Controller", nil)
    rawset(Other, "__throw", { Controller = true })
    Removed(Other, "Artefact_A")
    rawset(Other, "__throw", nil)
    rawset(Other, "Controller", GuestPC)
    Check("nor is a Controller that can't be read (M2)", ModsKept() == "7", ModsKept())
    Added(Other, "Artefact_A")
    -- A character that reads as leaving at a 2 s check while the partner is here: logged once, as its removals would
    -- then go uncounted (M2).
    rawset(Other, "IsActorBeingDestroyed", function() return true end)
    Fake.Run(4.5)
    rawset(Other, "IsActorBeingDestroyed", nil)
    Check("a partner's character that reads as leaving while they are here is logged once (M2)", ModsKept() == "8"
        and Count("reads as leaving at a 2 s check while they are here") == 1, Count("reads as leaving"))
    -- A respawn or a level load (0.6.1): a new character, the same player and connection; nothing is given.
    local Again = Pawn("OtherRespawned", { X = 2000, Y = 0, Z = 0 }, 3)
    Loadout(Again, 15, 15, 4.5)
    Again.CurrentGun = Gun(Hollowseeker, 12, KeptTraits, { 3, 5, 4 })
    Pockets(Again, 3, { { Resin, 3 }, { Syringe, 1 }, { Cube, 1 } })
    Again.Inventory.__money = 350
    Again.PlayerState, Again.Controller = Other.PlayerState, GuestPC
    -- The old character goes as it is replaced, and the game may remove its modifiers as at a leave: not counted, and
    -- the count the next leave logs is that leave's own (0.10.0, the final review's M3).
    rawset(Other, "IsActorBeingDestroyed", function() return true end)
    Removed(Other, "Artefact_B")
    Removed(Other, "Parasite_1")
    rawset(Other, "__alive", false)
    W.other = Again
    -- The game gives the new character its loadout: before the mod took it in, and in the moments after;
    -- neither is counted on top (0.6.2).
    Fake.Run(0.3)
    Added(Again, "Artefact_A")
    Fake.Run(2)
    Added(Again, "Artefact_B")
    Fake.Run(5)
    local Kept = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("the game's own giving to a new character is not counted again", Kept:find("Partner: max health 4.5, proficiency 15, 8 modifiers", 1, true) ~= nil, Kept)
    Check("a respawn on the same connection gets nothing given back", Again.Inventory.__given == nil
        and Logged("Partner has a new character on the same connection (a respawn or a level load): nothing given back") ~= nil)
    Check("and is seen as a new character of the same player", Logged("seen: the partner has a new character") ~= nil)
    -- The partner drops (the engine destroys their character), and comes back as a new one with the
    -- client loadout.
    W.multi, W.other = false, nil
    -- As in game (the fourth run): the leaving character's modifiers are removed one by one while it is being
    -- destroyed and still answers as itself (0.10.0).
    rawset(Again, "IsActorBeingDestroyed", function() return true end)
    for _, Name in ipairs({ "Artefact_A", "Artefact_B", "Artefact_B", "Parasite_1", "Parasite_2", "Parasite_3", "Parasite_4", "Parasite_5" }) do
        Fire("/Script/Returnal.Inventory:HandleMetaModifierRemoved", Param(Again.Inventory), Param(nil), Param(FName(Name)))
    end
    rawset(Again, "__alive", false)
    rawset(GuestPC, "__alive", false) -- the connection ends: the engine destroys the guest's controller
    Fake.Run(2.5)
    Check("the partner's controller gone: they left", Logged("loadout: Partner left the session") ~= nil)
    -- While they are away a garbage collection unloads the syringe's class, and it is loaded again as a new
    -- object at the same path: the kept one is not handed to the game, the one there now is (0.9.6).
    local OldSyringe = Syringe
    rawset(OldSyringe, "__alive", false)
    local NewSyringe = ItemClass("BP_Consumable_Syringe_C")
    Fake.paths["/Engine/Transient.BP_Consumable_Syringe_C"] = NewSyringe
    local Back = Pawn("OtherAgain", { X = 2000, Y = 0, Z = 0 }, 3)
    Loadout(Back, 0, 15, 3)
    local DefaultGun = Gun(Pistol, 0, {}, {})
    Back.CurrentGun = DefaultGun
    Pockets(Back, 2)
    Back.Inventory.__money = 0
    Back.Inventory.SaveData.UnlockedItems = Fake.Array({})
    -- A rejoin is a new connection: a new controller.
    Back.Controller = Obj("BP_TouristPlayerController_C", { Pawn = Back }, {
        IsLocalController = function() return false end,
        ClientMessage = function(_, Text, Type) W.messages[#W.messages + 1] = { text = Text, type = Type } end,
    })
    -- After a garbage collection the engine may put the new ones at the old addresses (0.6.2).
    rawset(Back, "__address", Again:GetAddress())
    rawset(Back.Controller, "__address", GuestPC:GetAddress())
    rawset(Back.Controller, "__name", "BP_TouristPlayerController_C_1")
    W.multi, W.other = true, Back
    -- The guest's TowerCoop sees a new host too, and says hello again; its numbers go on.
    FromGuest(3, "hello", CoreSim.HelloText(Version, "guest", "follow=on"))
    Fake.Run(1.5)
    Check("nothing given back in the first two seconds", Back.Inventory.__given == nil)
    Fake.Run(3)
    local Given = Back.Inventory.__given or {}
    local Times = {}
    for _, Name in ipairs(Given) do Times[Name] = (Times[Name] or 0) + 1 end
    local Parasites = 0
    for Name, N in pairs(Times) do if Name:find("^Parasite") then Parasites = Parasites + N end end
    Check("its modifiers come back", Times.Artefact_A == 1 and Times.Artefact_B == 2 and Times.Curse_X == nil
        and Times.Artefact_Mine == nil, table.concat(Given, ","))
    Check("the removals during the leave are logged as not counted (0.10.0)",
        Logged("loadout: 8 removals from a character that is leaving, not counted") ~= nil)
    Check("at most four parasites (a fifth reports a trophy)", Parasites == 4, Parasites)
    Check("its maximum health comes back", Back.HealthComponent.__set == 4.5)
    Check("its proficiency comes back one level under the maximum", Back.ProficiencyComponent.__set == 14)
    Check("once", (function() local N = #Given; Fake.Run(5); return #(Back.Inventory.__given or {}) == N end)())
    -- The gun (0.9.0): through the developers' weapon spawner, the level written back, the locked level-3 trait
    -- by GiveTrait, the stat blocks through the tweakables, and nothing left behind for another gun.
    local NewGun = Back.CurrentGun
    local function TraitOf(G, i) local E = rawget(G.TraitsRuntime, "items")[i]; return E and (E[TF.type] .. "/" .. E[TF.slot] .. "/" .. E[TF.level] .. "/" .. (E[TF.goal] > 0 and "locked" or "open")) end
    Check("its gun comes back through the weapon spawner", NewGun ~= DefaultGun and NewGun:GetClass() == Hollowseeker and Back.__gunGiven == 1
        and W.listAtGive == 2 and W.spawnersAdded == 1 and DefaultGun:IsValid() == false)
    Check("with its traits: two from the list, the locked level-3 one by GiveTrait", NewGun.TraitsRuntime:GetArrayNum() == 3
        and TraitOf(NewGun, 1) == "7/0/2/open" and TraitOf(NewGun, 2) == "40/2/1/locked" and TraitOf(NewGun, 3) == "12/1/3/locked",
        (TraitOf(NewGun, 1) or "-") .. " " .. (TraitOf(NewGun, 2) or "-") .. " " .. (TraitOf(NewGun, 3) or "-"))
    Check("its level written back over the proficiency's, and sent", NewGun.WeaponProficiencyLevel == 12 and NewGun.__onRep == 1
        and NewGun.__dirty == "22 WeaponProficiencyLevel" and NewGun.TraitsFound == true)
    Check("its stat blocks through the tweakables, the override put back", rawget(NewGun.ReplicatedStatBlockLevels, "items")[2] == 5
        and W.tweaks["tourist__weapons__stat_blocks__override_stat_blocks"] == false)
    Check("the spawner's list left empty", #GameState.__spawner.__list == 0)
    Check("the give logged", Logged("gun BP_Gun_Hollowseeker, level 12 of 12, 3 of 3 traits, stat blocks 3/5/4") ~= nil)
    -- The consumables and the obolites (0.8.0).
    Check("its consumables come back in their pockets, no more kinds than pockets", PocketText(Back) == "BP_Consumable_Resin_C x3, BP_Consumable_Syringe_C x1"
        and (Back.__dropped or 0) == 0, PocketText(Back))
    Check("the kind with no pocket is named", Logged("consumables back: 4 of 5 items into 2 pockets (no pocket left for: BP_Consumable_Cube x1)") ~= nil)
    Check("a class unloaded while they were away: the one loaded again is given, not the kept one (0.9.6)",
        Back.PocketsComponent.__pockets[2][1] and Back.PocketsComponent.__pockets[2][1].__owner:GetClass() == NewSyringe)
    Check("the obolites wait for the partner's save data", Back.Inventory.__added == nil)
    -- The partner's save data comes: the host copies the saved keys over the inventory's (RE-P060).
    Back.Inventory.SaveData.UnlockedItems = Fake.Array({ "BP_Gun_Pistol_C", "BP_Gun_Hollowseeker_C" })
    Back.Inventory.__money = 0
    Fake.Run(2.5)
    Check("then the obolites come back", Back.Inventory.__added == 350 and Back.Inventory.__money == 350
        and Logged("Partner's obolites back: 350 added (kept 350, had 0)") ~= nil)
    Check("once each", (function() Fake.Run(5); return Back.Inventory.__added == 350 and Back.Inventory.__items == 4 and Back.__gunGiven == 1 end)())
    -- The partner drops again, comes back, and drops once more before their save data reaches the host: the kept
    -- obolites are kept for their next character, not taken for the 0 of the one that went (0.9.6).
    local function Rejoin(Name, PocketCount)
        local New = Pawn(Name, { X = 2000, Y = 0, Z = 0 }, 3)
        Loadout(New, 0, 15, 3)
        New.CurrentGun = Gun(Pistol, 0, {}, {})
        Pockets(New, PocketCount or 2)
        New.Inventory.__money = 0
        New.Inventory.SaveData.UnlockedItems = Fake.Array({})
        New.PlayerState = Back.PlayerState -- the same player's state here, so their TowerCoop's hello stands
        New.Controller = Obj("BP_TouristPlayerController_C", { Pawn = New }, {
            IsLocalController = function() return false end,
            ClientMessage = function(_, Text, Type) W.messages[#W.messages + 1] = { text = Text, type = Type } end,
        })
        W.multi, W.other = true, New
        return New
    end
    local function Drop(Gone)
        W.multi, W.other = false, nil
        rawset(Gone, "__alive", false)
        rawset(Gone.Controller, "__alive", false)
    end
    Drop(Back)
    Fake.Run(2.5)
    local Back2 = Rejoin("OtherThird")
    Fake.Run(6)
    Check("a second rejoin: its obolites wait for its save data", Back2.Inventory.__added == nil
        and Count("obolites 350 when their save data is in") == 2, Count("obolites 350 when their save data is in"))
    Drop(Back2)
    Fake.Run(2.5)
    Check("dropped again before its save data: the obolites kept for the next one",
        Logged("obolites NOT given back yet: their character went first (350 kept for their next rejoin)") ~= nil)
    -- The resin's class goes from memory for good while they are away: it takes no pocket of the one there is (0.9.6).
    rawset(Resin, "__alive", false)
    local Back3 = Rejoin("OtherFourth", 1)
    Fake.Run(6)
    Check("a kept kind whose class is gone takes no pocket: the other one gets it", PocketText(Back3) == "BP_Consumable_Syringe_C x1"
        and Logged("1 of 4 items into 1 pockets (their class is gone: BP_Consumable_Resin)") ~= nil, PocketText(Back3))
    Back3.Inventory.SaveData.UnlockedItems = Fake.Array({ "BP_Gun_Pistol_C" })
    Fake.Run(2.5)
    Check("and given to that one once its save data is in", Back3.Inventory.__added == 350, Back3.Inventory.__added)
    -- A rejoin whose character a level load replaces before its save data comes (the same connection): the kept
    -- obolites wait for the new one's save data instead (0.9.6).
    Drop(Back3)
    Fake.Run(2.5)
    local Back4 = Rejoin("OtherFifth")
    Fake.Run(6)
    local Back5 = Pawn("OtherFifthLoaded", { X = 2000, Y = 0, Z = 0 }, 3)
    Loadout(Back5, 0, 15, 3)
    Back5.CurrentGun = Gun(Pistol, 0, {}, {})
    Pockets(Back5, 2)
    Back5.Inventory.__money = 0
    Back5.Inventory.SaveData.UnlockedItems = Fake.Array({})
    Back5.PlayerState, Back5.Controller = Back.PlayerState, Back4.Controller
    rawset(Back4, "__alive", false)
    W.other = nil -- the new character comes a few seconds after the old one goes
    Fake.Run(4.5)
    W.other = Back5
    Fake.Run(2.5)
    Check("a level load before the save data: the obolites wait for the new character's", Back4.Inventory.__added == nil
        and Logged("Partner's kept obolites wait for their new character's save data") ~= nil)
    Back5.Inventory.SaveData.UnlockedItems = Fake.Array({ "BP_Gun_Pistol_C" })
    Fake.Run(2.5)
    Check("and come to it once that is in", Back5.Inventory.__added == 350, Back5.Inventory.__added)
    Back = Back5
    Other = Back
    -- A new climb (another play mode): kills start again.
    TowerManager.PlayMode = Obj("TimelessTowerPlayMode", nil, { GetCurrentScore = function() return 0 end, GetCurrentScoreMultiplier = function() return 1 end })
    Fake.Run(1.5)
    Check("a new play mode starts the kills again", Logged("the kills start again from 0") ~= nil)
    -- Off the leaderboard, coop_scoring "none": a climb begun in co-op has no play mode at all.
    EditSettings('coop_scoring = "display"', 'coop_scoring = "none"')
    Fake.Command("redux_coop reload")
    Check("the leaderboard stop's hooks are in", Logged("hook /Script/Returnal.TimelessTowerManager:EndTimelessTower: true") ~= nil)
    local Mode = BeginClimb()
    Check("a climb begun in co-op has its play mode emptied", rawget(TowerManager, "PlayMode") == nil)
    Check("a climb's begin starts the kills again", Logged("a new climb: the kills start again from 0") ~= nil)
    Fake.Run(2.5)
    Check("and collected, so its handlers are gone", rawget(Mode, "__alive") == false and Logged("the play mode is gone") ~= nil)
    Fake.Run(2)
    local Panel3 = Panel()
    Check("the panel shows no score for it", Panel3 and not Panel3.__text:find("SCORE", 1, true), Panel3 and Panel3.__text)
    EndClimb()
    Check("its end sends nothing", W.submitted == false)
    -- The dying player's PC ends the climb a second time a little later (RE-P054): logged once, and the end
    -- goes to the partner's log (0.6.3).
    Fake.Run(0.6)
    EndClimb()
    Fake.Run(1)
    Check("a co-op climb's end is logged once", Count("leaderboard: a co-op climb ended, with no play mode left: nothing to send") == 1,
        Count("leaderboard: a co-op climb ended, with no play mode left"))
    Check("and goes to the partner's log", AnyLine(LogLines(W.messages), "event", "a co-op climb ended, with no play mode left") ~= nil)
    Check("an ended climb gains no partner before the next begins", (table.concat(Fake.Command("redux_coop") or {}, "\n")):find("this climb ended", 1, true) ~= nil)
    -- Another mod calling the play mode's SubmitScore by name in co-op: only logged, as it may have sent (RE-P054).
    Fire("/Script/Returnal.TouristArcadePlayMode:SubmitScore", Param(PlayMode))
    Check("a SubmitScore by name in co-op is logged", Logged("leaderboard: the play mode's SubmitScore was called by name during a co-op climb") ~= nil)
    -- Riding together (0.5.0): the host's PC holds its ride's two rooms until the guest is there.
    local Dest = Obj("BP_TimelessTowerElevatorTarget", { __at = { X = 35000, Y = 0, Z = 0 } }, {
        K2_GetActorLocation = function(Self) return Self.__at end })
    local E0 = Elevator(0, { X = 600, Y = 0, Z = 0 })
    E0.__dest = Dest
    Me.__pos, Me.CharacterMovement.MovementMode = { X = 500, Y = 0, Z = 0 }, 1
    Back.__pos, Back.CharacterMovement.MovementMode = { X = 700, Y = 0, Z = 0 }, 1
    Fake.Run(1)
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(0.5)
    Check("the host's ride holds its source and its destination", #W.holds == 2 and W.holds[1].on == true
        and W.holds[1].at.X == 500 and W.holds[2].at.X == 35000, #W.holds)
    -- A poll that can't read the biome is no new section: the holds stay, and are let go later (0.6.1).
    W.biome = nil
    Fake.Run(0.3)
    W.biome = 13
    Fake.Run(1)
    Me.__pos, Me.CharacterMovement.MovementMode = { X = 35000, Y = 0, Z = 0 }, 1
    Fake.Run(1)
    Check("not let go while the guest is not there", #W.holds == 2)
    Back.__pos = { X = 35500, Y = 0, Z = 0 }
    Fake.Run(0.5)
    Check("let go once the guest is in the host's arrival room", #W.holds == 4 and W.holds[3].on == false and W.holds[4].on == false)
    -- A guest who never arrives: let go after 30 s.
    local E3h = Elevator(3, { X = 35100, Y = 0, Z = 0 })
    E3h.__dest = Dest
    Back.__pos = { X = 500, Y = 0, Z = 0 }
    Fake.Run(1)
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    Me.CharacterMovement.MovementMode = 1
    Fake.Run(31)
    Check("let go after 30 s without the guest", #W.holds == 8 and W.holds[7].on == false and W.holds[8].on == false, #W.holds)
    -- A half-second flight at the elevator holds and lets go at once; one 25 m from it holds nothing (0.6.1).
    Fake.Run(1)
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(0.5)
    Me.CharacterMovement.MovementMode = 1
    Fake.Run(0.5)
    Check("a short flight at the elevator lets go at once", #W.holds == 12 and W.holds[11].on == false
        and Logged("not an elevator ride: it was over within a second") ~= nil, #W.holds)
    Me.__pos = { X = 37600, Y = 0, Z = 0 }
    Fake.Run(1)
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(1)
    Check("a riding movement 25 m from the elevator holds nothing", #W.holds == 12
        and Logged("ride: no rooms held, this movement is not an elevator ride") ~= nil, #W.holds)
    Me.CharacterMovement.MovementMode = 1
    Me.__pos = { X = 35000, Y = 0, Z = 0 }
    -- A section change drops the holds with the old section's rooms, without a call.
    Fake.Run(1)
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    local Held = #W.holds
    W.biome = 14
    Fake.Run(31)
    Check("a new section drops the holds without letting go of rooms that are gone", #W.holds == Held, #W.holds - Held)
    W.biome = 13
    Me.CharacterMovement.MovementMode = 1
    Fake.Run(1)
    -- Sections 2 and 3 are both biome 14: the biome leaving Running is the new section too, and the holds go
    -- without a call (0.6.4).
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    local HeldNow2 = #W.holds
    W.state = 1
    Fake.Run(0.5)
    W.state = 2
    Me.CharacterMovement.MovementMode = 1
    Fake.Run(31)
    Check("a section change within biome 14 drops the holds without letting go", HeldNow2 >= 2 and #W.holds == HeldNow2
        and Logged("the held rooms went with the section") ~= nil, #W.holds - HeldNow2)
    -- Holding stops while rooms are held (hold_rooms off here; the guest leaving the session does the same):
    -- they are let go at once (0.6.2).
    Me.CharacterMovement.MovementMode = 5
    Fake.Run(1.5)
    local HeldNow = #W.holds
    EditSettings("hold_rooms = true", "hold_rooms = false")
    Fake.Command("redux_coop reload")
    Fake.Run(0.5)
    Check("holding stops: what is held is let go at once", HeldNow >= 2 and #W.holds == HeldNow + 2 and W.holds[#W.holds].on == false
        and Logged("let go of the held rooms (no longer holding: hold_rooms is off)") ~= nil, #W.holds - HeldNow)
    EditSettings("hold_rooms = false", "hold_rooms = true")
    Fake.Command("redux_coop reload")
    Me.CharacterMovement.MovementMode = 1
    Fake.Run(1)
    -- The guest's own press on an elevator of the host's room (0.9.1, RE-P066): the ride runs on the host's PC for
    -- the guest's character, which its effect holds there (RE-P067), leaves the elevator at LOADING, and is
    -- restarted once it is over. A ride that holds the host is the host's, left alone (0.9.6).
    Fake.Run(2.5)
    Check("the host's PC leaves the prompts alone", E3h.Interactable.__local == nil)
    E3h.RoutePlayer, Back.ControlFlags = Obj("BP_TimelessTowerElevatorPlayer_C"), 8
    Fake.Run(0.5)
    E3h.RoutePlayer, E3h.State, Back.ControlFlags = nil, 2, 0
    Fake.Run(0.5)
    Check("not restarted the moment the guest's ride is over", E3h.__started == nil)
    Fake.Run(1)
    Check("the guest's own ride: the elevator restarted once it is over", E3h.__started == 1 and E3h.State == 3
        and Logged("lift: room 3 elevator restarted (state 2, Loading): the guest's own ride on it is over") ~= nil)
    Check("and the host is told", W.notices[#W.notices]:find("only the host should", 1, true) ~= nil, W.notices[#W.notices])
    E3h.RoutePlayer, Me.ControlFlags = Obj("BP_TimelessTowerElevatorPlayer_C"), 8
    Fake.Run(0.5)
    E3h.RoutePlayer, Me.ControlFlags = nil, 0
    Fake.Run(2)
    Check("a ride that held the host is the host's, left alone", E3h.__started == 1)
    -- The guest's ride while the host grapples (movement none, not held): still the guest's (0.9.6).
    E3h.RoutePlayer, Back.ControlFlags, Me.CharacterMovement.MovementMode = Obj("BP_TimelessTowerElevatorPlayer_C"), 8, 0
    Fake.Run(0.5)
    E3h.RoutePlayer, E3h.State, Back.ControlFlags, Me.CharacterMovement.MovementMode = nil, 2, 0, 1
    Fake.Run(1.5)
    Check("the guest's ride while the host grapples is still the guest's, restarted", E3h.__started == 2, E3h.__started)
    E3h.State = 2
    Fake.Command("redux_coop lift")
    Check("redux_coop lift restarts the room's elevators by hand", E3h.__started == 3 and Logged("lift: 1 elevator(s) of room 3 restarted") ~= nil)
    -- A guest on another version: the host restarts no elevator by itself (0.10.0).
    FromGuest(4, "hello", CoreSim.HelloText("0.0.1", "guest", "follow=on"))
    Fake.Run(2.5)
    -- An older guest checks no version either, but the host's PC keeps every override: the game's own tether comes back
    -- (0.10.0, the final review's I2).
    local HostSaid = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("an older guest: the host keeps every override, its rescue off too", AllAt(9999999) == false
        and HostSaid:find("rescue of a partner who is down: off", 1, true) ~= nil
        and HostSaid:match("versions: [^\n]*") == "versions: this PC " .. Version .. ", partner 0.0.1; co-op parts off",
        tostring(HostSaid:match("versions: [^\n]*")))
    E3h.RoutePlayer, Back.ControlFlags = Obj("BP_TimelessTowerElevatorPlayer_C"), 8
    Fake.Run(0.5)
    E3h.RoutePlayer, E3h.State, Back.ControlFlags = nil, 2, 0
    Fake.Run(2)
    Check("another version: the guest's ride restarts nothing", E3h.__started == 3, E3h.__started)
    FromGuest(5, "hello", CoreSim.HelloText(Version, "guest", "follow=on"))
    Fake.Run(2.5)
    Check("the same version again: the ride from before restarts nothing late", E3h.__started == 3, E3h.__started)
    E3h.State = 3
    -- The pedestals' fix is the host's own, so it stays on while the versions differ.
    FromGuest(6, "hello", CoreSim.HelloText("0.0.1", "guest", "follow=on"))
    Fake.Run(0.5)
    local Differs = Pedestal(true)
    Fake.Run(0.5)
    Check("another version: a pedestal still keeps its item", Differs.Box_Trigger.__overlaps == false)
    FromGuest(7, "hello", CoreSim.HelloText(Version, "guest", "follow=on"))
    Fake.Run(0.5)
    -- A burst of lines goes out a few at a poll, all of them, in order.
    Fake.Run(0.1)
    local Sent0 = #LogLines(W.messages)
    for _ = 1, 6 do Fake.Command("redux_coop mark") end
    Fake.Run(0.2)
    local Sent1 = #LogLines(W.messages)
    Fake.Run(4)
    local All = LogLines(W.messages)
    local Marks = 0
    for _, D in ipairs(All) do if D.kind == "mark" then Marks = Marks + 1 end end
    Check("a burst goes out at most 3 lines a poll", Sent1 - Sent0 <= 3, Sent1 - Sent0)
    Check("and all of it arrives", Marks == 6 and #All - Sent0 >= 12, Marks)
    Check("the host's lines are numbered with no gap", Numbered(All))
    Check("a partner that said hello gets no warning", Logged("the partner shows no TowerCoop") == nil)
    Check("the host's snapshots", Logged("snapshot: biome 13 state 2, host; me: room ") ~= nil)
    -- A flood of partner lines: at most 10 written a poll, at most 100 waiting, the rest counted (0.6.2).
    local function Flood(Seq, Text)
        Fire("/Script/Returnal.ServerRelay:ServerSendGenericSignalFromClient", Param(Relay), Param(nil),
            Param(CoreSim.EncodeLog(Seq, "event", "21:00:09", Text)))
    end
    for i = 1, 150 do Flood(3 + i, "flood " .. i) end
    Fake.Run(0.25)
    local OnePoll = Count("partner event 21:00:09: flood ")
    Fake.Run(5)
    Check("a flood of partner lines: at most 10 written a poll", OnePoll >= 1 and OnePoll <= 10, OnePoll)
    -- This PC without a character for a moment (a respawn or a load): the partner and the lines for them stay (0.6.4).
    local Gone0 = Count("seen: the partner is gone")
    PC.Pawn = nil
    Fake.Command("redux_coop mark while respawning")
    Fake.Run(0.6)
    PC.Pawn = Me
    Fake.Run(0.6)
    Check("without a character for a moment, the lines still go to the partner",
        AnyLine(LogLines(W.messages), "mark", "while respawning") ~= nil and Count("seen: the partner is gone") == Gone0)
    -- A game over and the restart: a new cycle starts the kills again, on the guest's PC too (0.6.4).
    Fire("/Script/Returnal.AdrenalineComponent:OnEnemyKilled", Param(Adrenaline))
    Fake.Run(0.5)
    GameState.CurrentGameState = 3
    Fake.Run(0.5)
    GameState.CurrentGameState = 4
    Fake.Run(0.5)
    GameState.CurrentGameState = 2
    Fake.Run(0.5)
    local Kills = table.concat(Fake.Command("redux_coop") or {}, "\n")
    Check("a new cycle after a game over starts the kills again", Kills:find("kills: you 0, partner 0", 1, true) ~= nil
        and Logged("a new cycle after the game over: the kills start again from 0") ~= nil, Kills:match("kills: [^;]*"))
    Check("at most 100 kept, the rest counted as dropped", Count("partner event 21:00:09: flood ") == 100
        and Logged("50 partner lines dropped: more than 100 were waiting at once") ~= nil, Count("partner event 21:00:09: flood "))
elseif Scenario == "gates" then
    -- The host in the boss room: the section ride's end is read off the exit elevator.
    local Exit = ElevatorClass.Make(nil)
    Exit.TransitionMode = 2
    Exit.LevelGenStreamingFocus = BoxClass.Make(Exit)
    Exit.LevelGenStreamingFocus.__at = { X = 80000, Y = 0, Z = 5000 }
    BeginPlay(Exit)
    Me.__pos = { X = 75000, Y = 0, Z = 0 }
    Fake.Run(2.5)
    Check("the section ride's end is known", Logged("the section ride ends at (80000, 0, 5000)") ~= nil)
    -- The gate-wait hook refused (0.6.4): a busy tether alone never lets its gate go, which would start the
    -- section at once; you standing in the gate while it is busy is taken as the wait.
    local Gate0 = MakeTrigger(EnterClass, "TT3", "BC_TimelessTower_p3", { X = 60000, Y = 0, Z = 5200 }, { X = 500, Y = 2000, Z = 2000 }, 0,
        nil, "BP_BiomeEnterTrigger_C_3")
    Fake.Run(2.5)
    Check("the gate-wait hook, tried once an enter trigger is noted, refused at first", Logged(":FinalizeBiomeTransition_Internal: false (") ~= nil)
    local T0 = Gate0.BiomeTransitionTetherTrigger
    Check("a tether trigger at the gate", T0 ~= nil)
    T0.IsTetheringPlayer = true
    Fake.Run(20)
    Check("busy, you outside the gate: never let go", (Gate0.__released or 0) == 0)
    local Before0 = Me.__pos
    Me.__pos = { X = 60000, Y = 0, Z = 5200 }
    Fake.Run(2.5)
    Check("you in the gate while it is busy: taken as the wait", Logged("taken as the gate waiting (its hook is not in)") ~= nil)
    Fake.Run(16)
    Check("then let go after gate_wait_s", Gate0.__released == 1, Gate0.__released)
    T0.IsTetheringPlayer, Me.__pos = false, Before0
    rawset(Gate0, "__alive", false)
    -- The hook is tried again at most every 30 s (0.9.7: each try looks the function up) while an enter trigger is
    -- noted, its class in memory then: with none left, not at all.
    W.refuse[ENTER_HOOK] = nil
    Fake.Run(32)
    Check("no enter trigger left: the gate-wait hook is not tried", Logged(":FinalizeBiomeTransition_Internal: true") == nil)
    -- The next section's boot layer loads: its enter trigger appears, and gets a tether trigger.
    local Gate2 = MakeTrigger(EnterClass, "TT2", "BC_TimelessTower_p2", { X = 80000, Y = 0, Z = 5200 }, { X = 500, Y = 2000, Z = 2000 }, 90)
    Fake.Run(2.5)
    Check("the gate-wait hook, tried again once an enter trigger is here, is in", Logged(":FinalizeBiomeTransition_Internal: true") ~= nil)
    local T = Spawned[#Spawned]
    Check("a tether trigger spawned at gate TT2", T ~= nil and T.__deferred == false and T.__at.X == 80000)
    Check("and linked", T ~= nil and Gate2.BiomeTransitionTetherTrigger == T)
    Check("its boxes are the gate's grown by gate_margin", T and T.TetherTrigger.__extent.X == 1500 and T.TetherTrigger.__extent.Y == 3000
        and T.AllowedAreaTrigger.__extent.Z == 3000 and T.TetherTrigger.__relative ~= nil)
    local P1, P2 = T and T.TetherTeleportLocation, T and T.TetherTeleportLocation2
    -- 2 m either side of the ride's end along X, in the space of a trigger turned 90 degrees.
    Check("a straggler lands 2 m beside the ride's end, in the trigger's own space", P1 and math.abs(P1.X) < 1e-6
        and math.abs(P1.Y + 200) < 1e-6 and math.abs(P1.Z + 200) < 1e-6, P1 and string.format("%g %g %g", P1.X, P1.Y, P1.Z))
    Check("or 2 m on its other side", P2 and math.abs(P2.X) < 1e-6 and math.abs(P2.Y - 200) < 1e-6, P2 and string.format("%g %g %g", P2.X, P2.Y, P2.Z))
    Check("section 2's enter trigger counts the guest (client_triggers all)", Gate2.CanBeTriggeredByClient == true)
    -- A busy tether whose gate has not fired: never let go, which would start the section at once (0.6.2).
    T.IsTetheringPlayer = true
    Fake.Run(18)
    Check("a busy tether whose gate has not fired is not let go", (Gate2.__released or 0) == 0)
    -- The gate fires and waits on a straggler who can't be moved: let go after gate_wait_s.
    Fire(GAME .. "Blueprints/BP_BiomeEnterTrigger.BP_BiomeEnterTrigger_C" .. ":FinalizeBiomeTransition_Internal", Param(Gate2))
    Check("the gate's wait is seen", Logged("gate TT2: the gate fired and waits for its tether trigger") ~= nil)
    Fake.Run(10)
    Check("a waiting gate is not let go early", (Gate2.__released or 0) == 0)
    -- The host steps out of the gate and back in: the wait goes on from its start (0.6.4).
    Fire(GAME .. "Blueprints/BP_BiomeEnterTrigger.BP_BiomeEnterTrigger_C" .. ":FinalizeBiomeTransition_Internal", Param(Gate2))
    Fake.Run(8)
    Check("a gate waiting longer than gate_wait_s is let go once", Gate2.__released == 1, Gate2.__released)
    Fake.Run(6)
    Check("only once", Gate2.__released == 1)
    T.IsTetheringPlayer = false
    -- The door room's two triggers.
    local Load1 = MakeTrigger(LoadClass, "TT", "BC_TimelessTower_p1", { X = -27000, Y = -6000, Z = 107000 }, { X = 26000, Y = 6000, Z = 12000 }, 0)
    local Gate1 = MakeTrigger(EnterClass, "TT", "BC_TimelessTower_p1", { X = -27500, Y = -6000, Z = 107100 }, { X = 1000, Y = 4000, Z = 4000 }, 0)
    local Story = MakeTrigger(EnterClass, "AF2", "BC_Desert", { X = 0, Y = 0, Z = 0 }, { X = 100, Y = 100, Z = 100 }, 0)
    local Gate3 = MakeTrigger(EnterClass, "TT3", "BC_TimelessTower_p3", { X = 80000, Y = 0, Z = 5200 }, { X = 500, Y = 2000, Z = 2000 }, 90)
    Fake.Run(2.5)
    Check("the door room's load trigger counts the guest, its enter trigger never", Load1.CanBeTriggeredByClient == true
        and Gate1.CanBeTriggeredByClient == false)
    Check("a story exit is left alone", Story.CanBeTriggeredByClient == false and Story.BiomeTransitionTetherTrigger == nil)
    local Door = Gate1.BiomeTransitionTetherTrigger
    -- The host's safe spot is still where it started, (500, 0, 0); the door gate's box centre (-27500, -6000, 107100).
    Check("the door room's gate lands beside the host's safe spot", Door ~= nil
        and math.abs(Door.TetherTeleportLocation.X - (700 + 27500)) < 1e-6 and math.abs(Door.TetherTeleportLocation.Y - 6000) < 1e-6
        and math.abs(Door.TetherTeleportLocation.Z + 107100) < 1e-6,
        Door and string.format("%g %g %g", Door.TetherTeleportLocation.X, Door.TetherTeleportLocation.Y, Door.TetherTeleportLocation.Z))
    Me.SafeLocationComponent.__safe = { X = -27400, Y = -6000, Z = 106500 }
    Fake.Run(2.5)
    Check("and follows it until the gate fires", Door and math.abs(Door.TetherTeleportLocation.X - 300) < 1e-6
        and math.abs(Door.TetherTeleportLocation.Z + 600) < 1e-6,
        Door and string.format("%g %g %g", Door.TetherTeleportLocation.X, Door.TetherTeleportLocation.Y, Door.TetherTeleportLocation.Z))
    local Lines = table.concat(Fake.Command("redux_coop gates") or {}, "\n")
    Check("redux_coop gates lists them", Lines:find("enter trigger TT2 (BC_TimelessTower_p2)", 1, true) ~= nil
        and Lines:find("load trigger TT (BC_TimelessTower_p1)", 1, true) ~= nil and Lines:find("RequiresMultiplayer true", 1, true) ~= nil, Lines)
    -- Section 2's boot layer unloads and loads again between two looks, its new enter trigger at the old
    -- address (0.6.4): the old record goes with its tether trigger, and the new trigger gets one of its own.
    rawset(Gate2, "__alive", false)
    local Gate2b = MakeTrigger(EnterClass, "TT2", "BC_TimelessTower_p2", { X = 80000, Y = 0, Z = 5200 }, { X = 500, Y = 2000, Z = 2000 }, 90,
        Gate2:GetAddress(), "BP_BiomeEnterTrigger_C_7")
    Fake.Run(2.5)
    Check("the tether trigger goes with its gate", T ~= nil and rawget(T, "__alive") == false)
    local T2b = Gate2b.BiomeTransitionTetherTrigger
    Check("a gate loaded again at the old address gets a tether trigger of its own", T2b ~= nil and T2b ~= T
        and rawget(T2b, "__alive") ~= false)
    rawset(Gate2b, "__alive", false)
    Fake.Run(2.5)
    Check("and its tether trigger goes with it", T2b ~= nil and rawget(T2b, "__alive") == false)
    -- The leaderboard stop's end hook refused since the start (0.10.0, the final review's I4): nothing would empty a
    -- co-op climb's play mode at its end, so under "display" too it goes at once, and a notice says so once.
    local Unhooked = BeginClimb()
    Fake.Run(2.5)
    local function Noticed(Text)
        local N = 0
        for _, Notice in ipairs(W.notices) do if Notice:find(Text, 1, true) then N = N + 1 end end
        return N
    end
    Check("its end hook refused: a co-op climb under \"display\" loses its play mode at once (0.10.0)",
        rawget(TowerManager, "PlayMode") == nil and rawget(Unhooked, "__alive") == false
        and Logged("leaderboard: the leaderboard stop's hook is not in: no score in co-op; the play mode is gone") ~= nil,
        Logged("leaderboard:"))
    Check("and a notice says so, once", Noticed("the leaderboard stop's hook is not in") == 1, Noticed("the leaderboard stop's hook is not in"))
    -- The hook goes in at the next pawn restart; that climb's end has no play mode to send.
    W.refuse[END_HOOK] = nil
    Fire("/Script/Engine.PlayerController:ClientRestart", Param(PC))
    Fake.Run(0.1)
    Check("the end hook goes in at the next pawn restart", Logged("hook " .. END_HOOK .. ": true") ~= nil)
    EndClimb()
    Check("and that climb's end sends nothing", W.submitted == false)
    Fake.Run(1)
    -- Off the leaderboard, coop_scoring "display": the play mode stays through the climb, and goes at its end.
    local Shown = BeginClimb()
    Fake.Run(1)
    Check("display: the play mode stays through the co-op climb", rawget(TowerManager, "PlayMode") == Shown)
    EndClimb()
    Check("display: its end sends nothing", W.submitted == false)
    Fake.Run(1)
    Check("display: the play mode goes at the end", rawget(Shown, "__alive") == false)
    -- The session ends while the door room's gate waits on its busy tether, and section 3's tether is busy
    -- before its gate fired (0.6.2).
    local T3 = Gate3.BiomeTransitionTetherTrigger
    Door.IsTetheringPlayer, T3.IsTetheringPlayer = true, true
    Fire(GAME .. "Blueprints/BP_BiomeEnterTrigger.BP_BiomeEnterTrigger_C" .. ":FinalizeBiomeTransition_Internal", Param(Gate1))
    -- The session ends: everything the mod set is put back.
    W.multi = false
    Fake.Run(2.5)
    Check("a gate that waits when its tether goes is let go first", Gate1.__released == 1 and rawget(Door, "__alive") == false
        and Logged("gate TT: its tether trigger goes while the gate waits, let go") ~= nil, Gate1.__released)
    Check("one that has not fired is not, and finds no tether when it does", (Gate3.__released or 0) == 0
        and Gate3.BiomeTransitionTetherTrigger == nil and rawget(T3, "__alive") == false)
    Check("alone again: the door is the game's", Condition.RequiresMultiplayer == false and DoorNode.AllowMultiplePlayers == false)
    Check("and each value put back is logged", Logged("the Tower's door: RequiresMultiplayer put back to false") ~= nil
        and Logged("the Tower's door: AllowMultiplePlayers put back to false") ~= nil)
    local GatesAlone = table.concat(Fake.Command("redux_coop gates") or {}, "\n")
    Check("redux_coop gates shows a condition that reads false as false", GatesAlone:find("its condition's RequiresMultiplayer false", 1, true) ~= nil, GatesAlone)
    Check("alone again: the door room's triggers are host-only", Load1.CanBeTriggeredByClient == false and Gate1.CanBeTriggeredByClient == false)
    Check("alone again: no tether trigger", Gate1.BiomeTransitionTetherTrigger == nil)
else -- solo
    -- A solo climb is the game's own: its play mode stays, and its end submits.
    W.biome = 13
    Fake.Run(0.6)
    local SoloMode = BeginClimb()
    Fake.Run(1.5)
    Check("a solo climb keeps its play mode", rawget(TowerManager, "PlayMode") == SoloMode)
    local P3 = Pedestal(true)
    Fake.Run(0.5)
    Check("alone, the pedestal is the game's", P3.Box_Trigger.__overlaps == nil)
    EndClimb()
    Check("and its end submits, as the game does", W.submitted == true)
    W.biome = 1
    Fake.Run(0.6)
    -- The co-op key: a Chronosis 6 m ahead, on the floor, its front (+Y) to the player, used a second later.
    KeyOf("F7").handler()
    Fake.Run(0.5)
    local D1 = Devices[1]
    Check("the co-op key puts a Chronosis 6 m ahead at the feet", D1 ~= nil and math.abs(D1.__at.X - 500) < 1e-6
        and math.abs(D1.__at.Y - 600) < 1e-6 and math.abs(D1.__at.Z + 90) < 1e-6 and D1.__deferred == false,
        D1 and string.format("%g %g %g", D1.__at.X, D1.__at.Y, D1.__at.Z))
    Check("turned 90 degrees past the player's facing, so its front faces the player", D1 and math.abs(math.abs(D1.__rot.Z) - 1) < 1e-9
        and math.abs(D1.__rot.W) < 1e-9, D1 and string.format("%g %g", D1.__rot.Z, D1.__rot.W))
    Check("its reuse grace period is raised", D1 and D1.ReuseGracePeriod == 1e9)
    Check("not used before a second", D1 and D1.__usedBy == nil)
    Fake.Run(1)
    Check("then used with OnInteract by this PC's controller", D1 and D1.__usedBy == PC and D1.CurrentState == 3)
    Fake.Run(2.5)
    Check("and seen in use", Logged("the Chronosis is in use (state 3)") ~= nil)
    -- While a Chronosis is in use, the key does nothing: removing any Chronosis would clear the game's pointer.
    KeyOf("F7").handler()
    Fake.Run(1.5)
    Check("nothing while a Chronosis is in use", #Devices == 1 and Logged("a Chronosis is in use (state 3)") ~= nil)
    -- Once none is in use: the previous one goes, a fresh one comes.
    D1.CurrentState = 2
    Me.__pos = { X = 3000, Y = 0, Z = 0 }
    Fake.Command("redux_coop coop")
    Fake.Run(1.5)
    local D2 = Devices[2]
    Check("a fresh Chronosis each press, the previous one removed", #Devices == 2 and rawget(D1, "__alive") == false
        and D2 and D2.__at.X == 3000 and D2.__usedBy == PC)
    -- Offline: OnInteract only starts connecting, so it is called again until the Chronosis is in use.
    D2.CurrentState = 2
    W.offline = true
    KeyOf("F7").handler()
    Fake.Run(5.5)
    local D3 = Devices[3]
    Check("offline it keeps trying", D3 and D3.CurrentState == 2 and (D3.__uses or 0) >= 2, D3 and D3.__uses)
    W.offline = false
    Fake.Run(2.5)
    Check("and opens once online", D3 and D3.CurrentState == 3)
    -- Multiplayer locked: refused before any Chronosis is put (one would destroy itself and clear the pointer).
    D3.CurrentState = 2
    W.unlocked = false
    KeyOf("F7").handler()
    Fake.Run(1.5)
    Check("refused when multiplayer is not unlocked", #Devices == 3 and rawget(D3, "__alive") ~= false
        and W.notices[#W.notices]:find("not unlocked", 1, true) ~= nil, W.notices[#W.notices])
    W.unlocked = true
    -- A biome change leaves it be.
    W.biome = 2
    Fake.Run(0.6)
    Check("a new biome leaves the Chronosis in place", rawget(D3, "__alive") ~= false)
    -- The helper gives no biome manager for a while: one search for it with this controller, and no more (0.9.6).
    local Helper = rawget(Fake.paths["/Script/Returnal.Default__TouristHelperLibrary"], "__methods")
    local GetManager = Helper.GetBiomeManager
    Helper.GetBiomeManager = function() return nil end
    local BiomeSearches0 = Count("search: every object, for BiomeManager")
    Fake.Run(70)
    Check("no biome manager from the helper: one search for it with this controller, not every 30 s",
        Count("search: every object, for BiomeManager") == BiomeSearches0 + 1, Count("search: every object, for BiomeManager") - BiomeSearches0)
    Helper.GetBiomeManager = GetManager
    W.biome = 1
    Fake.Run(3)
    Check("alone: no panel", Panel() == nil)
    Check("alone: nothing sent", #W.signals == 0 and #W.messages == 0)
    Check("alone: no hello, no warning, no partner seen", Logged("the partner shows no TowerCoop") == nil and Logged("seen: the partner") == nil)
    EditSettings("log_file = true", "log_file = false")
    Fake.Command("redux_coop reload")
    Check("log_file off: the file ends", Logged("log_file is off: this file ends here") ~= nil
        and FileText(LogFiles()[1]):find("log_file is off: this file ends here", 1, true) ~= nil)
    Fake.Command("redux_coop mark after the file")
    Check("then lines go to UE4SS.log only", Logged("MARK 1: after the file") ~= nil
        and FileText(LogFiles()[1]):find("after the file", 1, true) == nil)
    Check("alone: nobody moved", (Me.__teleports or 0) == 0)
    -- A tether_distance float32 can't hold (0.6.4): it reads back as 100000000, which counts as taken, and the
    -- game's own come back outside the Tower.
    EditSettings("tether_distance = 9999999", "tether_distance = 99999999")
    Fake.Command("redux_coop reload")
    W.biome = 13
    Fake.Run(2.5)
    Check("a distance float32 rounds still takes", AllAt(100000000) and Logged("tether off: all four at 99999999") ~= nil
        and Logged("tether NOT off") == nil, Asset.DefaultSettings.TriggerDistanceHorizontal)
    W.biome = 1
    Fake.Run(2.5)
    Check("and the game's own come back outside the Tower", Game(), Asset.DefaultSettings.TriggerDistanceHorizontal)
    EditSettings("tether_distance = 99999999", "tether_distance = 9999999")
    Fake.Command("redux_coop reload")
end

-- Out of the Tower again.
W.biome = 1
Fake.Run(0.6)
Check("out of the Tower the game's hold on a guest is off again", W.flags.MEFClientPlrManipOn ~= true)
if Scenario ~= "guest" then Check("only a guest's PC ever sets it", W.flags.MEFClientPlrManipOn == nil) end
Check("out of the Tower: the game's distances back", Game(), Asset.DefaultSettings.TriggerDistanceHorizontal)
Check("out of the Tower: the panel goes", Panel() == nil)

local StatusLines = Fake.Command("redux_coop") or {}
Check("status", #StatusLines >= 5 and StatusLines[1]:find(Version .. ", partly tested", 1, true) ~= nil, StatusLines[1])
Check("status: what was found at begin play", StatusLines[2] and StatusLines[2]:find("found at begin play: ", 1, true) ~= nil
    and StatusLines[2]:find("the hook: on every actor's begin play", 1, true) ~= nil, StatusLines[2])
-- No search of the game's objects runs on a timer (0.9.6): after the start, only the ones a key or command asks
-- for (the co-op key's look for a Chronosis in use) and the boss fallback the guest's scenario sets up.
local Allowed = { BP_SocialLobbyDevice_C = 99, BiomeManager = Scenario == "solo" and 1 or 0 }
local Timed, Seen = {}, {}
for i = SearchesAtStart + 1, #Fake.searches do
    local Name = Fake.searches[i].name
    Seen[Name] = (Seen[Name] or 0) + 1
    if Seen[Name] > (Allowed[Name] or 0) then Timed[#Timed + 1] = Name .. " at " .. Fake.searches[i].at end
end
Check("no search of the game's objects on a timer, from start to end (0.9.6)", #Timed == 0, table.concat(Timed, ", "))
-- A lookup by path of something not in memory walks every object in this game (0.9.7): none more than every 30 s,
-- one action's own tries at the same moment aside.
local Missed, Rapid = {}, {}
for _, L in ipairs(Fake.lookups) do
    if not L.found then
        local Last = Missed[L.path]
        if Last and L.at ~= Last and L.at - Last < 29.9 then Rapid[#Rapid + 1] = L.path .. " at " .. L.at end
        Missed[L.path] = L.at
    end
end
Check("no lookup of a path not in memory again within 30 s (0.9.7)", #Rapid == 0, table.concat(Rapid, ", "))
Check("no begin-play error", Logged("BEGIN PLAY ERROR") == nil, Logged("BEGIN PLAY ERROR"))
Check("usage on a wrong word", (Fake.Command("redux_coop fly") or {})[1]:find("usage", 1, true) ~= nil)
Check("no task error", Logged("TASK ERROR") == nil, Logged("TASK ERROR"))
Check("no poll error", Logged("the poll stopped on an error") == nil, Logged("the poll stopped on an error"))
Check("no hook error", Logged("(logged once)") == nil, Logged("(logged once)"))

if Failed > 0 then -- the mod's own lines, to see why
    for _, Line in ipairs(Fake.log) do
        if Line:find("[TowerCoop]", 1, true) then RealPrint("  log: " .. Line) end
    end
end
RealPrint(string.format("tc-sim %s: %d passed, %d failed", Scenario, Passed, Failed))
os.exit(Failed == 0 and 0 or 1)
