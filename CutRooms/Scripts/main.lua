-- CutRooms: open Returnal's cut and test maps that you can play in, on PC. UE4SS Lua mod, 0.3.0.
--
-- The list: the maps opened with the console `open` during this project's research on 20-21 Dec 2026
-- (research/cut-content/README.md, E06o, E06p, E06ad, E06q, E06s, E06ai) where the player spawned and
-- could stand, and Hospital_Master and House_Master_01-06, which the user tried on 22 Dec 2026. Each is
-- opened exactly as `open <map>` does, nothing loaded on top. Maps where the
-- player fell through (room layers, showpieces, the Fractured Wastes versions of Crimson Wastes rooms)
-- are left out; so is NM_Theia_00, which TheiaFight handles. AF_Benchmark_Boot is out too: it starts the
-- game's benchmark, and leaving it while that runs crashed the game in UBenchmarkManager::PopulateData.
--
--   F8           next map           Shift+F8   previous map           F9   back to base
--   cutroom      list the maps      cutroom <number or name>          cutroom base
--   F5 / cutroom fly   free camera: fly through walls, press again to put your character there
--
-- F5 uses the game's own cheat ToggleDebugCameraWithTeleport (UTouristCheatManager): the first call
-- switches the player to ATouristDebugCameraController, the second teleports the character to the
-- camera (TeleportPlayerToCamera) and switches back. The camera controller has no cheat manager, so
-- the second call would go nowhere: the mod gives it a TouristCheatManager the way CheatManagerEnabler
-- does for the normal controller (StaticConstructObject, then .CheatManager), then runs the cheat there.
--
-- A death in one of these maps sends you back to base (`open /Game/Maps/System/Boot`, the map the whole
-- game runs in), as TheiaFight 0.2.0 does: the game's own restart does nothing in a map opened this way.
-- The mod writes no files and changes no save data.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local TAG = "[CutRooms]"
local BOOT_MAP = "/Game/Maps/System/Boot"

local ROOMS = {
    { Name = "DM_Start_01", Map = "/Game/Maps/DebugMinimal/DM_Start_01",
      Note = "Debug Minimal start room: a Reconstructor, an online orb and a door mesh" },
    { Name = "DM_Corridor_01", Map = "/Game/Maps/DebugMinimal/DM_Corridor_01",
      Note = "Debug Minimal: a test corridor" },
    { Name = "DM_Corridor_02", Map = "/Game/Maps/DebugMinimal/DM_Corridor_02",
      Note = "Debug Minimal: a large corridor" },
    { Name = "PS5_TestLevel1_HT", Map = "/Game/Maps/PS5Tests/PS5_TestLevel1_HT/PS5_TestLevel1_HT",
      Note = "a PS5 test level you can explore" },
    { Name = "Social_Empty_Sandbox", Map = "/Game/Maps/Social/Social_Empty_Sandbox",
      Note = "the online-features sandbox" },
    { Name = "Hospital_Empty", Map = "/Game/Maps/Hospital/Hospital_Empty",
      Note = "a small hospital room; the bed plays a cutscene once" },
    { Name = "Hospital_Master", Map = "/Game/Maps/Hospital/Hospital_Master",
      Note = "the hospital: the master map of the hospital levels" },
    { Name = "House_Master_01", Map = "/Game/Maps/House/House_Master_01",
      Note = "the house, visit 1; you start outside the entrance" },
    { Name = "House_Master_02", Map = "/Game/Maps/House/House_Master_02",
      Note = "the house, visit 2; you start outside the entrance" },
    { Name = "House_Master_03", Map = "/Game/Maps/House/House_Master_03",
      Note = "the house, visit 3; you start outside the entrance" },
    { Name = "House_Master_04", Map = "/Game/Maps/House/House_Master_04",
      Note = "the house, visit 4; you start outside the entrance" },
    { Name = "House_Master_05", Map = "/Game/Maps/House/House_Master_05",
      Note = "the house, visit 5; you start outside the entrance" },
    { Name = "House_Master_06", Map = "/Game/Maps/House/House_Master_06",
      Note = "the house, visit 6; you start outside the entrance" },
}

for _, R in ipairs(ROOMS) do R.World = "/" .. R.Name .. "." .. R.Name end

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

local function WorldName()
    local World = UEHelpers.GetWorld()
    return Valid(World) and FullName(World) or ""
end

-- The listed map you are in, if any.
local function CurrentRoom()
    local W = WorldName()
    for i, R in ipairs(ROOMS) do
        if W:find(R.World, 1, true) then return i, R end
    end
    return nil, nil
end

-- One map load at a time. A load counts as under way from `open` until the new world is up (at most
-- 30 s), and the next one waits 10 s more: reopening a map right after another load crashed the
-- engine's loader in the Theia tests.
local LoadStarted = nil
local LastLoaded = 0
local Generation = 0
local Current = 0

local function Busy()
    if LoadStarted and Now() - LoadStarted < 30 then
        Out(nil, "a map is still loading; try again in a moment")
        return true
    end
    if Now() - LastLoaded < 10 then
        Out(nil, "the last map has just loaded; try again in a few seconds")
        return true
    end
    return false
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

-- Polls every 0.25 s, up to 30 s, until the current world's name contains Needle.
local function WaitForWorld(Needle, Mine, Tries, OnReady)
    ExecuteWithDelay(250, function()
        ExecuteInGameThread(function()
            if Mine ~= Generation then return end
            if WorldName():find(Needle, 1, true) then
                OnReady()
                return
            end
            if Tries <= 0 then
                Out(nil, "gave up waiting for " .. Needle)
                LoadStarted = nil
                return
            end
            WaitForWorld(Needle, Mine, Tries - 1, OnReady)
        end)
    end)
end

local function OpenRoom(i)
    local R = ROOMS[i]
    if not R or Busy() then return end
    Current = i
    Generation = Generation + 1
    LoadStarted = Now()
    local Mine = Generation
    Out(nil, string.format("map %d of %d: %s, %s", i, #ROOMS, R.Name, R.Note))
    if not Open(R.Map) then
        LoadStarted = nil
        return
    end
    WaitForWorld(R.World, Mine, 120, function()
        LoadStarted = nil
        LastLoaded = Now()
    end)
end

local function GoToBase()
    if Busy() then return end
    Generation = Generation + 1
    LoadStarted = Now()
    local Mine = Generation
    if not Open(BOOT_MAP) then
        LoadStarted = nil
        return
    end
    WaitForWorld("/Boot.Boot", Mine, 120, function()
        LoadStarted = nil
        LastLoaded = Now()
    end)
end

local function Step(Delta)
    local i = CurrentRoom() or Current
    i = ((i - 1 + Delta) % #ROOMS) + 1
    OpenRoom(i)
end

-- Death in a listed map: about 0.5 s after it the game calls OnDismissGameOver itself; 1.5 s later the
-- mod goes to base. A fallback fires 6 s after the death if that call does not come.
local Dying = false

local function OnDeath()
    if Dying then return end
    Dying = true
    local Mine = Generation
    Out(nil, "you died in a listed map")
    ExecuteWithDelay(6000, function()
        ExecuteInGameThread(function()
            Dying = false
            if Mine ~= Generation or LoadStarted then return end
            Out(nil, "no restart call from the game 6 s after the death; going to base")
            GoToBase()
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
        if CurrentRoom() then OnDeath() end
    end)
    Out(nil, "hook HandlePlayerDeath: " .. tostring(OkDeath) .. (OkDeath and "" or (" " .. tostring(ErrDeath))))
    local OkDismiss, ErrDismiss = pcall(RegisterHook, "/Script/Returnal.TouristPlayerController:OnDismissGameOver", function(Context, RestartGame)
        if CurrentRoom() then
            Out(nil, "the game called OnDismissGameOver in a listed map; going to base in 1.5 s")
            ExecuteWithDelay(1500, function() ExecuteInGameThread(function() GoToBase() end) end)
        end
    end)
    Out(nil, "hook OnDismissGameOver: " .. tostring(OkDismiss) .. (OkDismiss and "" or (" " .. tostring(ErrDismiss))))
end

local OkRestartHook, ErrRestartHook = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    RegisterGameHooks()
end)
if not OkRestartHook then Out(nil, "hook ClientRestart failed: " .. tostring(ErrRestartHook)) end

-- The game's debug camera controller, if it is the active one (it holds the local player then).
local function ActiveDebugCamera()
    local List = FindAllOf("TouristDebugCameraController")
    if List then
        for _, C in ipairs(List) do
            local Ok, HasPlayer = pcall(function() return C.Player:IsValid() end)
            if Valid(C) and Ok and HasPlayer then return C end
        end
    end
    return nil
end

-- The player controller that holds the local player. An unused debug camera controller from an earlier
-- F5 stays in the world without a player, so UEHelpers.GetPlayerController could return it.
local function ActivePlayerController()
    local List = FindAllOf("PlayerController")
    if List then
        for _, C in ipairs(List) do
            local Ok, HasPlayer = pcall(function() return C.Player:IsValid() end)
            if Valid(C) and Ok and HasPlayer then return C end
        end
    end
    return UEHelpers.GetPlayerController()
end

local function RunCheat(Controller, Command)
    local Kismet = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    if not Valid(Controller) or not Valid(Kismet) then
        Out(nil, "free camera: no controller or KismetSystemLibrary")
        return
    end
    local Ok, Err = pcall(function() Kismet:ExecuteConsoleCommand(Controller, Command, Controller) end)
    Out(nil, Command .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
end

local function FreeCamera()
    local Camera = ActiveDebugCamera()
    if Camera then
        local OkCm, HasCm = pcall(function() return Camera.CheatManager:IsValid() end)
        if not (OkCm and HasCm) then
            local Class = StaticFindObject("/Script/Returnal.TouristCheatManager")
            if not Valid(Class) then
                Out(nil, "free camera: TouristCheatManager class not found")
                return
            end
            local Ok, Created = pcall(function() return StaticConstructObject(Class, Camera) end)
            if not (Ok and Valid(Created)) then
                Out(nil, "free camera: could not create a cheat manager for the camera")
                return
            end
            Camera.CheatManager = Created
        end
        Out(nil, "free camera: putting your character at the camera")
        RunCheat(Camera, "ToggleDebugCameraWithTeleport")
    else
        Out(nil, "free camera: on (press F5 again to land)")
        RunCheat(ActivePlayerController(), "ToggleDebugCameraWithTeleport")
    end
end

local function FindRoom(Text)
    local n = tonumber(Text)
    if n and ROOMS[n] then return n end
    for i, R in ipairs(ROOMS) do
        if R.Name:lower() == Text:lower() then return i end
    end
    return nil
end

RegisterConsoleCommandHandler("cutroom", function(FullCommand, Parameters, Ar)
    local Arg = Parameters[1]
    if not Arg then
        for i, R in ipairs(ROOMS) do Out(Ar, string.format("%2d  %-24s %s", i, R.Name, R.Note)) end
        Out(Ar, "cutroom <number or name> opens one; cutroom base goes back to base; cutroom fly or F5 is the free camera; F8 / Shift+F8 step through them")
        return true
    end
    if Arg:lower() == "fly" then
        Out(Ar, "free camera")
        ExecuteInGameThread(function() FreeCamera() end)
        return true
    end
    if Arg:lower() == "base" then
        if not CurrentRoom() then
            Out(Ar, "you are not in a listed map")
            return true
        end
        Out(Ar, "going back to base")
        ExecuteInGameThread(function() GoToBase() end)
        return true
    end
    local i = FindRoom(Arg)
    if not i then
        Out(Ar, "no map called " .. Arg .. "; type cutroom for the list")
        return true
    end
    Out(Ar, "opening " .. ROOMS[i].Name)
    ExecuteInGameThread(function() OpenRoom(i) end)
    return true
end)

RegisterKeyBind(Key.F8, function() ExecuteInGameThread(function() Step(1) end) end)
RegisterKeyBind(Key.F8, { ModifierKey.SHIFT }, function() ExecuteInGameThread(function() Step(-1) end) end)
RegisterKeyBind(Key.F5, function() ExecuteInGameThread(function() FreeCamera() end) end)

-- F9 only leaves a listed map: opening Boot during a normal run would restart the game's boot flow.
RegisterKeyBind(Key.F9, function()
    ExecuteInGameThread(function()
        if CurrentRoom() then GoToBase() else Out(nil, "F9: you are not in a listed map") end
    end)
end)

print(TAG .. " 0.3.0 loaded: " .. #ROOMS .. " maps. F8 / Shift+F8 step through them, F9 back to base, F5 free camera, 'cutroom' lists them\n")
