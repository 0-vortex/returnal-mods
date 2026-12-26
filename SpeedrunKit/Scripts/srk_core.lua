-- SpeedrunKit core: the trait data and the rules logic. It makes no UE4SS calls, so its tests
-- (srk_tests.lua) run in any Lua 5.4 as well as in game.
--
-- The data is the game's own, read from GunTraitSpawnDataTable and EGunTraitType (Steam build of
-- 25 Apr 2023) by the reverse-engineering session: returnal-save-editor,
-- research/reverse-engineering/weapon-traits.md and README.md RE-064 to RE-068.

local Core = {}

Core.VERSION = "0.10.0"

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

-- In-game English names, from the game's own texts (returnal-save-editor,
-- research/reverse-engineering/weapon-traits-names.md, RE-072). The same trait value has a different
-- name, and often a different effect, on each weapon, so names are kept per weapon. The rules accept
-- these names as well as the internal ones.
Core.WEAPON_NAMES = {
    BP_Player_Pistol_WithTraits_C = "Modified Sidearm SD-M8",
    BP_Player_BionicShotgun_WithTraits_C = "Spitmaw Blaster",
    BP_Player_GooGun_WithTraits_C = "Rotgland Lobber",
    BP_Player_KineticRifle_WithTraits_C = "Tachyomatic Carbine",
    BP_Player_PinPointer_WithTraits_C = "Hollowseeker",
    BP_Player_ShellCaster_WithTraits_C = "Pyroshell Caster",
    BP_Player_PylonLauncher_WithTraits_C = "Electropylon Driver",
    BP_Player_RocketLauncher_WithTraits_C = "Thermogenic Launcher",
    BP_Player_DiscLauncher_WithTraits_C = "Coilspine Shredder",
    BP_Player_CrystalGun_WithTraits_C = "Dreadbound",
}
Core.DISPLAY = {
    BP_Player_Pistol_WithTraits_C = {
        [1] = "Homing Missile", -- tier 1, HomingRocket
        [4] = "Snubnose Barrel", -- tier 1, SnubNoseBarrel
        [2] = "Ricochet", -- tier 1, Ricochet
        [7] = "Burst Fire", -- tier 2, BurstedShots
        [3] = "Piercing", -- tier 2, Piercing
        [8] = "Charging Shot", -- tier 3, PowerShot
        [6] = "Shrapnel", -- tier 3, Shrapnel
        [5] = "Serrated Projectiles", -- tier 4, DamageOverTime
        [9] = "Hit Reload", -- tier 4, InstantReloadChance
    },
    BP_Player_BionicShotgun_WithTraits_C = {
        [22] = "Narrow Maw", -- tier 1, HyperAccuracy
        [30] = "Slug Shot", -- tier 1, SlugShot
        [4] = "Wide Maw", -- tier 1, SnubNoseBarrel
        [31] = "Rapid Spitter", -- tier 2, RapidFire
        [29] = "Explosive Spit", -- tier 2, Flak
        [33] = "Backsplash", -- tier 3, PrecisionBonus
        [32] = "Critical Stagger", -- tier 3, Stagger
        [21] = "Acid Clouds", -- tier 4, Payload
        [3] = "Piercing Spit", -- tier 4, Piercing
    },
    BP_Player_GooGun_WithTraits_C = {
        [49] = "Bouncing Rot", -- tier 1, BouncingProjectiles
        [50] = "Trailing Rot", -- tier 1, PoisonTrail
        [51] = "Durable Rot", -- tier 1, GooDuration
        [52] = "Explosive Rot", -- tier 2, ExplodingBullets
        [38] = "Enlarged Chamber", -- tier 2, Ammo
        [53] = "Caustic Rot", -- tier 3, Pestilence
        [55] = "Protective Rot", -- tier 3, ShieldingGoo
        [56] = "Portal Rot", -- tier 4, BulletPortal
        [57] = "Tendril Rot", -- tier 4, Miasma
    },
    BP_Player_KineticRifle_WithTraits_C = {
        [17] = "Hardened", -- tier 1, Shield
        [20] = "Critical Hit", -- tier 1, CriticalHit
        [2] = "Armor Piercing", -- tier 1, Ricochet
        [18] = "High Caliber", -- tier 2, HighCaliber
        [19] = "Rising Pitch", -- tier 2, WindUp
        [24] = "Leech Rounds", -- tier 3, LifeLeech
        [21] = "Payload Rounds", -- tier 3, Payload
        [22] = "Hyper-accurate", -- tier 4, HyperAccuracy
        [79] = "Accelerated", -- tier 4, CombatAptitude
    },
    BP_Player_PinPointer_WithTraits_C = {
        [3] = "Phasing Rounds", -- tier 1, Piercing
        [26] = "Retarget", -- tier 1, Retarget
        [80] = "Waves", -- tier 1, Waves
        [5] = "Serrated Projectiles", -- tier 2, DamageOverTime
        [6] = "Shrapnel", -- tier 2, Shrapnel
        [81] = "Portal Beam", -- tier 3, BeamTurret
        [25] = "Split Stream", -- tier 3, SecondaryBullets
        [82] = "Oscillator", -- tier 4, Oscillator
        [28] = "Portal Turret", -- tier 4, Turret
    },
    BP_Player_ShellCaster_WithTraits_C = {
        [73] = "Streamlined Chamber", -- tier 1, FireRate
        [67] = "Secondary Explosion", -- tier 1, DoubleExplosion
        [49] = "Bouncy Projectiles", -- tier 1, BouncingProjectiles
        [6] = "Seeking Flares", -- tier 2, Shrapnel
        [65] = "Sticky Bonus", -- tier 2, AttachingProjectile
        [38] = "Enlarged Chamber", -- tier 3, Ammo
        [66] = "Anti-gravity Projectiles", -- tier 3, GravityNegate
        [78] = "Auxiliary Projectiles", -- tier 4, AuxiliaryProjectiles
        [68] = "Simmering Explosion", -- tier 4, SimmeringBomb
    },
    BP_Player_PylonLauncher_WithTraits_C = {
        [34] = "Silphium Extractor", -- tier 1, HealthDrop
        [35] = "Obolite Extractor", -- tier 1, MoneyDrop
        [7] = "Pylon Web", -- tier 1, BurstedShots
        [60] = "Finisher", -- tier 2, DamageBonus
        [73] = "Streamlined Chamber", -- tier 2, FireRate
        [38] = "Enlarged Chamber", -- tier 3, Ammo
        [36] = "Blade Harmonizer", -- tier 3, MeleeBonus
        [40] = "Blade Pulse", -- tier 4, MeleeSynergy
        [17] = "Protective Pylons", -- tier 4, Shield
    },
    BP_Player_RocketLauncher_WithTraits_C = {
        [42] = "Obolite Magnet", -- tier 1, InstaObolites
        [41] = "Easy to Use", -- tier 1, ExtraProficiency
        [20] = "Critical Rockets", -- tier 1, CriticalHit
        [38] = "Enlarged Chamber", -- tier 2, Ammo
        [6] = "Replicating Hits", -- tier 2, Shrapnel
        [30] = "Mega Rocket", -- tier 3, SlugShot
        [43] = "Full Auto", -- tier 3, FullAuto
        [21] = "Thermite Rockets", -- tier 4, Payload
        [44] = "Tail Fire", -- tier 4, EmpoweredSalvo
    },
    BP_Player_DiscLauncher_WithTraits_C = {
        [45] = "Adrenaline Discs", -- tier 1, AdrenalineBonus
        [21] = "Shattering Discs", -- tier 1, Payload
        [46] = "Alt-Fire Cooling", -- tier 1, AltFireBonus
        [7] = "Twin Discs", -- tier 2, BurstedShots
        [38] = "Enlarged Chamber", -- tier 2, Ammo
        [6] = "Splitting Discs", -- tier 3, Shrapnel
        [26] = "Retarget", -- tier 3, Retarget
        [47] = "Negating Discs", -- tier 4, BulletDestroyer
        [48] = "Enhanced Charge", -- tier 4, ChargingBonus
    },
    BP_Player_CrystalGun_WithTraits_C = {
        [38] = "Fourth Shard", -- tier 1, Ammo
        [59] = "Obolite Magnet", -- tier 1, OboliteCollection
        [32] = "Staggering", -- tier 1, Stagger
        [62] = "Protection Steal", -- tier 2, DamageMitigation
        [61] = "Expanding Shards", -- tier 2, LargeBullets
        [58] = "Returning Damage", -- tier 3, ReturnDamage
        [29] = "Explosive Shards", -- tier 3, Flak
        [60] = "Damage Steal", -- tier 4, DamageBonus
        [63] = "Obolite Generator", -- tier 4, OboliteGenerator
    },
}
Core.ALTFIRE_DISPLAY = {
    [11] = "Blast Shell", -- AltFire_Grenade
    [12] = "Shockstream", -- AltFire_Lightning
    [13] = "Shieldbreaker", -- AltFire_BreakShot
    [14] = "Critical Shot", -- AltFire_CriticalShot_DEPRECATED
    [15] = "Proximity Mine", -- AltFire_LandMine
    [16] = "Killsight", -- AltFire_Sniper
    [69] = "Tendrilpod", -- AltFire_TentacleGun
    [70] = "Swarm", -- AltFire_BugGun
    [71] = "Voidbeam", -- AltFire_BeamGun
    [72] = "Doombringer", -- AltFire_WaveGun
    [74] = "Trackerswarm", -- AltFire_HomingBarrage
    [75] = "Horizontal Barrage", -- AltFire_HorizontalBlast
    [76] = "Vertical Barrage", -- AltFire_VerticalBlast
    [77] = "Curving Shots", -- AltFire_CurvingShots
}
-- Other names a weapon answers to in a rules file.
Core.WEAPON_ALIASES = {
    BP_Player_Pistol_WithTraits_C = { "Modified Sidearm", "Sidearm" },
}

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

-- A weapon by its short name, its row, its in-game name or an alias.
function Core.FindWeapon(Name)
    local K = Key(Name)
    for _, W in ipairs(Core.WEAPONS) do
        if Key(W.short) == K or Key(W.row) == K then return W end
        if Core.WEAPON_NAMES[W.row] and Key(Core.WEAPON_NAMES[W.row]) == K then return W end
        for _, Alias in ipairs(Core.WEAPON_ALIASES[W.row] or {}) do
            if Key(Alias) == K then return W end
        end
    end
    return nil
end

-- A weapon by any of its names (Core.FindWeapon), or else by one word of its in-game name ("spitmaw",
-- "carbine") or the start of it (at least 3 letters), when that fits one weapon only.
-- Returns the weapon, or nil and the weapons that fit.
function Core.FindWeaponLoose(Name)
    local Exact = Core.FindWeapon(Name)
    if Exact then return Exact end
    local K = Key(Name)
    local Hits = {}
    if K == "" then return nil, Hits end
    for _, W in ipairs(Core.WEAPONS) do
        local Display = Core.WEAPON_NAMES[W.row] or ""
        local Fits = #K >= 3 and Key(Display):sub(1, #K) == K
        for Word in Display:gmatch("%S+") do
            if Key(Word) == K then Fits = true end
        end
        if Fits then Hits[#Hits + 1] = W end
    end
    if #Hits == 1 then return Hits[1] end
    return nil, Hits
end

-- A weapon's pickup class, as the game's SpawnActor cheat takes it.
function Core.PickupClass(Row)
    local W = WeaponByRow(Row)
    if not W then return nil end
    local Name = "BP_ColWpn_" .. W.short .. "_WithTraits"
    return "/Game/Gameplay/Collectibles/Weapons/" .. Name .. "." .. Name .. "_C"
end

-- A weapon's own class, the one a player holds and PlayerCharacter.DefaultGun takes (RE-165): its
-- object path, and the asset path LoadAsset takes when it isn't loaded yet.
function Core.WeaponClass(Row)
    local W = WeaponByRow(Row)
    if not W then return nil end
    local Name = (Row:gsub("_C$", ""))
    local Package = "/Game/Gameplay/PlayerWeapons/" .. W.short .. "/" .. Name
    return Package .. "." .. Row, Package .. "." .. Name
end

-- The name a weapon is shown with.
function Core.WeaponName(Row)
    local W = WeaponByRow(Row)
    return Core.WEAPON_NAMES[Row] or (W and W.short) or tostring(Row)
end

-- The name a trait is shown with: its in-game name on that weapon if known, else the internal one.
function Core.NameOf(Row, Type)
    local Display = Core.DISPLAY[Row] and Core.DISPLAY[Row][Type] or Core.ALTFIRE_DISPLAY[Type]
    return Display or Core.TRAITS[Type] or ("type " .. tostring(Type))
end

local function MatchesDisplay(Row, Type, K)
    local Display = Core.DISPLAY[Row] and Core.DISPLAY[Row][Type]
    if Display and Key(Display) == K then return true end
    local AltDisplay = Core.ALTFIRE_DISPLAY[Type]
    return AltDisplay ~= nil and Key(AltDisplay) == K
end

local function MatchesInternal(Type, K)
    local Internal = Core.TRAITS[Type]
    if not Internal then return false end
    if Key(Internal) == K then return true end
    local Short = Internal:match("^AltFire_(.+)$")
    return Short ~= nil and Key(Short) == K
end

-- The entry a name means: an in-game name on that weapon first, then an internal name.
local function IndexOf(Entries, Given, Row)
    local K = Key(Given)
    for i, E in ipairs(Entries) do
        if MatchesDisplay(Row, E.type, K) then return i end
    end
    for i, E in ipairs(Entries) do
        if MatchesInternal(E.type, K) then return i end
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

-- "Homing Missile 0, Snubnose Barrel 0, Ricochet 1"
function Core.Describe(Row, Pool, Entries, Chances)
    local Parts = {}
    for i, E in ipairs(Entries) do
        local C = Chances and Chances[i]
        Parts[i] = Core.NameOf(Row, E.type) .. " " .. (C ~= nil and Fmt(C) or "?")
    end
    return table.concat(Parts, ", ")
end

-- How many traits a weapon can roll under a plan (its tiers' entries above 0), and the count per tier.
function Core.Possible(RowPlan)
    local Total, PerTier = 0, {}
    for i, Pool in ipairs({ "Tier1", "Tier2", "Tier3", "Tier4" }) do
        local N = 0
        for _, C in ipairs(RowPlan and RowPlan[Pool] or {}) do
            if C > 0 then N = N + 1 end
        end
        PerTier[i] = N
        Total = Total + N
    end
    return Total, PerTier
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

-- The settings a rules file can have, and the keys of a weapon's table. Keys are matched like names,
-- so "Tier1", "tier_1" and "alt_fire" work; anything else is reported.
local SETTINGS = { "weapons", "disabled_altfires", "disable_locked_traits", "trait_level", "one_kill_level_up", "seeds",
    "random_lockdowns", "tower", "disabled_consumables", "rooms" }
local WEAPON_KEYS = { "altfire", "tier1", "tier2", "tier3", "tier4", "never" }

local function Canonical(List, Given)
    if type(Given) ~= "string" then return nil end
    local K = Key(Given)
    for _, Name in ipairs(List) do
        if Key(Name) == K then return Name end
    end
    return nil
end

-- The rules with every key spelled the canonical way and every weapon found by row:
-- { weapons = { [row] = { altfire =, tier1 =, ..., never = } }, disabled_altfires =, ... }.
function Core.Normalize(Rules)
    local Norm, Warnings = { weapons = {} }, {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    if Rules == nil then return Norm, Warnings end
    if type(Rules) ~= "table" then
        Warn("the rules must be a table, not %s; ignored", type(Rules))
        return Norm, Warnings
    end
    local Raw = {}
    for _, K in ipairs(SortedKeys(Rules)) do
        local Name = Canonical(SETTINGS, K)
        if not Name then
            Warn("unknown setting %q (settings: %s); ignored", tostring(K), table.concat(SETTINGS, ", "))
        elseif Raw[Name] ~= nil then
            Warn("%s is given twice; one of them is used", Name)
        else
            Raw[Name] = Rules[K]
        end
    end
    for _, Name in ipairs(SETTINGS) do
        if Name ~= "weapons" then Norm[Name] = Raw[Name] end
    end
    local Weapons = Raw.weapons
    if Weapons ~= nil and type(Weapons) ~= "table" then
        Warn("weapons must be a table; ignored")
    elseif type(Weapons) == "table" then
        for _, Name in ipairs(SortedKeys(Weapons)) do
            local W = Core.FindWeapon(Name)
            local R = Weapons[Name]
            if not W then
                local Known = {}
                for i, K in ipairs(Core.WEAPONS) do Known[i] = K.short .. " (" .. Core.WeaponName(K.row) .. ")" end
                Warn("weapons: %q is not a weapon (weapons: %s); ignored", tostring(Name), table.concat(Known, ", "))
            elseif type(R) ~= "table" then
                Warn("weapons.%s must be a table; ignored", W.short)
            else
                if Norm.weapons[W.row] then Warn("weapons.%s is given twice; one of them is used", W.short) end
                local NR = {}
                for _, K in ipairs(SortedKeys(R)) do
                    local KeyName = Canonical(WEAPON_KEYS, K)
                    if not KeyName then
                        Warn("weapons.%s: unknown key %q (keys: %s); ignored", W.short, tostring(K), table.concat(WEAPON_KEYS, ", "))
                    elseif NR[KeyName] ~= nil then
                        Warn("weapons.%s: %s is given twice; one of them is used", W.short, KeyName)
                    else
                        NR[KeyName] = R[K]
                    end
                end
                Norm.weapons[W.row] = NR
            end
        end
    end
    return Norm, Warnings
end

-- A set's tower part (its tower table), checked: nil when the set has none, and the Tower is then left
-- to the game, as before 0.6.0. Returns the part and its warnings. The part:
--   enabled: the set's rules apply in the Tower of Sisyphus while the game is offline (true unless false);
--   only: the main game is left to the game (false unless true);
--   start: the row of the weapon the Tower's door hands out instead of the pistol, or nil for the game's own.
--   layouts: the set's fixed Tower layouts as written (tower.layouts), or nil; srk_seeds' TowerNormalize reads them.
Core.TOWER_KEYS = { "enabled", "only", "start_weapon", "layouts" }
function Core.TowerPart(Raw)
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    if Raw == nil then return nil, Warnings end
    if type(Raw) ~= "table" then
        Warn("tower must be a table, not %s; the Tower is left to the game", type(Raw))
        return nil, Warnings
    end
    local Given = {}
    for _, K in ipairs(SortedKeys(Raw)) do
        local Name = Canonical(Core.TOWER_KEYS, K)
        if not Name then
            Warn("tower: unknown key %q (keys: %s); ignored", tostring(K), table.concat(Core.TOWER_KEYS, ", "))
        elseif Given[Name] ~= nil then
            Warn("tower: %s is given twice; one of them is used", Name)
        else
            Given[Name] = Raw[K]
        end
    end
    local Part = { enabled = true, only = false, start = nil, layouts = Given.layouts }
    for _, Key in ipairs({ "enabled", "only" }) do
        local Value = Given[Key]
        if Value ~= nil and type(Value) ~= "boolean" then
            Warn("tower.%s must be true or false, not %s; %s is used", Key, tostring(Value), tostring(Part[Key]))
        elseif Value ~= nil then
            Part[Key] = Value
        end
    end
    local Start = Given.start_weapon
    if Start ~= nil and Start ~= "" then
        local W = type(Start) == "string" and Core.FindWeapon(Start) or nil
        if W then
            Part.start = W.row
        else
            local Known = {}
            for i, K in ipairs(Core.WEAPONS) do Known[i] = Core.WeaponName(K.row) end
            Warn("tower.start_weapon: %q is not a weapon (weapons: %s); the Tower's door hands out the game's own",
                tostring(Start), table.concat(Known, ", "))
        end
    end
    return Part, Warnings
end

-- Whether a set's rules apply to a roll, and the Tower's start weapon is handed out, with the set's tower
-- part (Core.TowerPart). InTower: in a Tower biome, or between the Tower's door and the Tower. Online: the
-- game's own answer (IsConnectedToServers), nil when it couldn't be asked. Returns true, or false and why.
function Core.TowerDecision(Part, InTower, Online)
    if not InTower then
        if Part and Part.only then return false, "this set is for the Tower only (tower.only = true)" end
        return true
    end
    if not Part then return false, "this set has no Tower part" end
    if not Part.enabled then return false, "this set's Tower part is off (tower.enabled = false)" end
    if Online == nil then return false, "whether the game is online could not be checked" end
    if Online then return false, "the game is online" end
    return true
end

-- A list of names from a rules value: a name, a list of names, or names as keys set to true.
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
    for _, K in ipairs(SortedKeys(Value)) do
        if type(K) == "string" then
            if Value[K] == true then List[#List + 1] = K
            elseif Value[K] ~= false then Warn("%s: write %q as a name in a list; ignored", Where, K) end
        end
    end
    return List
end

-- The consumables a set can leave out (0.6.1), by their in-game names from the game's databank
-- (research/reverse-engineering/in-game-names.tsv), with each class's folder under Gameplay/Collectibles.
Core.CONSUMABLES = {
    { row = "BP_ColCon_SuperWeapon_DetonatingBlast", name = "Absolution Disgorger", folder = "Consumables/SuperWeapons" },
    { row = "BP_ColCon_DoubleCharge", name = "Alt-Fire Coolant", folder = "Consumables" },
    { row = "BP_ColCon_DashUpMeleeCharges", name = "Alt-Fire Stimulant", folder = "Consumables" },
    { row = "BP_ColCon_Pulse", name = "Anti-Energy Pulse", folder = "Consumables" },
    { row = "BP_ColCon_InstantMaxAdrenaline", name = "Apex Sphere", folder = "Consumables" },
    { row = "BP_ColCon_SuperWeapon_MissileSwarm", name = "Blight-Wave Disgorger", folder = "Consumables/SuperWeapons" },
    { row = "BP_ColCon_DMGHeals", name = "Damage Siphon", folder = "Consumables" },
    { row = "BP_ColCon_SuperWeapon_OverdriveBeam", name = "Dire-Beam Disgorger", folder = "Consumables/SuperWeapons" },
    { row = "BP_ColCon_SmartBomb", name = "Dismantler", folder = "Consumables" },
    { row = "BP_ColCon_Barricade", name = "Energy Barricade", folder = "Consumables" },
    { row = "BP_ColCon_RemoveParasites", name = "Extermination Sphere", folder = "Consumables" },
    { row = "BP_ColCon_RerollShop", name = "Fabricator Shifter", folder = "Consumables" },
    { row = "BP_ColCon_SummonSpike", name = "Ground Surge", folder = "Consumables" },
    { row = "BP_ColCon_DisableRoomTurrets", name = "Interference Sphere", folder = "Consumables" },
    { row = "BP_ColCon_KeysToMaxHP", name = "Key Liquifier", folder = "Consumables" },
    { row = "BP_ColCon_Radiance", name = "Kinetic Field", folder = "Consumables" },
    { row = "BP_ColCon_DashUpMeleeHeals", name = "Kinetic Siphon", folder = "Consumables" },
    { row = "BP_ColCon_HPLarge", name = "Large Silphium Vial", folder = "Health" },
    { row = "BP_ColCon_LeachKit", name = "Leeching Nanoswarm", folder = "Consumables" },
    { row = "BP_ColCon_RemoveCurses", name = "Nullification Sphere", folder = "Consumables" },
    { row = "BP_ColCon_EnemyKillCurrencyRadius", name = "Obolite Seeder", folder = "Consumables" },
    { row = "BP_ColCon_MoneyHeals", name = "Obolite Siphon", folder = "Consumables" },
    { row = "BP_ColCon_ReplaceParasite", name = "Parasite Harvester", folder = "Consumables" },
    { row = "BP_ColCon_Turret", name = "Projectile Portal", folder = "Consumables" },
    { row = "BP_ColCon_SuperWeapon_Minigun", name = "Quad-Swarm Disgorger", folder = "Consumables/SuperWeapons" },
    { row = "BP_ColCon_SlowDownTime", name = "Reflex Stimulant", folder = "Consumables" },
    { row = "BP_ColCon_DoubleHeal", name = "Repair Enhancer", folder = "Consumables" },
    { row = "BP_ColCon_DropMaxHPUp", name = "Residual Sphere", folder = "Consumables" },
    { row = "BP_ColCon_1HitShield", name = "Shield Vial", folder = "Consumables" },
    { row = "BP_ColCon_ExplosiveJump", name = "Shocking Springs", folder = "Consumables" },
    { row = "BP_ColCon_HPSmall", name = "Silphium Vial", folder = "Health" },
    { row = "BP_ColCon_FreezeBlast", name = "Sub-zero Pulse", folder = "Consumables" },
    { row = "BP_ColCon_RabbitHole", name = "Translocation Sphere", folder = "Consumables" },
    { row = "BP_ColCon_ReplaceWeapon", name = "Weapon Harvester", folder = "Consumables/ReplaceItemCollectibles" },
    { row = "BP_ColCon_DamageNoMovement", name = "Weapon Stimulant", folder = "Consumables" },
}
-- The four Disgorgers, in the order of the Tower altars' own list (RE-P033). They appear only in the Tower.
Core.DISGORGERS = { "BP_ColCon_SuperWeapon_DetonatingBlast", "BP_ColCon_SuperWeapon_Minigun",
    "BP_ColCon_SuperWeapon_MissileSwarm", "BP_ColCon_SuperWeapon_OverdriveBeam" }

local function ConsumableByRow(Row)
    local K = string.lower(tostring(Row)):gsub("_c$", "")
    for _, C in ipairs(Core.CONSUMABLES) do
        if string.lower(C.row) == K then return C end
    end
    return nil
end

-- A consumable by its in-game name ("Quad-Swarm Disgorger", or "Quad-Swarm" for a Disgorger) or its row.
function Core.FindConsumable(Name)
    local K = Key(Name)
    for _, C in ipairs(Core.CONSUMABLES) do
        if Key(C.name) == K or Key(C.row) == K or Key((C.name:gsub(" Disgorger$", ""))) == K then return C end
    end
    return nil
end

-- A consumable's in-game name, from its row or its class's name.
function Core.ConsumableName(Row)
    local C = ConsumableByRow(Row)
    return C and C.name or tostring(Row)
end

-- A consumable's class: its object path, and the asset path LoadAsset takes.
function Core.ConsumableClass(Row)
    local C = ConsumableByRow(Row)
    if not C then return nil end
    local Package = "/Game/Gameplay/Collectibles/" .. C.folder .. "/" .. C.row
    return Package .. "." .. C.row .. "_C", Package .. "." .. C.row
end

-- A set's disabled_consumables, checked: { swap = { [row] = row }, left = { names } } and warnings.
-- A left-out Disgorger is replaced by an allowed one, in turn in the altars' order, so the four
-- sources keep their Disgorger rate (the user, 24 Dec 2026: "Replace them"). Other consumables
-- can't be left out yet: they are named in left, and still appear.
function Core.ConsumableRules(Raw)
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    local Out = { swap = {}, left = {} }
    local Banned = {}
    for _, Name in ipairs(NameList(Raw, "disabled_consumables", Warn)) do
        local C = Core.FindConsumable(Name)
        if not C then
            local Known = {}
            for i, K in ipairs(Core.CONSUMABLES) do Known[i] = K.name end
            Warn("disabled_consumables: %q is not a consumable (consumables: %s); ignored", Name, table.concat(Known, ", "))
        elseif not C.row:find("^BP_ColCon_SuperWeapon_") then
            Out.left[#Out.left + 1] = C.name
            Warn("disabled_consumables: %s still appears; only the Disgorgers can be left out so far", C.name)
        else
            Banned[C.row] = true
        end
    end
    local Allowed, Left = {}, {}
    for _, Row in ipairs(Core.DISGORGERS) do
        if Banned[Row] then Left[#Left + 1] = Row else Allowed[#Allowed + 1] = Row end
    end
    if #Left > 0 and #Allowed == 0 then
        Warn("disabled_consumables: all four Disgorgers are left out, so they stay as the game makes them: at least one has to stay to replace the others")
    else
        for i, Row in ipairs(Left) do Out.swap[Row] = Allowed[((i - 1) % #Allowed) + 1] end
    end
    return Out, Warnings
end

-- An altar's list of rows (or class names) with the left-out Disgorgers replaced: the new rows and how
-- many changed.
function Core.AltarList(Rows, Swap)
    local New, Changed = {}, 0
    for i, Row in ipairs(Rows) do
        local Base = (tostring(Row):gsub("_C$", ""))
        New[i] = Swap[Base] or Base
        if Swap[Base] then Changed = Changed + 1 end
    end
    return New, Changed
end

-- What a pool's rule asks for: index -> chance, or nil to keep the game's chances.
local function Wanted(Spec, Entries, Row, Where, Warn)
    local Items = {}
    if type(Spec) == "string" then
        Items[1] = { name = Spec, chance = 1 }
    elseif type(Spec) == "table" then
        if next(Spec) == nil then
            Warn("%s is empty; the game's chances are kept (leave it out to say so, or name what may roll)", Where)
            return nil
        end
        for _, N in ipairs(Spec) do
            if type(N) == "string" then Items[#Items + 1] = { name = N, chance = 1 }
            else Warn("%s: %s is not a name; ignored", Where, tostring(N)) end
        end
        for _, K in ipairs(SortedKeys(Spec)) do
            if type(K) == "string" then
                local V = Spec[K]
                if type(V) == "number" and V >= 0 and V < math.huge then Items[#Items + 1] = { name = K, chance = V }
                else Warn("%s: the chance for %q must be a number of 0 or more, not %s; ignored", Where, K, tostring(V)) end
            end
        end
    else
        Warn("%s must be a name or a list of names, not %s; the game's chances are kept", Where, type(Spec))
        return nil
    end
    if #Items == 0 and type(Spec) == "table" and next(Spec) ~= nil then
        local Valued = false
        for K, V in pairs(Spec) do
            if type(K) == "string" or (type(K) == "number" and K >= 1 and K <= #Spec) then Valued = true end
        end
        if not Valued then
            Warn("%s has no names (write it as { \"Name\", ... }); the game's chances are kept", Where)
            return nil
        end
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
    local Norm, Warnings = Core.Normalize(Rules)
    local Plan = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end

    local Disabled = NameList(Norm.disabled_altfires, "disabled_altfires", Warn)
    local DisabledMatched = {}

    for _, Row in ipairs(OrderedRows(Pools)) do
        local W = WeaponByRow(Row)
        local Label = W and W.short or Row
        local R = Norm.weapons[Row] or {}
        local Never = NameList(R.never, Label .. " never", Warn)
        local NeverMatched = {}
        Plan[Row] = {}
        for _, Pool in ipairs(Core.POOLS) do
            local Entries = Pools[Row][Pool]
            if Entries then
                local Where = Label .. " " .. Core.POOL_KEYS[Pool]
                local Chances = {}
                for i, E in ipairs(Entries) do Chances[i] = tonumber(E.chance) or 0 end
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
                -- disabled_altfires, unless the weapon names its own alt-fires: the weapon's rule wins.
                if Pool == "AltFire" then
                    for _, N in ipairs(Disabled) do
                        local i = IndexOf(Entries, N, Row)
                        if i then
                            DisabledMatched[N] = true
                            if Spec == nil then Chances[i] = 0 end
                        end
                    end
                end
                local Any = false
                for i = 1, #Entries do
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

-- The level of a weapon's traits and alt-fire with trait_level = 0: speedrun.com's "Proficiency
-- Requirements", which are the game's own caps for the weapon's level (RE-064). nil without a level.
function Core.TraitLevelFor(WeaponLevel)
    if type(WeaponLevel) ~= "number" then return nil end
    if WeaponLevel >= 20 then return 3 end
    if WeaponLevel >= 10 then return 2 end
    return 1
end

-- The game's own trait switches (RE-068), from a rules table. Every switch is set each time, so
-- the rules file alone decides them; a missing key means the game's default. Unknown keys are
-- reported by Resolve, not here. level_by_weapon is not a switch of the game's: with it main.lua
-- sets force_trait_level at each roll, so trait_level's 0 never reaches the game (it would make
-- traits of level 0).
function Core.Switches(Rules)
    local Norm = Core.Normalize(Rules)
    local S = { disable_locked_traits = false, force_trait_level = -1, one_kill_level_up = false, level_by_weapon = false }
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    for _, Name in ipairs({ "disable_locked_traits", "one_kill_level_up" }) do
        local V = Norm[Name]
        if V ~= nil then
            if type(V) == "boolean" then S[Name] = V
            else Warn("%s must be true or false, not %s; false is used", Name, tostring(V)) end
        end
    end
    local L = Norm.trait_level
    if L ~= nil then
        if L == 0 then S.level_by_weapon = true
        elseif L == -1 or L == 1 or L == 2 or L == 3 then S.force_trait_level = math.floor(L)
        else
            Warn("trait_level must be -1 (the game's rules), 0 (by the weapon's level) or 1 to 3, not %s; -1 is used",
                tostring(L))
        end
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

-- A trait level's word (the rules' trait_level): 1, 2 or 3 (the level of every trait and alt-fire that rolls next), "off" (the
-- rules set's own level again), or nil for anything else.
function Core.ParseLevel(Text)
    if type(Text) ~= "string" then return nil end
    local T = Text:lower()
    if T == "off" then return "off" end
    if T == "1" or T == "2" or T == "3" then return tonumber(T) end
    return nil
end

return Core
