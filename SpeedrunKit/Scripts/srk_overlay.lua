-- srk_overlay: SpeedrunKit's on-screen overlay, without any UE4SS call (DESIGN-0.3.0.md).
-- The modes, the time format, the rules file's fingerprint, the weapon-level tiers, the lines composed
-- from a snapshot of values, the run timer's saved state, and the overlay settings.

local Overlay = {}

Overlay.MODES = { "none", "minimal", "extended" }
Overlay.CORNERS = { "top-left", "top-right", "bottom-left", "bottom-right" }
Overlay.DEFAULTS = { key = "F6", start = "none", corner = "top-left", size = 14, refresh_ms = 250 }

local SEP = " | "
local TIERS = { 5, 15, 25 } -- the weapon levels at which tiers 2, 3 and 4 start (RE-064)

local function IndexOf(List, Value)
    for i, Item in ipairs(List) do
        if Item == Value then return i end
    end
    return nil
end

-- A value as text; "-" for one that is not known.
local function V(X)
    if X == nil then return "-" end
    return tostring(X)
end

-- A number as a whole number; "-" for one that is not known.
local function Whole(X)
    if type(X) ~= "number" then return "-" end
    return string.format("%d", math.floor(X + 0.5))
end

-- none -> minimal -> extended -> none.
function Overlay.NextMode(Mode)
    local i = IndexOf(Overlay.MODES, Mode)
    if not i then return "none" end
    return Overlay.MODES[i % #Overlay.MODES + 1]
end

-- HH:MM:SS.t, tenths cut, hours not capped; "-" for no time or a negative one.
function Overlay.FormatTime(Seconds)
    if type(Seconds) ~= "number" or Seconds < 0 then return "-" end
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
        if E then Parts[#Parts + 1] = V(E.name) .. " " .. (E.seed and tostring(E.seed) or "random") end
    end
    return #Parts > 0 and table.concat(Parts, SEP) or "-"
end

-- The text of each line, by number (line 5 is two lines).
local LINES = {
    function(S) return "SpeedrunKit " .. V(S.version) .. SEP .. V(S.set) .. SEP
        .. (type(S.fingerprint) == "string" and S.fingerprint:sub(1, 6) or "-") end,
    function(S) return V(S.state) end,
    function(S) return "warnings " .. V(S.warnings) end,
    function(S) return "layout " .. V(S.layout) end,
    function(S) return "next act 1: " .. Upcoming(S.upcoming, 1, 3) .. "\nnext act 2: " .. Upcoming(S.upcoming, 4, 6) end,
    function(S) return "loaded in " .. (type(S.loadTime) == "number" and string.format("%.1f", S.loadTime) or "-") .. " s" end,
    function(S) return "weapon " .. V(S.weapon) end,
    function(S) return "last roll " .. V(S.lastRoll) end,
    function(S)
        if type(S.level) ~= "number" then return "level -" end
        local Lv = Overlay.Levels(S.level, S.maxLevel)
        return string.format("level %d %s%simproved %d-%d%sshop %d", math.floor(S.level),
            Lv.next and ("(next tier at " .. Lv.next .. ")") or "(all tiers)", SEP,
            Lv.improved[1], Lv.improved[2], SEP, Lv.shop)
    end,
    function(S) return "integrity " .. Whole(S.hp) .. "/" .. Whole(S.maxHp) .. SEP .. "obolites " .. Whole(S.obolites) end,
    function(S) return "room " .. V(S.roomIndex) .. " " .. V(S.roomName) end,
    function(S)
        local Split = type(S.split) == "table" and S.split or {}
        return "run " .. Overlay.FormatTime(S.rta) .. SEP .. V(Split.biome) .. " " .. Overlay.FormatTime(Split.at)
    end,
    function(S) return "cycle " .. Overlay.FormatTime(S.cycleTime) end,
    function(S) return "fps " .. Whole(S.fps) end,
    function(S) return "deaths " .. V(S.deathsSession) .. " (profile " .. V(S.deathsProfile) .. ")" .. SEP .. "cycles "
        .. V(S.cycles) .. SEP .. "loads " .. V(S.loads) .. SEP .. "rolls " .. V(S.rollsApplied) end,
    function(S)
        local Hooks = type(S.hooks) == "table" and #S.hooks > 0 and table.concat(S.hooks, " ") or "-"
        return "hooks " .. Hooks .. SEP .. "problems " .. V(S.problems)
    end,
}

local SETS = {
    minimal = { 1, 2, 4, 12 },
    extended = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 },
}

-- The overlay's text for a mode: its lines joined with line breaks; "" for none.
function Overlay.Compose(Mode, Snap)
    local Set = SETS[Mode]
    if not Set then return "" end
    local S = type(Snap) == "table" and Snap or {}
    local Out = {}
    for _, N in ipairs(Set) do Out[#Out + 1] = LINES[N](S) end
    return table.concat(Out, "\n")
end

-- The run timer's state as Lua source, for state/timer.lua.
function Overlay.SaveTimer(Timer)
    local Parts = {}
    for _, Sp in ipairs(Timer.splits or {}) do
        Parts[#Parts + 1] = string.format("{ biome = %q, at = %.17g }", tostring(Sp.biome), Sp.at)
    end
    return string.format("-- SpeedrunKit's run timer: written at a fresh cycle and at each split.\nreturn { start = %.17g, splits = { %s } }\n",
        Timer.start, table.concat(Parts, ", "))
end

-- The run timer's state from state/timer.lua's text, or nil for anything else. It runs with no globals.
function Overlay.LoadTimer(Text)
    if type(Text) ~= "string" or Text == "" then return nil end
    local Chunk = load(Text, "timer", "t", {})
    if not Chunk then return nil end
    local Ok, R = pcall(Chunk)
    if not Ok or type(R) ~= "table" or type(R.start) ~= "number" or type(R.splits) ~= "table" then return nil end
    for _, Sp in ipairs(R.splits) do
        if type(Sp) ~= "table" or type(Sp.biome) ~= "string" or type(Sp.at) ~= "number" then return nil end
    end
    return R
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
        else Warn("overlay.corner must be top-left, top-right, bottom-left or bottom-right, not %s; top-left is used", tostring(Raw.corner)) end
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
