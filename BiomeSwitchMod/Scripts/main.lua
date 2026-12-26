-- BiomeSwitchMod: the developers' biome switch for Returnal (PC), as console commands.
--
-- What the game files show (research/cut-content/fmodel-findings.md, section 2):
--   * The MegaDebug menu (UI/DebugUI/WBP_MegaDebug) switches biomes with
--       BiomeManager:GetBiomeTransitionManager():EnterBiome_Async(<BC_ config>, 2 --[[Teleport]], None)
--     and only does so in boot mode FastBoot (2); in SingleRoomPIE (0) and Shelter (1) it prints
--     "Ignoring biome switch, not in fast boot mode."
--   * The in-world path (Gameplay/Blueprints/BPC_BiomeTransition) in FastBoot does
--       GameTransitionScreen:RegisterBiomeTransition(Type, Id)
--       BiomeTransitionManager:EnterBiome_Async(Config, Type, Id)
--       SetPersistentFlags(...)            -- story flags; NOT done here
--       StartGameTransitionScreen(Switch, Config)
--   * The console cheat StartGameTransitionScreen does only the last step, which is why it hangs.
--
-- Commands (type them in lower case in the UE4SS console):
--   biome_info
--   biome_enter <BC_Name or /Game/path> [type 0|1|2] [id]      -- the MegaDebug call
--   biome_enter_full <BC_Name or /Game/path> [type] [mode]      -- register + enter + transition screen
--
-- EBiomeTransitionType: 0 WalkInDirect, 1 WalkInPortal, 2 Teleport (default).
-- EGameTransitionMode:  0 Boot, 1 Restart, 2 Switch (default), 3 Resume.
--
-- Untested. A biome switch can write to the save (suspend data, biome history): back up SaveGames first.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local TAG = "[BiomeSwitch]"

local BOOT_MODES = { [0] = "SingleRoomPIE", [1] = "Shelter", [2] = "FastBoot" }
local TRANSITION_TYPES = { [0] = "WalkInDirect", [1] = "WalkInPortal", [2] = "Teleport" }
local TRANSITION_MODES = { [0] = "Boot", [1] = "Restart", [2] = "Switch", [3] = "Resume" }
local ENTER_RESULTS = { [0] = "Success", [1] = "Ignored", [2] = "Delayed" }
local BIOMES = {
    [0] = "NoBiome", [1] = "AlienForest", [2] = "Swamp", [3] = "Citadel", [4] = "CrimsonDesert",
    [5] = "UnderwaterRuins", [6] = "CrimsonCity", [7] = "IceComplex", [8] = "CitadelPast",
    [9] = "ExcavationSite", [10] = "Nightmare", [11] = "AF_AprilDemo", [12] = "Debug_Minimal",
    [13] = "TimelessTower", [14] = "TimelessTower_Open",
}

local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
end

local function Label(Table, Value)
    if Value == nil then return "nil" end
    return string.format("%s (%s)", tostring(Value), Table[Value] or "?")
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

-- "BC_Nightmare" -> "/Game/Gameplay/Biomes/BC_Nightmare.BC_Nightmare"; full paths pass through.
local function ConfigPath(Name)
    local Path = Name
    if not Path:find("/", 1, true) then
        Path = "/Game/Gameplay/Biomes/" .. Path
    end
    if not Path:find(".", 1, true) then
        local Short = Path:match("([^/]+)$")
        Path = Path .. "." .. Short
    end
    return Path
end

local function LoadBiomeConfig(Name)
    local Path = ConfigPath(Name)
    local Config = StaticFindObject(Path)
    if not Valid(Config) then
        LoadAsset(Path)
        Config = StaticFindObject(Path)
    end
    return Config, Path
end

local function GetBiomeManager()
    local Controller = UEHelpers.GetPlayerController()
    local Helpers = StaticFindObject("/Script/Returnal.Default__TouristHelperLibrary")
    if Valid(Helpers) and Valid(Controller) then
        local Manager = Helpers:GetBiomeManager(Controller)
        if Valid(Manager) then return Manager end
    end
    local Manager = FindFirstOf("BiomeManager")
    if Valid(Manager) then return Manager end
    return nil
end

local function GetTransitionManager(Ar)
    local Manager = GetBiomeManager()
    if not Manager then
        Out(Ar, "BiomeManager not found")
        return nil, nil
    end
    local TransitionManager = Manager:GetBiomeTransitionManager()
    if not Valid(TransitionManager) then
        Out(Ar, "BiomeTransitionManager not found")
        return Manager, nil
    end
    return Manager, TransitionManager
end

local function TransitionId(Text)
    if Text == nil or Text == "" or Text == "None" then return NAME_None end
    return FName(Text)
end

local function WarnBootMode(Ar, Manager)
    local BootMode = Manager:GetBootMode()
    if BootMode ~= 2 then
        Out(Ar, "boot mode " .. Label(BOOT_MODES, BootMode) ..
            ": the developers only switch biomes in FastBoot (2). Trying anyway.")
    end
end

RegisterConsoleCommandHandler("biome_info", function(FullCommand, Parameters, Ar)
    local Manager, TransitionManager = GetTransitionManager(Ar)
    if not Manager then return true end
    Out(Ar, "boot mode " .. Label(BOOT_MODES, Manager:GetBootMode()))
    Out(Ar, "BiomeTransitionSystem_Version " .. tostring(Manager.BiomeTransitionSystem_Version))
    Out(Ar, "current biome " .. Label(BIOMES, Manager:GetCurrentBiome()) ..
        ", state " .. tostring(Manager:GetCurrentBiomeState()))
    if TransitionManager then
        Out(Ar, "transition target biome " .. Label(BIOMES, TransitionManager:GetTargetBiome()))
    end
    return true
end)

RegisterConsoleCommandHandler("biome_enter", function(FullCommand, Parameters, Ar)
    if #Parameters < 1 then
        Out(Ar, "usage: biome_enter <BC_Name or /Game/path> [type 0|1|2] [id]")
        return true
    end
    local Config, Path = LoadBiomeConfig(Parameters[1])
    if not Valid(Config) then
        Out(Ar, "could not load " .. Path)
        return true
    end
    local Manager, TransitionManager = GetTransitionManager(Ar)
    if not TransitionManager then return true end
    WarnBootMode(Ar, Manager)

    local Type = tonumber(Parameters[2] or "2") or 2
    local Result = TransitionManager:EnterBiome_Async(Config, Type, TransitionId(Parameters[3]))
    Out(Ar, string.format("EnterBiome_Async(%s, %s) -> %s", Path, Label(TRANSITION_TYPES, Type),
        Label(ENTER_RESULTS, Result)))
    return true
end)

RegisterConsoleCommandHandler("biome_enter_full", function(FullCommand, Parameters, Ar)
    if #Parameters < 1 then
        Out(Ar, "usage: biome_enter_full <BC_Name or /Game/path> [type 0|1|2] [mode 1|2]")
        return true
    end
    local Config, Path = LoadBiomeConfig(Parameters[1])
    if not Valid(Config) then
        Out(Ar, "could not load " .. Path)
        return true
    end
    local Manager, TransitionManager = GetTransitionManager(Ar)
    if not TransitionManager then return true end
    WarnBootMode(Ar, Manager)

    local Controller = UEHelpers.GetPlayerController()
    local Statics = StaticFindObject("/Script/Returnal.Default__TouristGameplayStatics")
    if not Valid(Controller) or not Valid(Statics) then
        Out(Ar, "player controller or TouristGameplayStatics not found")
        return true
    end
    local Screen = Statics:GetGameTransitionScreen(Controller)
    if not Valid(Screen) then
        Out(Ar, "GameTransitionScreenComponent not found")
        return true
    end

    local Type = tonumber(Parameters[2] or "2") or 2
    local Mode = tonumber(Parameters[3] or "2") or 2
    local Id = NAME_None

    Screen:RegisterBiomeTransition(Type, Id)
    Out(Ar, "RegisterBiomeTransition(" .. Label(TRANSITION_TYPES, Type) .. ", None)")
    local Result = TransitionManager:EnterBiome_Async(Config, Type, Id)
    Out(Ar, "EnterBiome_Async(" .. Path .. ") -> " .. Label(ENTER_RESULTS, Result))
    Statics:StartGameTransitionScreen(Controller, Mode, Config)
    Out(Ar, "StartGameTransitionScreen(" .. Label(TRANSITION_MODES, Mode) .. ")")
    return true
end)

-- ULevelGenCache.GetLastLoadStatus(): what the layout cache did on its last load (static, BlueprintCallable).
RegisterConsoleCommandHandler("biome_cache", function(FullCommand, Parameters, Ar)
    local Cache = StaticFindObject("/Script/Returnal.Default__LevelGenCache")
    if not Valid(Cache) then
        Out(Ar, "LevelGenCache default object not found")
        return true
    end
    local Status = Cache:GetLastLoadStatus()
    if type(Status) ~= "string" and Status ~= nil and Status.ToString then
        Status = Status:ToString()
    end
    Out(Ar, "last layout load: " .. tostring(Status))
    return true
end)

-- Theia arena helpers. With the Theia layout pak, BC_Nightmare streams NM_Theia_00 as its only room,
-- but the player can end up outside it. These read the actors' real positions at run time.
-- Map-local positions from the files: PlayerStart_3 (-8587, -45189, 10738),
-- BP_TheiaBoss_TeleportLocation_2 (-7705, -41988, 8051), biome anchor (-8756, -42524, 8030).

local function Fmt(V)
    if V == nil then return "nil" end
    return string.format("(%.0f, %.0f, %.0f)", V.X, V.Y, V.Z)
end

local function FullName(Object)
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    if Ok and Name then return Name end
    return "?"
end

-- All live actors of a class whose full name mentions NeedleInName (e.g. the level "NM_Theia_00").
local function ActorsIn(ClassName, NeedleInName)
    local Found = {}
    local All = FindAllOf(ClassName)
    if All then
        for _, Actor in ipairs(All) do
            if Valid(Actor) and (NeedleInName == nil or FullName(Actor):find(NeedleInName, 1, true)) then
                table.insert(Found, Actor)
            end
        end
    end
    return Found
end

local function TheiaTarget()
    for _, Spec in ipairs({
        { "PlayerStart", "NM_Theia_00" },
        { "BP_TheiaBoss_TeleportLocation_C", nil },
        { "BP_TheiaChair_C", nil },
    }) do
        local Actors = ActorsIn(Spec[1], Spec[2])
        if #Actors > 0 then return Actors[1], Spec[1] end
    end
    return nil, nil
end

RegisterConsoleCommandHandler("theia_info", function(FullCommand, Parameters, Ar)
    local Pawn = UEHelpers.GetPlayer()
    if Valid(Pawn) then Out(Ar, "player " .. Fmt(Pawn:K2_GetActorLocation())) end
    for _, Spec in ipairs({
        { "PlayerStart", nil },
        { "BP_BiomeAnchorActor_C", nil },
        { "BP_TheiaBoss_TeleportLocation_C", nil },
        { "BP_TheiaBoss_C", nil },
        { "BP_TheiaChair_C", nil },
    }) do
        local Actors = ActorsIn(Spec[1], Spec[2])
        if #Actors == 0 then Out(Ar, Spec[1] .. ": none") end
        for _, Actor in ipairs(Actors) do
            Out(Ar, Spec[1] .. " " .. Fmt(Actor:K2_GetActorLocation()) .. "  " .. FullName(Actor))
        end
    end
    return true
end)

RegisterConsoleCommandHandler("theia_tp", function(FullCommand, Parameters, Ar)
    local Pawn = UEHelpers.GetPlayer()
    if not Valid(Pawn) then
        Out(Ar, "no player pawn")
        return true
    end
    local Target, Kind = TheiaTarget()
    if not Target then
        Out(Ar, "no Theia actors loaded: the NM_Theia_00 room is not in the world")
        return true
    end
    local Location = Target:K2_GetActorLocation()
    if Location.X == 0 and Location.Y == 0 and Location.Z == 0 then
        Out(Ar, "the Theia level is loaded but hidden (its actors are at 0,0,0): run theia_show first, then theia_info")
        return true
    end
    local Rotation = Pawn:K2_GetActorRotation()
    -- A table vector 1.5 m above the target first; if UE4SS refuses the table, the returned vector itself.
    local Ok, Moved = pcall(function()
        return Pawn:K2_TeleportTo({ X = Location.X, Y = Location.Y, Z = Location.Z + 150 }, Rotation)
    end)
    if not Ok then
        Ok, Moved = pcall(function() return Pawn:K2_TeleportTo(Location, Rotation) end)
    end
    Out(Ar, string.format("teleport to %s %s -> ok=%s moved=%s, player now %s", Kind, Fmt(Location), tostring(Ok),
        tostring(Moved), Fmt(Pawn:K2_GetActorLocation())))
    return true
end)

-- Theia level state (cut-content session, 21 Dec 2026). theia_levels only reads; theia_show asks the
-- engine to load and show the Theia room's streaming level. Neither writes files or the save.
local STREAMING_CLASSES = { "LevelStreamingDynamic", "LevelStreamingKismet", "LevelStreaming" }

local function PackageOf(Streaming)
    local Ok, Name = pcall(function() return Streaming.PackageNameToLoad:ToString() end)
    if Ok and Name and Name ~= "None" and Name ~= "" then return Name end
    Ok, Name = pcall(function() return Streaming.WorldAsset:ToString() end)
    if Ok and Name then return tostring(Name) end
    return FullName(Streaming)
end

local function StreamingState(Streaming)
    local function Get(F) local Ok, V = pcall(F) return Ok and tostring(V) or "?" end
    local T = Get(function() return Fmt(Streaming.LevelTransform.Translation) end)
    return string.format("loaded %s visible %s shouldBeVisible %s at %s",
        Get(function() return Streaming:IsLevelLoaded() end), Get(function() return Streaming:IsLevelVisible() end),
        Get(function() return Streaming.bShouldBeVisible end), T)
end

local function TheiaStreamingLevels()
    local Found, Seen = {}, {}
    for _, ClassName in ipairs(STREAMING_CLASSES) do
        local All = FindAllOf(ClassName)
        if All then
            for _, Streaming in ipairs(All) do
                if Valid(Streaming) then
                    local Package = PackageOf(Streaming)
                    local Key = FullName(Streaming)
                    if not Seen[Key] and Package:find("NM_", 1, true) then
                        Seen[Key] = true
                        table.insert(Found, { Streaming = Streaming, Package = Package })
                    end
                end
            end
        end
    end
    return Found
end

RegisterConsoleCommandHandler("theia_levels", function(FullCommand, Parameters, Ar)
    local Levels = TheiaStreamingLevels()
    if #Levels == 0 then Out(Ar, "no NM_ streaming levels found") end
    for _, L in ipairs(Levels) do Out(Ar, L.Package .. ": " .. StreamingState(L.Streaming)) end
    local Rooms = FindAllOf("LevelGenRoomStreamingActor")
    if Rooms then
        for _, Room in ipairs(Rooms) do
            if Valid(Room) then
                local function Get(Name) local Ok, V = pcall(function() return Room[Name] end) return Ok and tostring(V) or "?" end
                Out(Ar, "room actor " .. FullName(Room) .. " RoomIndex " .. Get("RoomIndex") .. " handles " .. Get("HandleCountForStreamingPurposes"))
            end
        end
    else
        Out(Ar, "no LevelGenRoomStreamingActor")
    end
    return true
end)

RegisterConsoleCommandHandler("theia_show", function(FullCommand, Parameters, Ar)
    local Shown = 0
    for _, L in ipairs(TheiaStreamingLevels()) do
        if L.Package:find("NM_Theia_00", 1, true) then
            Out(Ar, "before " .. L.Package .. ": " .. StreamingState(L.Streaming))
            pcall(function() L.Streaming:SetShouldBeLoaded(true) end)
            pcall(function() L.Streaming:SetShouldBeVisible(true) end)
            Out(Ar, "after  " .. L.Package .. ": " .. StreamingState(L.Streaming))
            Shown = Shown + 1
        end
    end
    if Shown == 0 then Out(Ar, "no NM_Theia_00 streaming level: run HMQSetStreamLevelInstanceLoaded NM_Theia_00 1 at the anchor first") end
    return true
end)

-- Theia with the biome's lighting (cut-content session, 21 Dec 2026).
-- BC_Nightmare loads one global sublevel, /Game/Maps/Global/AF_WorldAtmosphere (bShouldStartVisible),
-- through UBiomeBootEnvironment. NM_Theia_00 itself has only two point lights and a spot light, so
-- `open /Game/Maps/Nightmare/NM_Theia_00` alone is dark. These load that sublevel into the current
-- world as a level instance at the origin, where `open` puts the arena. No file or save writes.
local ATMOSPHERE = "/Game/Maps/Global/AF_WorldAtmosphere"
local THEIA_MAP = "/Game/Maps/Nightmare/NM_Theia_00"
local PendingLight = false

local function LoadAtmosphere(Ar, Level)
    local Controller = UEHelpers.GetPlayerController()
    local Streaming = StaticFindObject("/Script/Engine.Default__LevelStreamingDynamic")
    if not Valid(Controller) or not Valid(Streaming) then
        Out(Ar, "theia_light: no player controller or LevelStreamingDynamic")
        return
    end
    local Out1 = {}
    local Ok, Instance = pcall(function()
        return Streaming:LoadLevelInstance(Controller, Level, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, Out1)
    end)
    Out(Ar, string.format("LoadLevelInstance(%s) -> ok=%s instance=%s", Level, tostring(Ok), Valid(Instance) and FullName(Instance) or tostring(Instance)))
end

RegisterConsoleCommandHandler("theia_light", function(FullCommand, Parameters, Ar)
    LoadAtmosphere(Ar, Parameters[1] or ATMOSPHERE)
    return true
end)

-- Open the Theia map by its full path, exactly as `open /Game/Maps/Nightmare/NM_Theia_00` typed in the
-- console, and load the atmosphere once the new player pawn is in. APlayerController::ConsoleCommand is
-- not reflected (UE4SS: "attempt to call a TrivialObject value"), so this goes through
-- UKismetSystemLibrary::ExecuteConsoleCommand, a BlueprintCallable static called on its default object,
-- like LoadLevelInstance above.
-- It runs deferred (ExecuteInGameThread), so it logs only to UE4SS.log: a console command's Ar is the
-- console's output device for that one command and is gone once the handler returns (writing to it later
-- crashed the game on 21 Dec, EXCEPTION_ACCESS_VIOLATION in UE4SS.dll right after this line was logged).
-- One reload at a time: ReloadPending is set when `open` is issued and cleared when the new map's pawn
-- arrives (ClientRestart). Generation counts the reloads, so a delayed atmosphere load or a death
-- fallback that belongs to an older map does nothing (21 Dec test: two reloads 5 s apart put two
-- atmosphere copies into the second map). Force (theia_end) ignores a pending reload.
local ReloadPending = false
local Generation = 0

local function OpenArena(Force)
    if ReloadPending and not Force then
        Out(nil, "open arena: a reload is already under way")
        return
    end
    local Controller = UEHelpers.GetPlayerController()
    local Kismet = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    if not Valid(Controller) or not Valid(Kismet) then
        Out(nil, "open arena: no player controller or KismetSystemLibrary")
        return
    end
    Generation = Generation + 1
    PendingLight = true
    ReloadPending = true
    local Ok, Err = pcall(function() Kismet:ExecuteConsoleCommand(Controller, "open " .. THEIA_MAP, Controller) end)
    if not Ok then
        PendingLight = false
        ReloadPending = false
    end
    Out(nil, "open " .. THEIA_MAP .. ": " .. tostring(Ok) .. (Ok and "; the atmosphere loads after the map" or (" " .. tostring(Err))))
end

RegisterConsoleCommandHandler("theia_open", function(FullCommand, Parameters, Ar)
    Out(Ar, "theia_open: opening " .. THEIA_MAP .. "; the atmosphere loads after the map")
    ExecuteInGameThread(function() OpenArena(false) end)
    return true
end)

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    if not PendingLight then return end
    PendingLight = false
    ReloadPending = false
    local Mine = Generation
    ExecuteWithDelay(3000, function()
        ExecuteInGameThread(function()
            if Mine ~= Generation then
                Out(nil, "atmosphere skipped: the map was reloaded again")
                return
            end
            LoadAtmosphere(nil, ATMOSPHERE)
        end)
    end)
end)

-- theia_go (cut-content session, 21 Dec 2026): what the developers' MegaDebug "TeleportToRoom" does
-- (WBP_MegaDebug: GetCurrentBiomeMap().GetRoomTeleportLocation(RoomIndex), then TeleportPlayers to
-- that point + 2 m), for the Theia room, index 0. It logs the room's streaming state before and
-- after, and if the room is still not shown 5 s later it calls the room's own Show(). Reads and
-- moves the player only; no file or save writes.
local function RoomState(Room)
    local function Get(F) local Ok, V = pcall(F) return Ok and tostring(V) or "?" end
    return string.format("loaded %s shown %s visibleCount %s",
        Get(function() return Room:IsLoaded() end), Get(function() return Room:IsShown() end), Get(function() return Room:GetVisibleCount() end))
end

RegisterConsoleCommandHandler("theia_go", function(FullCommand, Parameters, Ar)
    local Controller = UEHelpers.GetPlayerController()
    local Pawn = UEHelpers.GetPlayer()
    local Helper = StaticFindObject("/Script/Returnal.Default__TouristHelperLibrary")
    if not (Valid(Controller) and Valid(Pawn) and Valid(Helper)) then
        Out(Ar, "theia_go: no controller, pawn or TouristHelperLibrary")
        return true
    end
    local OkMap, Map = pcall(function() return Helper:GetCurrentBiomeMap(Controller) end)
    if not (OkMap and Valid(Map)) then
        Out(Ar, "theia_go: no current biome map")
        return true
    end
    Out(Ar, "map " .. FullName(Map))
    local OkRoom, Room = pcall(function() return Map:GetRoomStreamingActorByIndex(0) end)
    if OkRoom and Valid(Room) then Out(Ar, "room 0 " .. FullName(Room) .. ": " .. RoomState(Room)) else Out(Ar, "room 0: none") Room = nil end
    local Foci = FindAllOf("LevelGenStreamingFocus")
    if Foci then
        for _, Focus in ipairs(Foci) do
            if Valid(Focus) then
                local Ok, Added = pcall(function() return Focus:IsAddedToStreamer() end)
                Out(Ar, "streaming focus " .. FullName(Focus) .. " added " .. tostring(Ok and Added or "?"))
            end
        end
    else
        Out(Ar, "no LevelGenStreamingFocus")
    end
    local Loc, Rot = {}, {}
    local OkTp, Found = pcall(function() return Map:GetRoomTeleportLocation(0, Loc, Rot) end)
    Out(Ar, string.format("room 0 teleport location: ok=%s found=%s at %s", tostring(OkTp), tostring(Found), Loc.X and Fmt(Loc) or "?"))
    if OkTp and Found and Loc.X then
        local Moved = pcall(function() Pawn:K2_TeleportTo({ X = Loc.X, Y = Loc.Y, Z = Loc.Z + 200 }, Pawn:K2_GetActorRotation()) end)
        Out(Ar, "teleported " .. tostring(Moved) .. ", player now " .. Fmt(Pawn:K2_GetActorLocation()))
    end
    if not Room then return true end
    ExecuteWithDelay(5000, function()
        ExecuteInGameThread(function()
            Out(nil, "after 5 s: room 0 " .. RoomState(Room) .. ", player " .. Fmt(Pawn:K2_GetActorLocation()))
            local OkShown, Shown = pcall(function() return Room:IsShown() end)
            if OkShown and Shown then return end
            local OkShow, Err = pcall(function() Room:Show(Controller, FName("TheiaGo")) end)
            if not OkShow then OkShow, Err = pcall(function() Room:Show(Controller, {}) end) end
            Out(nil, "called the room's Show(): " .. tostring(OkShow) .. (OkShow and "" or (" " .. tostring(Err))))
            ExecuteWithDelay(5000, function()
                ExecuteInGameThread(function() Out(nil, "after Show + 5 s: room 0 " .. RoomState(Room) .. ", player " .. Fmt(Pawn:K2_GetActorLocation())) end)
            end)
        end)
    end)
    return true
end)

-- Death in the Theia arena (cut-content session, 21 Dec 2026).
-- What the game does (Returnal-Returnal-Win64-Shipping.dll): about 0.5 s after the player dies in the
-- arena it calls TouristPlayerController.OnDismissGameOver itself, with no game-over screen (21 Dec
-- log). That leads to TouristGameMode::RestartGame, which for a map that was not booted as a biome (boot
-- mode 0, as after `open`) is ReloadLevel: UHMQLevelBlueprintLibrary::ServerOpenLevel with the short
-- name NM_Theia_00, i.e. UWorld::ServerTravel. BP_GameMode has bUseSeamlessTravel, and that travel does
-- not happen in the packaged game. In the editor ReloadLevel uses OpenLevel, which works.
-- So in NM_Theia_00 this reloads the arena the way ReloadLevel means to, with the full map path:
--   1.5 s after the game's own OnDismissGameOver (one reload; a second call is ignored while it runs);
--   6 s after TouristPlayerController.HandlePlayerDeath, only if no reload has started by then;
--   theia_end, by hand, at once.
-- Game classes don't exist yet when UE4SS starts mods (RegisterHook on them fails then and would stop
-- the script), so their hooks are registered on the first pawn restart, each in pcall.
local EndingRun = false

local function InTheiaArena()
    local World = UEHelpers.GetWorld()
    return Valid(World) and FullName(World):find("NM_Theia_00", 1, true) ~= nil
end

local function EndRun(Why)
    if EndingRun then return end
    EndingRun = true
    local Mine = Generation
    Out(nil, "player died in the Theia arena (" .. Why .. "); the arena reloads after the game's restart call")
    ExecuteWithDelay(6000, function()
        ExecuteInGameThread(function()
            EndingRun = false
            if Mine ~= Generation or ReloadPending then return end
            Out(nil, "no restart call from the game 6 s after the death; reloading the arena")
            OpenArena(false)
        end)
    end)
end

RegisterConsoleCommandHandler("theia_end", function(FullCommand, Parameters, Ar)
    Out(Ar, "theia_end: reloading the arena")
    ExecuteInGameThread(function() OpenArena(true) end)
    return true
end)

local GameHooksDone = false
local function RegisterGameHooks()
    if GameHooksDone then return end
    GameHooksDone = true
    local OkDeath, ErrDeath = pcall(RegisterHook, "/Script/Returnal.TouristPlayerController:HandlePlayerDeath", function(Context, DamagedActor, DamageEvent)
        if InTheiaArena() then EndRun("HandlePlayerDeath") end
    end)
    Out(nil, "hook TouristPlayerController:HandlePlayerDeath: " .. tostring(OkDeath) .. (OkDeath and "" or (" " .. tostring(ErrDeath))))
    local OkDismiss, ErrDismiss = pcall(RegisterHook, "/Script/Returnal.TouristPlayerController:OnDismissGameOver", function(Context, RestartGame)
        if InTheiaArena() then
            Out(nil, "the game called OnDismissGameOver in the Theia arena; reloading the arena in 1.5 s")
            ExecuteWithDelay(1500, function() ExecuteInGameThread(function() OpenArena(false) end) end)
        end
    end)
    Out(nil, "hook TouristPlayerController:OnDismissGameOver: " .. tostring(OkDismiss) .. (OkDismiss and "" or (" " .. tostring(ErrDismiss))))
end

local OkRestartHook, ErrRestartHook = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    RegisterGameHooks()
end)
if not OkRestartHook then Out(nil, "hook PlayerController:ClientRestart failed: " .. tostring(ErrRestartHook)) end

print(TAG .. " loaded: biome_info, biome_enter, biome_enter_full, biome_cache, theia_info, theia_tp, theia_levels, theia_show, theia_light, theia_open, theia_go, theia_end (death reloads NM_Theia_00)\n")
