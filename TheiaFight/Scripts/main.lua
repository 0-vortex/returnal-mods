-- TheiaFight: Returnal's cut Theia boss fight (map NM_Theia_00), playable. UE4SS Lua mod.
-- Tested with UE4SS 4.0.0, set up as in the repo README, on the Steam version, 21 Dec 2026.
--
-- Press F7 (or type `theia` in the UE4SS console) during a run. The mod then:
--   * opens /Game/Maps/Nightmare/NM_Theia_00 by its full path, as the console command `open` does;
--   * 3 s after you spawn, loads /Game/Maps/Global/AF_WorldAtmosphere into it. That is the Nightmare
--     biome's only global sublevel (BC_Nightmare); the arena alone has two point lights and a spot light;
--   * sends you back to base when you die there, like a normal death: a new cycle starts, and F7
--     takes you to the arena again. About 0.5 s after a death in this map the game calls
--     TouristPlayerController.OnDismissGameOver itself (no game-over screen). Its own restart for a
--     map opened this way, TouristGameMode::ReloadLevel, travels to the short name NM_Theia_00 with
--     seamless travel, which does not happen in the packaged game. 1.5 s after that call the mod opens
--     /Game/Maps/System/Boot, the map the whole game runs in (UBenchmarkManager::ReturnToBoot does the
--     same). Reopening the arena right after another load sometimes crashes the engine's loader, so
--     F7 does nothing inside the arena.
-- After you win, Theia stays where she fell: her behaviour tree ends in a 1,000,000 s wait, and
-- nothing in this build follows the fight.
-- The mod writes no files and no save data. The game's own death handling still runs as usual.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local START_KEY = Key.F7
local START_COMMAND = "theia"

local TAG = "[TheiaFight]"
local THEIA_MAP = "/Game/Maps/Nightmare/NM_Theia_00"
local ATMOSPHERE = "/Game/Maps/Global/AF_WorldAtmosphere"

-- Ar is the console's output device for one command: write to it only inside the command handler.
local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function FullName(Object)
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    if Ok and Name then return Name end
    return "?"
end

local function Now()
    local Ok, T = pcall(function() return os.time() end)
    return Ok and T or 0
end

-- Light: the atmosphere level as a level instance at the origin, where the arena is.
local function LoadAtmosphere()
    local Controller = UEHelpers.GetPlayerController()
    local Streaming = StaticFindObject("/Script/Engine.Default__LevelStreamingDynamic")
    if not Valid(Controller) or not Valid(Streaming) then
        Out(nil, "no player controller or LevelStreamingDynamic; the atmosphere was not loaded")
        return
    end
    local Out1 = {}
    local Ok, Instance = pcall(function()
        return Streaming:LoadLevelInstance(Controller, ATMOSPHERE, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, Out1)
    end)
    Out(nil, string.format("LoadLevelInstance(%s) -> ok=%s instance=%s", ATMOSPHERE, tostring(Ok), Valid(Instance) and FullName(Instance) or tostring(Instance)))
end

-- Opening a map, one load at a time. A load counts as under way from `open` until the new pawn arrives
-- (ClientRestart), at most 25 s. Generation counts the loads, so a delayed step that belongs to an older
-- load does nothing. APlayerController::ConsoleCommand is not reflected, so `open` goes through
-- UKismetSystemLibrary::ExecuteConsoleCommand on its default object.
--
-- Back to base: the whole game runs in the persistent level /Game/Maps/System/Boot (UBiomeManager boot
-- mode FastBoot = level name starting with "Boot"); Helios and the biomes stream into it. The game's
-- own way back there is UGameplayStatics::OpenLevel("Boot") (UBenchmarkManager::ReturnToBoot).
-- The reload crash ("Could not find SuperStruct BP_DST_Generic_C to create BP_DST_FogBoss_C") never
-- happened when the arena was opened from Helios, only when it was opened from another map (the arena
-- itself, or an empty map in between). So after a death this goes to base instead of reloading.
local BOOT_MAP = "/Game/Maps/System/Boot"
local PendingLight = false
local LoadStarted = nil
local Generation = 0

local function InTheiaArena()
    local World = UEHelpers.GetWorld()
    return Valid(World) and FullName(World):find("NM_Theia_00", 1, true) ~= nil
end

local function InBase()
    local World = UEHelpers.GetWorld()
    return Valid(World) and FullName(World):find("/Game/Maps/System/Boot.Boot", 1, true) ~= nil
end

local function Open(Map)
    local Controller = UEHelpers.GetPlayerController()
    local Kismet = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    if not Valid(Controller) or not Valid(Kismet) then
        Out(nil, "no player controller or KismetSystemLibrary; " .. Map .. " was not opened")
        return false
    end
    local Ok, Err = pcall(function() Kismet:ExecuteConsoleCommand(Controller, "open " .. Map, Controller) end)
    Out(nil, "open " .. Map .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    return Ok
end

local function Busy()
    if LoadStarted and Now() - LoadStarted < 25 then
        Out(nil, "a map is already loading")
        return true
    end
    return false
end

local function OpenArena()
    if Busy() then return end
    Generation = Generation + 1
    LoadStarted = Now()
    PendingLight = true
    if not Open(THEIA_MAP) then
        PendingLight = false
        LoadStarted = nil
    end
end

local function GoToBase()
    if Busy() then return end
    Generation = Generation + 1
    LoadStarted = Now()
    PendingLight = false
    if not Open(BOOT_MAP) then LoadStarted = nil end
end

-- After a death in the arena.
local function AfterDeath()
    GoToBase()
end

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    if not PendingLight then
        if InBase() then LoadStarted = nil end
        return
    end
    PendingLight = false
    LoadStarted = nil
    local Mine = Generation
    ExecuteWithDelay(3000, function()
        ExecuteInGameThread(function()
            if Mine ~= Generation then return end
            LoadAtmosphere()
        end)
    end)
end)

-- Death in the arena.

local Dying = false

local function OnDeath()
    if Dying then return end
    Dying = true
    local Mine = Generation
    Out(nil, "you died in the arena")
    -- Fallback, if the game does not call OnDismissGameOver.
    ExecuteWithDelay(6000, function()
        ExecuteInGameThread(function()
            Dying = false
            if Mine ~= Generation or LoadStarted then return end
            Out(nil, "no restart call from the game 6 s after the death; going on")
            AfterDeath()
        end)
    end)
end

-- The game's classes don't exist yet when UE4SS starts mods, and a failed RegisterHook stops the
-- script, so these hooks are registered on the first pawn restart, each in pcall.
local GameHooksDone = false
local function RegisterGameHooks()
    if GameHooksDone then return end
    GameHooksDone = true
    local OkDeath, ErrDeath = pcall(RegisterHook, "/Script/Returnal.TouristPlayerController:HandlePlayerDeath", function(Context, DamagedActor, DamageEvent)
        if InTheiaArena() then OnDeath() end
    end)
    Out(nil, "hook HandlePlayerDeath: " .. tostring(OkDeath) .. (OkDeath and "" or (" " .. tostring(ErrDeath))))
    local OkDismiss, ErrDismiss = pcall(RegisterHook, "/Script/Returnal.TouristPlayerController:OnDismissGameOver", function(Context, RestartGame)
        if InTheiaArena() then
            Out(nil, "the game called OnDismissGameOver in the arena; " .. "going to base" .. " in 1.5 s")
            ExecuteWithDelay(1500, function() ExecuteInGameThread(function() AfterDeath() end) end)
        end
    end)
    Out(nil, "hook OnDismissGameOver: " .. tostring(OkDismiss) .. (OkDismiss and "" or (" " .. tostring(ErrDismiss))))
end

local OkRestartHook, ErrRestartHook = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    RegisterGameHooks()
end)
if not OkRestartHook then Out(nil, "hook ClientRestart failed: " .. tostring(ErrRestartHook)) end

-- Start (or restart) the fight.
local function Start(Ar)
    if InTheiaArena() then
        Out(Ar, "you are already in the arena")
        return
    end
    OpenArena()
end

RegisterConsoleCommandHandler(START_COMMAND, function(FullCommand, Parameters, Ar)
    if InTheiaArena() then
        Out(Ar, "you are already in the arena")
        return true
    end
    Out(Ar, "opening the Theia arena")
    ExecuteInGameThread(function() Start(nil) end)
    return true
end)

RegisterKeyBind(START_KEY, function()
    ExecuteInGameThread(function() Start(nil) end)
end)

print(TAG .. " 0.3.0 loaded: press F7 or type '" .. START_COMMAND .. "' in the console\n")
