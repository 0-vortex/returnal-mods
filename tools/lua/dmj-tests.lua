-- DMJKey's tests outside the game (compose.yaml: docker compose run --rm dmj-tests). First its decisions,
-- DMJKey/Scripts/dmj_core.lua. Then its real main.lua on tools/lua/fake/ue4ss.lua's stand-in for UE4SS, in a
-- simulated game made here: engine ticks of 1/60 s; a player character whose ability system holds the specs
-- of the three abilities and answers the engine's two input calls and the start by class the way RE-P030
-- reads them; a crude model of the three abilities (RE-175 to RE-177, RE-P018); the screen stack, the pause,
-- the biome and the daily challenge the key refuses on; the tag's widget. It checks the mod's own behaviour:
-- the six steps' order and ticks, each ability's flag set before its start, the releases, both forms of the
-- handle, every refusal, the tag, the test commands. What the game does with the calls is seen only in game.
-- Exits 1 if any check fails.

package.path = "/repo/tools/lua/fake/?.lua;/repo/DMJKey/Scripts/?.lua;" .. package.path
local Fake = require("ue4ss")
local Core = require("dmj_core")

local Passed, Failed = 0, 0
local function Check(Name, Ok, Detail)
    if Ok then
        Passed = Passed + 1
    else
        Failed = Failed + 1
        Fake.print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
    end
end

local function Has(Text, Part) return type(Text) == "string" and Text:find(Part, 1, true) ~= nil end

-- Part 1: the decisions ------------------------------------------------------------------------------

do
    local S, W = Core.Settings(nil)
    Check("defaults: the key", S.key == "XBUTTON_ONE", S.key)
    Check("defaults: off", S.start_on == false)
    Check("defaults: the tag at the top", S.tag == "top")
    Check("defaults: the macro's timing", Core.IsMacroTiming(S.timing))
    Check("defaults: no warnings", #W == 0, table.concat(W, " | "))
    S, W = Core.Settings({})
    Check("an empty table: no warnings", #W == 0 and Core.IsMacroTiming(S.timing))
    S, W = Core.Settings("XBUTTON_ONE")
    Check("not a table: one warning, the defaults", #W == 1 and Has(W[1], "must return a table") and S.key == "XBUTTON_ONE")
    S, W = Core.Settings({ key = "F10", start_on = true, tag = "bottom-left" })
    Check("good values are taken", S.key == "F10" and S.start_on == true and S.tag == "bottom-left" and #W == 0)
    S, W = Core.Settings({ key = 5, start_on = "yes", tag = "middle", colour = "red" })
    Check("bad values: four warnings", #W == 4, table.concat(W, " | "))
    Check("bad values: the defaults kept", S.key == "XBUTTON_ONE" and S.start_on == false and S.tag == "top")
    Check("bad values: the unknown setting named", Has(table.concat(W, " | "), "\"colour\""))
    S, W = Core.Settings({ key = "F1 F2" })
    Check("a key name with a space is refused", S.key == "XBUTTON_ONE" and #W == 1)
    S, W = Core.Settings({ timing = 10 })
    Check("timing not a table: warned, the macro's", #W == 1 and Core.IsMacroTiming(S.timing))
    S, W = Core.Settings({ timing = { dash_press = -1, melee_press = 10.5, jump_press = "20", melee_release = 3000,
        dash_release = 0 / 0, fade = 1 } })
    Check("bad times: six warnings", #W == 6, table.concat(W, " | "))
    Check("bad times: the macro's kept", Core.IsMacroTiming(S.timing))
    S, W = Core.Settings({ timing = { jump_press = 600 } })
    Check("a release before its press: warned", #W == 1 and Has(W[1], "jump_release (540) comes before timing.jump_press (600)"), W[1])
    Check("a release before its press: both the macro's", S.timing.jump_press == 20 and S.timing.jump_release == 540)
    S, W = Core.Settings({ timing = { dash_press = 5, jump_release = 400.0 } })
    Check("custom times taken", #W == 0 and S.timing.dash_press == 5 and S.timing.jump_release == 400
        and math.type(S.timing.jump_release) == "integer")
    Check("custom times: not the macro's", not Core.IsMacroTiming(S.timing))
    Check("custom times: the tag says so", Core.TagText(S.timing) == "DMJKey " .. Core.VERSION .. ", custom timing")
    Check("the macro's: the tag is the version", Core.TagText(Core.MACRO) == "DMJKey " .. Core.VERSION)
    Check("timing text", Core.TimingText(Core.MACRO) == "dash 0-40, melee 10-30, jump 20-540 ms", Core.TimingText(Core.MACRO))
    S = Core.Settings({ timing = { melee_release = 10 } })
    Check("a release at its press's time is allowed", S.timing.melee_release == 10 and S.timing.melee_press == 10)
end

do
    local function Names(Schedule)
        local Parts = {}
        for _, Step in ipairs(Schedule) do Parts[#Parts + 1] = Step.name .. "@" .. Step.at end
        return table.concat(Parts, " ")
    end
    local M = Core.Schedule(Core.MACRO)
    Check("schedule: the macro's order", Names(M)
        == "dash_press@0 melee_press@10 jump_press@20 melee_release@30 dash_release@40 jump_release@540", Names(M))
    Check("schedule: no leftover field", M[1].order == nil and M[1].press == true and M[4].press == false)
    local Zero = { dash_press = 0, melee_press = 0, jump_press = 0, melee_release = 0, dash_release = 0, jump_release = 0 }
    Check("schedule: due together, presses first, dash melee jump", Names(Core.Schedule(Zero))
        == "dash_press@0 melee_press@0 jump_press@0 melee_release@0 dash_release@0 jump_release@0")
    local Odd = { dash_press = 50, melee_press = 0, jump_press = 0, melee_release = 5, dash_release = 60, jump_release = 5 }
    Check("schedule: by time first", Names(Core.Schedule(Odd))
        == "melee_press@0 jump_press@0 melee_release@5 jump_release@5 dash_press@50 dash_release@60", Names(Core.Schedule(Odd)))
    Check("due at 0: the dash press", Core.DueCount(M, 0) == 1)
    Check("due at 9.9: still one", Core.DueCount(M, 9.9) == 1)
    Check("due at 10: the melee too", Core.DueCount(M, 10) == 2)
    Check("due at 33.4: four", Core.DueCount(M, 33.4) == 4)
    Check("due at 539: five", Core.DueCount(M, 539) == 5)
    Check("due at 5000: all six", Core.DueCount(M, 5000) == 6)
    Check("due before the first", Core.DueCount(Core.Schedule(Odd), -1) == 0)
    local One = Core.Single("dash", 300)
    Check("a test's schedule", Names(One) == "dash_press@0 dash_release@300")
end

do
    local function Clear()
        return { tag = true, pawn = "BP_PlayerCharacter_C", authority = true, challenge = false, biome = 1, paused = false,
            loading = false, screen = false, moveIgnored = false, flags = 0 }
    end
    Check("all clear: a press may go", Core.Refusal(Clear()) == nil, Core.Refusal(Clear()))
    local Cases = {
        { "tag", false, "the tag is not on screen" }, { "tag", nil, "the tag is not on screen" },
        { "pawn", nil, "no player character" }, { "pawn", "FirstPersonPlayerCharacter_C", "not the player character" },
        { "authority", false, "co-op guest" }, { "authority", nil, "can't tell whether this is a co-op guest" },
        { "challenge", true, "the daily challenge" }, { "challenge", nil, "can't tell whether the daily challenge" },
        { "biome", nil, "the biome can't be read" },
        { "paused", true, "the game is paused" }, { "paused", nil, "can't tell whether the game is paused" },
        { "loading", true, "the loading screen is up" }, { "loading", nil, "can't tell whether the loading screen is up" },
        { "screen", "WBP_PauseMenu_C", "a game screen is up (WBP_PauseMenu_C)" }, { "screen", nil, "can't read the game's screens" },
        { "moveIgnored", true, "ignores movement input" }, { "moveIgnored", nil, "can't tell whether the game takes movement" },
        { "flags", 1, "control flags are 1" }, { "flags", 255, "control flags are 255" }, { "flags", nil, "can't read the character's control flags" },
    }
    for _, Case in ipairs(Cases) do
        local S = Clear()
        S[Case[1]] = Case[2]
        local Why = Core.Refusal(S)
        Check("refused when " .. Case[1] .. " is " .. tostring(Case[2]), Has(Why, Case[3]), Why)
    end
    local S = Clear()
    S.screen = "WBP_TutorialFrame_C"
    Check("the tutorial frame lets a press go", Core.Refusal(S) == nil)
    for _, Biome in ipairs({ 13, 14 }) do
        S = Clear()
        S.biome = Biome
        S.online = false
        Check("the Tower offline lets a press go, biome " .. Biome, Core.Refusal(S) == nil)
        S.online = true
        Check("the Tower online is refused, biome " .. Biome, Has(Core.Refusal(S), "the Tower while the game is online"))
        S.online = nil
        Check("the Tower, online unknown, is refused, biome " .. Biome, Has(Core.Refusal(S), "can't tell whether the game is online"))
    end
    S = Clear()
    S.online = true
    Check("online outside the Tower is fine", Core.Refusal(S) == nil)
end

do
    local Dash, X = {}, 0
    for i = 0, 40 do
        local T = i / 60
        local V = T < 0.2 and 3000 or 900
        Dash[#Dash + 1] = { t = T, x = X, y = 0, z = 0, vx = V, vy = 0 }
        X = X + V / 60
    end
    local Sum = Core.Summary(Dash)
    Check("summary: a dash's fast time", math.abs(Sum.fast - 0.2) < 0.02, Sum.fast)
    Check("summary: a dash's distance", math.abs(Sum.fastUnits - 600) < 60, Sum.fastUnits)
    Check("summary: the peak", Sum.peak == 3000 and Sum.rise == 0 and Sum.n == 41)
    local Jump = {}
    for i = 0, 60 do
        local T = i / 60
        Jump[#Jump + 1] = { t = T, x = 0, y = 0, z = 100 + math.max(0, 1668.5 * T - 0.5 * 3234 * T * T), vx = 0, vy = 600 }
    end
    Sum = Core.Summary(Jump)
    Check("summary: a jump's rise", math.abs(Sum.rise - 430) < 5 and math.abs(Sum.riseAt - 0.52) < 0.03, Sum.rise .. " at " .. Sum.riseAt)
    Check("summary: nothing fast in a jump at 600", Sum.fast == 0 and Sum.peak == 600)
    Check("summary text", Has(Core.SummaryText(Sum), "rose 430 u"), Core.SummaryText(Sum))
    Check("summary of nothing", Core.Summary({}).n == 0 and Has(Core.SummaryText(Core.Summary({})), "no samples"))
    local Fast = Core.Summary({ { t = 0, x = 0, y = 0, z = 0, vx = 3000, vy = 0 }, { t = 0.5, x = 1500, y = 0, z = 0, vx = 3000, vy = 0 } })
    Check("summary: fast to the end of the window", Fast.fast == 0.5 and Fast.fastUnits == 1500)
end

local CorePassed, CoreFailed = Passed, Failed

-- Part 2: main.lua in a simulated game ----------------------------------------------------------------

local FRAME = 1 / 60
-- The start of the engine tick after the one T falls in, and the first tick start at or after T.
local function NextFrame(T) return (math.floor(T / FRAME + 1e-9) + 1) * FRAME end
local function FrameAt(T) return math.ceil(T / FRAME - 1e-9) * FRAME end

local Mode = { reverse = false, handle = "both", settings = nil }

-- UE4SS 4.0.0's game-thread timers, by engine ticks. With Mode.reverse, delayed tasks due in one tick run
-- last-queued first, so the mod's order can't come from UE4SS's.
EGameThreadMethod = { ProcessEvent = 0, EngineTick = 1 }
local FakeExecute = ExecuteInGameThread
function ExecuteInGameThread(F, Method)
    if Method == EGameThreadMethod.EngineTick then
        table.insert(Fake.queue, { at = NextFrame(Fake.now), f = F })
    else
        FakeExecute(F)
    end
end
function ExecuteInGameThreadAfterFrames(Frames, F)
    table.insert(Fake.queue, { at = NextFrame(Fake.now) + (Frames - 1) * FRAME, f = F })
end
local Queued = 0
function ExecuteInGameThreadWithDelay(Ms, F)
    Queued = Queued + 1
    local At = FrameAt(Fake.now + Ms / 1000)
    if Mode.reverse then At = At - Queued * 1e-9 end
    table.insert(Fake.queue, { at = At, f = F })
end

local KEYS = { XBUTTON_ONE = 5, XBUTTON_TWO = 6, F10 = 0x79 }
Key = setmetatable({}, { __index = function(_, Name) return KEYS[Name] end })

-- settings.lua as a test wants it, read instead of the file when Mode.settings is set.
local RealLoadfile = loadfile
function loadfile(Path, ...)
    if Mode.settings ~= nil and tostring(Path):match("[/\\]DMJKey[/\\]settings%.lua$") then
        local Value = Mode.settings
        return function() return Value end
    end
    return RealLoadfile(Path, ...)
end

-- The world the key reads, and what it changes.
local W = {}
local function World()
    W = { authority = true, flags = 0, paused = false, stackPaused = false, loading = false, top = nil, moveIgnored = false,
        biome = 1, challenge = false, online = false, x = 0, y = 0, z = 0, vx = 0, vz = 0, located = true }
end
World()

local Player = Fake.Class("BP_PlayerCharacter_C", nil, {
    HasAuthority = function() return W.authority end,
    GetControlFlags = function() return W.flags end,
    K2_GetActorLocation = function()
        if not W.located then error("no place") end
        return { X = W.x, Y = W.y, Z = W.z }
    end,
    GetVelocity = function() return { X = W.vx, Y = 0, Z = W.vz } end,
}).Make(nil, "BP_PlayerCharacter_C_0")
local Other = Fake.Class("FirstPersonPlayerCharacter_C").Make(nil, "FirstPersonPlayerCharacter_C_0")
Fake.PC.Pawn = Player
rawget(Fake.PC, "__methods").IsMoveInputIgnored = function() return W.moveIgnored end

local StaticsMethods = rawget(Fake.paths["/Script/Engine.Default__GameplayStatics"], "__methods")
local Social = Fake.Class("TouristSocialManager", nil, { IsConnectedToServers = function() return W.online end }).Make(nil)
local Instance = Fake.Class("BP_TouristGameInstance_C", nil, { GetSocialManager = function() return Social end }).Make(nil)
StaticsMethods.IsGamePaused = function() return W.paused end
StaticsMethods.GetGameInstance = function() return Instance end
local BiomeManager = Fake.Class("BiomeManager", nil, { GetCurrentBiome = function() return W.biome end }).Make(nil)
Fake.paths["/Script/Returnal.Default__TouristHelperLibrary"] = Fake.Class("TouristHelperLibrary", nil, {
    GetBiomeManager = function() return BiomeManager end,
}).Make(nil, "Default__TouristHelperLibrary")
Fake.Class("SocialChallengeManager", nil, { IsChallengeModeActive = function() return W.challenge end }).Make(nil)
local Screens = Fake.Class("TouristScreenManager", nil, {
    IsGamePaused = function() return W.stackPaused end,
    K2_GetTopmostScreen = function() return W.top end,
}).Make(nil, "TouristScreenManager_0")
Fake.paths["/Script/HMQScreen.Default__HMQScreenBlueprintLibrary"] = Fake.Class("HMQScreenBlueprintLibrary", nil, {
    GetScreenManager = function() return Screens end,
    IsLoadingScreenVisible = function() return W.loading end,
}).Make(nil, "Default__HMQScreenBlueprintLibrary")
local PauseMenu = Fake.Class("WBP_PauseMenu_C").Make(nil)
local Tutorial = Fake.Class("WBP_TutorialFrame_C").Make(nil)
Fake.paths["/Script/UMG.Default__WidgetLayoutLibrary"] = Fake.Class("WidgetLayoutLibrary", nil, {
    GetViewportSize = function() return { X = 1920, Y = 1080 } end,
}).Make(nil, "Default__WidgetLayoutLibrary")

local WIDGET_CLASS = "/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C"
local Heading = Fake.Class("WBP_BorderHeadingText_C", WIDGET_CLASS, {
    AddToViewport = function(Self, Z) Self.inViewport, Self.z = true, Z end,
    IsInViewport = function(Self) return Self.inViewport == true end,
    RemoveFromParent = function(Self) Self.inViewport, Self.removed = false, true end,
    SetAlignmentInViewport = function(Self, A) Self.alignment = A end,
    SetPositionInViewport = function(Self, P) Self.position = P end,
    SetVisibility = function(Self, V) Self.visibility = V end,
    SetFontSize = function(Self, N) Self.size = N end,
    SetShadowOffset = function() end,
    SetShadowColorAndOpacity = function() end,
    SetText = function(Self, T) Self.text = T:ToString() end,
})

-- The tags made so far and the one on screen.
local function Tags()
    local Made, Shown = 0, nil
    for _, O in ipairs(Fake.live) do
        if rawget(O, "__classname") == "WBP_BorderHeadingText_C" then
            Made = Made + 1
            if O.inViewport then Shown = O end
        end
    end
    return Made, Shown
end

-- The ability system. Specs[name] is each spec; Calls lists every call the mod made on it, in order.
local Specs, Calls = {}, {}
local SpecStruct = Fake.Class("FGameplayAbilitySpec")
local HandleStruct = Fake.Class("FGameplayAbilitySpecHandle")
local CLASS_OF = { hookshot = "GA_HookShot_C", dash = "GA_Dash_C", melee = "GA_Melee_C", jump = "GA_Jump_C" }
local AbilityClasses = {}
for Name, ClassName in pairs(CLASS_OF) do AbilityClasses[Name] = Fake.Class(ClassName) end
local Model = {}

local function NameOf(Spec)
    for Name, S in pairs(Specs) do
        if S == Spec then return Name end
    end
    return nil
end

-- The spec a handle names. Mode.handle says which forms this UE4SS passes: "both"; "table" (the struct
-- arrives as a handle that names nothing); "struct" (the table arrives as a handle that names nothing);
-- "neither" (the table raises an error, the struct names nothing).
local function SpecOf(Handle)
    local Number = nil
    local Form = rawget(Handle, "__fake") and "struct" or "table"
    if Form == "struct" then
        if Mode.handle == "both" or Mode.handle == "struct" then Number = rawget(Handle, "Handle") end
    else
        if Mode.handle == "neither" then error("a table can't be a FGameplayAbilitySpecHandle here") end
        if Mode.handle == "both" or Mode.handle == "table" then Number = Handle.Handle end
    end
    for _, Spec in pairs(Specs) do
        if Number ~= nil and Spec.Handle.Handle == Number then return Spec, Form end
    end
    return nil, Form
end

local function Log(What, Name, Extra)
    local Entry = { t = Fake.now, what = What, ability = Name }
    for K, V in pairs(Extra or {}) do Entry[K] = V end
    Calls[#Calls + 1] = Entry
end

local Abilities = Fake.Class("TouristAbilitySystemComponent", nil, {
    ServerSetInputPressed = function(_, Handle)
        local Spec, Form = SpecOf(Handle)
        Log("press", NameOf(Spec), { form = Form })
        if not Spec then return end
        Spec.InputPressed = true
        if Spec.ActiveCount > 0 then Log("InputPressed", NameOf(Spec)) end
    end,
    ServerSetInputReleased = function(_, Handle)
        local Spec, Form = SpecOf(Handle)
        Log("release", NameOf(Spec), { form = Form })
        if not Spec then return end
        Spec.InputPressed = false
        if Spec.ActiveCount > 0 then Log("InputReleased", NameOf(Spec)) end
    end,
    TryActivateAbilityByClass = function(_, Class, Remote)
        local Name = nil
        for N, C in pairs(AbilityClasses) do
            if C == Class then Name = N end
        end
        local Spec = Specs[Name]
        Log("start", Name, { flag = Spec and Spec.InputPressed, remote = Remote })
        if not Spec or Spec.ActiveCount > 0 then return false end
        -- A jump is blocked while the dash runs (RE-175); the melee's start cancels the dash, the jump's
        -- the melee (RE-P018). A cancelled dash keeps its speed (RE-175).
        if Name == "jump" and Specs.dash.ActiveCount > 0 then return false end
        if Name == "melee" and Specs.dash.ActiveCount > 0 then Specs.dash.ActiveCount, Model.dash = 0, nil end
        if Name == "jump" and Specs.melee.ActiveCount > 0 then Specs.melee.ActiveCount = 0 end
        Spec.ActiveCount = 1
        if Name == "dash" then Model.dash, W.vx = { from = Fake.now, held = Spec.InputPressed }, 3000 end
        if Name == "melee" then Model.melee = { from = Fake.now } end
        if Name == "jump" then Model.jump, W.vz = { from = Fake.now }, 1668.5 end
        return true
    end,
}).Make(nil, "TouristAbilitySystemComponent_0")
Player.AbilitySystemComponent = Abilities

local function NewSpecs()
    Specs, Model = {}, {}
    local Items = {}
    for i, Name in ipairs({ "hookshot", "dash", "melee", "jump" }) do
        local Handle = HandleStruct.Make(nil)
        Handle.Handle = 40 + i
        local Spec = SpecStruct.Make(nil)
        Spec.Handle, Spec.InputID, Spec.ActiveCount, Spec.InputPressed = Handle, i, 0, false
        Spec.Ability = AbilityClasses[Name].Make(nil, "Default__" .. CLASS_OF[Name])
        Specs[Name] = Spec
        Items[i] = Spec
    end
    Abilities.ActivatableAbilities = { Items = Fake.Array(Items) }
end

-- At every engine tick: the dash ends at 0.195 s, or when let go up to 0.38 s, and slows to 900 (RE-176);
-- a swing ends after 0.3 s; a jump falls at 3.3 times the world's gravity, more when let go early (RE-177).
local function Physics()
    local Dash = Model.dash
    if Dash and Specs.dash.ActiveCount > 0 then
        local Age = Fake.now - Dash.from + 1e-9
        if Age >= 0.38 or (Age >= 0.195 and not (Dash.held and Specs.dash.InputPressed)) then
            Specs.dash.ActiveCount, Model.dash, W.vx = 0, nil, 900
        end
    end
    if Model.melee and Specs.melee.ActiveCount > 0 and Fake.now - Model.melee.from >= 0.3 then Specs.melee.ActiveCount = 0 end
    if Model.jump then
        local Gravity = 3.3 * 980
        if not Specs.jump.InputPressed and W.vz > 0 and Fake.now - Model.jump.from < 0.4 then Gravity = 7.59 * 980 end
        W.vz = W.vz - Gravity * FRAME
        W.z = W.z + W.vz * FRAME
        if W.z <= 0 then
            W.z, W.vz, Model.jump, Specs.jump.ActiveCount = 0, 0, nil, 0
            W.vx = math.min(W.vx, 900)
        end
    end
    W.x = W.x + W.vx * FRAME
    table.insert(Fake.queue, { at = NextFrame(Fake.now), f = Physics })
end
table.insert(Fake.queue, { at = NextFrame(Fake.now), f = Physics })

local function Logged(Part)
    for i = #Fake.log, 1, -1 do
        if Has(Fake.log[i], Part) then return Fake.log[i] end
    end
    return nil
end
local function Run(Text) return table.concat(Fake.Command(Text) or {}, "\n") end
local function PressKey(Code)
    for _, Bind in ipairs(Fake.keybinds) do
        if Bind.key == Code then Bind.handler() end
    end
end
local function Of(What, Name)
    local List = {}
    for _, C in ipairs(Calls) do
        if C.what == What and (Name == nil or C.ability == Name) then List[#List + 1] = C end
    end
    return List
end
local function Order()
    local Parts = {}
    for _, C in ipairs(Calls) do Parts[#Parts + 1] = C.what .. " " .. tostring(C.ability) end
    return table.concat(Parts, ", ")
end
local function AllReleased() return not Specs.dash.InputPressed and not Specs.melee.InputPressed and not Specs.jump.InputPressed end
-- Halfway into a tick, so a key press is taken at the next one.
local function MidFrame() Fake.Run(NextFrame(Fake.now) - Fake.now + FRAME / 2) end

-- A fresh main.lua: UE4SS's frame-based delays or not, and a clean world.
local function Reset(Opts)
    Opts = Opts or {}
    Mode.reverse, Mode.handle, Mode.settings = Opts.reverse == true, Opts.handle or "both", Opts.settings
    EngineTickAvailable = Opts.frames ~= false
    local Kept = {}
    for _, T in ipairs(Fake.queue) do
        if T.f == Physics then Kept[#Kept + 1] = T end
    end
    Fake.queue, Fake.commands, Fake.keybinds, Fake.log = Kept, {}, {}, {}
    for _, O in ipairs(Fake.live) do
        if rawget(O, "__classname") == "WBP_BorderHeadingText_C" then O.inViewport = false end
    end
    Fake.paths[WIDGET_CLASS] = Heading
    Fake.PC.Pawn = Player
    World()
    NewSpecs()
    Calls = {}
    dofile("/repo/DMJKey/Scripts/main.lua")
    MidFrame()
end

-- Loading, and off by default.
Reset()
Check("main.lua registers dmj", Fake.commands.dmj ~= nil)
Check("main.lua binds XBUTTON_ONE", #Fake.keybinds == 1 and Fake.keybinds[1].key == 5)
Check("loaded: says off", Has(Logged("loaded"), "off until 'dmj on'") and Has(Logged("loaded"), "by engine ticks"), Logged("loaded"))
PressKey(5)
Fake.Run(1)
Check("off: the key presses nothing", #Calls == 0, Order())
Check("off: said once", Has(Logged("key: off"), "said once"))
Check("off: no tag", select(2, Tags()) == nil)
Check("status: off", Has(Run("dmj"), "untested in game: off"))

-- On: the tag.
local Out = Run("dmj on")
local _, Shown = Tags()
Check("on: said", Has(Out, "on: the key XBUTTON_ONE does dash, melee, jump") and Has(Out, "the tag is on screen"), Out)
Check("on: the tag shows the version", Shown ~= nil and Shown.text == "DMJKey " .. Core.VERSION, Shown and Shown.text)
Check("on: the tag at the top, centred", Shown and Shown.position.X == 960 and Shown.position.Y == 16 and Shown.alignment.X == 0.5)
Check("on: the tag takes no input, small, above the screens", Shown and Shown.visibility == 3 and Shown.size == 12 and Shown.z == 1000)
Check("status: a press would go ahead", Has(Run("dmj"), "now: a press would go ahead"), Run("dmj"))
Check("status: the specs", Has(Run("dmj"), "spec dash: GA_Dash_C, handle 42, input 2, active 0, pressed false"), Run("dmj"))

-- One press of the key, by engine ticks, with the macro's timing.
MidFrame()
local Pressed = Fake.now
PressKey(5)
local First = NextFrame(Pressed)
Fake.Run(2)
local function Tick(C) return C and math.floor((C.t - First) / FRAME + 0.5) or -1 end
Check("key: the six calls and three starts in order", Order() == "press dash, start dash, press melee, start melee, press jump, start jump, "
    .. "release melee, release dash, release jump, InputReleased jump", Order())
Check("key: the dash at the next tick", Tick(Of("press", "dash")[1]) == 0 and math.abs(Of("press", "dash")[1].t - First) < 1e-9)
Check("key: the melee one tick later (10 ms)", Tick(Of("press", "melee")[1]) == 1)
Check("key: the jump two ticks later (20 ms)", Tick(Of("press", "jump")[1]) == 2)
Check("key: the melee let go at tick 2 (30 ms), after the jump", Tick(Of("release", "melee")[1]) == 2)
Check("key: the dash let go at tick 3 (40 ms)", Tick(Of("release", "dash")[1]) == 3)
Check("key: the jump let go at tick 33 (540 ms)", Tick(Of("release", "jump")[1]) == 33)
local FlagFirst = true
for _, C in ipairs(Of("start")) do FlagFirst = FlagFirst and C.flag == true and C.remote == true end
Check("key: each start with its flag already set", FlagFirst and #Of("start") == 3)
Check("key: the table form first, and kept", Of("press", "dash")[1].form == "table" and Of("release", "jump")[1].form == "table")
Check("key: everything let go", AllReleased())
Check("key: the steps logged", Has(Logged("key: dash_press +0 ms, tick 0: ok, ServerSetInputPressed (table); TryActivateAbilityByClass true"),
    "jump_release +550 ms, tick 33: ok, ServerSetInputReleased (table)"), Logged("key: dash_press"))
Check("key: the jump wasn't blocked: the melee cancelled the dash", Model.jump ~= nil or W.z > 0 or Has(Logged("measured"), "rose"))
local Measured = Logged("key, measured:")
Check("key: measured", Has(Measured, "peak lateral speed 3000 u/s") and Has(Measured, "rose 4"), Measured)
Check("status: the handle form", Has(Run("dmj"), "a table { Handle = n } works"))
Check("status: the last press", Has(Run("dmj"), "last, key: dash_press +0 ms"))

-- A second press while the steps run, and a press the game thread took up late.
Calls = {}
MidFrame()
PressKey(5)
Fake.Run(0.1)
PressKey(5)
Fake.Run(1)
Check("busy: the second press refused", Has(Logged("key: refused"), "the last press's steps are still running"), Logged("key: refused"))
Check("busy: one press's calls only", #Of("press") == 3 and #Of("release") == 3, Order())
Calls = {}
PressKey(5)
Fake.now = Fake.now + 0.3
Fake.Run(1)
Check("late: dropped", Has(Logged("key: dropped"), "took it up 0.3") and #Calls == 0, Logged("key: dropped"))

-- Every refusal: nothing is pressed.
local Refusals = {
    { "the game is paused", function() W.paused = true end },
    { "the game is paused", function() W.stackPaused = true end },
    { "the loading screen is up", function() W.loading = true end },
    { "can't tell whether the loading screen is up", function() W.loading = "yes" end },
    { "a game screen is up (WBP_PauseMenu_C)", function() W.top = PauseMenu end },
    { "co-op guest", function() W.authority = false end },
    { "ignores movement input", function() W.moveIgnored = true end },
    { "control flags are 1", function() W.flags = 1 end },
    { "the daily challenge", function() W.challenge = true end },
    { "the Tower while the game is online", function() W.biome, W.online = 13, true end },
    { "the Tower, and can't tell", function() W.biome, W.online = 14, nil end },
    { "no player character", function() Fake.PC.Pawn = nil end },
    { "not the player character", function() Fake.PC.Pawn = Other end },
    { "the tag is not on screen", function() Fake.paths[WIDGET_CLASS] = nil; select(2, Tags()).inViewport = false end },
}
for _, Case in ipairs(Refusals) do
    Reset()
    Run("dmj on")
    Case[2]()
    Fake.log = {}
    PressKey(5)
    Fake.Run(1)
    Check("refused: " .. Case[1], #Calls == 0 and Has(Logged("key: refused"), Case[1]), Logged("key: refused") or Order())
end
for _, Case in ipairs({ { "the tutorial frame", function() W.top = Tutorial end },
    { "the Tower offline", function() W.biome, W.online = 13, false end },
    { "a tag taken off the screen by a load", function() select(2, Tags()).inViewport = false end } }) do
    Reset()
    Run("dmj on")
    Case[2]()
    PressKey(5)
    Fake.Run(1)
    Check("goes ahead: " .. Case[1], #Of("press") == 3 and AllReleased(), Logged("key: refused") or Order())
end
Check("a new tag when the old one left the screen", select(2, Tags()) ~= nil)

-- A pause that comes after the dash: the later presses are skipped, the dash is still let go.
Reset()
Run("dmj on")
PressKey(5)
Fake.Run(NextFrame(Fake.now) - Fake.now + 0.001)
Check("mid-way: the dash pressed", #Of("press", "dash") == 1 and Specs.dash.InputPressed)
W.stackPaused = true
Fake.Run(1)
Check("mid-way: the melee and the jump not pressed", #Of("press") == 1 and #Of("start") == 1, Order())
Check("mid-way: the dash let go", #Of("release", "dash") == 1 and AllReleased(), Order())
Check("mid-way: logged", Has(Logged("key:"), "melee_press +17 ms, tick 1: skipped, the game is paused") and Has(Logged("key:"),
    "melee_release +33 ms, tick 2: skipped, not pressed"), Logged("key:"))

-- The player character gone in the middle (a death): no error, nothing more called.
Reset()
Run("dmj on")
PressKey(5)
Fake.Run(NextFrame(Fake.now) - Fake.now + 0.001)
rawset(Abilities, "__alive", false)
Fake.Run(1)
rawset(Abilities, "__alive", nil)
Check("gone: only the dash's press", Order() == "press dash, start dash", Order())
Check("gone: logged", Has(Logged("key:"), "dash_release +50 ms, tick 3: skipped, the ability system is gone"), Logged("key:"))
Check("gone: no task error", Logged("TASK ERROR") == nil, Logged("TASK ERROR"))

-- Without frame-based delays, with UE4SS running tasks due in one tick last-queued first, and a UE4SS that
-- passes only the struct: still dash, melee, jump in order, and the struct kept once the table didn't take.
Reset({ frames = false, reverse = true, handle = "struct" })
Check("ms: loaded says milliseconds", Has(Logged("loaded"), "by milliseconds"), Logged("loaded"))
Run("dmj on")
PressKey(5)
Fake.Run(2)
Check("ms: the order kept", Order() == "press nil, press dash, start dash, press melee, start melee, press jump, start jump, "
    .. "release melee, release dash, release jump, InputReleased jump", Order())
Check("ms: the table tried first, then the struct", Of("press", nil)[1].form == "table" and Of("press", nil)[1].ability == nil
    and Of("press", "dash")[1].form == "struct")
Check("ms: the struct kept", Of("press", "melee")[1].form == "struct" and #Of("press") == 4)
Check("ms: each start with its flag", #Of("start") == 3 and Of("start")[1].flag and Of("start")[2].flag and Of("start")[3].flag)
Check("ms: all let go", AllReleased())
Check("ms: logged", Has(Logged("key:"), "dash_press +0 ms: ok, ServerSetInputPressed (struct)"), Logged("key:"))
Check("status: the struct form", Has(Run("dmj"), "the spec's own Handle struct works"))

-- A UE4SS that takes neither form: the dash is not pressed or started, and nothing after it.
Reset({ handle = "neither" })
Run("dmj on")
PressKey(5)
Fake.Run(1)
Check("neither: no start", #Of("start") == 0 and Specs.dash.InputPressed == false, Order())
Check("neither: logged", Has(Logged("key:"), "dash_press +0 ms, tick 0: FAILED, ServerSetInputPressed didn't take (table:")
    and Has(Logged("key:"), "struct: InputPressed still false") and Has(Logged("key:"), "jump_press +33 ms, tick 2: skipped, dash was not pressed"),
    Logged("key:"))

-- A handle whose number can't be read: the table form is not sent (it would arrive as handle 0), and the
-- struct form is used.
Reset()
Run("dmj on")
Specs.dash.Handle.Handle = "unreadable"
PressKey(5)
Fake.Run(1)
Check("no number: the table form not sent", Of("press", "dash")[1] and Of("press", "dash")[1].form == "struct"
    and #Of("press") == 3, Order())
Check("no number: the dash still pressed and started", #Of("start", "dash") == 1 and Of("start", "dash")[1].flag == true, Order())
Check("no number: logged", Has(Logged("key:"), "dash_press +0 ms, tick 0: ok, ServerSetInputPressed (struct)"), Logged("key:"))

-- A running ability gets the press from the engine, not a second start.
Reset()
Run("dmj on")
Specs.melee.ActiveCount = 1
PressKey(5)
Fake.Run(1)
Check("running: the melee's InputPressed, no start", #Of("InputPressed", "melee") == 1 and #Of("start", "melee") == 0, Order())
Check("running: logged", Has(Logged("key:"), "it runs, so the engine gave it the press"), Logged("key:"))

-- The test commands.
Reset()
Out = Run("dmj dash")
Check("dash test: refused while off", Has(Out, "the key is off"), Out)
Run("dmj on")
Out = Run("dmj dash 300")
Check("dash test: queued", Has(Out, "dash, released after 300 ms"), Out)
local DashFrom = NextFrame(Fake.now)
Fake.Run(2)
Check("dash test: press and release", Order() == "press dash, start dash, release dash, InputReleased dash" or
    Order() == "press dash, start dash, release dash", Order())
Check("dash test: let go at the first tick after 300 ms", math.abs(Of("release", "dash")[1].t - FrameAt(DashFrom + 0.3)) < 1e-6)
local Held = Logged("dash test, held 300 ms, measured:")
Check("dash test: a held dash measured", Has(Held, "peak lateral speed 3000"), Held)
Calls = {}
Run("dmj dash")
Fake.Run(2)
local Tap = Logged("dash test, held 0 ms, measured:")
Check("dash test: a tap pressed and let go in one tick", #Of("press") == 1 and #Of("release") == 1 and Of("press")[1].t == Of("release")[1].t)
local function FastTime(Line) return tonumber(tostring(Line):match("for ([%d%.]+) s")) end
Check("dash test: the held dash lasts longer than the tap", (FastTime(Held) or 0) > (FastTime(Tap) or 1) + 0.05,
    tostring(FastTime(Held)) .. " against " .. tostring(FastTime(Tap)))
Calls = {}
Run("dmj jump")
Fake.Run(2)
local function Rose(Line) return tonumber(tostring(Line):match("rose ([%d%.]+) u")) end
local TapJump = Logged("jump test, held 0 ms, measured:")
Run("dmj jump 500")
Fake.Run(2.5)
local FullJump = Logged("jump test, held 500 ms, measured:")
Check("jump test: a tap rises less than a held jump", (Rose(TapJump) or 1e9) < (Rose(FullJump) or 0), tostring(TapJump) .. " | " .. tostring(FullJump))
Check("dash test: a bad time", Has(Run("dmj dash 2001"), "ms is a whole number from 0 to 2000"))
Out = Run("dmj measure 500")
Fake.Run(1)
Check("measure: queued and logged", Has(Out, "measuring your movement for 500 ms") and Has(Logged("measure, measured:"), "samples"),
    Logged("measure, measured:"))
Check("an unknown word: the usage", Has(Run("dmj fly"), "usage: dmj"))

-- Off: the tag goes and the key presses nothing.
Calls = {}
Out = Run("dmj off")
Check("off: said", Has(Out, "off: the key presses nothing"), Out)
Check("off: the tag gone", select(2, Tags()) == nil)
PressKey(5)
Fake.Run(1)
Check("off: nothing pressed", #Calls == 0, Order())

-- settings.lua: start_on, custom timing (all at once: one tick, in order), the tag's place, a key swap on
-- reload, and a key name UE4SS doesn't have.
Reset({ settings = { start_on = true, tag = "bottom-left", timing = { dash_press = 0, melee_press = 0, jump_press = 0,
    melee_release = 0, dash_release = 0, jump_release = 0 } } })
Check("start_on: on at load", Has(Logged("loaded"), "on (settings.lua or mods-settings.lua start_on)"), Logged("loaded"))
Fake.Run(0.1)
_, Shown = Tags()
Check("start_on: the tag up without a command", Shown ~= nil and Shown.text == "DMJKey " .. Core.VERSION .. ", custom timing", Shown and Shown.text)
Check("the tag bottom-left", Shown and Shown.position.X == 16 and Shown.position.Y == 1064 and Shown.alignment.X == 0 and Shown.alignment.Y == 1)
PressKey(5)
Fake.Run(1)
local OneTick = true
for _, C in ipairs(Calls) do OneTick = OneTick and math.abs(C.t - Calls[1].t) < 1e-9 end
Check("all at 0: one tick, in order", OneTick and Order() == "press dash, start dash, press melee, start melee, press jump, start jump, "
    .. "release melee, release dash, release jump, InputReleased jump", Order())
Mode.settings = { key = "F10", timing = { jump_press = 900 } }
Out = Run("dmj reload")
Check("reload: the warning", Has(Out, "jump_release (540) comes before timing.jump_press (900)"), Out)
Check("reload: F10 bound", Has(Out, "key F10") and #Fake.keybinds == 2 and Fake.keybinds[2].key == 0x79, Out)
Calls = {}
PressKey(5)
Fake.Run(1)
Check("reload: the old key does nothing", #Calls == 0, Order())
PressKey(0x79)
Fake.Run(1)
Check("reload: the new key works", #Of("press") == 3, Order())
_, Shown = Tags()
Check("reload: the tag back at the top, the macro's timing", Shown and Shown.position.Y == 16 and Shown.text == "DMJKey " .. Core.VERSION,
    Shown and Shown.text)
Reset({ settings = { key = "NOPE" } })
Check("an unknown key name: said, nothing bound", Has(Logged("settings.lua or mods-settings.lua: key"), "\"NOPE\" is not one of UE4SS's key names")
    and #Fake.keybinds == 0, Logged("settings.lua"))
Check("an unknown key name: in the status", Has(Run("dmj"), "\"NOPE\", not a key name: none bound"))

Fake.print(string.format("dmj-tests: core %d passed, %d failed; main.lua %d passed, %d failed", CorePassed, CoreFailed,
    Passed - CorePassed, Failed - CoreFailed))
os.exit(Failed == 0 and 0 or 1)
