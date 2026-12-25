-- srk_overlay: SpeedrunKit's on-screen overlay, without any UE4SS call (DESIGN-0.3.0.md).
-- The modes, the time format, the rules file's fingerprint, the weapon-level tiers, the lines composed
-- from a snapshot of values, the run timer's saved state, and the overlay settings.

local Overlay = {}

Overlay.MODES = { "none", "minimal", "extended" }
-- The places. upper-right and upper-left are that edge a fifth of the way down, below the game's
-- own HUD in the corner; upper-right is where the game's Performance HUD sits, the user's choice
-- (24 Dec, in game). left and right are the middle of that edge.
Overlay.CORNERS = { "upper-right", "upper-left", "right", "left", "top-right", "top-left", "bottom-right", "bottom-left" }
Overlay.DEFAULTS = { key = "F6", start = "none", corner = "upper-right", size = 10, refresh_ms = 250 }
Overlay.UPPER = 0.2 -- where upper-right and upper-left start, as a share of the screen's height

local SEP = " | "
local TIERS = { 5, 15, 25 } -- the weapon levels at which tiers 2, 3 and 4 start (RE-064)
local SLACK = 2 -- seconds the timer checks allow: the wall clock may be whole seconds (os.time)

local function IndexOf(List, Value)
    for i, Item in ipairs(List) do
        if Item == Value then return i end
    end
    return nil
end

-- A number that is neither infinite nor NaN.
local function Finite(X)
    return type(X) == "number" and X == X and X ~= math.huge and X ~= -math.huge
end

-- A value as text; "-" for one that is not known.
local function V(X)
    if X == nil then return "-" end
    return tostring(X)
end

-- A number as a whole number; "-" for one that is not known.
local function Whole(X)
    if not Finite(X) or math.abs(X) > 2 ^ 53 then return "-" end
    return string.format("%d", math.floor(X + 0.5))
end

-- none -> minimal -> extended -> none.
function Overlay.NextMode(Mode)
    local i = IndexOf(Overlay.MODES, Mode)
    if not i then return "none" end
    return Overlay.MODES[i % #Overlay.MODES + 1]
end

-- HH:MM:SS.t, tenths cut, hours not capped; "-" for no time, a negative one, or one that is not a number.
function Overlay.FormatTime(Seconds)
    if not Finite(Seconds) or Seconds < 0 or Seconds >= 1e9 then return "-" end
    local Tenths = math.floor(Seconds * 10 + 1e-6)
    return string.format("%02d:%02d:%02d.%d", Tenths // 36000, (Tenths // 600) % 60, (Tenths // 10) % 60, Tenths % 10)
end

-- FNV-1a, 32 bits, as 8 lowercase hex digits.
function Overlay.Fingerprint(Text)
    local H = 0x811c9dc5
    for i = 1, #Text do
        H = ((H ~ string.byte(Text, i)) * 0x01000193) & 0xffffffff
    end
    return string.format("%08x", H)
end

-- The fingerprint of a rules file's text, its Windows line endings read as Unix ones, so a copy whose
-- line endings an editor or an unzip changed still matches the shipped file's. nil for no text.
function Overlay.RulesFingerprint(Text)
    if type(Text) ~= "string" then return nil end
    return Overlay.Fingerprint((Text:gsub("\r\n", "\n")))
end

-- A rules file's load error, short enough for the overlay: the file's name, its line and the message,
-- without the folders ("phase3.lua:101: unexpected symbol near <eof>"). nil for no error.
function Overlay.ShortError(Err)
    if type(Err) ~= "string" or Err == "" then return nil end
    local Short = Err:match("([^/\\]+%.lua:%d+:.*)$") or Err:match("([^/\\]+%.lua.*)$") or Err
    return (Short:gsub("%s+", " "))
end

-- The next tier's weapon level, and the levels the next pickups come at: an Improved one at +1 or +2,
-- a shop at +3, all capped at the profile's maximum (RE-064, RE-103).
function Overlay.Levels(Level, Max)
    local L = tonumber(Level) or 0
    local M = tonumber(Max) or math.huge
    local Next = nil
    for _, T in ipairs(TIERS) do
        if T > L then Next = T; break end
    end
    return { next = Next, improved = { math.min(L + 1, M), math.min(L + 2, M) }, shop = math.min(L + 3, M) }
end

-- The upcoming seeds of three biomes: "name seed" each, "random" when there is none.
local function Upcoming(List, From, To)
    if type(List) ~= "table" then return "-" end
    local Parts = {}
    for i = From, To do
        local E = List[i]
        if E then Parts[#Parts + 1] = "B" .. i .. " " .. (E.seed and tostring(E.seed) or "random") end
    end
    return #Parts > 0 and table.concat(Parts, SEP) or "-"
end

local WIDTH = 60 -- the characters a line takes before it wraps; the font is monospaced

-- A line longer than Width, broken at its last " | " (dropped) or ", " (the comma kept) in the second
-- half of the room left, else at its last space; the rest is indented by two spaces. A line with no
-- place to break stays whole.
function Overlay.Wrap(Line, Width)
    if #Line <= Width then return Line end
    local Out, Rest, Prefix = {}, Line, ""
    while #Prefix + #Rest > Width do
        local Room = Width - #Prefix
        local Head, Tail = nil, nil
        for i = Room, math.floor(Room / 2) + 1, -1 do
            if Rest:sub(i, i + 2) == " | " then Head, Tail = Rest:sub(1, i - 1), Rest:sub(i + 3); break end
            if Rest:sub(i, i + 1) == ", " then Head, Tail = Rest:sub(1, i), Rest:sub(i + 2); break end
        end
        if not Head then
            for i = Room + 1, 2, -1 do
                if Rest:sub(i, i) == " " then Head, Tail = Rest:sub(1, i - 1), Rest:sub(i + 1); break end
            end
        end
        if not Head or Head == "" then break end
        Out[#Out + 1] = Prefix .. Head
        Rest, Prefix = Tail, "  "
    end
    Out[#Out + 1] = Prefix .. Rest
    return table.concat(Out, "\n")
end

-- A weapon as main.lua describes it, shorter: "Name, weapon level 12: alt-fire A 1; B 2" as "Name L12: A 1, B 2".
local function Compact(Text)
    if type(Text) ~= "string" then return V(Text) end
    local Short = Text:gsub(", weapon level (%S+):", " L%1:")
    Short = Short:gsub("alt%-fire ", "")
    Short = Short:gsub("; ", ", ")
    return Short
end

-- The text of each line, by name.
local LINES = {
    title = function(S) return "SpeedrunKit " .. V(S.version) .. SEP .. V(S.set) .. SEP
        .. (type(S.fingerprint) == "string" and S.fingerprint:sub(1, 6) or "-")
        .. (type(S.practice) == "number" and (SEP .. "practice P" .. math.floor(S.practice)) or "") end,
    state = function(S) return V(S.state) end,
    stateAndWarnings = function(S) return V(S.state) .. SEP .. "warnings " .. V(S.warnings) end,
    layout = function(S) return "layout " .. V(S.layout) end,
    loaded = function(S) return V(S.where) .. SEP .. "loaded in "
        .. (type(S.loadTime) == "number" and string.format("%.1f", S.loadTime) or "-") .. " s" end,
    nextAct1 = function(S) return "next " .. Upcoming(S.upcoming, 1, 3) end,
    nextAct2 = function(S) return "next " .. Upcoming(S.upcoming, 4, 6) end,
    weapon = function(S) return "weapon " .. Compact(S.weapon) end,
    roll = function(S) return "roll " .. Compact(S.lastRoll) end,
    level = function(S)
        if type(S.level) ~= "number" then return "level -" end
        local Lv = Overlay.Levels(S.level, S.maxLevel)
        return string.format("level %d %s%simproved %d-%d%sshop %d", math.floor(S.level),
            Lv.next and ("(next tier at " .. Lv.next .. ")") or "(all tiers)", SEP,
            Lv.improved[1], Lv.improved[2], SEP, Lv.shop)
    end,
    integrity = function(S) return "integrity " .. Whole(S.hp) .. "/" .. Whole(S.maxHp) .. SEP .. "obolites " .. Whole(S.obolites) end,
    room = function(S) return "room " .. V(S.roomIndex) .. " " .. V(S.roomName)
        .. (type(S.roomClass) == "string" and (" (" .. S.roomClass .. ")") or "") end,
    run = function(S)
        local Split = type(S.split) == "table" and S.split or {}
        return "run " .. Overlay.FormatTime(S.rta) .. SEP .. V(Split.biome) .. " " .. Overlay.FormatTime(Split.at)
    end,
    cycle = function(S) return "cycle " .. Overlay.FormatTime(S.cycleTime) .. SEP .. "fps " .. Whole(S.fps) end,
    counts = function(S) return "deaths " .. V(S.deathsSession) .. " (profile " .. V(S.deathsProfile) .. ")" .. SEP .. "cycles "
        .. V(S.cycles) .. SEP .. "loads " .. V(S.loads) .. SEP .. "rolls " .. V(S.rollsApplied) end,
    -- Your kills since the cycle started or the Tower was entered, and how many a minute (real time).
    kills = function(S)
        if type(S.kills) ~= "number" then return "kills -" end
        local Rate = (type(S.killMinutes) == "number" and S.killMinutes > 0.05) and string.format("%.1f", S.kills / S.killMinutes) or "-"
        return string.format("kills %d", math.floor(S.kills)) .. SEP .. Rate .. " per min"
    end,
    -- The same in minimal mode, in the Tower only: the runners measure kill count and speed there (24 Dec 2026).
    towerKills = function(S)
        if S.inTower ~= true then return false end
        if type(S.kills) ~= "number" then return "kills -" end
        local Rate = (type(S.killMinutes) == "number" and S.killMinutes > 0.05) and string.format("%.1f", S.kills / S.killMinutes) or "-"
        return string.format("kills %d", math.floor(S.kills)) .. SEP .. Rate .. " per min"
    end,
    -- The Tower's climb (0.9.0), in the Tower only: the phase and room as the game's HUD counts them, and how
    -- long the section under way has run (real time, from its layout's load).
    towerProgress = function(S)
        if S.inTower ~= true then return false end
        local T = type(S.tower) == "table" and S.tower or {}
        return "phase " .. Whole(T.phase) .. SEP .. "room " .. Whole(T.room) .. SEP .. "section " .. Overlay.FormatTime(T.section)
    end,
    -- The climb's finished sections, the last six: phase, time and kills.
    towerSplits = function(S)
        if S.inTower ~= true then return false end
        local T = type(S.tower) == "table" and S.tower or {}
        local List = type(T.splits) == "table" and T.splits or {}
        if #List == 0 then return "splits -" end
        local Parts = {}
        for i = math.max(1, #List - 5), #List do
            local P = type(List[i]) == "table" and List[i] or {}
            Parts[#Parts + 1] = "p" .. Whole(P.phase) .. " " .. Overlay.FormatTime(P.seconds) .. " " .. Whole(P.kills) .. "k"
        end
        return "splits " .. table.concat(Parts, ", ")
    end,
    -- The game's own counters, read only: the scored run's time and score, and the difficulty manager's kills,
    -- rooms, active time and step (RE-P028).
    towerGame = function(S)
        if S.inTower ~= true then return false end
        local T = type(S.tower) == "table" and S.tower or {}
        return "game " .. Overlay.FormatTime(T.time) .. SEP .. "score " .. Whole(T.score) .. SEP .. "kills " .. Whole(T.gameKills)
            .. SEP .. "rooms " .. Whole(T.rooms) .. SEP .. "active " .. Whole(T.active) .. SEP .. "step " .. Whole(T.step)
    end,
    hooks = function(S)
        local Count = type(S.hooks) == "table" and #S.hooks or nil
        return "hooks " .. V(Count) .. "/" .. V(S.hooksOf) .. SEP .. "problems " .. V(S.problems)
    end,
}

local SETS = {
    minimal = { "title", "state", "layout", "run", "towerProgress", "towerKills" },
    extended = { "title", "stateAndWarnings", "layout", "loaded", "nextAct1", "nextAct2", "weapon", "roll", "level",
        "integrity", "room", "run", "towerProgress", "towerSplits", "towerGame", "cycle", "kills", "counts", "hooks" },
}

-- The overlay's text for a mode: its lines joined with line breaks, each wrapped at WIDTH; "" for none.
-- A line that can't be shown is "-", and the others are still shown; a line that returns false is left out.
function Overlay.Compose(Mode, Snap)
    local Set = SETS[Mode]
    if not Set then return "" end
    local S = type(Snap) == "table" and Snap or {}
    local Out = {}
    for _, Name in ipairs(Set) do
        local Ok, Line = pcall(LINES[Name], S)
        if not (Ok and Line == false) then
            Out[#Out + 1] = Overlay.Wrap((Ok and type(Line) == "string") and Line or "-", WIDTH)
        end
    end
    return table.concat(Out, "\n")
end

-- The run timer -------------------------------------------------------------------------------
-- { start = wall time of the cycle's start, splits = { { biome, at = seconds after start } },
--   biome = the last of the six biomes entered, cycle = the cycle time at the last save, saved = the
--   wall time of that save, tutorial = true while it was started in the tutorial and not yet past it }.
--   Wall times are in seconds; main.lua saves it to state/timer.lua.

local function ValidTimer(T)
    if type(T) ~= "table" or not Finite(T.start) or type(T.splits) ~= "table" then return false end
    for _, Sp in ipairs(T.splits) do
        if type(Sp) ~= "table" or type(Sp.biome) ~= "string" or not Finite(Sp.at) or Sp.at < 0 then return false end
    end
    if T.biome ~= nil and type(T.biome) ~= "string" then return false end
    if T.cycle ~= nil and (not Finite(T.cycle) or T.cycle < 0) then return false end
    if T.saved ~= nil and not Finite(T.saved) then return false end
    if T.tutorial ~= nil and type(T.tutorial) ~= "boolean" then return false end
    return true
end

-- The run timer's state as Lua source, for state/timer.lua.
function Overlay.SaveTimer(Timer)
    local Parts = {}
    for _, Sp in ipairs(Timer.splits or {}) do
        Parts[#Parts + 1] = string.format("{ biome = %q, at = %.17g }", tostring(Sp.biome), Sp.at)
    end
    local Fields = { string.format("start = %.17g", Timer.start) }
    if type(Timer.biome) == "string" then Fields[#Fields + 1] = string.format("biome = %q", Timer.biome) end
    if Finite(Timer.cycle) and Finite(Timer.saved) then
        Fields[#Fields + 1] = string.format("cycle = %.17g, saved = %.17g", Timer.cycle, Timer.saved)
    end
    if Timer.tutorial == true then Fields[#Fields + 1] = "tutorial = true" end
    Fields[#Fields + 1] = "splits = { " .. table.concat(Parts, ", ") .. " }"
    return "-- SpeedrunKit's run timer: written at a fresh cycle and at each split.\nreturn { "
        .. table.concat(Fields, ", ") .. " }\n"
end

-- The run timer's state from state/timer.lua's text, or nil for anything else, a value that is not a
-- time included. It runs with no globals.
function Overlay.LoadTimer(Text)
    if type(Text) ~= "string" or Text == "" then return nil end
    local Chunk = load(Text, "timer", "t", {})
    if not Chunk then return nil end
    local Ok, R = pcall(Chunk)
    if not Ok or not ValidTimer(R) then return nil end
    return R
end

-- Whether a timer can be the cycle's under way: its run at least as long as the cycle, and the cycle
-- time neither below the one saved with it nor further on than the clock allows since. A timer from
-- another cycle still passes when its times happen to fit.
function Overlay.TimerMatches(Timer, CycleTime, Now)
    if not ValidTimer(Timer) or not Finite(CycleTime) or not Finite(Now) then return false end
    if Now - Timer.start < CycleTime - SLACK then return false end
    if Timer.cycle ~= nil and Timer.saved ~= nil then
        if CycleTime < Timer.cycle - SLACK then return false end
        if CycleTime > Timer.cycle + (Now - Timer.saved) + SLACK then return false end
    end
    return true
end

-- A cycle starting. A fresh one (the cycle time under 1 s, RE-104) starts a new timer, at the wall time
-- its clock started; Stage (Seeds.Stage) "the tutorial" marks it. The one exception: the restart that
-- leaves the tutorial keeps a timer started in it, so a run from a new save is timed from its start
-- (the user, 23 Dec 2026). Any other start (a resume, a continued cycle) keeps Timer if it can be this
-- cycle's, else there is none: "-" rather than a wrong time. Returns the timer and whether a fresh
-- cycle started (the timer is then saved).
function Overlay.CycleStarted(Timer, CycleTime, Now, Biome, Stage)
    if not Finite(CycleTime) or not Finite(Now) then return nil, false end
    if CycleTime < 1 then
        if Stage == "after the tutorial" and ValidTimer(Timer) and Timer.tutorial == true then
            Timer.tutorial = nil
            Timer.cycle, Timer.saved = CycleTime, Now
            return Timer, true
        end
        return { start = Now - math.max(CycleTime, 0), splits = {}, biome = type(Biome) == "string" and Biome or nil,
            cycle = CycleTime, saved = Now, tutorial = Stage == "the tutorial" or nil }, true
    end
    if Overlay.TimerMatches(Timer, CycleTime, Now) then return Timer, false end
    return nil, false
end

-- One of the six biomes entered: a split at its time, unless the timer is in that biome already (a
-- resume enters it again). The cycle time, when known, is kept with it for TimerMatches. true when a
-- split was added (and the timer should be saved).
function Overlay.Split(Timer, Biome, Now, CycleTime)
    if type(Timer) ~= "table" or type(Timer.splits) ~= "table" or type(Biome) ~= "string" or not Finite(Now) then return false end
    if Timer.biome == Biome then return false end
    Timer.splits[#Timer.splits + 1] = { biome = Biome, at = math.max(Now - Timer.start, 0) }
    Timer.biome = Biome
    if Finite(CycleTime) then Timer.cycle, Timer.saved = CycleTime, Now end
    return true
end

-- The overlay settings from settings.lua, each wrong value defaulted or clamped with a warning.
-- The key stays a name; main.lua checks it against UE4SS's Key table.
function Overlay.Settings(Raw)
    local D = Overlay.DEFAULTS
    local S = { key = D.key, start = D.start, corner = D.corner, size = D.size, refresh_ms = D.refresh_ms }
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    if Raw == nil then return S, Warnings end
    if type(Raw) ~= "table" then
        Warn("overlay must be a table, not %s; the defaults are used", type(Raw))
        return S, Warnings
    end
    for K in pairs(Raw) do
        if D[K] == nil then Warn("overlay: unknown setting %q; ignored", tostring(K)) end
    end
    if Raw.key ~= nil then
        if type(Raw.key) == "string" then S.key = Raw.key else Warn("overlay.key must be a key name such as \"F6\"; F6 is used") end
    end
    if Raw.start ~= nil then
        if IndexOf(Overlay.MODES, Raw.start) then S.start = Raw.start
        else Warn("overlay.start must be none, minimal or extended, not %s; none is used", tostring(Raw.start)) end
    end
    if Raw.corner ~= nil then
        if IndexOf(Overlay.CORNERS, Raw.corner) then S.corner = Raw.corner
        else Warn("overlay.corner must be %s, not %s; upper-right is used", table.concat(Overlay.CORNERS, ", "),
            tostring(Raw.corner)) end
    end
    if Raw.size ~= nil then
        if type(Raw.size) ~= "number" then
            Warn("overlay.size must be a number, not %s; %d is used", tostring(Raw.size), D.size)
        else
            S.size = math.max(8, math.min(48, math.floor(Raw.size)))
            if S.size ~= Raw.size then Warn("overlay.size %s is out of 8 to 48; %d is used", tostring(Raw.size), S.size) end
        end
    end
    if Raw.refresh_ms ~= nil then
        if type(Raw.refresh_ms) ~= "number" then
            Warn("overlay.refresh_ms must be a number, not %s; %d is used", tostring(Raw.refresh_ms), D.refresh_ms)
        else
            S.refresh_ms = math.max(100, math.min(2000, math.floor(Raw.refresh_ms)))
            if S.refresh_ms ~= Raw.refresh_ms then
                Warn("overlay.refresh_ms %s is out of 100 to 2000; %d is used", tostring(Raw.refresh_ms), S.refresh_ms)
            end
        end
    end
    return S, Warnings
end

return Overlay
