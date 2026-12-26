-- CrossoverTweaks 0.2.0 (26 Dec 2026): sets engine console variables for loading, level streaming,
-- texture streaming and garbage collection once the game is up, to test later against the hitches the
-- game has under CrossOver on a Mac. UNTESTED: it has never run in game, and it ships switched off
-- (enabled.txt.off). `CrossoverTweaks : 1` in Mods/mods.txt switches it on.
--
-- The variables and our values are in settings.lua (in the mod folder), one line each with the UE4
-- default, the game's own value and why ours. Every value is a guess until tested. The list of variables
-- is the one xNestya's Returnal Stuttering Fix (Nexus 104) sets; none of its values or code are used.
--
-- At the first pawn restart (PlayerController:ClientRestart), on the game thread, for each variable:
--   * read it with KismetSystemLibrary:GetConsoleVariableIntValue or GetConsoleVariableFloatValue
--     (a variable that can't be read is not set, since it could not be put back);
--   * set it through the console, KismetSystemLibrary:ExecuteConsoleCommand("<name> <value>"), the way
--     SpeedrunKit and the ChaddingtonDuck mods run console commands;
--   * read it again, and log the game's value, ours and the read-back to UE4SS.log.
-- The getters give 0 for a name the engine doesn't know. The game's own Blueprints call the Int getter;
-- the Float one is reflected the same way in the Engine module, but nothing has called it in game yet.
-- HMQ.ActorActivatorUpdatesPerFrame is registered as a cheat variable, and this build's console refuses
-- those (returnal-save-editor RE-097), so it will most likely stay at the game's 128; the log says so.
--
-- Console commands:
--   crossover_tweaks        status: each variable's game value, ours, and its value now
--   crossover_tweaks off    puts the game's values back (as read before the mod first set them)
--   crossover_tweaks on     reads settings.lua again (or your list in Mods/mods-settings.lua) and sets the values
--
-- No keys: the other mods and the stutter fix use F2 and F4 to F9. No DLL, no pak, no game files; it
-- writes no files and no save data. A value set through the console lasts until the game is closed.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local TAG = "[CrossoverTweaks]"
local VERSION = "0.2.0"
local COMMAND = "crossover_tweaks"
local KISMET = "/Script/Engine.Default__KismetSystemLibrary"

-- Which getter reads each variable: its type as the game's modules register it (Engine and HMQGame,
-- Steam build, read 24 Dec 2026). A variable added to settings.lua that is not listed here is read as a
-- float, which the engine also gives for an int variable.
local TYPES = {
    ["HMQ.ActorActivatorUpdatesPerFrame"] = "int",
    ["gc.TimeBetweenPurgingPendingKillObjects"] = "float",
    ["r.Streaming.HiddenPrimitiveScale"] = "float",
    ["r.Streaming.MaxNumTexturesToStreamPerFrame"] = "int",
    ["r.Streaming.AmortizeCPUToGPUCopy"] = "int",
    ["s.AsyncLoadingTimeLimit"] = "float",
    ["s.PriorityAsyncLoadingExtraTime"] = "float",
    ["s.LevelStreamingActorsUpdateTimeLimit"] = "float",
    ["s.PriorityLevelStreamingActorsUpdateExtraTime"] = "float",
    ["s.LevelStreamingComponentsRegistrationGranularity"] = "int",
    ["s.LevelStreamingComponentsUnregistrationGranularity"] = "int",
    ["s.UnregisterComponentsTimeLimit"] = "float",
}

-- Registered with the cheat flag (0x1), which this build's console refuses to set (RE-097).
local CHEATS = { ["HMQ.ActorActivatorUpdatesPerFrame"] = true }

local State = {
    mode = "waiting", -- "waiting" for the first pawn restart, "on", "off", or "broken" (nothing set; see the log)
    queued = false,   -- the first pawn restart's run is queued for the game thread
    game = {},        -- name -> its value before this mod first set it
    order = {},       -- the names this mod has set, in the order it first set them
    list = {},        -- the variables of the last run: { name = ..., value = ... }
    last = nil,       -- what the last run or "off" did, for the status
}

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

-- A number as the console takes it: a whole number without a decimal point, anything else with up to 7
-- significant digits, about what a float console variable holds.
local function Format(Value)
    if type(Value) ~= "number" then return tostring(Value) end
    if Value == math.floor(Value) and math.abs(Value) < 2 ^ 31 then
        return string.format("%d", math.floor(Value))
    end
    return string.format("%.7g", Value)
end

local function Show(Value)
    if Value == nil then return "?" end
    return Format(Value)
end

-- Equal as far as a float console variable can tell.
local function Same(A, B)
    if type(A) ~= "number" or type(B) ~= "number" then return false end
    return math.abs(A - B) <= 1e-4 * math.max(1, math.abs(B))
end

-- The CrossoverTweaks folder, from this file's own path, and the path separator it uses.
local function ModFolder()
    local Source = nil
    pcall(function() Source = debug.getinfo(1, "S").source end)
    if type(Source) == "string" then
        Source = Source:gsub("^@", "")
        local Folder = Source:match("^(.*)[/\\][Ss]cripts[/\\][^/\\]+$")
        if Folder then return Folder, (Source:find("\\", 1, true) and "\\" or "/") end
    end
    for Entry in tostring(package.path):gmatch("[^;]+") do
        local Folder = Entry:match("^(.*[/\\]CrossoverTweaks)[/\\][Ss]cripts[/\\]%?%.lua$")
        if Folder then return Folder, (Entry:find("\\", 1, true) and "\\" or "/") end
    end
    return nil, "/"
end

-- The variables in their list's order, as { name = ..., value = ... }, then the problems with single
-- entries (each one skipped), the path of the file the list is from and that file's name. The list is
-- settings.lua's, or the CrossoverTweaks one of Mods/mods-settings.lua in its place. nil and the reason
-- when settings.lua can't be used at all.
local function LoadSettings(Ar)
    local Folder, Sep = ModFolder()
    if not Folder then return nil, "could not find the CrossoverTweaks folder" end
    local Path = Folder .. Sep .. "settings.lua"
    local Chunk, Err = loadfile(Path)
    if not Chunk then return nil, "could not read " .. Path .. ": " .. tostring(Err) end
    local Ok, Result = pcall(Chunk)
    if not Ok then return nil, "error in " .. Path .. ": " .. tostring(Result) end
    if type(Result) ~= "table" then return nil, Path .. " must return a table" end
    local From = "settings.lua"
    local OkSwitch, Switch = pcall(require, "mods_switch")
    if not OkSwitch then
        Out(Ar, "mods-settings.lua could not be read, so it changes nothing: " .. tostring(Switch))
    else
        local Merged, Warnings, Section = Switch.Settings(Result)
        for _, Warning in ipairs(Warnings) do Out(Ar, Warning) end
        Result = Merged
        local Named = false
        for Key in pairs(Section or {}) do
            if type(Key) ~= "number" then Named = true end
        end
        if Named then
            Out(Ar, "mods-settings.lua: CrossoverTweaks has named keys, which are ignored: its settings are a list of { variable, value } pairs")
        end
        if Section and Section[1] ~= nil then
            Result = Section -- only its list entries are read below
            From = "mods-settings.lua"
            Path = Folder:match("^(.*)[/\\]") .. Sep .. From
        end
    end
    local List, Problems, Seen = {}, {}, {}
    for Index, Entry in ipairs(Result) do
        local Name, Value = nil, nil
        if type(Entry) == "table" then Name, Value = Entry[1], Entry[2] end
        -- Only a plain name: the console would run anything after a space or a "|" as well.
        if type(Name) ~= "string" or not Name:match("^[%a_][%w_%.]*$") then
            Problems[#Problems + 1] = "entry " .. Index .. " has no console variable name"
        elseif type(Value) ~= "number" or Value ~= Value or math.abs(Value) == math.huge then
            Problems[#Problems + 1] = Name .. ": the value must be a number, not " .. tostring(Value)
        elseif Seen[Name] then
            Problems[#Problems + 1] = Name .. " is listed twice; only its first line counts"
        else
            Seen[Name] = true
            List[#List + 1] = { name = Name, value = Value }
        end
    end
    return List, nil, Problems, Path, From
end

local function Kismet()
    local Object = nil
    pcall(function() Object = StaticFindObject(KISMET) end)
    return Valid(Object) and Object or nil
end

local function Controller()
    local PC = nil
    pcall(function() PC = UEHelpers.GetPlayerController() end)
    return Valid(PC) and PC or nil
end

-- A console variable's value now; nil and why when the getter could not run.
local function Read(K, Name)
    local Value = nil
    local Ok, Err = pcall(function()
        if TYPES[Name] == "int" then
            Value = K:GetConsoleVariableIntValue(Name)
        else
            Value = K:GetConsoleVariableFloatValue(Name)
        end
    end)
    if not Ok then return nil, tostring(Err) end
    Value = tonumber(Value)
    if Value == nil then return nil, "the getter gave no number" end
    return Value
end

-- "<name> <value>" through the console, as if typed there. true, or false and the error.
local function Set(K, PC, Name, Value)
    return pcall(function() K:ExecuteConsoleCommand(PC, Name .. " " .. Format(Value), PC) end)
end

-- What the read-back says: "set", "already" (it had our value before) or "not", and the words for the log.
local function Verdict(Name, Before, Wanted, After)
    if Same(After, Wanted) then
        if Same(Before, Wanted) then return "already", "it already had this value" end
        return "set", "set"
    end
    if Same(After, Before) then
        if CHEATS[Name] then
            return "not", "NOT set: the console refused it (a cheat variable, which this build's console refuses)"
        end
        if Same(After, 0) then
            return "not", "NOT set: it reads 0 before and after, so the name may be wrong (the getters give 0 for an unknown variable)"
        end
        return "not", "NOT set: the console left it unchanged"
    end
    return "not", "NOT as asked: it reads " .. Format(After) .. " (rounded or clamped by the engine?)"
end

-- Reads settings.lua and sets each of its variables: read, set, read back, log. true when it ran; else
-- false and whether a later try can work (no player controller yet) or not (settings.lua unusable).
local function Apply(Ar, Why)
    local List, Err, Problems, Path, From = LoadSettings(Ar)
    if not List then
        Out(Ar, tostring(Err) .. "; nothing was set")
        return false, false
    end
    for _, Problem in ipairs(Problems) do Out(Ar, From .. ": " .. Problem .. "; skipped") end
    local K, PC = Kismet(), Controller()
    if not K or not PC then
        Out(Ar, "no player controller or KismetSystemLibrary yet; nothing was set")
        return false, true
    end
    Out(Ar, string.format("%s: setting %d console variables from %s", Why, #List, Path))
    local Counts = { set = 0, already = 0, ["not"] = 0 }
    for _, V in ipairs(List) do
        local Before, BeforeErr = Read(K, V.name)
        if Before == nil then
            Counts["not"] = Counts["not"] + 1
            Out(Ar, string.format("%s: NOT set: its value could not be read (%s), so it could not be put back later",
                V.name, tostring(BeforeErr)))
        else
            local First = State.game[V.name] == nil
            if First then
                State.game[V.name] = Before
                State.order[#State.order + 1] = V.name
            end
            local Ran, RunErr = Set(K, PC, V.name, V.value)
            local After, AfterErr = Read(K, V.name)
            local Kind, Words
            if not Ran then
                Kind, Words = "not", "NOT set: the console command failed: " .. tostring(RunErr)
            elseif After == nil then
                Kind, Words = "not", "NOT known: it could not be read back (" .. tostring(AfterErr) .. ")"
            else
                Kind, Words = Verdict(V.name, Before, V.value, After)
            end
            Counts[Kind] = Counts[Kind] + 1
            Out(Ar, string.format("%s: %s %s, ours %s, read back %s: %s", V.name, First and "game" or "before",
                Format(Before), Format(V.value), Show(After), Words))
        end
    end
    State.list = List
    State.mode = "on"
    State.last = string.format("%d set, %d already had our value, %d not set", Counts.set, Counts.already, Counts["not"])
    Out(Ar, "on: " .. State.last .. (Counts["not"] > 0 and " (see the lines above)" or ""))
    return true, false
end

-- Puts every variable this mod has set back to the game's value, through the console.
local function Restore(Ar)
    if #State.order == 0 then
        State.mode = "off"
        State.last = "nothing had been set"
        Out(Ar, "nothing to put back: no variable has been set yet. The mod now stays off until '" .. COMMAND .. " on'")
        return
    end
    local K, PC = Kismet(), Controller()
    if not K or not PC then
        Out(Ar, "no player controller or KismetSystemLibrary; nothing was put back")
        return
    end
    local Back, NotBack = 0, 0
    for _, Name in ipairs(State.order) do
        local Game = State.game[Name]
        local Ran, RunErr = Set(K, PC, Name, Game)
        local After, AfterErr = Read(K, Name)
        if Ran and Same(After, Game) then
            Back = Back + 1
            Out(Ar, string.format("%s: back to the game's %s", Name, Format(Game)))
        else
            NotBack = NotBack + 1
            local Why = Ran and (After == nil and (": it could not be read back (" .. tostring(AfterErr) .. ")") or "")
                or (": the console command failed: " .. tostring(RunErr))
            Out(Ar, string.format("%s: NOT back to the game's %s, it reads %s%s", Name, Format(Game), Show(After), Why))
        end
    end
    State.mode = "off"
    State.last = string.format("%d back to the game's values, %d not", Back, NotBack)
    Out(Ar, "off: " .. State.last .. "; '" .. COMMAND .. " on' sets ours again")
end

local function ModeText()
    if State.mode == "waiting" then
        return "waiting for the first pawn restart to set the variables ('" .. COMMAND .. " on' sets them now)"
    elseif State.mode == "on" then
        return "on, last run: " .. tostring(State.last) .. " ('" .. COMMAND .. " off' puts the game's values back)"
    elseif State.mode == "off" then
        return "off, last run: " .. tostring(State.last) .. " ('" .. COMMAND .. " on' sets ours again)"
    end
    return "nothing set: settings.lua could not be used, or an error stopped the run; see UE4SS.log ('" ..
        COMMAND .. " on' tries again)"
end

local function Status(Ar)
    Out(Ar, VERSION .. ", untested. " .. ModeText())
    local List = State.list
    if #List == 0 then
        local Fresh, Err = LoadSettings(Ar)
        if Fresh then List = Fresh else Out(Ar, tostring(Err)) end
    end
    local K = Kismet()
    local Shown = {}
    for _, V in ipairs(List) do
        Shown[V.name] = true
        local Game = State.game[V.name]
        Out(Ar, string.format("%s: game %s, ours %s, now %s", V.name, Game ~= nil and Format(Game) or "not read yet",
            Format(V.value), Show(K and Read(K, V.name) or nil)))
    end
    for _, Name in ipairs(State.order) do
        if not Shown[Name] then
            Out(Ar, string.format("%s: game %s, no longer listed, now %s", Name, Format(State.game[Name]),
                Show(K and Read(K, Name) or nil)))
        end
    end
end

-- Console commands run on the game thread, so the handler calls the game directly and can write to the
-- console's output device.
RegisterConsoleCommandHandler(COMMAND, function(FullCommand, Parameters, Ar)
    local Word = type(Parameters) == "table" and Parameters[1] or nil
    if Word == nil and type(FullCommand) == "string" then Word = FullCommand:match("^%S+%s+(%S+)") end
    Word = type(Word) == "string" and Word:lower() or "status"
    local Ok, Err = pcall(function()
        if Word == "status" then
            Status(Ar)
        elseif Word == "off" then
            Restore(Ar)
        elseif Word == "on" then
            local Ran, Retry = Apply(Ar, COMMAND .. " on")
            if not Ran then
                -- Without a usable settings.lua the first pawn restart won't try; once it is usable again, it
                -- will. Values set before stay either way.
                if not Retry and State.mode == "waiting" then
                    State.mode = "broken"
                elseif Retry and State.mode == "broken" then
                    State.mode = "waiting"
                end
            end
        else
            Out(Ar, "usage: " .. COMMAND .. " [status|on|off]")
        end
    end)
    if not Ok then Out(Ar, COMMAND .. " " .. Word .. " failed: " .. tostring(Err)) end
    return true
end)

-- Once the game is up: at the first pawn restart, on the game thread once the hook has returned. Once per
-- game session; without a player controller yet, the next pawn restart tries again.
local OkRestart, ErrRestart = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    if State.mode ~= "waiting" or State.queued then return end
    State.queued = true
    ExecuteInGameThread(function()
        State.queued = false
        if State.mode ~= "waiting" then return end
        local Ok, Ran, Retry = pcall(Apply, nil, "first pawn restart")
        if not Ok then
            Out(nil, "an error stopped the run: " .. tostring(Ran))
            State.mode = #State.order > 0 and "on" or "broken"
            State.last = "stopped by an error, see UE4SS.log"
        elseif not Ran and not Retry then
            State.mode = "broken"
        end
    end)
end)
if not OkRestart then Out(nil, "hook ClientRestart failed: " .. tostring(ErrRestart)) end

local Listed, ListErr, ListProblems, _, ListFrom = LoadSettings(nil)
if Listed then
    Out(nil, string.format("%s loaded, untested: %d console variables in %s, set at the first pawn restart; '%s' for status, '%s off' puts the game's values back",
        VERSION, #Listed, ListFrom, COMMAND, COMMAND))
    for _, Problem in ipairs(ListProblems) do Out(nil, ListFrom .. ": " .. Problem .. "; skipped") end
else
    Out(nil, VERSION .. " loaded, untested: " .. tostring(ListErr) .. "; nothing will be set")
end
