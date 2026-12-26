-- DMJKey 0.2.0 (26 Dec 2026): Returnal's dash, melee, jump ("DMJ") on one key, with exact timing, for a
-- speedrun category where combat-heavy play meets easy mobility. UNTESTED: it has never run in game. Private
-- for now: not published, not on Nexus, not in the repo's mod table (README.md).
--
-- One press of the key (XBUTTON_ONE, the mouse's back thumb button, by default) presses and releases the
-- game's three abilities as the community macro presses their keys (dilirity's returnal-dmj): dash at 0 ms,
-- melee at 10, jump at 20, melee released at 30, dash at 40, and the jump held until 540. settings.lua
-- changes the key, the six times and where the tag shows.
--
-- Off at every launch: the key does nothing until `dmj on` (or start_on = true in settings.lua). While it
-- is on, a small tag, "DMJKey 0.2.0", shows on screen, so a run's video shows that the key is in use, and
-- the key presses nothing while the tag isn't on screen.
--
-- A press as a key makes it (returnal-save-editor RE-P030 and RE-P056, read in code, not yet tried from a
-- mod): the ability's spec in PlayerCharacter.AbilitySystemComponent.ActivatableAbilities.Items, found by
-- its class; the engine's ServerSetInputPressed(Handle), which sets the spec's InputPressed and, when the
-- ability runs, calls its InputPressed; then TryActivateAbilityByClass(Class, true) when it doesn't run.
-- The flag comes first because the dash reads it as it starts: without it a dash is always the shortest.
-- The jump's start is the same as a key's, and its release marks the early let-go its height rule reads;
-- a jump runs until the character lands, so a press in the air reaches its InputPressed (RE-P056). A
-- release is ServerSetInputReleased(Handle). The spec's InputPressed, read back after each call, shows
-- whether UE4SS passed the handle; the form that worked is kept for the session.
--
-- Timing: every step runs on the game thread at the start of an engine tick, each at the first tick at
-- least its time after the tick that took the key press, and in order when several are due in one tick
-- (the order in which the game takes keys that arrive within one frame). Ticks are counted with UE4SS
-- 4.0.0's ExecuteInGameThreadAfterFrames; without it each step waits with ExecuteInGameThreadWithDelay.
-- Nothing runs on UE4SS's own thread: its key callback only hands the press to the game thread.
--
-- Refused, nothing pressed, because a direct call skips the game's own input gate (RE-P030): while the tag
-- isn't on screen; without the player character; on a co-op guest; in the daily challenge; in the Tower
-- unless the game says it is offline; while the game is paused; while the loading screen is up; while a
-- game screen other than the tutorial frame is up; while the game ignores movement input; while the
-- character's control flags are set; while the last press's steps still run. Once a press is under way,
-- each later press checks again and is skipped when one of these comes up; the releases of what was
-- pressed always follow. The rest the game refuses itself: each of the three abilities tests that the
-- player is playable (gameplay ready, no cinematic mode, alive) as it starts (RE-P056).
--
-- Console commands (README.md):
--   dmj                status: on or off, the key, the timing, what it reads now, the three abilities' specs
--   dmj on | dmj off   the key and its tag on or off until the game is closed
--   dmj reload         reads settings.lua again, with your Mods/mods-settings.lua over it
--   dmj dash [ms]      one dash, released after ms (0, the default: in the same tick), measured
--   dmj jump [ms]      one jump, the same way
--   dmj measure [ms]   measures your own movement for ms (1500): the same numbers for the game's own keys
-- Every press and test logs its steps and a measurement of the character's movement to UE4SS.log.
--
-- It writes no file, no save data, no statistic, achievement or score: it presses and releases three
-- abilities, as their keys do, and shows the tag.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local UEHelpers = require("UEHelpers")

local TAG = "[DMJKey]"
local COMMAND = "dmj"
local GAMEPLAY_STATICS = "/Script/Engine.Default__GameplayStatics"
local HELPERS = "/Script/Returnal.Default__TouristHelperLibrary"
local SCREEN_LIBRARY = "/Script/HMQScreen.Default__HMQScreenBlueprintLibrary"
-- The tag is the game's heading widget, as SpeedrunKit's overlay is (seen in game).
local WIDGET_CLASS = "/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C"
local WIDGET_LIBRARY = "/Script/UMG.Default__WidgetBlueprintLibrary"
local LAYOUT_LIBRARY = "/Script/UMG.Default__WidgetLayoutLibrary"
local STALE_S = 0.25 -- a key press that waited longer than this for the game thread is dropped
local TAG_MS = 500   -- how often the tag is checked while the key is on
local TAG_SIZE = 12  -- its font size
local TAG_Z = 1000   -- its draw order, as SpeedrunKit's overlay: above the game's screens
local MEASURE_MS = { key = 1500, dash = 800, jump = 1200, measure = 1500 }

-- Small helpers --------------------------------------------------------------------------------

-- Ar is the console's output device for one command: written to only inside the command's handler.
local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function Find(Path)
    local Ok, Object = pcall(function() return StaticFindObject(Path) end)
    if Ok and Valid(Object) then return Object end
    return nil
end

local function Ask(F)
    local Ok, Value = pcall(F)
    if Ok then return Value end
    return nil
end

local function Bool(F)
    local Value = Ask(F)
    if type(Value) == "boolean" then return Value end
    return nil
end

local function Number(F)
    return tonumber(Ask(F))
end

local function ClassName(Object)
    local Name = Ask(function() return Object:GetClass():GetFName():ToString() end)
    return type(Name) == "string" and Name or nil
end

local function NotDefault(Object)
    return Valid(Object) and not tostring(Ask(function() return Object:GetFullName() end)):find("Default__", 1, true)
end

-- The DMJKey folder, from this file's own path, and the path separator it uses.
local function ModFolder()
    local Source = Ask(function() return debug.getinfo(1, "S").source end)
    if type(Source) == "string" then
        Source = Source:gsub("^@", "")
        local Folder = Source:match("^(.*)[/\\][Ss]cripts[/\\][^/\\]+$")
        if Folder then return Folder, (Source:find("\\", 1, true) and "\\" or "/") end
    end
    for Entry in tostring(package.path):gmatch("[^;]+") do
        local Folder = Entry:match("^(.*[/\\]DMJKey)[/\\][Ss]cripts[/\\]%?%.lua$")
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

local Core = Load("dmj_core")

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

-- settings.lua and mods-settings.lua checked by Core.Settings, its warnings, and why settings.lua
-- couldn't be read, or nil; the defaults stand in for it then.
local function ReadSettings(Ar)
    local Folder, Sep = ModFolder()
    local Raw, Problem = nil, nil
    if not Folder then
        Problem = "could not find the DMJKey folder"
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
    Raw = WithModsSettings(Ar, Raw)
    local Settings, Warnings = Core.Settings(Raw)
    return Settings, Warnings, Problem
end

local State = {
    settings = nil,  -- Core.Settings' result
    on = false,
    keyName = nil,   -- the key whose press counts: settings.key, once bound
    bound = {},      -- the key names bound this session (UE4SS can't take a bind back)
    run = nil,       -- the press under way
    last = nil,      -- the last press or test, finished
    handleForm = nil, -- "struct" or "table": how UE4SS took a spec's handle, once seen to work
    tagLoop = 0,     -- the tag loop's generation; a new one ends the old
    said = {},       -- lines logged once
}
local Tag = { widget = nil, text = nil, triedAt = -10 }
local Kept = { controller = nil, screens = nil, challenge = nil }

local function Once(Key, Message)
    if State.said[Key] then return end
    State.said[Key] = true
    Out(nil, Message .. " (said once)")
end

-- The game thread ------------------------------------------------------------------------------

-- F on the game thread after Ms milliseconds. ExecuteInGameThreadWithDelay counts the delay on the game
-- thread; ExecuteWithDelay, the fallback, runs its callback on UE4SS's own thread, which only hands F over.
local function Later(Ms, F)
    if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, Ms, F) then return end
    ExecuteWithDelay(Ms, function() ExecuteInGameThread(F) end)
end

local function EngineTicks()
    return EngineTickAvailable == true and type(EGameThreadMethod) == "table" and EGameThreadMethod.EngineTick ~= nil
end

-- Whether steps can wait by whole engine ticks (UE4SS 4.0.0's frame-based delays, which need its EngineTick hook).
local function Frames()
    return EngineTicks() and type(ExecuteInGameThreadAfterFrames) == "function"
end

-- F at the start of the next engine tick when UE4SS offers that, else on the game thread as soon as it can.
local function AtTick(F)
    if EngineTicks() and pcall(ExecuteInGameThread, F, EGameThreadMethod.EngineTick) then return end
    ExecuteInGameThread(F)
end

-- F at the next engine tick, or about 10 ms later without frame-based delays.
local function NextTick(F)
    if Frames() and pcall(ExecuteInGameThreadAfterFrames, 1, F) then return end
    Later(10, F)
end

-- What the game is doing ------------------------------------------------------------------------

-- The player controller, kept while valid: UEHelpers looks through the game's objects each time.
local function Controller()
    if Valid(Kept.controller) then return Kept.controller end
    Kept.controller = nil
    pcall(function() Kept.controller = UEHelpers.GetPlayerController() end)
    if not Valid(Kept.controller) then Kept.controller = nil end
    return Kept.controller
end

local function PawnOf(PC)
    local Pawn = Ask(function() return PC.Pawn end)
    return Valid(Pawn) and Pawn or nil
end

-- The game's screen stack (module HMQScreen), which owns input in this game (RE-166, RE-167): from the screen
-- library, as MegaDebug finds it, else among the objects; kept while valid.
local function ScreenManager(Context)
    if Valid(Kept.screens) then return Kept.screens end
    Kept.screens = nil
    local Library = Find(SCREEN_LIBRARY)
    if Library and Context then
        local Manager = Ask(function() return Library:GetScreenManager(Context) end)
        if NotDefault(Manager) then Kept.screens = Manager end
    end
    if not Kept.screens then
        for _, Manager in ipairs(Ask(function() return FindAllOf("HMQScreenManager") end) or {}) do
            if NotDefault(Manager) then
                Kept.screens = Manager
                break
            end
        end
    end
    return Kept.screens
end

-- true, false, or nil when it can't be asked. The manager always exists in play (RE-076).
local function ChallengeActive()
    if not Valid(Kept.challenge) then
        Kept.challenge = Ask(function() return FindFirstOf("SocialChallengeManager") end)
        if not Valid(Kept.challenge) then Kept.challenge = nil end
    end
    if not Kept.challenge then return nil end
    return Bool(function() return Kept.challenge:IsChallengeModeActive() end)
end

local function Biome(PC)
    local Id = Number(function() return Find(HELPERS):GetBiomeManager(PC):GetCurrentBiome() end)
    if Id == nil then Id = Number(function() return FindFirstOf("BiomeManager"):GetCurrentBiome() end) end
    return Id
end

-- The game's own answer to whether it is connected to its servers (TouristSocialManager, RE-076).
local function Online(PC)
    return Bool(function() return Find(GAMEPLAY_STATICS):GetGameInstance(PC):GetSocialManager():IsConnectedToServers() end)
end

-- The engine's pause (the stack's in single player, and the window's when it isn't active) and the screen
-- stack's own, which in multiplayer switches the pawn's input off instead of pausing (RE-167).
local function Paused(PC, Manager)
    local Engine = Bool(function() return Find(GAMEPLAY_STATICS):IsGamePaused(PC) end)
    local Stack = nil
    if Manager then Stack = Bool(function() return Manager:IsGamePaused() end) end
    if Engine == true or Stack == true then return true end
    if Engine == false and Stack == false then return false end
    return nil
end

-- The class of the stack's top screen, false when the stack is empty (as it usually is in play: the HUD is
-- no screen, RE-167), nil when it can't be read.
local function TopScreen(Manager)
    if not Manager then return nil end
    local Ok, Screen = pcall(function() return Manager:K2_GetTopmostScreen() end)
    if not Ok then return nil end
    if not Valid(Screen) then return false end
    return ClassName(Screen) or "a screen whose class can't be read"
end

-- The tag ---------------------------------------------------------------------------------------

-- On screen: made by this mod, in the viewport, with its text set.
local function TagShown()
    return Valid(Tag.widget) and Tag.text ~= nil and Bool(function() return Tag.widget:IsInViewport() end) == true
end

local function PlaceTag(W, PC)
    local Width, Height = 1920, 1080
    pcall(function()
        local Size = Find(LAYOUT_LIBRARY):GetViewportSize(PC)
        Width, Height = Size.X, Size.Y
    end)
    local Place = State.settings.tag
    local Left, Right = Place:find("left", 1, true) ~= nil, Place:find("right", 1, true) ~= nil
    local Bottom = Place:find("bottom", 1, true) ~= nil
    pcall(function() W:SetAlignmentInViewport({ X = Left and 0 or (Right and 1 or 0.5), Y = Bottom and 1 or 0 }) end)
    pcall(function()
        W:SetPositionInViewport({ X = Left and 16 or (Right and (Width - 16) or (Width / 2)), Y = Bottom and (Height - 16) or 16 }, true)
    end)
end

local function RemoveTag()
    if Valid(Tag.widget) then pcall(function() Tag.widget:RemoveFromParent() end) end
    Tag.widget, Tag.text = nil, nil
end

-- The tag on screen, made again when a load or a restart has taken it off the viewport. Never two: one
-- still alive is removed first, one already gone only forgotten (as SpeedrunKit's overlay does). Without
-- MayLook it looks for the player and the class at most once a second. true when it is on screen.
local function EnsureTag(MayLook)
    local Text = Core.TagText(State.settings.timing)
    if TagShown() then
        if Tag.text ~= Text and pcall(function() Tag.widget:SetText(FText(Text)) end) then Tag.text = Text end
        return true
    end
    RemoveTag()
    if not MayLook and os.clock() - Tag.triedAt < 1 then return false end
    Tag.triedAt = os.clock()
    local PC, Class, Library = Controller(), Find(WIDGET_CLASS), Find(WIDGET_LIBRARY)
    if not (PC and Class and Library) then return false end
    local W = Ask(function() return Library:Create(PC, Class, PC) end)
    if not Valid(W) then return false end
    pcall(function() W:AddToViewport(TAG_Z) end)
    PlaceTag(W, PC)
    pcall(function() W:SetVisibility(3) end) -- HitTestInvisible: seen, takes no input
    pcall(function() W:SetFontSize(TAG_SIZE) end)
    pcall(function() W:SetShadowOffset({ X = 1, Y = 1 }) end)
    pcall(function() W:SetShadowColorAndOpacity({ R = 0, G = 0, B = 0, A = 1 }) end)
    Tag.widget = W
    if pcall(function() W:SetText(FText(Text)) end) then Tag.text = Text end
    return TagShown()
end

-- Every TAG_MS while the key is on, at engine ticks. A new loop ends the old one.
local function TagLoop()
    State.tagLoop = State.tagLoop + 1
    local Mine = State.tagLoop
    local function Again()
        if State.tagLoop ~= Mine or not State.on then return end
        local Ok, Err = pcall(EnsureTag, false)
        if not Ok then Once("tag", "tag: " .. tostring(Err)) end
        Later(TAG_MS, function() AtTick(Again) end)
    end
    AtTick(Again)
end

-- What the key may do now ---------------------------------------------------------------------

-- What Core.Refusal decides on, read now, with the controller and the pawn.
local function Snapshot()
    local PC = Controller()
    local Pawn = PC and PawnOf(PC) or nil
    local S = { tag = TagShown(), pawn = Pawn and ClassName(Pawn) or nil }
    if Pawn then
        S.authority = Bool(function() return Pawn:HasAuthority() end)
        S.flags = Number(function() return Pawn:GetControlFlags() end)
    end
    if PC then
        local Manager = ScreenManager(Pawn or PC)
        S.challenge = ChallengeActive()
        S.biome = Biome(PC)
        if S.biome ~= nil and Core.TOWER[S.biome] then S.online = Online(PC) end
        S.paused = Paused(PC, Manager)
        S.loading = Bool(function() return Find(SCREEN_LIBRARY):IsLoadingScreenVisible(Pawn or PC) end)
        S.screen = TopScreen(Manager)
        S.moveIgnored = Bool(function() return PC:IsMoveInputIgnored() end)
    end
    return S, PC, Pawn
end

local function SnapshotText(S)
    local function V(X)
        if X == nil then return "unreadable" end
        if X == false then return "none" end
        return tostring(X)
    end
    return string.format("tag %s; pawn %s; authority %s; daily challenge %s; biome %s%s; paused %s; loading screen %s; "
        .. "top screen %s; movement input ignored %s; control flags %s", tostring(S.tag), V(S.pawn), tostring(S.authority),
        tostring(S.challenge), V(S.biome), Core.TOWER[S.biome or -1] and (", online " .. tostring(S.online)) or "",
        tostring(S.paused), tostring(S.loading), V(S.screen), tostring(S.moveIgnored), V(S.flags))
end

-- The abilities ----------------------------------------------------------------------------------

local function AbilitiesOf(Pawn)
    local Abilities = Ask(function() return Pawn.AbilitySystemComponent end) -- RE-153
    return Valid(Abilities) and Abilities or nil
end

-- The spec of an ability among the player's (ActivatableAbilities.Items), by the class of its Ability (the
-- class default object, RE-P030). nil and why when it isn't there.
local function FindSpec(Abilities, Class)
    local Items = Ask(function() return Abilities.ActivatableAbilities.Items end)
    if Items == nil then return nil, "the ability system's ActivatableAbilities.Items can't be read" end
    local Found = nil
    local function Look(Spec)
        if not Found and ClassName(Ask(function() return Spec.Ability end)) == Class then Found = Spec end
    end
    pcall(function()
        Items:ForEach(function(_, Element)
            local Spec = Ask(function() return Element:get() end)
            Look(Spec ~= nil and Spec or Element)
        end)
    end)
    if not Found then
        pcall(function()
            for i = 1, Items:GetArrayNum() do Look(Items[i]) end
        end)
    end
    if not Found then return nil, Class .. " is not among the player's abilities" end
    return Found, nil
end

local function Pressed(Spec)
    local Value = Ask(function() return Spec.InputPressed end)
    if type(Value) == "number" then return Value ~= 0 end
    if type(Value) == "boolean" then return Value end
    return nil
end

-- The handle as the engine's calls take it: a table with its one field, Handle (int32), or the spec's own
-- Handle struct as read. By UE4SS's source both work (RE-P056: a table is filled by its fields' exact
-- names, a struct of the same type is copied; read on UE4SS's main branch, not its 4.0.0 release). The
-- table comes first: its number is the one read from the spec, so it can't name another ability. A table
-- without the number would arrive as handle 0, so the form is not tried when the number can't be read.
local function HandleArg(Spec, Form)
    if Form == "struct" then return Spec.Handle end
    local Id = math.tointeger(tonumber(Spec.Handle.Handle))
    if Id == nil then error("the spec's Handle.Handle can't be read as a number") end
    return { Handle = Id }
end

-- ServerSetInputPressed or ServerSetInputReleased (Function) on the spec of Ability, with the handle in the
-- first form whose call the spec's InputPressed shows: Want after the call and not before. A form whose call
-- left the flag as it was is followed by the next; one whose effect can't be seen is taken as it is, said
-- unverified. true and how, or false and why.
local function SetInput(Abilities, Ability, Function, Want)
    local Class = Core.CLASSES[Ability]
    local Spec, Why = FindSpec(Abilities, Class)
    if not Spec then return false, Why end
    local Before = Pressed(Spec)
    local Forms = State.handleForm and { State.handleForm } or { "table", "struct" }
    local Tried = {}
    for _, Form in ipairs(Forms) do
        local Ok, Err = pcall(function() Abilities[Function](Abilities, HandleArg(Spec, Form)) end)
        if Ok then
            local After = Pressed(FindSpec(Abilities, Class) or Spec)
            if After == Want and Before ~= Want and Before ~= nil then
                State.handleForm = Form
                return true, Function .. " (" .. Form .. ")"
            end
            if After == nil or Before == nil or Before == Want then
                return true, string.format("%s (%s, unverified: InputPressed %s before, %s after)", Function, Form,
                    tostring(Before), tostring(After))
            end
            Tried[#Tried + 1] = Form .. ": InputPressed still " .. tostring(After)
        else
            Tried[#Tried + 1] = Form .. ": " .. tostring(Err)
        end
    end
    return false, Function .. " didn't take (" .. table.concat(Tried, "; ") .. ")"
end

-- One press as a key makes it: the flag, then the start unless the ability runs (whose InputPressed the
-- engine called with the flag). ActiveCount is the engine's own test (FGameplayAbilitySpec::IsActive).
local function Press(Abilities, Ability)
    local Ok, What = SetInput(Abilities, Ability, "ServerSetInputPressed", true)
    if not Ok then return false, What end
    local Spec = FindSpec(Abilities, Core.CLASSES[Ability])
    local Active = Spec and Number(function() return Spec.ActiveCount end) or nil
    if Active == nil then return true, What .. "; ActiveCount can't be read, so it was not started" end
    if Active > 0 then return true, What .. "; it runs, so the engine gave it the press" end
    local Class = Ask(function() return Spec.Ability:GetClass() end)
    local Started = Ask(function() return Abilities:TryActivateAbilityByClass(Class, true) end)
    return true, What .. "; TryActivateAbilityByClass " .. tostring(Started)
end

local function SpecLine(Abilities, Ability)
    local Spec, Why = FindSpec(Abilities, Core.CLASSES[Ability])
    if not Spec then return Ability .. " " .. Why end
    return string.format("%s: %s, handle %s, input %s, active %s, pressed %s", Ability, Core.CLASSES[Ability],
        tostring(Number(function() return Spec.Handle.Handle end) or "unreadable"),
        tostring(Number(function() return Spec.InputID end) or "unreadable"),
        tostring(Number(function() return Spec.ActiveCount end) or "unreadable"), tostring(Pressed(Spec)))
end

-- Measuring ----------------------------------------------------------------------------------------

-- The character's place and speed at every engine tick for Ms milliseconds, then one line in UE4SS.log.
local function Measure(Label, Ms, Pawn)
    local Samples, T0 = {}, os.clock()
    local function Sample()
        local P = Ask(function() return Pawn:K2_GetActorLocation() end)
        local V = Ask(function() return Pawn:GetVelocity() end)
        local X, Y, Z = Number(function() return P.X end), Number(function() return P.Y end), Number(function() return P.Z end)
        local VX, VY = Number(function() return V.X end), Number(function() return V.Y end)
        if X and Y and Z and VX and VY then
            Samples[#Samples + 1] = { t = os.clock() - T0, x = X, y = Y, z = Z, vx = VX, vy = VY }
        end
    end
    local function Step()
        if Valid(Pawn) then pcall(Sample) end
        if not Valid(Pawn) or (os.clock() - T0) * 1000 >= Ms then
            Out(nil, Label .. ", measured: " .. Core.SummaryText(Core.Summary(Samples)))
            return
        end
        NextTick(Step)
    end
    Step()
end

-- One press of the key, or a test: its steps ------------------------------------------------------

local function Note(R, Step, Text)
    local Ms = (os.clock() - R.t0) * 1000
    local When = R.frames and string.format("+%.0f ms, tick %d", Ms, R.tick) or string.format("+%.0f ms", Ms)
    R.lines[#R.lines + 1] = string.format("%s %s: %s", Step.name, When, Text)
end

local function Finish(R)
    if State.run == R then State.run = nil end
    State.last = R
    Out(nil, R.label .. ": " .. table.concat(R.lines, "; "))
end

local function Fire(R, Step)
    if Step.press then
        if R.stopped then return Note(R, Step, "skipped, " .. R.stopped) end
        if not R.fresh then
            local Why = Core.Refusal((Snapshot()))
            if Why then
                R.stopped = Why
                return Note(R, Step, "skipped, " .. Why)
            end
        end
        R.fresh = false
        if not Valid(R.abilities) then
            R.stopped = "the ability system is gone"
            return Note(R, Step, "skipped, " .. R.stopped)
        end
        local Ok, What = Press(R.abilities, Step.ability)
        if Ok then R.pressed[Step.ability] = true else R.stopped = Step.ability .. " was not pressed" end
        return Note(R, Step, (Ok and "ok, " or "FAILED, ") .. What)
    end
    if not R.pressed[Step.ability] then return Note(R, Step, "skipped, not pressed") end
    R.pressed[Step.ability] = nil
    if not Valid(R.abilities) then return Note(R, Step, "skipped, the ability system is gone") end
    local Ok, What = SetInput(R.abilities, Step.ability, "ServerSetInputReleased", false)
    return Note(R, Step, (Ok and "ok, " or "FAILED, ") .. What)
end

-- Fires the steps up to UpTo that haven't fired, in order.
local function Advance(R, UpTo)
    while State.run == R and R.next <= UpTo do
        local Step = R.schedule[R.next]
        R.next = R.next + 1
        local Ok, Err = pcall(Fire, R, Step)
        if not Ok then
            Note(R, Step, "error, " .. tostring(Err))
            if Step.press then R.stopped = R.stopped or "an error" end
        end
    end
    if State.run == R and R.next > #R.schedule then Finish(R) end
end

-- At every engine tick: the steps due by now. A press whose steps can't all fire within the longest
-- timing and five seconds more fires the rest at once (the releases among them).
local function Tick(R)
    if State.run ~= R then return end
    R.tick = R.tick + 1
    local Ms = (os.clock() - R.t0) * 1000
    local Ok, Err = pcall(Advance, R, Ms > Core.MAX_MS + 5000 and #R.schedule or Core.DueCount(R.schedule, Ms))
    if not Ok then Once("tick", R.label .. ": " .. tostring(Err)) end
    if State.run == R then NextTick(function() Tick(R) end) end
end

local function Refused(Ar, Label, Why)
    Out(Ar, Label .. ": refused, " .. Why)
    return false
end

-- Starts one press of the key or a test, on the game thread at an engine tick, when nothing refuses it.
local function Begin(Ar, Label, Schedule, MeasureMs)
    if not State.on then return Refused(Ar, Label, "the key is off ('" .. COMMAND .. " on' switches it on)") end
    if State.run then return Refused(Ar, Label, "the last press's steps are still running") end
    EnsureTag(true)
    local S, _, Pawn = Snapshot()
    local Why = Core.Refusal(S)
    if Why then return Refused(Ar, Label, Why) end
    local Abilities = AbilitiesOf(Pawn)
    if not Abilities then return Refused(Ar, Label, "the player character has no ability system") end
    local R = { label = Label, schedule = Schedule, next = 1, t0 = os.clock(), tick = 0, frames = Frames(),
        abilities = Abilities, pressed = {}, lines = {}, fresh = true }
    State.run = R
    if MeasureMs then Measure(Label, MeasureMs, Pawn) end
    Advance(R, Core.DueCount(Schedule, 0))
    if State.run ~= R then return true end
    if R.frames then
        NextTick(function() Tick(R) end)
    else
        for i = R.next, #Schedule do
            Later(Schedule[i].at, function()
                if State.run == R then Advance(R, i) end
            end)
        end
    end
    return true
end

-- The key and the commands ----------------------------------------------------------------------

local function OnKey(Name, PressedAt)
    if Name ~= State.keyName then return end
    if not State.on then return Once("off", "key: off, nothing pressed ('" .. COMMAND .. " on' switches it on)") end
    local Waited = os.clock() - PressedAt
    if Waited > STALE_S then
        return Out(nil, string.format("key: dropped, the game thread took it up %.2f s after the press", Waited))
    end
    Begin(nil, "key", Core.Schedule(State.settings.timing), MEASURE_MS.key)
end

-- Binds a key name once per session; its callback only hands the press to the game thread.
local function Bind(Name)
    if State.bound[Name] then return true end
    local Code = Ask(function() return Key[Name] end)
    if Code == nil then return false end
    local Ok, Err = pcall(RegisterKeyBind, Code, function()
        local At = os.clock()
        AtTick(function()
            local Fine, Problem = pcall(OnKey, Name, At)
            if not Fine then Out(nil, "key: " .. tostring(Problem)) end
        end)
    end)
    if not Ok then
        Out(nil, "RegisterKeyBind " .. Name .. " failed: " .. tostring(Err))
        return false
    end
    State.bound[Name] = true
    return true
end

local function ApplySettings(Ar)
    local Settings, Warnings, Problem = ReadSettings(Ar)
    State.settings = Settings
    if Problem then Out(Ar, "settings.lua: " .. Problem .. "; the defaults are used") end
    for _, Warning in ipairs(Warnings) do
        -- A warning that itself starts with "settings.lua" is about the shipped file alone.
        local From = Warning:find("^settings%.lua") and "settings.lua: " or "settings.lua or mods-settings.lua: "
        Out(Ar, From .. Warning)
    end
    if Bind(Settings.key) then
        State.keyName = Settings.key
    else
        State.keyName = nil
        Out(Ar, "settings.lua or mods-settings.lua: key \"" .. Settings.key .. "\" is not one of UE4SS's key names (README.md, Keys): no key works")
    end
    if Tag.widget then
        RemoveTag()
        if State.on then EnsureTag(true) end
    end
end

local function SwitchOn(Ar)
    State.on = true
    local Shown = EnsureTag(true)
    TagLoop()
    Out(Ar, "on: the key " .. tostring(State.keyName or "(none bound)") .. " does dash, melee, jump ("
        .. Core.TimingText(State.settings.timing) .. "); " .. (Shown and "the tag is on screen"
        or "the tag shows once the game is up, and the key waits for it"))
end

local function SwitchOff(Ar)
    State.on = false
    State.tagLoop = State.tagLoop + 1
    RemoveTag()
    Out(Ar, "off: the key presses nothing and the tag is gone ('" .. COMMAND .. " on' switches it on again)")
end

local function Status(Ar)
    local S = State.settings
    Out(Ar, string.format("%s, untested in game: %s; key %s; timing %s%s; tag %s, %s", Core.VERSION, State.on and "on" or "off",
        State.keyName and (State.keyName .. " (bound)") or ("\"" .. S.key .. "\", not a key name: none bound"),
        Core.TimingText(S.timing), Core.IsMacroTiming(S.timing) and " (the macro's)" or " (custom)", S.tag,
        TagShown() and "on screen" or "not on screen"))
    Out(Ar, "steps wait " .. (Frames() and "by engine ticks (ExecuteInGameThreadAfterFrames)"
        or "by milliseconds (ExecuteInGameThreadWithDelay; this UE4SS has no frame-based delays)"))
    local Snap, _, Pawn = Snapshot()
    local Why = Core.Refusal(Snap)
    Out(Ar, "now: " .. (not State.on and "off" or (State.run and "a press is under way") or (Why and ("refused, " .. Why))
        or "a press would go ahead"))
    Out(Ar, "reads: " .. SnapshotText(Snap))
    local Abilities = Pawn and AbilitiesOf(Pawn) or nil
    if Abilities then
        for _, Ability in ipairs(Core.ABILITIES) do Out(Ar, "spec " .. SpecLine(Abilities, Ability)) end
    else
        Out(Ar, "specs: no player character with an ability system")
    end
    Out(Ar, "handle: " .. (State.handleForm == "struct" and "the spec's own Handle struct works"
        or State.handleForm == "table" and "a table { Handle = n } works" or "not seen to work yet"))
    if State.last then Out(Ar, "last, " .. State.last.label .. ": " .. table.concat(State.last.lines, "; ")) end
end

local function Milliseconds(Word, Default)
    if Word == nil then return Default end
    local N = tonumber(Word)
    if N and N == math.floor(N) and N >= 0 and N <= Core.MAX_MS then return math.floor(N) end
    return nil
end

local USAGE = "usage: " .. COMMAND .. " [on|off|reload|dash [ms]|jump [ms]|measure [ms]]"

RegisterConsoleCommandHandler(COMMAND, function(FullCommand, Parameters, Ar)
    local Words = {}
    if type(Parameters) == "table" and #Parameters > 0 then
        for _, W in ipairs(Parameters) do Words[#Words + 1] = tostring(W) end
    elseif type(FullCommand) == "string" then
        for W in FullCommand:gmatch("%S+") do Words[#Words + 1] = W end
        table.remove(Words, 1)
    end
    local Word = (Words[1] or "status"):lower()
    local Ok, Err = pcall(function()
        if Word == "status" then
            Status(Ar)
        elseif Word == "on" then
            SwitchOn(Ar)
        elseif Word == "off" then
            SwitchOff(Ar)
        elseif Word == "reload" then
            ApplySettings(Ar)
            Out(Ar, "settings.lua or mods-settings.lua read: key " .. tostring(State.keyName or "(none)") .. ", timing "
                .. Core.TimingText(State.settings.timing) .. ", tag " .. State.settings.tag)
        elseif Word == "dash" or Word == "jump" then
            local Hold = Milliseconds(Words[2], 0)
            if not Hold then return Out(Ar, string.format("%s [ms]: ms is a whole number from 0 to %d", Word, Core.MAX_MS)) end
            if not State.on then return Out(Ar, Word .. ": the key is off ('" .. COMMAND .. " on' first: the tag must show)") end
            Out(Ar, string.format("%s, released after %d ms: at the next engine tick; its steps and measurement go to UE4SS.log",
                Word, Hold))
            AtTick(function()
                Begin(nil, Word .. " test, held " .. Hold .. " ms", Core.Single(Word, Hold), MEASURE_MS[Word] + Hold)
            end)
        elseif Word == "measure" then
            local Ms = Milliseconds(Words[2], MEASURE_MS.measure)
            if not Ms or Ms == 0 then return Out(Ar, string.format("measure [ms]: ms is a whole number from 1 to %d", Core.MAX_MS)) end
            local Pawn = PawnOf(Controller())
            if not Pawn then return Out(Ar, "measure: no player character") end
            Out(Ar, string.format("measuring your movement for %d ms from the next engine tick: the result goes to UE4SS.log", Ms))
            AtTick(function() Measure("measure", Ms, Pawn) end)
        else
            Out(Ar, USAGE)
        end
    end)
    if not Ok then Out(Ar, COMMAND .. " " .. Word .. " failed: " .. tostring(Err)) end
    return true
end)

-- Start-up ---------------------------------------------------------------------------------------

ApplySettings(nil)
if State.settings.start_on then
    State.on = true
    TagLoop()
end
Out(nil, string.format("%s loaded, untested in game: key %s, %s; timing %s; steps wait %s; '%s' for the status",
    Core.VERSION, tostring(State.keyName or "none"), State.on and "on (settings.lua or mods-settings.lua start_on)" or ("off until '" .. COMMAND .. " on'"),
    Core.TimingText(State.settings.timing), Frames() and "by engine ticks" or "by milliseconds", COMMAND))
