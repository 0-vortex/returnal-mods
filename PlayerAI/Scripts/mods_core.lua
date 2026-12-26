-- Our mods' shared foundation (DESIGN-mods-core.md): output, the player, the daily challenge check, the game
-- thread, features that register only while they are on, console commands and keys, the start line and status.
-- Copy this file unchanged into a mod's Scripts folder; change it only here (common/mods_core.lua).
-- tools/check_mods_switch.py compares the copies.
--
-- In a mod's main.lua, after the mods.txt check line (common/mods_switch.lua):
--   local M = require("mods_core").Mod("<Mod>", "<version>", { changesGame = true })
--   ... its features, commands and keys ...
--   M.Started()
--
-- Plain Lua and UE4SS calls: no game knowledge beyond the player and the challenge check, and no settings
-- (mods_switch.lua reads them). Every call into the game or into the mod runs in pcall, and nothing here raises
-- an error. Each UE4SS function is read when it is needed, so one this UE4SS lacks is nil: what needs it is
-- counted as not registered, and said once in the log. The game's classes may not exist yet when UE4SS starts
-- mods (TheiaFight's and CutRooms' notes), so a hook that doesn't register at load is tried again at the game's
-- first tick, and after that at each pawn restart (ClientRestart) until it is in.

local Core = {}

-- The game's two answers to "is a daily challenge on?", and the start of one, as SpeedrunKit asks them (RE-076).
local STATICS_CDO = "/Script/Returnal.Default__TouristGameplayStatics"
local CHALLENGE_MANAGER = "SocialChallengeManager"
local CHALLENGE_START = "/Script/Returnal.SocialChallengeManager:StartChallenge"
-- A pawn's restart, where what isn't registered yet is tried again, as TheiaFight, CutRooms and SpeedrunKit do.
local CLIENT_RESTART = "/Script/Engine.PlayerController:ClientRestart"
-- A status prints the live state in at most this many lines (DESIGN-mods-core.md, goal 3).
local STATUS_LINES = 8

-- Any value as text; "?" when tostring fails.
local function Str(Value)
    local Ok, Text = pcall(tostring, Value)
    return Ok and Text or "?"
end

-- A delay as UE4SS takes one: whole milliseconds, 0 or more.
local function Whole(Ms)
    local N = type(Ms) == "number" and Ms or 0
    if N ~= N or N < 0 then N = 0 end
    return math.floor(N)
end

-- Where a function was written (its file and line), so that its failures are said once per place.
local function Site(Fn)
    local Ok, Where = pcall(function()
        local Info = debug.getinfo(Fn, "S")
        return Info.short_src .. ":" .. Info.linedefined
    end)
    return Ok and Where or "?"
end

-- The words typed after a console command's name: UE4SS's Parameters when it has any, else the command's line
-- without its first word.
local function Words(FullCommand, Parameters)
    local List = {}
    if type(Parameters) == "table" and #Parameters > 0 then
        for _, Word in ipairs(Parameters) do List[#List + 1] = Str(Word) end
    elseif type(FullCommand) == "string" then
        for Word in FullCommand:gmatch("%S+") do List[#List + 1] = Word end
        table.remove(List, 1)
    end
    return List
end

-- Core.ScoredFrom(Mode, Active, Started) -> boolean: whether a daily challenge may be on. Mode is the statics'
-- IsChallengeMode and Active the challenge manager's IsChallengeModeActive, each true, false, or nil when it
-- can't be asked; Started is whether a challenge was started this session. It is false ("no challenge") only
-- when both answers are false and none was started: anything else, one unreadable answer included, is true.
function Core.ScoredFrom(Mode, Active, Started)
    return not (Mode == false and Active == false and Started ~= true)
end

-- Core.Mod(Tag, Version, Options) -> M, once per mod. Tag is the mod's name: its lines start "[<Tag>] ".
-- Options:
--   changesGame = true  the mod changes the game: the hook that remembers a daily challenge started this
--                       session (StartChallenge, M.Scored's latch) is wanted from load, so it counts from the
--                       start.
--   env = { ... }       for tests: the UE4SS functions the core would take from the globals (RegisterHook,
--                       UnregisterHook, NotifyOnNewObject, RegisterKeyBind, RegisterConsoleCommandHandler,
--                       ExecuteInGameThreadWithDelay, ExecuteWithDelay, ExecuteInGameThread, StaticFindObject,
--                       FindFirstOf, FindAllOf, print), and Key, ModifierKey and UEHelpers, are read from it
--                       instead. One it doesn't have is nil. env.Valid(O), when given, says whether a test's
--                       object is live.
function Core.Mod(Tag, Version, Options)
    local Opts = type(Options) == "table" and Options or {}
    local Env = type(Opts.env) == "table" and Opts.env or nil
    local Prefix = "[" .. Str(Tag) .. "] "
    local Ver = Str(Version)
    local M = {}
    -- What is registered now; the features; every hook of the mod (the latch, State.latch below, and the
    -- features'), and the core's own restart retry (State.restart); the places already said, and a count that
    -- names new ones; whether the latch saw a start; whether the game's first tick has come, and whether the
    -- start line waits for it; how many of the core's hook callbacks run now, and the hooks whose removal waits
    -- for them; and what is kept while valid.
    local State = { hooks = 0, watchers = 0, keys = 0, commands = 0, timers = 0, features = {}, all = {},
        latch = nil, restart = nil, said = {}, places = 0, started = false, ticked = false, starting = false,
        calling = 0, held = {}, helpers = nil, controller = nil, statics = nil, manager = nil }

    -- A UE4SS function or table, read when it is needed.
    local function Api(Name)
        if Env then return Env[Name] end
        return _G[Name]
    end

    -- M.Out(Ar, Text): one line, "[<Tag>] <Text>", to UE4SS.log, and to the console when Ar (a console
    -- command's output device) is given.
    function M.Out(Ar, Text)
        local Line = Prefix .. Str(Text)
        pcall(Api("print"), Line .. "\n")
        if Ar ~= nil then pcall(function() Ar:Log(Line) end) end
    end

    -- Text to the log the first time Place has something to say; later ones from the same place are left out.
    local function Say(Place, Text)
        if State.said[Place] then return end
        State.said[Place] = true
        M.Out(nil, Text .. " (said once)")
    end

    -- A place of its own, "<Kind> <n>", for what one hook or watcher says once, so that two of them on one
    -- function or class each say their own.
    local function NewPlace(Kind)
        State.places = State.places + 1
        return Kind .. " " .. State.places
    end

    -- M.Valid(O): whether O is a live game object. In tests, env.Valid decides, so a test's objects can be tables.
    function M.Valid(O)
        local TestValid = Env and Env.Valid
        if TestValid ~= nil then
            local Ok, Live = pcall(TestValid, O)
            return Ok and Live == true
        end
        if type(O) ~= "userdata" then return false end
        local Ok, Live = pcall(function() return O:IsValid() end)
        return Ok and Live == true
    end

    -- M.Name(O): O's full name, or "?".
    function M.Name(O)
        local Ok, Name = pcall(function() return O:GetFullName() end)
        return Ok and type(Name) == "string" and Name or "?"
    end

    -- UE4SS's UEHelpers module, or nil.
    local function Helpers()
        if State.helpers == nil then
            State.helpers = false
            if Env then
                if type(Env.UEHelpers) == "table" then State.helpers = Env.UEHelpers end
            else
                local Ok, Module = pcall(require, "UEHelpers")
                if Ok and type(Module) == "table" then State.helpers = Module end
            end
        end
        return State.helpers or nil
    end

    -- M.Player() -> Controller, Pawn: the local player's controller and its pawn, each nil when there is none.
    -- UEHelpers' controller when it is valid, else the first valid PlayerController that isn't another player's;
    -- kept while valid, since both ways look through the game's objects. While there is none, each call looks
    -- again, so it is asked when something happens, not on a timer.
    function M.Player()
        if not M.Valid(State.controller) then
            local Found = nil
            local UEH = Helpers()
            if UEH then pcall(function() Found = UEH.GetPlayerController() end) end
            if not M.Valid(Found) then
                Found = nil
                local Ok, List = pcall(Api("FindAllOf"), "PlayerController")
                if Ok and type(List) == "table" then
                    for _, PC in ipairs(List) do
                        if M.Valid(PC) then
                            local Asked, IsLocal = pcall(function() return PC:IsLocalController() end)
                            if not Asked or IsLocal ~= false then
                                Found = PC
                                break
                            end
                        end
                    end
                end
            end
            State.controller = Found
        end
        local Controller = State.controller
        if not Controller then return nil, nil end
        local Pawn = nil
        pcall(function() Pawn = Controller.Pawn end)
        return Controller, M.Valid(Pawn) and Pawn or nil
    end

    -- The statics' IsChallengeMode(WorldContext): true, false, or nil when it can't be asked, a WorldContext
    -- that isn't a live object included. SpeedrunKit's InChallenge; the statics object is kept while valid.
    local function InChallenge(WorldContext)
        if not M.Valid(State.statics) then
            local Found = nil
            pcall(function() Found = Api("StaticFindObject")(STATICS_CDO) end)
            State.statics = M.Valid(Found) and Found or nil
        end
        local Statics, Result = State.statics, nil
        if not Statics or not M.Valid(WorldContext) then return nil end
        local Ok = pcall(function() Result = Statics:IsChallengeMode(WorldContext) end)
        if not Ok or type(Result) ~= "boolean" then return nil end
        return Result
    end

    -- The challenge manager's IsChallengeModeActive(), which also covers a start in progress: true, false, or
    -- nil when it can't be asked. SpeedrunKit's ChallengeActive; the manager always exists, so it is kept.
    local function ChallengeActive()
        if not M.Valid(State.manager) then
            local Found = nil
            pcall(function() Found = Api("FindFirstOf")(CHALLENGE_MANAGER) end)
            State.manager = M.Valid(Found) and Found or nil
        end
        local Manager = State.manager
        if not Manager then return nil end
        local Ok, Result = pcall(function() return Manager:IsChallengeModeActive() end)
        if not Ok or type(Result) ~= "boolean" then return nil end
        return Result
    end

    -- What a mod's function returned, or nothing after it failed, which Place says once.
    local function Returned(Place, What, Ok, ...)
        if Ok then return ... end
        Say(Place, What .. ": " .. Str((...)))
    end

    -- Fn on the game thread after Ms milliseconds: ExecuteInGameThreadWithDelay, or else ExecuteWithDelay, whose
    -- callback runs off the game thread and only hands Fn over (ExecuteInGameThread). false when neither works.
    local function Schedule(Ms, Fn)
        if pcall(Api("ExecuteInGameThreadWithDelay"), Ms, Fn) then return true end
        return (pcall(Api("ExecuteWithDelay"), Ms, function()
            local Ok, Err = pcall(Api("ExecuteInGameThread"), Fn)
            if not Ok then Say("game thread", "ExecuteInGameThread failed: " .. Str(Err)) end
        end))
    end

    -- A hook of the mod: Path, its Pre and Post, and its Feature (nil for the latch), with its own place.
    local function NewHook(Path, Pre, Post, Feature)
        local H = { path = Str(Path), pre = Pre, post = Post, feature = Feature, place = NewPlace("hook"),
            gen = 0, registered = false, wanted = false }
        State.all[#State.all + 1] = H
        return H
    end

    -- Whether hook H of the mod is due, so it should be registered: a feature's while the feature is on, the
    -- latch once it is wanted.
    local function Due(H)
        if H.feature then return H.feature.on end
        return H.wanted
    end

    -- How many of the mod's hooks are due and not registered.
    local function Missing()
        local N = 0
        for _, H in ipairs(State.all) do
            if Due(H) and not H.registered then N = N + 1 end
        end
        return N
    end

    -- Whether hook H should be registered now: one of the mod's while it is due, the core's restart retry while
    -- one of the mod's is missing.
    local function Needed(H)
        if H.retry then return Missing() > 0 end
        return Due(H)
    end

    -- A hook's callback has returned: one fewer of them runs, and what the mod's function returned is passed on.
    local function Leave(Place, What, ...)
        State.calling = State.calling - 1
        return Returned(Place, What, ...)
    end

    -- Registers hook H unless it is registered: RegisterHook with wrappers around its Pre and Post, which call
    -- them, in pcall, only while this registration is H's live one and H is needed; while one runs, removals
    -- wait (Disarm). The ids RegisterHook gives are kept for UnregisterHook. Before the game's first tick a
    -- failure goes unsaid, since the game's classes may not exist yet and the first tick tries again; after it,
    -- a failure is said once, and so is the success that follows it.
    local function Arm(H)
        if H.registered then return end
        H.gen = H.gen + 1
        local Gen = H.gen
        local What = "hook " .. H.path
        local function Live() return H.registered and H.gen == Gen and Needed(H) end
        local function Wrap(Fn, Where)
            return function(...)
                if not Live() then return end
                State.calling = State.calling + 1
                return Leave(Where, What, pcall(Fn, ...))
            end
        end
        local Pre = type(H.pre) == "function" and Wrap(H.pre, H.place .. " before") or function() end
        local Post = type(H.post) == "function" and Wrap(H.post, H.place .. " after") or nil
        local Register = Api("RegisterHook")
        local Ok, PreId, PostId
        if Post then
            Ok, PreId, PostId = pcall(Register, H.path, Pre, Post)
        else
            Ok, PreId, PostId = pcall(Register, H.path, Pre)
        end
        if not Ok then
            if State.ticked and not State.said[H.place .. " register"] then
                H.late = true
                Say(H.place .. " register", What .. " could not be registered: " .. Str(PreId))
            end
            return
        end
        H.registered, H.preId, H.postId = true, PreId, PostId
        if not H.retry then State.hooks = State.hooks + 1 end
        if H.late then
            H.late = false
            M.Out(nil, What .. " registered on a later try")
        end
    end

    local Release
    -- Release, on the game thread a tick later. When it can't be put there, the held hooks stay registered and
    -- do nothing while they aren't needed, which is said once.
    local function ReleaseLater()
        if Schedule(0, Release) then return end
        for _, H in ipairs(State.held) do H.held = false end
        State.held = {}
        Say("release", "hooks stay registered, doing nothing while they aren't needed: their removal could not"
            .. " be put on the game thread")
    end

    -- Holds back hook H's removal while one of the core's hook callbacks runs, since UE4SS may be going through
    -- the callbacks of that very function: Release removes it a tick later.
    local function Hold(H)
        if H.held then return end
        H.held = true
        State.held[#State.held + 1] = H
        if #State.held == 1 then ReleaseLater() end
    end

    -- Removes hook H with UnregisterHook(Path, PreId, PostId), or holds the removal back while one of the core's
    -- hook callbacks runs. Without UnregisterHook, or when it fails, H stays registered and its wrappers do
    -- nothing while it isn't needed.
    local function Disarm(H)
        if not H.registered then return end
        if State.calling > 0 then return Hold(H) end
        local Ok, Err = pcall(Api("UnregisterHook"), H.path, H.preId, H.postId)
        if Ok then
            H.registered, H.preId, H.postId = false, nil, nil
            if not H.retry then State.hooks = State.hooks - 1 end
        else
            Say(H.place .. " unhook", "hook " .. H.path .. " stays registered, doing nothing while "
                .. (H.feature and (H.feature.name .. " is off") or "it isn't needed") .. ": " .. Str(Err))
        end
    end

    -- The held removals, a tick after they were asked for: each hook that still isn't needed is removed. If one of
    -- the core's hook callbacks runs even then, they wait another tick.
    Release = function()
        if State.calling > 0 then return ReleaseLater() end
        local Held = State.held
        State.held = {}
        for _, H in ipairs(Held) do
            H.held = false
            if not Needed(H) then Disarm(H) end
        end
    end

    -- Registers watcher W (NotifyOnNewObject) unless it is registered. UE4SS can't remove one, so its wrapper
    -- calls W's function, in pcall, only while W's feature is on. A failure is said once.
    local function Watch(W)
        if W.registered then return end
        local What = "watch " .. W.class
        local Ok, Err = pcall(Api("NotifyOnNewObject"), W.class, function(...)
            if W.feature.on then Returned(W.place, What, pcall(W.fn, ...)) end
        end)
        if not Ok then
            Say(W.place .. " register", What .. " could not be registered: " .. Str(Err))
            return
        end
        W.registered = true
        State.watchers = State.watchers + 1
    end

    -- The latch: the hook that remembers a daily challenge started this session, which then counts as on until
    -- the game is restarted. It is wanted from load when the mod changes the game, and from M.Scored's first call.
    State.latch = NewHook(CHALLENGE_START, function()
        if State.started then return end
        State.started = true
        M.Out(nil, "a daily challenge starts: it counts as on until the game is restarted")
    end)

    -- After the game's first tick: the restart retry is registered while one of the mod's hooks is missing, and
    -- removed once none is.
    local function Settle()
        if not State.ticked then return end
        if Missing() > 0 then Arm(State.restart) else Disarm(State.restart) end
    end

    -- Registers each of the mod's hooks that is due and isn't in, then settles the restart retry.
    local function Retry()
        for _, H in ipairs(State.all) do
            if Due(H) then Arm(H) end
        end
        Settle()
    end

    -- The core's own hook on each pawn restart, while one of the mod's hooks is missing: it tries them again. It
    -- is not counted among the mod's hooks.
    State.restart = { path = CLIENT_RESTART, pre = Retry, place = "hook restart", retry = true, gen = 0,
        registered = false }

    -- M.Scored(WorldContext) -> boolean: whether a daily challenge may be on (Core.ScoredFrom), with the
    -- statics asked for WorldContext, by default the player's controller. It needs the latch: when the latch
    -- isn't in, it is registered again, and while it can't be, a challenge counts as on. A mod that changes the
    -- game asks before it acts, and refuses on true.
    function M.Scored(WorldContext)
        State.latch.wanted = true
        Arm(State.latch)
        Settle()
        if not State.latch.registered then return true end
        if WorldContext == nil then WorldContext = M.Player() end
        return Core.ScoredFrom(InChallenge(WorldContext), ChallengeActive(), State.started)
    end

    -- Timer T marked running or not, with the count of running timers.
    local function Running(T, On)
        if T.running == On then return end
        T.running = On
        State.timers = State.timers + (On and 1 or -1)
    end

    -- A timer: Fn every Ms milliseconds on the game thread while it runs.
    local function Timer(Ms, Fn, What)
        return { ms = Whole(Ms), fn = Fn, what = What, place = "timer " .. Site(Fn), gen = 0, running = false }
    end

    -- Starts timer T unless it runs: T's function, in pcall, every T.ms milliseconds, rescheduled after each run,
    -- until it is stopped or the function returns true. Each start begins a new chain: a chain left from before
    -- a stop ends at its next run, so a timer started again never runs twice over.
    local function Start(T)
        if T.running then return end
        T.gen = T.gen + 1
        local Gen = T.gen
        local Tick
        local function Again()
            if Schedule(T.ms, Tick) then return end
            Running(T, false)
            Say(T.place .. " schedule", T.what .. " stopped: it could not be put on the game thread")
        end
        Tick = function()
            if not T.running or T.gen ~= Gen then return end
            local Ok, Done = pcall(T.fn)
            if not Ok then Say(T.place, T.what .. ": " .. Str(Done)) end
            if not T.running or T.gen ~= Gen then return end
            if Ok and Done == true then
                Running(T, false)
                return
            end
            Again()
        end
        Running(T, true)
        Again()
    end

    local function Stop(T)
        Running(T, false)
    end

    -- M.Later(Ms, Fn): Fn once, on the game thread, after Ms milliseconds. A failure is said once, not raised.
    function M.Later(Ms, Fn)
        local function Run()
            local Ok, Err = pcall(Fn)
            if not Ok then Say("later " .. Site(Fn), "later: " .. Str(Err)) end
        end
        if not Schedule(Whole(Ms), Run) then
            Say("later " .. Site(Fn) .. " schedule", "later: it could not be put on the game thread")
        end
    end

    -- M.Each(Ms, Fn) -> Stop: Fn every Ms milliseconds on the game thread, until Stop() or until Fn returns
    -- true. A failure is said once, and the timer goes on.
    function M.Each(Ms, Fn)
        local T = Timer(Ms, Fn, "timer")
        Start(T)
        return function() Stop(T) end
    end

    -- M.Feature(Name, On) -> F: a part of the mod, on when On is true. What it needs is declared on it and
    -- registered only while it is on, at once when it is on already:
    --   F:Hook(Path, Pre, Post) -> F  a hook (RegisterHook), registered when F turns on and removed when it turns
    --                                 off; if it can't be removed, it does nothing while F is off. Turned off
    --                                 inside one of the core's hook callbacks, its own included, it is removed a
    --                                 tick after that callback has returned
    --   F:Watch(Class, Fn) -> F       an object watcher (NotifyOnNewObject), registered the first time F is on
    --                                 and doing nothing while F is off, since UE4SS can't remove one
    --   F:Each(Ms, Fn) -> F           a timer, as M.Each, started when F turns on and stopped when it turns off
    --   F:Set(On)                     turns F on or off while the game runs. On registers and starts whatever
    --                                 of F's isn't yet, so a registration that failed is tried again; while F
    --                                 is on, a hook that isn't in is also tried again at each pawn restart
    -- F.on says whether F is on; change it only with F:Set.
    function M.Feature(Name, On)
        local F = { name = Str(Name), on = On == true }
        local Hooks, Watchers, Timers = {}, {}, {}
        State.features[#State.features + 1] = F
        function F.Hook(Self, Path, Pre, Post)
            local H = NewHook(Path, Pre, Post, F)
            Hooks[#Hooks + 1] = H
            if F.on then
                Arm(H)
                Settle()
            end
            return F
        end
        function F.Watch(Self, Class, Fn)
            local W = { class = Str(Class), fn = Fn, feature = F, place = NewPlace("watch"), registered = false }
            Watchers[#Watchers + 1] = W
            if F.on then Watch(W) end
            return F
        end
        function F.Each(Self, Ms, Fn)
            local T = Timer(Ms, Fn, F.name .. " timer")
            Timers[#Timers + 1] = T
            if F.on then Start(T) end
            return F
        end
        function F.Set(Self, Wanted)
            F.on = Wanted == true
            for _, H in ipairs(Hooks) do
                if F.on then Arm(H) else Disarm(H) end
            end
            if F.on then
                for _, W in ipairs(Watchers) do Watch(W) end
            end
            for _, T in ipairs(Timers) do
                if F.on then Start(T) else Stop(T) end
            end
            Settle()
        end
        return F
    end

    -- M.Command(Name, Fn): a console command, registered now. Its handler calls Fn(Ar, Words) in pcall, Words
    -- being the words typed after the name, says a failure on the console, and returns true (handled).
    function M.Command(Name, Fn)
        local Text = Str(Name)
        local Ok, Err = pcall(Api("RegisterConsoleCommandHandler"), Text, function(FullCommand, Parameters, Ar)
            local Fine, Problem = pcall(function() Fn(Ar, Words(FullCommand, Parameters)) end)
            if not Fine then M.Out(Ar, Text .. " failed: " .. Str(Problem)) end
            return true
        end)
        if Ok then
            State.commands = State.commands + 1
        else
            Say("register command " .. Text, "command " .. Text .. " could not be registered: " .. Str(Err))
        end
    end

    -- A name in UE4SS's table Table ("Key" or "ModifierKey"), looked up, or a value from it, as it is: nil when
    -- the name isn't there.
    local function KeyValue(Table, Value)
        if type(Value) ~= "string" then return Value end
        local Found = nil
        pcall(function() Found = Api(Table)[Value] end)
        return Found
    end

    -- M.Key(Key, Fn, Modifiers): a key, registered now: a name in UE4SS's Key table ("F6"), or a value from it.
    -- Modifiers, when given, is a list of names in UE4SS's ModifierKey table ("SHIFT", "CONTROL", "ALT"), or of
    -- values from it, held with the key; without it the key has none. UE4SS calls a key's function off the game
    -- thread, so a press hands Fn to it (ExecuteInGameThread), where Fn runs in pcall; a failure is said in the log.
    function M.Key(Which, Fn, Modifiers)
        local Code = KeyValue("Key", Which)
        local Names, Mods = {}, nil
        for _, Name in ipairs(type(Modifiers) == "table" and Modifiers or { Modifiers or nil }) do
            local Value = KeyValue("ModifierKey", Name)
            if Value == nil then Code = nil end
            Mods = Mods or {}
            Mods[#Mods + 1] = Value
            Names[#Names + 1] = Str(Name)
        end
        Names[#Names + 1] = Str(Which)
        local Label = table.concat(Names, "+")
        if Code == nil then
            Say("register key " .. Label, "key " .. Label .. " is not a key UE4SS knows, so it is not registered")
            return
        end
        local function Press()
            local Fine, Problem = pcall(Fn)
            if not Fine then M.Out(nil, "key " .. Label .. " failed: " .. Str(Problem)) end
        end
        local function Pressed()
            local Hand = Api("ExecuteInGameThread")
            if type(Hand) ~= "function" then return Press() end
            local Handed, Problem = pcall(Hand, Press)
            if not Handed then Say("key " .. Label .. " press", "key " .. Label .. ": ExecuteInGameThread failed: " .. Str(Problem)) end
        end
        local Ok, Err
        if Mods then
            Ok, Err = pcall(Api("RegisterKeyBind"), Code, Mods, Pressed)
        else
            Ok, Err = pcall(Api("RegisterKeyBind"), Code, Pressed)
        end
        if Ok then
            State.keys = State.keys + 1
        else
            Say("register key " .. Label, "key " .. Label .. " could not be registered: " .. Str(Err))
        end
    end

    -- M.Counts() -> { hooks, watchers, keys, commands, timers }: what is registered now; timers, what runs now.
    -- The core's own restart retry, in only while one of the mod's hooks is missing, is not among the hooks.
    function M.Counts()
        return { hooks = State.hooks, watchers = State.watchers, keys = State.keys, commands = State.commands,
            timers = State.timers }
    end

    -- The start line: "[<Tag>] <Version> loaded: on: <the features that are on, or none>; <n> hooks,
    -- <n> watchers, <n> keys, <n> commands, <n> timers".
    local function StartLine()
        local On = {}
        for _, F in ipairs(State.features) do
            if F.on then On[#On + 1] = F.name end
        end
        local C = M.Counts()
        M.Out(nil, string.format("%s loaded: on: %s; %d hooks, %d watchers, %d keys, %d commands, %d timers", Ver,
            #On > 0 and table.concat(On, ", ") or "none", C.hooks, C.watchers, C.keys, C.commands, C.timers))
    end

    -- M.Started(): the start line, asked for at the end of main.lua. It is printed at the game's first tick,
    -- after what didn't register at load has been tried again, so its counts are what is registered then.
    function M.Started()
        if State.ticked then return StartLine() end
        State.starting = true
    end

    -- The game's first tick, after main.lua has declared everything: the mod's hooks that are due and didn't
    -- register at load are tried again, then the start line, if it waits, is printed.
    local function FirstTick()
        if State.ticked then return end
        State.ticked = true
        Retry()
        if State.starting then
            State.starting = false
            StartLine()
        end
    end

    -- M.Status(Ar, Lines): a status command's lines, each through M.Out. A status prints the live state, never
    -- the settings, in at most 8 lines; with more, one warning goes to the log, so the growth is seen.
    function M.Status(Ar, Lines)
        local List = type(Lines) == "table" and Lines or { Lines }
        for _, Line in ipairs(List) do M.Out(Ar, Line) end
        if #List > STATUS_LINES then
            M.Out(nil, "status: " .. #List .. " lines, more than the " .. STATUS_LINES .. " a status may print")
        end
    end

    -- At load: a mod that changes the game wants the latch from the start (M.Scored's latch, above), and the
    -- game's first tick is asked for (ExecuteInGameThread runs its function there). Without ExecuteInGameThread
    -- there is no tick to wait for, so the first tick's work is done now.
    if Opts.changesGame == true then
        State.latch.wanted = true
        Arm(State.latch)
    end
    if not pcall(Api("ExecuteInGameThread"), FirstTick) then FirstTick() end

    return M
end

return Core
