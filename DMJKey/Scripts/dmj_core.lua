-- dmj_core: DMJKey's decisions, with no UE4SS call, so that they run outside the game too
-- (tools/lua/dmj-tests.lua: docker compose run --rm dmj-tests). main.lua reads the game and acts on them.

local Core = {}

Core.VERSION = "0.1.0"

-- The three abilities, by the class of the ability in each spec of the player's ability system (RE-P030).
Core.ABILITIES = { "dash", "melee", "jump" }
Core.CLASSES = { dash = "GA_Dash_C", melee = "GA_Melee_C", jump = "GA_Jump_C" }

-- The six steps of one press of the key, in the order they fire when two are due in the same tick:
-- presses before releases, dash before melee before jump. It is also the community macro's order.
Core.STEPS = {
    { name = "dash_press", ability = "dash", press = true },
    { name = "melee_press", ability = "melee", press = true },
    { name = "jump_press", ability = "jump", press = true },
    { name = "melee_release", ability = "melee", press = false },
    { name = "dash_release", ability = "dash", press = false },
    { name = "jump_release", ability = "jump", press = false },
}

-- When each step comes, in milliseconds after the key's first engine tick: dilirity's returnal-dmj macro
-- (AutoHotkey, May 2025) sends Shift down, wheel up down, Space down, wheel up up and Shift up 10 ms apart,
-- then lets Space go 500 ms after that. With the game's default keys those are dash, melee and jump.
Core.MACRO = { dash_press = 0, melee_press = 10, jump_press = 20, melee_release = 30, dash_release = 40, jump_release = 540 }
Core.MAX_MS = 2000 -- the latest a step may come

Core.PLACES = { "top", "top-left", "top-right", "bottom-left", "bottom-right" }
-- XBUTTON_ONE is the mouse's back thumb button: unbound in the game's defaults (DefaultInput.ini binds its
-- forward one, ThumbMouseButton2, to alt-fire).
Core.DEFAULTS = { key = "XBUTTON_ONE", start_on = false, tag = "top" }

Core.PLAYER_CLASS = "BP_PlayerCharacter_C"
Core.TOWER = { [13] = true, [14] = true } -- TimelessTower and TimelessTower_Open (RE-076)
-- The game screens that leave play running under them: the tutorial frame is an overlay that applies no
-- input mode and doesn't pause (RE-167, screens.md). Any other screen on the stack refuses the key.
Core.PLAY_SCREENS = { WBP_TutorialFrame_C = true }
Core.FAST = 2000 -- units a second: above a sprint (1,500, RE-178); a dash moves at 3,000 (RE-176)

local function IndexOf(List, Value)
    for i, Item in ipairs(List) do
        if Item == Value then return i end
    end
    return nil
end

local function Copy(T)
    local C = {}
    for K, V in pairs(T) do C[K] = V end
    return C
end

local function WholeMs(V)
    return type(V) == "number" and V == math.floor(V) and V >= 0 and V <= Core.MAX_MS
end

local KNOWN = { key = true, start_on = true, tag = true, timing = true }

-- settings.lua's table, checked: each wrong value is replaced by its default, with a warning. The key stays
-- a name; main.lua looks it up in UE4SS's Key table.
function Core.Settings(Raw)
    local D = Core.DEFAULTS
    local S = { key = D.key, start_on = D.start_on, tag = D.tag, timing = Copy(Core.MACRO) }
    local Warnings = {}
    local function Warn(...) Warnings[#Warnings + 1] = string.format(...) end
    if Raw == nil then return S, Warnings end
    if type(Raw) ~= "table" then
        Warn("settings.lua must return a table, not a %s; the defaults are used", type(Raw))
        return S, Warnings
    end
    local Names = {}
    for K in pairs(Raw) do
        if not KNOWN[K] then Names[#Names + 1] = tostring(K) end
    end
    table.sort(Names)
    for _, K in ipairs(Names) do Warn("unknown setting %q; ignored", K) end
    if Raw.key ~= nil then
        if type(Raw.key) == "string" and Raw.key:match("^[%w_]+$") then
            S.key = Raw.key
        else
            Warn("key must be a key name such as \"XBUTTON_ONE\", not %s; %s is used", tostring(Raw.key), D.key)
        end
    end
    if Raw.start_on ~= nil then
        if type(Raw.start_on) == "boolean" then
            S.start_on = Raw.start_on
        else
            Warn("start_on must be true or false, not %s; false is used", tostring(Raw.start_on))
        end
    end
    if Raw.tag ~= nil then
        if IndexOf(Core.PLACES, Raw.tag) then
            S.tag = Raw.tag
        else
            Warn("tag must be %s, not %s; %s is used", table.concat(Core.PLACES, ", "), tostring(Raw.tag), D.tag)
        end
    end
    if Raw.timing ~= nil and type(Raw.timing) ~= "table" then
        Warn("timing must be a table, not a %s; the macro's timing is used", type(Raw.timing))
    elseif Raw.timing ~= nil then
        local Unknown = {}
        for K in pairs(Raw.timing) do
            if Core.MACRO[K] == nil then Unknown[#Unknown + 1] = tostring(K) end
        end
        table.sort(Unknown)
        for _, K in ipairs(Unknown) do Warn("timing: unknown step %q; ignored", K) end
        for _, Step in ipairs(Core.STEPS) do
            local V = Raw.timing[Step.name]
            if V ~= nil then
                if WholeMs(V) then
                    S.timing[Step.name] = math.floor(V)
                else
                    Warn("timing.%s must be a whole number of milliseconds from 0 to %d, not %s; %d is used",
                        Step.name, Core.MAX_MS, tostring(V), Core.MACRO[Step.name])
                end
            end
        end
        for _, Ability in ipairs(Core.ABILITIES) do
            local P, R = Ability .. "_press", Ability .. "_release"
            if S.timing[R] < S.timing[P] then
                Warn("timing.%s (%d) comes before timing.%s (%d); the macro's %d and %d are used for both", R,
                    S.timing[R], P, S.timing[P], Core.MACRO[P], Core.MACRO[R])
                S.timing[P], S.timing[R] = Core.MACRO[P], Core.MACRO[R]
            end
        end
    end
    return S, Warnings
end

-- The steps in the order they fire: by time, and in STEPS' order when due together. Each is a new table:
-- { name, ability, press, at }.
function Core.Schedule(Timing)
    local List = {}
    for i, Step in ipairs(Core.STEPS) do
        List[i] = { name = Step.name, ability = Step.ability, press = Step.press, at = Timing[Step.name], order = i }
    end
    table.sort(List, function(A, B)
        if A.at ~= B.at then return A.at < B.at end
        return A.order < B.order
    end)
    for _, Step in ipairs(List) do Step.order = nil end
    return List
end

-- One ability pressed, then released Hold milliseconds later: the test commands' schedule.
function Core.Single(Ability, Hold)
    return {
        { name = Ability .. "_press", ability = Ability, press = true, at = 0 },
        { name = Ability .. "_release", ability = Ability, press = false, at = Hold },
    }
end

-- How many steps of a schedule are due Elapsed milliseconds after its first tick: steps 1 to that number.
function Core.DueCount(Schedule, Elapsed)
    local N = 0
    for i, Step in ipairs(Schedule) do
        if Step.at > Elapsed then break end
        N = i
    end
    return N
end

function Core.IsMacroTiming(Timing)
    for K, V in pairs(Core.MACRO) do
        if Timing[K] ~= V then return false end
    end
    return true
end

-- The tag's text: the version, and whether the timing is the macro's.
function Core.TagText(Timing)
    return "DMJKey " .. Core.VERSION .. (Core.IsMacroTiming(Timing) and "" or ", custom timing")
end

-- "dash 0-40, melee 10-30, jump 20-540 ms": each ability's press and release.
function Core.TimingText(Timing)
    local Parts = {}
    for _, Ability in ipairs(Core.ABILITIES) do
        Parts[#Parts + 1] = string.format("%s %d-%d", Ability, Timing[Ability .. "_press"], Timing[Ability .. "_release"])
    end
    return table.concat(Parts, ", ") .. " ms"
end

-- Why the key must not press now, or nil when it may. S is what main.lua read of the game in this tick. A
-- value it could not read is nil and counts against the press: better a refused key than a press the
-- game's own keys could not have made, since a direct call skips the game's input gate (RE-P030).
--   tag          the tag is on screen
--   pawn         the class of the controller's pawn
--   authority    the pawn's HasAuthority(): false on a co-op guest
--   challenge    the daily challenge runs (IsChallengeModeActive)
--   biome        the current biome's number
--   online       the game is connected to its servers (read only in the Tower)
--   paused       the engine or the screen stack pauses the game
--   loading      the game's loading screen is up (HMQScreenBlueprintLibrary:IsLoadingScreenVisible, RE-P056)
--   screen       the class of the top screen of the game's stack, or false for none
--   moveIgnored  the controller's IsMoveInputIgnored()
--   flags        the character's control flags (0 lets it move, RE-166)
function Core.Refusal(S)
    if S.tag ~= true then return "the tag is not on screen" end
    if S.pawn ~= Core.PLAYER_CLASS then
        return S.pawn == nil and "no player character" or ("the pawn is " .. tostring(S.pawn) .. ", not the player character")
    end
    if S.authority ~= true then
        return S.authority == false and "a co-op guest's presses would go to the host: not done yet (RE-P030)"
            or "can't tell whether this is a co-op guest"
    end
    if S.challenge ~= false then
        return S.challenge == true and "the daily challenge" or "can't tell whether the daily challenge runs"
    end
    if S.biome == nil then return "the biome can't be read" end
    if Core.TOWER[S.biome] and S.online ~= false then
        return S.online == true and "the Tower while the game is online"
            or "the Tower, and can't tell whether the game is online"
    end
    if S.paused ~= false then
        return S.paused == true and "the game is paused" or "can't tell whether the game is paused"
    end
    if S.loading ~= false then
        return S.loading == true and "the loading screen is up" or "can't tell whether the loading screen is up"
    end
    if S.screen ~= false then
        if S.screen == nil then return "can't read the game's screens" end
        if not Core.PLAY_SCREENS[S.screen] then return "a game screen is up (" .. tostring(S.screen) .. ")" end
    end
    if S.moveIgnored ~= false then
        return S.moveIgnored == true and "the game ignores movement input now"
            or "can't tell whether the game takes movement input"
    end
    if S.flags ~= 0 then
        return S.flags == nil and "can't read the character's control flags"
            or ("the character's control flags are " .. tostring(S.flags))
    end
    return nil
end

-- The player's movement in one window, from samples { t (seconds from the first), x, y, z, vx, vy }:
--   fast       seconds from the first sample faster than FAST laterally to the next one that isn't (or the last)
--   fastUnits  the ground covered between those two samples
--   peak       the highest lateral speed
--   rise, riseAt  the most height gained over the first sample, and when
--   moved      the ground covered from the first sample to the last; span, n: the window and its samples
function Core.Summary(Samples)
    local Sum = { n = #Samples, fast = 0, fastUnits = 0, peak = 0, rise = 0, riseAt = 0, moved = 0, span = 0 }
    if #Samples == 0 then return Sum end
    local First, Last = Samples[1], Samples[#Samples]
    local function Ground(A, B) return math.sqrt((B.x - A.x) ^ 2 + (B.y - A.y) ^ 2) end
    local FastFrom, FastTo = nil, nil
    for _, P in ipairs(Samples) do
        local Lateral = math.sqrt(P.vx ^ 2 + P.vy ^ 2)
        if Lateral > Sum.peak then Sum.peak = Lateral end
        if P.z - First.z > Sum.rise then Sum.rise, Sum.riseAt = P.z - First.z, P.t end
        if Lateral > Core.FAST then
            if not FastFrom then FastFrom = P end
        elseif FastFrom and not FastTo then
            FastTo = P
        end
    end
    if FastFrom then
        FastTo = FastTo or Last
        Sum.fast, Sum.fastUnits = FastTo.t - FastFrom.t, Ground(FastFrom, FastTo)
    end
    Sum.moved, Sum.span = Ground(First, Last), Last.t - First.t
    return Sum
end

function Core.SummaryText(Sum)
    if Sum.n == 0 then return "no samples: the character's place and speed could not be read" end
    return string.format("over %d u/s for %.2f s covering %.0f u; peak lateral speed %.0f u/s; rose %.0f u (at %.2f s); "
        .. "moved %.0f u in %.2f s (%d samples)", Core.FAST, Sum.fast, Sum.fastUnits, Sum.peak, Sum.rise, Sum.riseAt,
        Sum.moved, Sum.span, Sum.n)
end

return Core
