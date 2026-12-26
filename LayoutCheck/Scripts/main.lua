-- LayoutCheck 1.1.0: UE4SS console commands that show which biome and layout the game is in (README.md).
--
--   biome_cache                               the layout the cache loaded last (generator/flags/variant/seed)
--   biome_info                                boot mode, transition-system version, current and target biome
--   biome_enter <BC_Name or /Game/path> [type 0|1|2] [id]
--                                             what a biome door (BP_BiomeEnterTrigger) does:
--                                             BiomeTransitionManager:EnterBiome_Async(config, type, id)
--
-- The handlers are BiomeSwitchMod's, which worked in the CS, CF and Theia tests, without that mod's other
-- commands and its death hook: BiomeSwitchMod stays off while TheiaFight is on. This registers no hooks
-- and no keys, and writes no files. biome_enter is a real biome switch: the game may write story
-- progress into the save afterwards, so back up SaveGames first.
--
-- EBiomeTransitionType: 0 WalkInDirect, 1 WalkInPortal, 2 Teleport (default, the MegaDebug menu's).

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local TAG = "[LayoutCheck]"
local VERSION = "1.1.0"

local BOOT_MODES = { [0] = "SingleRoomPIE", [1] = "Shelter", [2] = "FastBoot" }
local TRANSITION_TYPES = { [0] = "WalkInDirect", [1] = "WalkInPortal", [2] = "Teleport" }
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

-- "BC_CrimsonDesert" -> "/Game/Gameplay/Biomes/BC_CrimsonDesert.BC_CrimsonDesert"; full paths pass through.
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

print(TAG .. " " .. VERSION .. " loaded: biome_cache, biome_info, biome_enter\n")
