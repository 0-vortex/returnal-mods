-- AtropianBlade: the logic that needs no game. No UE4SS call in this file (DESIGN.md, "Module split").
-- Its checks are in ab_tests.lua; in game: blade test.

local Core = {}

Core.VERSION = "0.1.0-probe"

-- The melee items: in-game name -> the code name of the modifier it is (RE-150, RE-155).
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

-- The melee fabricator's seven (RE-150), the kit's default.
Core.KIT = {
    "Blade Balancer", "Emergency Melee", "Melee Response", "Execution Bolts",
    "Execution Blast", "Execution Rush", "Execution Coolant",
}

-- The numbers of the game's own items that the mod can overwrite: the modifier that carries each,
-- its field, the game's value and the range the settings accept (RE-150, RE-154, RE-159).
Core.SCALED = {
    emergency_melee_cooldown = { modifier = "LowHealthMeleeCD", field = "MeleeCooldownMultiplier", game = 0.4, min = 0, max = 10 },
    melee_response_damage = { modifier = "MeleeDMGUp", field = "MeleeDamageMultiplier", game = 2, min = 0, max = 100 },
    adrenaline_fury_cooldown = { modifier = "BP_ColNART_Reflex_FuryMode", field = "MeleeCooldownMultiplier", game = 0.5, min = 0, max = 10 },
    adrenaline_fury_damage = { modifier = "BP_ColNART_Reflex_FuryMode", field = "MeleeDamageMultiplier", game = 2, min = 0, max = 100 },
}

local DEFAULT_SPEEDS = { 1, 1.5, 2, 3, 4 }
local DEFAULT_COOLDOWNS = { 1.0, 0.5, 0.25, 0.1, 0 }
local DEFAULT_PATTERNS = {
    { 0, -15, 15 },
    { 0, -15, 15, -30, 30 },
    { 0, 45, 90, 135, 180, 225, 270, 315 },
}
local TOP_KEYS = {
    enabled = true, speed = true, rate = true, cleave = true, hold = true, hit_stop = true, camera = true,
    levels = true, air_swings = true, patterns = true, chain = true, kit = true, items = true, repair = true,
    melee_key = true, keys = true,
}

local function Copy(List)
    local Out = {}
    for i, V in ipairs(List) do Out[i] = V end
    return Out
end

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

local function IsWhole(V, Min, Max)
    return IsNumber(V, Min, Max) and V == math.floor(V)
end

-- A list of numbers from Min to Max, with at least Least and at most Most entries.
local function IsNumberList(V, Least, Most, Min, Max)
    if type(V) ~= "table" or #V < Least or #V > Most then return false end
    for i = 1, #V do
        if not IsNumber(V[i], Min, Max) then return false end
    end
    return true
end

local function SortedKeys(Table)
    local Keys = {}
    for K in pairs(Table) do Keys[#Keys + 1] = tostring(K) end
    table.sort(Keys)
    return Keys
end

-- Core.Settings(Raw) -> Settings, Warnings. Raw is what settings.lua returned, or nil. Every key of
-- Settings is there; a wrong value has its default and one warning that names its key. The tables are
-- new at every call.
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

    -- A sub-table of Raw: {} when it is missing, and {} with a warning when it is not a table.
    local function Sub(Key)
        local V = Raw[Key]
        if V == nil then return {} end
        if type(V) ~= "table" then
            Warn(Key, V, "a table", "its defaults")
            return {}
        end
        return V
    end
    local function Bool(Key, V, Default)
        if V == nil then return Default end
        if type(V) == "boolean" then return V end
        Warn(Key, V, "true or false", tostring(Default))
        return Default
    end
    local function Whole(Key, V, Min, Max, Default)
        if V == nil then return Default end
        if IsWhole(V, Min, Max) then return V end
        Warn(Key, V, string.format("a whole number from %d to %d", Min, Max), G(Default))
        return Default
    end
    local function Number(Key, V, Min, Max, Default)
        if V == nil then return Default end
        if IsNumber(V, Min, Max) then return V end
        Warn(Key, V, string.format("a number from %s to %s", G(Min), G(Max)), G(Default))
        return Default
    end
    local function Text(Key, V, Default)
        if V == nil then return Default end
        if type(V) == "string" and V ~= "" then return V end
        Warn(Key, V, "a name", string.format("%q", Default))
        return Default
    end
    local function Five(Key, V, Min, Max, Default)
        if V == nil then return Copy(Default) end
        if IsNumberList(V, 5, 5, Min, Max) then return Copy(V) end
        Warn(Key, V, string.format("five numbers from %s to %s", G(Min), G(Max)), "the defaults")
        return Copy(Default)
    end

    local S = {}
    S.enabled = Bool("enabled", Raw.enabled, true)
    S.speed = Whole("speed", Raw.speed, 0, 4, 0)
    S.rate = Whole("rate", Raw.rate, 0, 4, 0)
    S.cleave = Whole("cleave", Raw.cleave, 0, 4, 0)
    S.hold = Bool("hold", Raw.hold, true)
    S.hit_stop = Bool("hit_stop", Raw.hit_stop, true)
    if Raw.camera == nil or Raw.camera == "locked" or Raw.camera == "free" then
        S.camera = Raw.camera or "locked"
    else
        Warn("camera", Raw.camera, "\"locked\" or \"free\"", "\"locked\"")
        S.camera = "locked"
    end

    local Levels = Sub("levels")
    S.levels = {
        speed = Five("levels.speed", Levels.speed, 1, 10, DEFAULT_SPEEDS),
        cooldown = Five("levels.cooldown", Levels.cooldown, 0, 10, DEFAULT_COOLDOWNS),
    }
    S.air_swings = Whole("air_swings", Raw.air_swings, 1, 999, 99)

    -- The three patterns: each 1 to 16 directions from -360 to 360, the first 0 (the game's own swing).
    S.patterns = {}
    local Patterns = Raw.patterns
    local Three = type(Patterns) == "table" and #Patterns == 3
    if Three then
        for i = 1, 3 do
            if type(Patterns[i]) ~= "table" then Three = false end
        end
    end
    if Patterns ~= nil and not Three then
        Warn("patterns", Patterns, "three lists of directions", "the defaults")
    end
    for i = 1, 3 do
        local List = Three and Patterns[i] or nil
        if List == nil then
            S.patterns[i] = Copy(DEFAULT_PATTERNS[i])
        elseif IsNumberList(List, 1, 16, -360, 360) and List[1] == 0 then
            S.patterns[i] = Copy(List)
        else
            Warn("patterns[" .. i .. "]", List, "1 to 16 directions from -360 to 360, the first 0", "its default")
            S.patterns[i] = Copy(DEFAULT_PATTERNS[i])
        end
    end

    local Chain = Sub("chain")
    S.chain = {
        swings = Whole("chain.swings", Chain.swings, 1, 50, 12),
        range = Number("chain.range", Chain.range, 300, 10000, 2000),
    }

    local Kit = Sub("kit")
    S.kit = { at_cycle_start = Bool("kit.at_cycle_start", Kit.at_cycle_start, true), items = {} }
    if Kit.items == nil then
        S.kit.items = Copy(Core.KIT)
    elseif type(Kit.items) ~= "table" then
        Warn("kit.items", Kit.items, "a list of item names", "the fabricator's seven")
        S.kit.items = Copy(Core.KIT)
    else
        for _, Name in ipairs(Kit.items) do
            if type(Name) == "string" and Core.ITEMS[Name] then
                S.kit.items[#S.kit.items + 1] = Name
            else
                W[#W + 1] = string.format("kit.items: %s is not a melee item; dropped", Show(Name))
            end
        end
    end

    local Items = Sub("items")
    S.items = {}
    for _, Key in ipairs(SortedKeys(Items)) do
        local Spec, V = Core.SCALED[Key], Items[Key]
        if not Spec then
            W[#W + 1] = string.format("items.%s: not an item number the mod can scale; dropped", Key)
        elseif IsNumber(V, Spec.min, Spec.max) then
            S.items[Key] = V
        else
            W[#W + 1] = string.format("items.%s: %s is not a number from %s to %s; the game's %s is kept",
                Key, Show(V), G(Spec.min), G(Spec.max), G(Spec.game))
        end
    end

    local Repair = Sub("repair")
    S.repair = { on = Bool("repair.on", Repair.on, false), hold_at = 0.99 }
    if Repair.hold_at ~= nil then
        if IsNumber(Repair.hold_at, 0, 1.0) and Repair.hold_at > 0 then
            S.repair.hold_at = Repair.hold_at
        else
            Warn("repair.hold_at", Repair.hold_at, "a number above 0 and at most 1", "0.99")
        end
    end

    S.melee_key = Text("melee_key", Raw.melee_key, "auto")
    local Keys = Sub("keys")
    S.keys = { toggle = Text("keys.toggle", Keys.toggle, "F4"), cleave = Text("keys.cleave", Keys.cleave, "F3") }

    for _, Key in ipairs(SortedKeys(Raw)) do
        if not TOP_KEYS[Key] then W[#W + 1] = string.format("%s: not a setting; ignored", Key) end
    end
    return S, W
end

-- Core.Values(Settings) -> what the levels ask the mod to apply. nil means "the game's own, write
-- nothing". With the mod off, nothing is asked.
function Core.Values(S)
    local V = { speed = nil, cooldown = nil, clearCooldown = false, airSwings = nil, hitStop = true }
    if not S.enabled then return V end
    if S.speed > 0 then V.speed = S.levels.speed[S.speed + 1] end
    if S.rate > 0 then
        local Cooldown = S.levels.cooldown[S.rate + 1]
        if Cooldown == 0 then V.clearCooldown = true else V.cooldown = Cooldown end
        V.airSwings = S.air_swings
    end
    V.hitStop = S.hit_stop
    return V
end

local function OnOff(Flag) return Flag and "on" or "off" end

-- Core.StatusLines(Settings, Warnings) -> the lines `blade` prints.
function Core.StatusLines(S, Warnings)
    Warnings = Warnings or {}
    local L = {}
    L[#L + 1] = "AtropianBlade " .. Core.VERSION .. ": " .. OnOff(S.enabled)
    if S.speed == 0 then
        L[#L + 1] = "speed 0: the game's"
    else
        L[#L + 1] = string.format("speed %d: x%s", S.speed, G(S.levels.speed[S.speed + 1]))
    end
    if S.rate == 0 then
        L[#L + 1] = "rate 0: the game's"
    else
        local Cooldown = S.levels.cooldown[S.rate + 1]
        if Cooldown == 0 then
            L[#L + 1] = string.format("rate %d: no cooldown, swings per jump %d", S.rate, S.air_swings)
        else
            L[#L + 1] = string.format("rate %d: cooldown %s s, swings per jump %d", S.rate, G(Cooldown), S.air_swings)
        end
    end
    if S.cleave == 0 then
        L[#L + 1] = "cleave 0: off"
    elseif S.cleave == 4 then
        L[#L + 1] = string.format("cleave 4: chain of up to %d swings within %s", S.chain.swings, G(S.chain.range))
    else
        local Directions = {}
        for i, D in ipairs(S.patterns[S.cleave]) do Directions[i] = G(D) end
        L[#L + 1] = string.format("cleave %d: %d swings at %s", S.cleave, #Directions, table.concat(Directions, ", "))
    end
    L[#L + 1] = string.format("hold %s, hit-stop %s, camera %s", OnOff(S.hold), OnOff(S.hit_stop), S.camera)
    L[#L + 1] = (S.kit.at_cycle_start and "kit at cycle start: " or "kit on command only: ")
        .. (#S.kit.items > 0 and table.concat(S.kit.items, ", ") or "none")
    local Scaled = {}
    for _, Key in ipairs(SortedKeys(S.items)) do Scaled[#Scaled + 1] = Key .. " " .. G(S.items[Key]) end
    L[#L + 1] = "scaled items: " .. (#Scaled > 0 and table.concat(Scaled, ", ") or "none")
    L[#L + 1] = string.format("auto-repair %s (holds %s)", OnOff(S.repair.on), G(S.repair.hold_at))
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

-- The angle between two directions, 0 to 180.
function Core.AngleDiff(A, B)
    return math.abs(Core.Wrap(A - B))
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

-- A swing's slice of the arc: half the smallest angle from its direction to any other direction of
-- the pattern, so each enemy belongs to one swing (DESIGN.md, "How a swing is aimed"). 180 for a
-- pattern of one.
function Core.Slice(Directions, Index)
    local Smallest = 360
    for i, D in ipairs(Directions) do
        if i ~= Index then
            local Gap = Core.AngleDiff(Directions[Index], D)
            if Gap < Smallest then Smallest = Gap end
        end
    end
    return Smallest / 2
end

-- The pattern the cleave level asks for. "none" also when the mod is off.
function Core.Pattern(S)
    if not S.enabled or S.cleave == 0 then return { kind = "none" } end
    if S.cleave == 4 then
        return { kind = "chain", swings = S.chain.swings, range = S.chain.range, slice = 10 }
    end
    local Directions, Slices = Copy(S.patterns[S.cleave]), {}
    for i = 1, #Directions do Slices[i] = Core.Slice(Directions, i) end
    return { kind = "fan", directions = Directions, slices = Slices }
end

-- How much integrity to heal so that it is back at HoldAt; 0 when it is there or above, or unknown.
function Core.Repair(Health, HoldAt)
    if type(Health) ~= "number" or type(HoldAt) ~= "number" or Health ~= Health then return 0 end
    local Now = Health > 0 and Health or 0
    if Now >= HoldAt then return 0 end
    return HoldAt - Now
end

return Core
