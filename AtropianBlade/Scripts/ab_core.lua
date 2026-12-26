-- AtropianBlade: the logic that needs no game. No UE4SS call in this file.
-- Its checks are in ab_tests.lua; in game: blade test.

local Core = {}

Core.VERSION = "0.2.1"

-- The three versions of the move, in the order the mode key steps through them.
Core.MODES = { "fan", "hop", "circle" }

-- The melee items: in-game name -> the code name of the modifier it is (RE-150, RE-155). The probe's.
Core.ITEMS = {
    ["Blade Balancer"] = "BP_ColArt_StrongSlash",
    ["Emergency Melee"] = "BP_ColNART_LowHealth_MeleeCooldown",
    ["Melee Response"] = "BP_ColNART_MeleeKill_DefUp",
    ["Execution Bolts"] = "BP_ColNART_MeleeKill_Bolt",
    ["Execution Blast"] = "BP_ColNART_Explosive_MeleeKill",
    ["Execution Rush"] = "BP_ColNART_MeleeKillSpeedUp",
    ["Execution Coolant"] = "BP_ColNART_Charger_MeleeKill",
    ["Adrenaline Fury"] = "BP_ColNART_Reflex_FuryMode",
}

-- Each setting a number can be given for: the least, the most, the default, and whether it is whole.
local NUMBERS = {
    swings = { 1, 3, 3, true },          -- slashes from one press; the game breaks past three
    speed = { 1, 4, 2, false },          -- how fast each slash plays
    angle = { 0, 90, 15, false },        -- fan: how far the second and third slash turn
    reach = { 100, 3000, 1000, false },  -- hop and circle: how far away an enemy may be
    radius = { 100, 300, 250, false },   -- hop and circle: how far from the enemy you appear; a
                                         -- standing slash finds no target much further off
    gap = { 1, 12, 2, true },            -- frames between cancelling a slash and starting the next
}
local NUMBER_ORDER = { "swings", "speed", "angle", "reach", "radius", "gap" }
local TOP_KEYS = {
    enabled = true, mode = true, swings = true, speed = true, angle = true, reach = true, radius = true,
    gap = true, camera = true, iframes = true, keys = true, probe = true, melee_key = true,
}

local function G(V) return string.format("%g", V) end

local function Show(V)
    if type(V) == "string" then return string.format("%q", V) end
    if type(V) == "number" then return G(V) end
    return tostring(V)
end

-- A number that is not NaN, from Min to Max.
local function IsNumber(V, Min, Max)
    return type(V) == "number" and V == V and V >= Min and V <= Max
end

local function IsMode(V)
    for _, Mode in ipairs(Core.MODES) do
        if V == Mode then return true end
    end
    return false
end

-- Core.Settings(Raw) -> Settings, Warnings. Raw is what settings.lua returned, or nil. Every key of
-- Settings is there; a wrong value has its default and one warning that names its key.
function Core.Settings(Raw)
    local W = {}
    local function Warn(Key, Value, Wanted, Used)
        W[#W + 1] = string.format("%s: %s is not %s; using %s", Key, Show(Value), Wanted, Used)
    end
    if Raw ~= nil and type(Raw) ~= "table" then
        W[#W + 1] = "settings.lua must return a table; the defaults are used"
        Raw = nil
    end
    Raw = Raw or {}
    local function Bool(Key, V, Default)
        if V == nil then return Default end
        if type(V) == "boolean" then return V end
        Warn(Key, V, "true or false", tostring(Default))
        return Default
    end
    local function Text(Key, V, Default)
        if V == nil then return Default end
        if type(V) == "string" and V ~= "" then return V end
        Warn(Key, V, "a name", string.format("%q", Default))
        return Default
    end

    local S = {}
    S.enabled = Bool("enabled", Raw.enabled, true)
    if Raw.mode == nil or IsMode(Raw.mode) then
        S.mode = Raw.mode or "fan"
    else
        Warn("mode", Raw.mode, "\"fan\", \"hop\" or \"circle\"", "\"fan\"")
        S.mode = "fan"
    end
    for _, Key in ipairs(NUMBER_ORDER) do
        local Spec, V = NUMBERS[Key], Raw[Key]
        if V == nil then
            S[Key] = Spec[3]
        elseif IsNumber(V, Spec[1], Spec[2]) and (not Spec[4] or V == math.floor(V)) then
            S[Key] = V
        else
            Warn(Key, V, string.format("a %snumber from %s to %s", Spec[4] and "whole " or "", G(Spec[1]), G(Spec[2])), G(Spec[3]))
            S[Key] = Spec[3]
        end
    end
    if Raw.camera == nil or Raw.camera == "free" or Raw.camera == "locked" then
        S.camera = Raw.camera or "free"
    else
        Warn("camera", Raw.camera, "\"free\" or \"locked\"", "\"free\"")
        S.camera = "free"
    end
    S.iframes = Bool("iframes", Raw.iframes, true)
    S.probe = Bool("probe", Raw.probe, false)
    S.melee_key = Text("melee_key", Raw.melee_key, "auto")

    local Keys = Raw.keys
    if Keys ~= nil and type(Keys) ~= "table" then
        Warn("keys", Keys, "a table", "its defaults")
        Keys = nil
    end
    Keys = Keys or {}
    S.keys = { toggle = Text("keys.toggle", Keys.toggle, "F4"), mode = Text("keys.mode", Keys.mode, "F3") }

    local Unknown = {}
    for Key in pairs(Raw) do
        if not TOP_KEYS[Key] then Unknown[#Unknown + 1] = tostring(Key) end
    end
    table.sort(Unknown)
    for _, Key in ipairs(Unknown) do W[#W + 1] = Key .. ": not a setting; ignored" end
    return S, W
end

-- Core.Set(Settings, Word, Value) -> true and a line, or false and why. For the console: one setting
-- changed while the game runs. Value is the word as typed.
function Core.Set(S, Word, Value)
    local Spec = NUMBERS[Word]
    if Spec then
        local N = tonumber(Value)
        if N == nil or not IsNumber(N, Spec[1], Spec[2]) or (Spec[4] and N ~= math.floor(N)) then
            return false, string.format("%s takes a %snumber from %s to %s", Word, Spec[4] and "whole " or "", G(Spec[1]), G(Spec[2]))
        end
        S[Word] = N
        return true, Word .. " " .. G(N)
    end
    if Word == "mode" then
        if not IsMode(Value) then return false, "mode takes fan, hop or circle" end
        S.mode = Value
        return true, "mode " .. Value
    end
    if Word == "camera" then
        if Value ~= "free" and Value ~= "locked" then return false, "camera takes free or locked" end
        S.camera = Value
        return true, "camera " .. Value
    end
    if Word == "iframes" then
        if Value ~= "on" and Value ~= "off" then return false, "iframes takes on or off" end
        S.iframes = Value == "on"
        return true, "iframes " .. Value
    end
    return false, "not a setting: " .. tostring(Word)
end

-- The mode after this one, for the mode key.
function Core.NextMode(Mode)
    for i, Name in ipairs(Core.MODES) do
        if Name == Mode then return Core.MODES[i % #Core.MODES + 1] end
    end
    return Core.MODES[1]
end

-- Core.StatusLines(Settings, Warnings, On) -> the lines `blade` prints first.
function Core.StatusLines(S, Warnings, On)
    Warnings = Warnings or {}
    local L = {}
    L[#L + 1] = "AtropianBlade " .. Core.VERSION .. ": " .. (On and "on" or "off") .. ", mode " .. S.mode
    L[#L + 1] = S.swings < 2 and "one melee press: the game's own slash"
        or string.format("one melee press: %d slashes at speed x%s", S.swings, G(S.speed))
    L[#L + 1] = string.format("fan angle %s, reach %s, radius %s, gap %s frame(s)", G(S.angle), G(S.reach), G(S.radius), G(S.gap))
    L[#L + 1] = "camera " .. S.camera .. ", iframes " .. (S.iframes and "on" or "off")
    L[#L + 1] = "keys: " .. S.keys.toggle .. " on/off, " .. S.keys.mode .. " next mode"
    L[#L + 1] = "warnings: " .. #Warnings
    for _, Warning in ipairs(Warnings) do L[#L + 1] = Warning end
    return L
end

-- Core.Words(FullCommand, Parameters) -> the lower-cased words after a console command's name.
-- UE4SS hands a handler both; Parameters is used when it has entries.
function Core.Words(FullCommand, Parameters)
    local Words = {}
    if type(Parameters) == "table" and #Parameters > 0 then
        for _, P in ipairs(Parameters) do Words[#Words + 1] = tostring(P):lower() end
    elseif type(FullCommand) == "string" then
        for Word in FullCommand:gmatch("%S+") do Words[#Words + 1] = Word:lower() end
        table.remove(Words, 1)
    end
    return Words
end

-- Angles, in degrees. A yaw is counted as Unreal counts it: 0 along +X, plus towards +Y, so a minus
-- offset turns to the left.

-- Lua 5.4 has the two-argument math.atan; older ones have math.atan2.
local Atan2 = math.atan2 or math.atan

-- Into the range above -180 and up to 180.
function Core.Wrap(Degrees)
    local D = Degrees % 360
    if D > 180 then D = D - 360 end
    return D
end

-- The yaw from one point to another; 0 when they coincide.
function Core.YawTo(FromX, FromY, ToX, ToY)
    local DX, DY = ToX - FromX, ToY - FromY
    if DX == 0 and DY == 0 then return 0 end
    return math.deg(Atan2(DY, DX))
end

function Core.Direction(BaseYaw, Offset)
    return Core.Wrap(BaseYaw + Offset)
end

-- Fan: how far slash N turns from the way the first slash faced. The second goes left, the third right.
function Core.Offset(S, N)
    if N == 2 then return -S.angle end
    if N == 3 then return S.angle end
    return 0
end

-- Whether a montage is the second part of a slash, the one with the hit window. The name of the
-- moving slash at high adrenaline goes on after "_End" (AM_melee2_0_Adrenaline_End_ShortHalf).
function Core.IsSlash(MontageName)
    return type(MontageName) == "string" and MontageName:find("melee", 1, true) ~= nil
        and MontageName:find("_End", 1, true) ~= nil
end

-- Whether a hit window's end is the window closing by itself, and not the slash being broken off:
-- the character still plays a slash's end montage, past the window's own end.
function Core.NaturalClose(MontageName, Position)
    return Core.IsSlash(MontageName) and type(Position) == "number" and Position >= 0.2
end

-- Hop and circle: how far an entry { x, y, id } is from a point, and how many degrees it lies off the
-- way Yaw points.
function Core.Off(X, Y, Yaw, E)
    local DX, DY = E.x - X, E.y - Y
    return math.sqrt(DX * DX + DY * DY), math.abs(Core.Wrap(Core.YawTo(X, Y, E.x, E.y) - Yaw))
end

-- Circle: the entry of List closest to the way Yaw points, within 30 degrees of it and within Reach:
-- the enemy a slash that faces along Yaw went at. Gives its index, or nil.
function Core.Ahead(X, Y, Yaw, List, Reach)
    local Best, BestOff = nil, nil
    for i, E in ipairs(List) do
        local Distance, Off = Core.Off(X, Y, Yaw, E)
        if Distance <= Reach and Off <= 30 and (BestOff == nil or Off < BestOff) then Best, BestOff = i, Off end
    end
    return Best
end

-- Hop: whether a slash that faces along Yaw sweeps over an entry.
function Core.Swept(X, Y, Yaw, E)
    local Distance, Off = Core.Off(X, Y, Yaw, E)
    return Distance <= 300 and Off <= 90
end

-- Hop and circle: the nearest entry of List ({ x, y, id }) within Reach of a point, leaving out the
-- ids in Skip. Gives its index, or nil.
function Core.Nearest(X, Y, List, Skip, Reach)
    local Best, BestDistance = nil, nil
    for i, E in ipairs(List) do
        if not (Skip and Skip[E.id]) then
            local DX, DY = E.x - X, E.y - Y
            local Distance = math.sqrt(DX * DX + DY * DY)
            if Distance <= Reach and (BestDistance == nil or Distance < BestDistance) then
                Best, BestDistance = i, Distance
            end
        end
    end
    return Best
end

-- Hop and circle: where slash N starts from, and the way it faces. Side is the yaw from the enemy
-- to the side to start from; each later N is a third of the way further round the enemy. Hop asks
-- for N = 1 with the side the player comes from.
function Core.CirclePoint(EnemyX, EnemyY, Side, N, Radius)
    local Angle = Side + 120 * (N - 1)
    local X = EnemyX + math.cos(math.rad(Angle)) * Radius
    local Y = EnemyY + math.sin(math.rad(Angle)) * Radius
    return X, Y, Core.Wrap(Angle + 180)
end

-- The probe's: how much integrity to heal so that it is back at HoldAt.
function Core.Repair(Health, HoldAt)
    if type(Health) ~= "number" or type(HoldAt) ~= "number" or Health ~= Health then return 0 end
    local Now = Health > 0 and Health or 0
    if Now >= HoldAt then return 0 end
    return HoldAt - Now
end

return Core
