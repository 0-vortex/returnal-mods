-- SpeedrunKit core: the trait data and the rules logic. It makes no UE4SS calls, so its tests
-- (srk_tests.lua) run in any Lua 5.4 as well as in game.
--
-- The data is the game's own, read from GunTraitSpawnDataTable and EGunTraitType (Steam build of
-- 25 Apr 2023) by the reverse-engineering session: returnal-save-editor,
-- research/reverse-engineering/weapon-traits.md and README.md RE-064 to RE-068.

local Core = {}

Core.VERSION = "0.1.0"

-- EGunTraitType: the value a trait has in the table and in saves, and its internal name.
Core.TRAITS = {
    [0] = "NONE", [1] = "HomingRocket", [2] = "Ricochet", [3] = "Piercing", [4] = "SnubNoseBarrel",
    [5] = "DamageOverTime", [6] = "Shrapnel", [7] = "BurstedShots", [8] = "PowerShot",
    [9] = "InstantReloadChance", [10] = "Super Traktori 8000", [11] = "AltFire_Grenade",
    [12] = "AltFire_Lightning", [13] = "AltFire_BreakShot", [14] = "AltFire_CriticalShot_DEPRECATED",
    [15] = "AltFire_LandMine", [16] = "AltFire_Sniper", [17] = "Shield", [18] = "HighCaliber",
    [19] = "WindUp", [20] = "CriticalHit", [21] = "Payload", [22] = "HyperAccuracy", [23] = "Enfeeble",
    [24] = "LifeLeech", [25] = "SecondaryBullets", [26] = "Retarget", [27] = "StasisLock",
    [28] = "Turret", [29] = "Flak", [30] = "SlugShot", [31] = "RapidFire", [32] = "Stagger",
    [33] = "PrecisionBonus", [34] = "HealthDrop", [35] = "MoneyDrop", [36] = "MeleeBonus",
    [37] = "LifeTime", [38] = "Ammo", [39] = "ConnectivityBonus", [40] = "MeleeSynergy",
    [41] = "ExtraProficiency", [42] = "InstaObolites", [43] = "FullAuto", [44] = "EmpoweredSalvo",
    [45] = "AdrenalineBonus", [46] = "AltFireBonus", [47] = "BulletDestroyer", [48] = "ChargingBonus",
    [49] = "BouncingProjectiles", [50] = "PoisonTrail", [51] = "GooDuration", [52] = "ExplodingBullets",
    [53] = "Pestilence", [54] = "StickyGoo", [55] = "ShieldingGoo", [56] = "BulletPortal",
    [57] = "Miasma", [58] = "ReturnDamage", [59] = "OboliteCollection", [60] = "DamageBonus",
    [61] = "LargeBullets", [62] = "DamageMitigation", [63] = "OboliteGenerator", [64] = "ExplosionSize",
    [65] = "AttachingProjectile", [66] = "GravityNegate", [67] = "DoubleExplosion",
    [68] = "SimmeringBomb", [69] = "AltFire_TentacleGun", [70] = "AltFire_BugGun",
    [71] = "AltFire_BeamGun", [72] = "AltFire_WaveGun", [73] = "FireRate",
    [74] = "AltFire_HomingBarrage", [75] = "AltFire_HorizontalBlast", [76] = "AltFire_VerticalBlast",
    [77] = "AltFire_CurvingShots", [78] = "AuxiliaryProjectiles", [79] = "CombatAptitude",
    [80] = "Waves", [81] = "BeamTurret", [82] = "Oscillator",
}

-- In-game English names, by weapon row and trait value, and for alt-fires by value. Empty until
-- they are read from the game's texts; the rules accept them as well as the internal names.
Core.DISPLAY = {}
Core.ALTFIRE_DISPLAY = {}

-- The table's rows, one per weapon class.
Core.WEAPONS = {
    { short = "Pistol", row = "BP_Player_Pistol_WithTraits_C" },
    { short = "BionicShotgun", row = "BP_Player_BionicShotgun_WithTraits_C" },
    { short = "GooGun", row = "BP_Player_GooGun_WithTraits_C" },
    { short = "KineticRifle", row = "BP_Player_KineticRifle_WithTraits_C" },
    { short = "PinPointer", row = "BP_Player_PinPointer_WithTraits_C" },
    { short = "ShellCaster", row = "BP_Player_ShellCaster_WithTraits_C" },
    { short = "PylonLauncher", row = "BP_Player_PylonLauncher_WithTraits_C" },
    { short = "RocketLauncher", row = "BP_Player_RocketLauncher_WithTraits_C" },
    { short = "DiscLauncher", row = "BP_Player_DiscLauncher_WithTraits_C" },
    { short = "CrystalGun", row = "BP_Player_CrystalGun_WithTraits_C" },
}

-- A row's pools, and the key each has in a rules file.
Core.POOLS = { "AltFire", "Tier1", "Tier2", "Tier3", "Tier4" }
Core.POOL_KEYS = { AltFire = "altfire", Tier1 = "tier1", Tier2 = "tier2", Tier3 = "tier3", Tier4 = "tier4" }

-- The shipped pools, as trait values in table order. Every entry ships with Chance 1.
Core.ALTFIRES = { 11, 12, 13, 15, 16, 69, 71, 72, 74, 75, 76 }
Core.SHIPPED = {
    BP_Player_Pistol_WithTraits_C = { Tier1 = { 1, 4, 2 }, Tier2 = { 7, 3 }, Tier3 = { 8, 6 }, Tier4 = { 5, 9 } },
    BP_Player_BionicShotgun_WithTraits_C = { Tier1 = { 22, 30, 4 }, Tier2 = { 31, 29 }, Tier3 = { 33, 32 }, Tier4 = { 21, 3 } },
    BP_Player_GooGun_WithTraits_C = { Tier1 = { 49, 50, 51 }, Tier2 = { 52, 38 }, Tier3 = { 53, 55 }, Tier4 = { 56, 57 } },
    BP_Player_KineticRifle_WithTraits_C = { Tier1 = { 17, 20, 2 }, Tier2 = { 18, 19 }, Tier3 = { 24, 21 }, Tier4 = { 22, 79 } },
    BP_Player_PinPointer_WithTraits_C = { Tier1 = { 3, 26, 80 }, Tier2 = { 5, 6 }, Tier3 = { 81, 25 }, Tier4 = { 82, 28 } },
    BP_Player_ShellCaster_WithTraits_C = { Tier1 = { 73, 67, 49 }, Tier2 = { 6, 65 }, Tier3 = { 38, 66 }, Tier4 = { 78, 68 } },
    BP_Player_PylonLauncher_WithTraits_C = { Tier1 = { 34, 35, 7 }, Tier2 = { 60, 73 }, Tier3 = { 38, 36 }, Tier4 = { 40, 17 } },
    BP_Player_RocketLauncher_WithTraits_C = { Tier1 = { 42, 41, 20 }, Tier2 = { 38, 6 }, Tier3 = { 30, 43 }, Tier4 = { 21, 44 } },
    BP_Player_DiscLauncher_WithTraits_C = { Tier1 = { 45, 21, 46 }, Tier2 = { 7, 38 }, Tier3 = { 6, 26 }, Tier4 = { 47, 48 } },
    BP_Player_CrystalGun_WithTraits_C = { Tier1 = { 38, 59, 32 }, Tier2 = { 62, 61 }, Tier3 = { 58, 29 }, Tier4 = { 60, 63 } },
}

-- Names compare without case, spaces, underscores, hyphens, dots or apostrophes.
local function Key(Name)
    return (string.lower(tostring(Name)):gsub("[%s_%-%.']", ""))
end

local function WeaponByRow(Row)
    for _, W in ipairs(Core.WEAPONS) do
        if W.row == Row then return W end
    end
    return nil
end

function Core.FindWeapon(Name)
    local K = Key(Name)
    for _, W in ipairs(Core.WEAPONS) do
        if Key(W.short) == K or Key(W.row) == K then return W end
    end
    return nil
end

-- The name a trait is shown with: the in-game name if known, else the internal one.
function Core.NameOf(Row, Type)
    local Display = Core.DISPLAY[Row] and Core.DISPLAY[Row][Type] or Core.ALTFIRE_DISPLAY[Type]
    return Display or Core.TRAITS[Type] or ("type " .. tostring(Type))
end

-- Every name an entry answers to.
local function Accepts(Row, Type, Given)
    local K = Key(Given)
    local Internal = Core.TRAITS[Type]
    if Internal then
        if Key(Internal) == K then return true end
        local Short = Internal:match("^AltFire_(.+)$")
        if Short and Key(Short) == K then return true end
    end
    local Display = Core.DISPLAY[Row] and Core.DISPLAY[Row][Type]
    if Display and Key(Display) == K then return true end
    local AltDisplay = Core.ALTFIRE_DISPLAY[Type]
    if AltDisplay and Key(AltDisplay) == K then return true end
    return false
end

local function IndexOf(Entries, Given, Row)
    for i, E in ipairs(Entries) do
        if Accepts(Row, E.type, Given) then return i end
    end
    return nil
end

local function Options(Entries, Row)
    local Names = {}
    for i, E in ipairs(Entries) do Names[i] = Core.NameOf(Row, E.type) end
    return table.concat(Names, ", ")
end

local function Fmt(Number)
    return string.format("%g", Number)
end

-- "HomingRocket 0, SnubNoseBarrel 0, Ricochet 1"
function Core.Describe(Row, Pool, Entries, Chances)
    local Parts = {}
    for i, E in ipairs(Entries) do
        local C = Chances and Chances[i]
        Parts[i] = Core.NameOf(Row, E.type) .. " " .. (C ~= nil and Fmt(C) or "?")
    end
    return table.concat(Parts, ", ")
end

-- The shipped table as plain data: Pools[row][pool] = { { type = value, chance = 1 }, ... }.
function Core.ShippedPools()
    local Pools = {}
    for _, W in ipairs(Core.WEAPONS) do
        local R = {}
        for _, Pool in ipairs(Core.POOLS) do
            local Types = (Pool == "AltFire") and Core.ALTFIRES or Core.SHIPPED[W.row][Pool]
            local List = {}
            for i, T in ipairs(Types) do List[i] = { type = T, chance = 1 } end
            R[Pool] = List
        end
        Pools[W.row] = R
    end
    return Pools
end

-- Rows in a fixed order: the known weapons first, then any others by name.
local function OrderedRows(Pools)
    local Rows, Seen = {}, {}
    for _, W in ipairs(Core.WEAPONS) do
        if Pools[W.row] then
            Rows[#Rows + 1] = W.row
            Seen[W.row] = true
        end
    end
    local Others = {}
    for Row in pairs(Pools) do
        if not Seen[Row] then Others[#Others + 1] = Row end
    end
    table.sort(Others)
    for _, Row in ipairs(Others) do Rows[#Rows + 1] = Row end
    return Rows
end

local function SortedKeys(T)
    local Keys = {}
    for K in pairs(T) do Keys[#Keys + 1] = K end
    table.sort(Keys, function(A, B) return tostring(A) < tostring(B) end)
    return Keys
end

-- A list of names from a rules value that may be a name or a list of names.
local function NameList(Value, Where, Warn)
    if Value == nil then return {} end
    if type(Value) == "string" then return { Value } end
    if type(Value) ~= "table" then
        Warn("%s must be a list of names, not %s; ignored", Where, type(Value))
        return {}
    end
    local List = {}
    for _, N in ipairs(Value) do
        if type(N) == "string" then List[#List + 1] = N
        else Warn("%s: %s is not a name; ignored", Where, tostring(N)) end
    end
    return List
end

-- What a pool's rule asks for: index -> chance, or nil to keep the game's chances.
local function Wanted(Spec, Entries, Row, Where, Warn)
    local Items = {}
    if type(Spec) == "string" then
        Items[1] = { name = Spec, chance = 1 }
    elseif type(Spec) == "table" then
        for _, N in ipairs(Spec) do
            if type(N) == "string" then Items[#Items + 1] = { name = N, chance = 1 }
            else Warn("%s: %s is not a name; ignored", Where, tostring(N)) end
        end
        for _, K in ipairs(SortedKeys(Spec)) do
            if type(K) == "string" then
                local V = Spec[K]
                if type(V) == "number" and V >= 0 then Items[#Items + 1] = { name = K, chance = V }
                else Warn("%s: the chance for %q must be a number of 0 or more, not %s; ignored", Where, K, tostring(V)) end
            end
        end
    else
        Warn("%s must be a name or a list of names, not %s; the game's chances are kept", Where, type(Spec))
        return nil
    end
    local Result, Matched = {}, false
    for _, Item in ipairs(Items) do
        local i = IndexOf(Entries, Item.name, Row)
        if i then
            Result[i] = Item.chance
            Matched = true
        else
            Warn("%s: %q is not in this pool (options: %s)", Where, Item.name, Options(Entries, Row))
        end
    end
    if not Matched then
        if #Items > 0 then Warn("%s: nothing in the rule matched, so the game's chances are kept", Where) end
        return nil
    end
    return Result
end

-- Resolves a rules table against the shipped pools.
-- Pools[row][pool] = { { type =, chance = }, ... } holds the game's own chances.
-- Returns Plan[row][pool][i] = chance for every entry, and a list of warnings.
function Core.Resolve(Rules, Pools)
    Rules = type(Rules) == "table" and Rules or {}
    local Plan, Warnings = {}, {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end

    -- The rules for each weapon, by row.
    local ByRow = {}
    if Rules.weapons ~= nil and type(Rules.weapons) ~= "table" then
        Warn("weapons must be a table; ignored")
    elseif type(Rules.weapons) == "table" then
        for _, Name in ipairs(SortedKeys(Rules.weapons)) do
            local W = Core.FindWeapon(Name)
            local R = Rules.weapons[Name]
            if not W then
                local Known = {}
                for i, K in ipairs(Core.WEAPONS) do Known[i] = K.short end
                Warn("weapons: %q is not a weapon (weapons: %s); ignored", tostring(Name), table.concat(Known, ", "))
            elseif type(R) ~= "table" then
                Warn("weapons.%s must be a table; ignored", W.short)
            else
                if ByRow[W.row] then Warn("weapons.%s is given twice; one of them is used", W.short) end
                ByRow[W.row] = R
            end
        end
    end

    local Disabled = NameList(Rules.disabled_altfires, "disabled_altfires", Warn)
    local DisabledMatched = {}

    for _, Row in ipairs(OrderedRows(Pools)) do
        local W = WeaponByRow(Row)
        local Label = W and W.short or Row
        local R = ByRow[Row] or {}
        local Never = NameList(R.never, Label .. " never", Warn)
        local NeverMatched = {}
        Plan[Row] = {}
        for _, Pool in ipairs(Core.POOLS) do
            local Entries = Pools[Row][Pool]
            if Entries then
                local Where = Label .. " " .. Core.POOL_KEYS[Pool]
                local Chances = {}
                for i, E in ipairs(Entries) do Chances[i] = E.chance end
                local Spec = R[Core.POOL_KEYS[Pool]]
                if Spec ~= nil then
                    local Want = Wanted(Spec, Entries, Row, Where, Warn)
                    if Want then
                        for i = 1, #Entries do Chances[i] = Want[i] or 0 end
                    end
                end
                for _, N in ipairs(Never) do
                    local i = IndexOf(Entries, N, Row)
                    if i then
                        Chances[i] = 0
                        NeverMatched[N] = true
                    end
                end
                if Pool == "AltFire" then
                    for _, N in ipairs(Disabled) do
                        local i = IndexOf(Entries, N, Row)
                        if i then
                            Chances[i] = 0
                            DisabledMatched[N] = true
                        end
                    end
                end
                local Any = false
                for i = 1, #Entries do
                    Chances[i] = tonumber(Chances[i]) or 0
                    if Chances[i] > 0 then Any = true end
                end
                if #Entries > 0 and not Any then
                    Warn("%s: every chance is 0, so %s", Where,
                        Pool == "AltFire" and "this weapon gets no alt-fire" or "this tier gives no trait")
                end
                Plan[Row][Pool] = Chances
            end
        end
        for _, N in ipairs(Never) do
            if not NeverMatched[N] then Warn("%s never: %q is in none of its pools", Label, N) end
        end
    end
    for _, N in ipairs(Disabled) do
        if not DisabledMatched[N] then Warn("disabled_altfires: %q is in no weapon's alt-fire pool", N) end
    end
    return Plan, Warnings
end

-- The game's own trait switches (RE-068), from a rules table. Every switch is set each time, so
-- the rules file alone decides them; a missing key means the game's default.
function Core.Switches(Rules)
    Rules = type(Rules) == "table" and Rules or {}
    local S = { disable_locked_traits = false, force_trait_level = -1, one_kill_level_up = false }
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    for _, Name in ipairs({ "disable_locked_traits", "one_kill_level_up" }) do
        local V = Rules[Name]
        if V ~= nil then
            if type(V) == "boolean" then S[Name] = V
            else Warn("%s must be true or false, not %s; false is used", Name, tostring(V)) end
        end
    end
    local L = Rules.trait_level
    if L ~= nil then
        if L == -1 or L == 1 or L == 2 or L == 3 then S.force_trait_level = math.floor(L)
        else Warn("trait_level must be -1 (the game's rules) or 1 to 3, not %s; -1 is used", tostring(L)) end
    end
    return S, Warnings
end

-- Differences between a live table and the shipped copy above, e.g. after a game update.
function Core.CompareShipped(Pools)
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    for _, W in ipairs(Core.WEAPONS) do
        local R = Pools[W.row]
        if not R then
            Warn("the game's table has no row %s", W.row)
        else
            for _, Pool in ipairs(Core.POOLS) do
                local Expected = (Pool == "AltFire") and Core.ALTFIRES or Core.SHIPPED[W.row][Pool]
                local Actual = {}
                for i, E in ipairs(R[Pool] or {}) do Actual[i] = tostring(E.type) end
                local Want = {}
                for i, T in ipairs(Expected) do Want[i] = tostring(T) end
                if table.concat(Actual, ",") ~= table.concat(Want, ",") then
                    Warn("%s %s differs from SpeedrunKit's copy (a game update?): %s, expected %s",
                        W.short, Core.POOL_KEYS[Pool], table.concat(Actual, ","), table.concat(Want, ","))
                end
            end
        end
    end
    for Row in pairs(Pools) do
        if not WeaponByRow(Row) then Warn("the game's table has a row SpeedrunKit does not know: %s", tostring(Row)) end
    end
    return Warnings
end

return Core
