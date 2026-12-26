-- AtropianBlade: the Infinite Chaos Atropian Blade, a UE4SS Lua mod for Returnal on PC.
--
-- This is 0.3.0, an experiment: one melee press makes up to three fast slashes (ab_blade.lua), in
-- one of three ways to compare in game: fan, hop, circle. Nothing else of the game's melee is changed.
--
--   F4               the move on or off (off is the game's own melee)
--   F3               the next way: fan, hop, circle
--   blade            the status
--   blade on|off, blade fan|hop|circle, blade swings <1-3>, blade speed <1-4>, blade angle <0-90>,
--   blade reach <n>, blade radius <n>, blade gap <frames>, blade camera free|locked, blade iframes on|off
--   blade test       the self-test of the pure logic (ab_core.lua)
--   blade reload     reads settings.lua again, with your Mods/mods-settings.lua over it
--
-- With probe = true in settings.lua the test probe of check 1 (ab_probe.lua) is loaded in place of
-- the move: blade probe ...
--
-- Nothing is written or called in the Tower or in a daily challenge, nor for the rest of the game
-- session once a daily challenge has been started (RE-076). The mod writes no file.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local TAG = "[AtropianBlade]"
local STATICS_CDO = "/Script/Returnal.Default__TouristGameplayStatics"
local HELPERS_CDO = "/Script/Returnal.Default__TouristHelperLibrary"
local ENGINE_STATICS_CDO = "/Script/Engine.Default__GameplayStatics"
local CHALLENGE_START = "/Script/Returnal.SocialChallengeManager:StartChallenge"
local CLIENT_RESTART = "/Script/Engine.PlayerController:ClientRestart"
local BIOME_CHANGED = "/Script/Returnal.TouristGameState:OnBiomeChanged"
local MELEE_CLASS = "/Game/Gameplay/Abilities/GA_Melee.GA_Melee_C"
local TOWER_BIOMES = { [13] = true, [14] = true } -- TimelessTower, TimelessTower_Open (RE-076)

-- Ar is the console's output device for one command: write to it only inside the command handler.
-- Without it, a message goes to UE4SS.log and UE4SS's own console window only.
local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

-- The AtropianBlade folder, from this file's own path, and the path separator it uses.
local function ModFolder()
    local Source = nil
    pcall(function() Source = debug.getinfo(1, "S").source end)
    if type(Source) == "string" then
        Source = Source:gsub("^@", "")
        local Folder = Source:match("^(.*)[/\\][Ss]cripts[/\\][^/\\]+$")
        if Folder then return Folder, (Source:find("\\", 1, true) and "\\" or "/") end
    end
    for Entry in tostring(package.path):gmatch("[^;]+") do
        local Folder = Entry:match("^(.*[/\\]AtropianBlade)[/\\][Ss]cripts[/\\]%?%.lua$")
        if Folder then return Folder, (Entry:find("\\", 1, true) and "\\" or "/") end
    end
    return nil, "/"
end

-- A module from the Scripts folder.
local function Load(Module)
    local Ok, Result = pcall(require, Module)
    if Ok then return Result end
    local Folder, Sep = ModFolder()
    if Folder then
        local Chunk = loadfile(Folder .. Sep .. "Scripts" .. Sep .. Module .. ".lua")
        if Chunk then return Chunk() end
    end
    error("cannot load " .. Module .. ": " .. tostring(Result))
end

-- A Lua file of the AtropianBlade folder that returns a table.
local function LoadTable(Relative)
    local Folder, Sep = ModFolder()
    if not Folder then return nil, "could not find the AtropianBlade folder" end
    local Path = Folder .. Sep .. Relative:gsub("/", Sep)
    local Chunk, Err = loadfile(Path)
    if not Chunk then return nil, "could not read " .. Path .. ": " .. tostring(Err) end
    local Ok, Result = pcall(Chunk)
    if not Ok then return nil, "error in " .. Path .. ": " .. tostring(Result) end
    if type(Result) ~= "table" then return nil, Path .. " must return a table" end
    return Result, nil
end

local Core = Load("ab_core")

-- What the move and the probe get. Every finder gives nil, never an error, when there is
-- no such object: at the title, in a menu, in a cutscene, or before the sword is found.
local Game = { TAG = TAG, Out = Out, Valid = Valid, Settings = nil, Warnings = nil }

-- The player's objects ---------------------------------------------------------------------------

-- The player controller, kept: UEHelpers.GetPlayerController looks through every object, so it is
-- looked for again only when the kept one is gone. A pawn restart hands over the new one.
local KeptController = nil
function Game.Controller()
    if Valid(KeptController) then return KeptController end
    KeptController = nil
    pcall(function() KeptController = UEHelpers.GetPlayerController() end)
    if not Valid(KeptController) then KeptController = nil end
    return KeptController
end

-- A property of an object that holds another object, or nil.
local function Part(Object, Name)
    if not Valid(Object) then return nil end
    local Value = nil
    pcall(function() Value = Object[Name] end)
    return Valid(Value) and Value or nil
end

Game.Part = Part
function Game.Player() return Part(Game.Controller(), "Pawn") end
function Game.Blade() return Part(Game.Player(), "CurrentMeleeWeapon") end           -- RE-149
function Game.Abilities() return Part(Game.Player(), "AbilitySystemComponent") end   -- RE-153
function Game.Health() return Part(Game.Player(), "HealthComponent") end             -- RE-103

function Game.MeleeClass()
    local Class = nil
    pcall(function() Class = StaticFindObject(MELEE_CLASS) end)
    return Valid(Class) and Class or nil
end

-- Seconds, to compare the times of log lines: the engine's real time, which a hit-stop doesn't slow.
function Game.Time()
    local Seconds = nil
    pcall(function()
        local Statics, Controller = StaticFindObject(ENGINE_STATICS_CDO), Game.Controller()
        if Valid(Statics) and Controller then Seconds = tonumber(Statics:GetRealTimeSeconds(Controller)) end
    end)
    return Seconds or os.clock()
end

-- F on the game thread at the start of an engine tick when UE4SS offers that, so nothing is started
-- or cancelled inside another call of the game's.
function Game.AtTick(F)
    if EGameThreadMethod and EGameThreadMethod.EngineTick and pcall(ExecuteInGameThread, F, EGameThreadMethod.EngineTick) then return end
    ExecuteInGameThread(F)
end

-- Where the game is: nothing in the Tower or a daily challenge (RE-076) --------------------------

local ChallengeStarted = false
local ChallengeHookDone = false

-- true, false, or nil when it could not be asked.
local function InChallenge()
    local Statics, World, Result = nil, nil, nil
    pcall(function() Statics = StaticFindObject(STATICS_CDO) end)
    -- The world of the kept controller: UEHelpers.GetWorld looks through every object, which costs
    -- a visible hitch at every melee press (the review of 24 Dec measured 70 ms in check 1's log).
    pcall(function()
        local Controller = Game.Controller()
        if Controller then World = Controller:GetWorld() end
    end)
    if not Valid(World) then pcall(function() World = UEHelpers.GetWorld() end) end
    if not Valid(Statics) or not Valid(World) then return nil end
    local Ok = pcall(function() Result = Statics:IsChallengeMode(World) end)
    if not Ok or type(Result) ~= "boolean" then return nil end
    return Result
end

-- SocialChallengeManager:IsChallengeModeActive(), which also covers a start in progress.
-- true, false, or nil when it could not be asked. The manager always exists (RE-076).
local ChallengeManager = nil
local function ChallengeActive()
    if not Valid(ChallengeManager) then
        ChallengeManager = nil
        pcall(function() ChallengeManager = FindFirstOf("SocialChallengeManager") end)
    end
    if not Valid(ChallengeManager) then return nil end
    local Ok, Result = pcall(function() return ChallengeManager:IsChallengeModeActive() end)
    if not Ok or type(Result) ~= "boolean" then return nil end
    return Result
end

local function CurrentBiome()
    local Manager, Biome = nil, nil
    pcall(function()
        local Controller, Helpers = Game.Controller(), StaticFindObject(HELPERS_CDO)
        if Valid(Helpers) and Controller then Manager = Helpers:GetBiomeManager(Controller) end
    end)
    if not Valid(Manager) then pcall(function() Manager = FindFirstOf("BiomeManager") end) end
    if not Valid(Manager) then return nil end
    pcall(function() Biome = tonumber(Manager:GetCurrentBiome()) end)
    return Biome
end

-- true, or false and the reason; then the biome's number when it was read. An answer that can't be
-- read counts as "not allowed". Biome 0 is no biome: the title screen reads 0, and a character with
-- a blade already exists there (SpeedrunKit's log of 23 Dec), so the probe would otherwise act on it.
function Game.Allowed()
    if ChallengeStarted then return false, "a daily challenge was started this session", nil end
    if InChallenge() ~= false or ChallengeActive() ~= false then
        return false, "a daily challenge is on, or it could not be checked", nil
    end
    local Biome = CurrentBiome()
    if Biome == nil then return false, "the biome could not be read", nil end
    if Biome == 0 then return false, "no biome: the title, or between biomes", 0 end
    if TOWER_BIOMES[Biome] then return false, "the Tower", Biome end
    return true, nil, Biome
end

-- The same answer as one line, for the two statuses.
function Game.AllowedLine()
    local Allowed, Reason, Biome = Game.Allowed()
    if Allowed then return "allowed: yes (biome " .. tostring(Biome) .. ")" end
    return "allowed: no (" .. tostring(Reason) .. (Biome ~= nil and ("; biome " .. tostring(Biome)) or "") .. ")"
end

-- The settings ------------------------------------------------------------------------------------

-- Raw, settings.lua's table, with this mod's section of Mods/mods-settings.lua over it.
local function WithModsSettings(Ar, Raw)
    local Ok, Switch = pcall(Load, "mods_switch")
    if not Ok then
        Out(Ar, "mods-settings.lua could not be read, so it changes nothing: " .. tostring(Switch))
        return Raw
    end
    local Merged, Warnings = Switch.Settings(Raw)
    for _, Warning in ipairs(Warnings) do Out(Ar, Warning) end
    return Merged
end

-- A file that can't be read never switches the move on: at the start the move is off, and a reload
-- leaves the settings as they were.
local function ReadSettings(Ar)
    local Raw, Err = LoadTable("settings.lua")
    local Before = Game.Settings
    if Err and Before then
        Out(Ar, "settings: " .. Err .. "; the settings stay as they were")
        return
    end
    Raw = WithModsSettings(Ar, Raw)
    Game.Settings, Game.Warnings = Core.Settings(Raw)
    if Err then
        Game.Settings.enabled = false
        table.insert(Game.Warnings, 1, Err .. "; the defaults are used and the move is off")
    end
    if Before then
        -- The keys are bound once, when the game starts.
        local Keys, Bound = Game.Settings.keys, Before.keys
        if Keys.toggle ~= Bound.toggle or Keys.mode ~= Bound.mode then
            table.insert(Game.Warnings, "keys: the new keys work after a restart of the game")
        end
        Game.Settings.keys = Bound
    end
    for _, Warning in ipairs(Game.Warnings) do Out(Ar, "settings: " .. Warning) end
end

-- The command ------------------------------------------------------------------------------------

local Blade = nil -- ab_blade.lua, the move; loaded below
local Probe = nil -- ab_probe.lua, loaded in its place when settings.lua says probe = true

local function Status(Ar)
    if Blade then return Blade.Status(Ar) end
    if not Probe then
        Out(Ar, "AtropianBlade " .. Core.VERSION .. ": nothing is loaded: " .. tostring(Game.LoadError))
        return
    end
    Out(Ar, "AtropianBlade " .. Core.VERSION .. ": the probe is loaded in place of the move (probe = true in settings.lua)")
    Out(Ar, Game.AllowedLine())
    Out(Ar, Game.Blade() and "blade: found" or "blade: none (are you in a cycle, with the sword?)")
end

local function SelfTest(Ar)
    local Run = Load("ab_tests")
    local Passed, Failed = Run(Core, function(Message) Out(Ar, Message) end)
    Out(Ar, string.format("self-test: %d passed, %d failed", Passed, Failed))
end

-- Console commands run on the game thread, so the handlers call the game directly.
RegisterConsoleCommandHandler("blade", function(FullCommand, Parameters, Ar)
    local Ok, Err = pcall(function()
        local Words = Core.Words(FullCommand, Parameters)
        local First = Words[1]
        if First == nil then
            Status(Ar)
        elseif First == "test" then
            SelfTest(Ar)
        elseif First == "reload" then
            if Blade then Blade.Left("the settings are read again") end
            ReadSettings(Ar)
            Status(Ar)
        elseif First == "probe" then
            if Probe then
                table.remove(Words, 1)
                Probe.Command(Ar, Words)
            else
                Out(Ar, "the probe is not loaded: set probe = true in settings.lua and restart the game")
            end
        elseif Blade then
            Blade.Command(Ar, Words)
        else
            Out(Ar, "blade: status. blade test, blade reload, blade probe")
        end
    end)
    if not Ok then Out(Ar, "blade failed: " .. tostring(Err)) end
    return true
end)

-- Start-up ---------------------------------------------------------------------------------------

-- The game's classes may not exist yet when UE4SS starts mods, and a failed RegisterHook stops the
-- script, so every hook is tried in pcall, now and again on every pawn restart until it is in
-- (as SpeedrunKit and TheiaFight do).
local BiomeHookDone = false
local function RegisterFrameHooks()
    if not ChallengeHookDone then
        local Ok, Err = pcall(RegisterHook, CHALLENGE_START, function()
            if not ChallengeStarted then
                ChallengeStarted = true
                Out(nil, "a daily challenge starts: nothing is written or called until the game is restarted")
                if Blade then pcall(Blade.Left, "a daily challenge starts") end
                if Probe then pcall(Probe.Left, "a daily challenge starts") end
            end
        end)
        ChallengeHookDone = Ok
        Out(nil, "hook " .. CHALLENGE_START .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    end
    -- Every way into a biome comes through OnBiomeChanged (RE-079). Into the Tower, into no biome, or
    -- into one that can't be read, the probe puts back what it wrote and switches its states off.
    if not BiomeHookDone then
        local Ok, Err = pcall(RegisterHook, BIOME_CHANGED, function(Context, NewBiome)
            local Id = nil
            pcall(function() Id = tonumber(NewBiome:get()) end)
            if Id == nil or Id == 0 or TOWER_BIOMES[Id] then
                local Why = TOWER_BIOMES[Id or -1] and "the Tower is entered"
                    or "no biome, or one that can't be read, is entered"
                if Blade then pcall(Blade.Left, Why) end
                if Probe then pcall(Probe.Left, Why) end
            end
        end)
        BiomeHookDone = Ok
        Out(nil, "hook " .. BIOME_CHANGED .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    end
end

local OkRestart, ErrRestart = pcall(RegisterHook, CLIENT_RESTART, function(Context, NewPawn)
    pcall(function()
        local Controller = Context:get()
        if Valid(Controller) then KeptController = Controller end
    end)
    RegisterFrameHooks()
    if Blade then
        pcall(Blade.RegisterHooks)
        pcall(Blade.Left, "a pawn restart")
    end
    if Probe then
        pcall(Probe.RegisterHooks)
        pcall(Probe.Restarted)
    end
end)
if not OkRestart then Out(nil, "hook ClientRestart failed: " .. tostring(ErrRestart)) end

local OkSettings, ErrSettings = pcall(ReadSettings, nil)
if not OkSettings then
    Out(nil, "settings: " .. tostring(ErrSettings) .. "; the defaults are used")
    Game.Settings, Game.Warnings = Core.Settings(nil)
end

-- The move, or the probe in its place, once Game is complete. Without either the rest still works.
local Wanted = Game.Settings.probe and "ab_probe" or "ab_blade"
local OkModule, Loaded = pcall(function() return Load(Wanted)(Game, Core) end)
if OkModule and type(Loaded) == "table" then
    if Game.Settings.probe then Probe = Loaded else Blade = Loaded end
else
    Game.LoadError = Wanted .. " could not be loaded: " .. tostring(Loaded)
    Out(nil, Game.LoadError)
end

Out(nil, Core.VERSION .. " loaded: type blade in the console")
ExecuteInGameThread(function()
    RegisterFrameHooks()
    if Blade then pcall(Blade.RegisterHooks) end
    if Probe then pcall(Probe.RegisterHooks) end
end)
