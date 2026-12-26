-- Tests for srk_core.lua. They use no UE4SS call.
--   In game:   srk_selftest (in the console)
--   Elsewhere: from the SpeedrunKit folder, with any Lua 5.4:
--     lua -e 'package.path="Scripts/?.lua;"..package.path; local S={}; for _,n in ipairs({"default","glitched","glitchless","template","tower"}) do S[n]=dofile("rules/"..n..".lua") end; local p,f=require("srk_tests")(require("srk_core"), print, S, require("srk_seeds"), require("srk_layouts"), require("srk_overlay"), require("srk_lockdowns"), require("srk_nemesis")); print(p.." passed, "..f.." failed"); os.exit(f==0 and 0 or 1)'
--
-- Returns function(Core, Print, Sets, Seeds, Layouts, Overlay) -> passed, failed. Sets, when given, holds the tables the
-- shipped rules sets return, by name (default, glitched, glitchless, template, tower); their tests run only then.
-- Seeds is srk_seeds; its tests run when it is given, with a small made-up table. Layouts is srk_layouts.
-- Overlay is srk_overlay; its tests run when it is given. Lockdowns is srk_lockdowns, and Nemesis srk_nemesis, likewise.
-- TowerLayouts is srk_tower_layouts, the Tower's layout table; the checks of the set tower's layouts run with it.
-- EpochText is the text of a file beside the scripts. Switch is mods_switch and ModsCore mods_core; the checks of each run when it is given.

return function(Core, Print, Sets, Seeds, Layouts, Overlay, Lockdowns, Nemesis, TowerLayouts, EpochText, Switch, ModsCore)
    local Passed, Failed = 0, 0
    local PISTOL = "BP_Player_Pistol_WithTraits_C"
    local RIFLE = "BP_Player_KineticRifle_WithTraits_C"
    local SHOTGUN = "BP_Player_BionicShotgun_WithTraits_C"

    local function Check(Name, Ok, Detail)
        if Ok then
            Passed = Passed + 1
        else
            Failed = Failed + 1
            Print("FAIL " .. Name .. (Detail and (": " .. tostring(Detail)) or ""))
        end
    end

    local function Fmt(List)
        local Out = {}
        for i, V in ipairs(List or {}) do Out[i] = string.format("%g", V) end
        return table.concat(Out, ",")
    end

    local function AnyWarning(Warnings, Needle)
        for _, W in ipairs(Warnings) do
            if W:find(Needle, 1, true) then return true end
        end
        return false
    end

    local function Resolve(Rules)
        return Core.Resolve(Rules, Core.ShippedPools())
    end

    -- No rules: every entry keeps the game's chance.
    do
        local Plan, Warnings = Resolve({})
        Check("no rules: pistol tier 1 unchanged", Fmt(Plan[PISTOL].Tier1) == "1,1,1", Fmt(Plan[PISTOL].Tier1))
        Check("no rules: alt-fires unchanged", Fmt(Plan[PISTOL].AltFire) == "1,1,1,1,1,1,1,1,1,1,1", Fmt(Plan[PISTOL].AltFire))
        Check("no rules: no warnings", #Warnings == 0, Warnings[1])
    end

    -- A name keeps that entry only. Pistol tier 1 is HomingRocket, SnubNoseBarrel, Ricochet.
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = "Ricochet" } } })
        Check("string keeps one", Fmt(Plan[PISTOL].Tier1) == "0,0,1", Fmt(Plan[PISTOL].Tier1))
        Check("string leaves other tiers", Fmt(Plan[PISTOL].Tier2) == "1,1", Fmt(Plan[PISTOL].Tier2))
        Check("string: no warnings", #Warnings == 0, Warnings[1])
    end

    -- A list keeps the listed entries. Pistol tier 2 is BurstedShots, Piercing.
    do
        local Plan = Resolve({ weapons = { Pistol = { tier2 = { "Piercing" } } } })
        Check("list keeps listed", Fmt(Plan[PISTOL].Tier2) == "0,1", Fmt(Plan[PISTOL].Tier2))
    end

    -- Weights.
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = { Ricochet = 0.5, HomingRocket = 2 } } } })
        Check("weights", Fmt(Plan[PISTOL].Tier1) == "2,0,0.5", Fmt(Plan[PISTOL].Tier1))
        Check("weights: no warnings", #Warnings == 0, Warnings[1])
    end

    -- never: across tiers, the rest keeps the game's chances. Pistol tier 3 is PowerShot, Shrapnel.
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { never = { "Shrapnel" } } } })
        Check("never zeroes its entry", Fmt(Plan[PISTOL].Tier3) == "1,0", Fmt(Plan[PISTOL].Tier3))
        Check("never leaves other tiers", Fmt(Plan[PISTOL].Tier1) == "1,1,1", Fmt(Plan[PISTOL].Tier1))
        Check("never: no warnings", #Warnings == 0, Warnings[1])
    end

    -- disabled_altfires acts on every weapon. AltFire_Sniper (16) is the 5th alt-fire entry.
    do
        local Plan, Warnings = Resolve({ disabled_altfires = { "Sniper" } })
        Check("disabled alt-fire on the pistol", Fmt(Plan[PISTOL].AltFire) == "1,1,1,1,0,1,1,1,1,1,1", Fmt(Plan[PISTOL].AltFire))
        Check("disabled alt-fire on the rifle", Fmt(Plan[RIFLE].AltFire) == "1,1,1,1,0,1,1,1,1,1,1", Fmt(Plan[RIFLE].AltFire))
        Check("disabled alt-fire: no warnings", #Warnings == 0, Warnings[1])
    end

    -- A weapon's own alt-fire rule wins over disabled_altfires; other weapons keep the global list.
    do
        local Plan, Warnings = Resolve({ disabled_altfires = { "Horizontal Barrage" },
            weapons = { BionicShotgun = { altfire = "Horizontal Barrage" } } })
        Check("own alt-fire wins over disabled_altfires", Fmt(Plan[SHOTGUN].AltFire) == "0,0,0,0,0,0,0,0,0,1,0", Fmt(Plan[SHOTGUN].AltFire))
        Check("others keep disabled_altfires", Fmt(Plan[PISTOL].AltFire) == "1,1,1,1,1,1,1,1,1,0,1", Fmt(Plan[PISTOL].AltFire))
        Check("own alt-fire: no warnings", #Warnings == 0, Warnings[1])
    end

    -- Alt-fires by full and by short name; names ignore case and spaces.
    do
        local Plan, Warnings = Resolve({ weapons = {
            Pistol = { altfire = "AltFire_Sniper", tier1 = "snub nose barrel" },
            KineticRifle = { altfire = { "sniper", "Grenade" } },
        } })
        Check("alt-fire full name", Fmt(Plan[PISTOL].AltFire) == "0,0,0,0,1,0,0,0,0,0,0", Fmt(Plan[PISTOL].AltFire))
        Check("alt-fire short names", Fmt(Plan[RIFLE].AltFire) == "1,0,0,0,1,0,0,0,0,0,0", Fmt(Plan[RIFLE].AltFire))
        Check("name ignores case and spaces", Fmt(Plan[PISTOL].Tier1) == "0,1,0", Fmt(Plan[PISTOL].Tier1))
        Check("names: no warnings", #Warnings == 0, Warnings[1])
    end

    -- The weapon can be named by its row too.
    do
        local Plan = Resolve({ weapons = { [PISTOL] = { tier4 = "InstantReloadChance" } } })
        Check("weapon by row name", Fmt(Plan[PISTOL].Tier4) == "0,1", Fmt(Plan[PISTOL].Tier4))
    end

    -- A typo must not empty a pool: the game's chances stay, with a warning.
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = "Nope" } } })
        Check("unknown name keeps the pool", Fmt(Plan[PISTOL].Tier1) == "1,1,1", Fmt(Plan[PISTOL].Tier1))
        Check("unknown name warns", AnyWarning(Warnings, "Nope"), Warnings[1])
    end
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = { "Ricochet", "Nope" } } } })
        Check("partly unknown keeps the known", Fmt(Plan[PISTOL].Tier1) == "0,0,1", Fmt(Plan[PISTOL].Tier1))
        Check("partly unknown warns", AnyWarning(Warnings, "Nope"), Warnings[1])
    end
    do
        local _, Warnings = Resolve({ weapons = { Pistol = { never = { "Nope" } } } })
        Check("unknown never warns", AnyWarning(Warnings, "Nope"), Warnings[1])
    end
    do
        local _, Warnings = Resolve({ disabled_altfires = { "Nope" } })
        Check("unknown disabled alt-fire warns", AnyWarning(Warnings, "Nope"), Warnings[1])
    end

    -- A trait from another tier is not in this pool. Ricochet is pistol tier 1, not tier 2.
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier2 = "Ricochet" } } })
        Check("wrong tier keeps the pool", Fmt(Plan[PISTOL].Tier2) == "1,1", Fmt(Plan[PISTOL].Tier2))
        Check("wrong tier warns", AnyWarning(Warnings, "Ricochet"), Warnings[1])
    end

    -- A pool where nothing can roll is applied, with a warning.
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = { Ricochet = 0 } } } })
        Check("all-zero applied", Fmt(Plan[PISTOL].Tier1) == "0,0,0", Fmt(Plan[PISTOL].Tier1))
        Check("all-zero warns", AnyWarning(Warnings, "no trait"), Warnings[1])
    end
    do
        local _, Warnings = Resolve({ weapons = { Pistol = { tier1 = { Ricochet = -1 } } } })
        Check("negative weight warns", AnyWarning(Warnings, "Ricochet"), Warnings[1])
    end

    -- Unknown weapons and malformed rules warn.
    do
        local _, Warnings = Resolve({ weapons = { Nope = { tier1 = "Ricochet" } } })
        Check("unknown weapon warns", AnyWarning(Warnings, "Nope"), Warnings[1])
    end
    do
        local _, Warnings = Resolve({ weapons = { Pistol = { tier1 = 5 } } })
        Check("bad pool value warns", AnyWarning(Warnings, "tier1"), Warnings[1])
    end

    -- A row SpeedrunKit doesn't know (a game update) is kept, and disabled alt-fires still apply.
    do
        local Pools = Core.ShippedPools()
        Pools.BP_Player_NewGun_WithTraits_C = { AltFire = { { type = 16, chance = 1 }, { type = 11, chance = 1 } } }
        local Plan = Core.Resolve({ disabled_altfires = { "Sniper" } }, Pools)
        Check("new row: disabled alt-fire", Fmt(Plan.BP_Player_NewGun_WithTraits_C.AltFire) == "0,1",
            Fmt(Plan.BP_Player_NewGun_WithTraits_C.AltFire))
    end

    -- The game's switches.
    do
        local S, W = Core.Switches({})
        Check("switch defaults", S.disable_locked_traits == false and S.force_trait_level == -1 and S.one_kill_level_up == false
            and S.level_by_weapon == false)
        Check("switch defaults: no warnings", #W == 0, W[1])
        S, W = Core.Switches({ disable_locked_traits = true, trait_level = 2, one_kill_level_up = true })
        Check("switch values", S.disable_locked_traits == true and S.force_trait_level == 2 and S.one_kill_level_up == true
            and S.level_by_weapon == false)
        S, W = Core.Switches({ trait_level = 7, disable_locked_traits = "yes" })
        Check("bad level falls back to -1", S.force_trait_level == -1)
        Check("bad switches warn", AnyWarning(W, "trait_level") and AnyWarning(W, "disable_locked_traits"), table.concat(W, " | "))
        Check("a trait level's word", Core.ParseLevel("1") == 1 and Core.ParseLevel("3") == 3 and Core.ParseLevel("OFF") == "off"
            and Core.ParseLevel("0") == nil and Core.ParseLevel("4") == nil and Core.ParseLevel("2.5") == nil
            and Core.ParseLevel("") == nil and Core.ParseLevel(nil) == nil)
        -- trait_level = 0 (0.7.0): the level by the weapon's level, as in speedrun.com's table.
        local function LevelAt(L) return Core.TraitLevelFor(L) end
        Check("trait level: 1 below weapon level 10", LevelAt(0) == 1 and LevelAt(5) == 1 and LevelAt(9) == 1)
        Check("trait level: 2 from 10", LevelAt(10) == 2 and LevelAt(15) == 2 and LevelAt(19) == 2)
        Check("trait level: 3 from 20", LevelAt(20) == 3 and LevelAt(25) == 3 and LevelAt(45) == 3)
        Check("trait level: no weapon level", LevelAt(nil) == nil and LevelAt("10") == nil)
        S, W = Core.Switches({ trait_level = 0 })
        Check("trait_level 0: by weapon level, and 0 is not the switch's value", S.level_by_weapon == true
            and S.force_trait_level == -1 and #W == 0, W[1])
        for _, Bad in ipairs({ "0", false, 0.5, 4 }) do
            S, W = Core.Switches({ trait_level = Bad })
            Check("trait_level " .. tostring(Bad) .. ": refused", S.level_by_weapon == false
                and S.force_trait_level == -1 and #W == 1, W[1])
        end
    end

    -- The live table compared with the copy in srk_core.
    do
        Check("shipped table matches itself", #Core.CompareShipped(Core.ShippedPools()) == 0)
        local Pools = Core.ShippedPools()
        Pools[PISTOL].Tier1[1].type = 99
        Check("a changed type is reported", #Core.CompareShipped(Pools) > 0)
    end

    -- How a pool is printed.
    do
        local Pools = Core.ShippedPools()
        local Line = Core.Describe(PISTOL, "Tier1", Pools[PISTOL].Tier1, { 0, 0, 1 })
        Check("describe", Line == "Homing Missile 0, Snubnose Barrel 0, Ricochet 1", Line)
    end

    -- Keys are matched like names, and unknown keys are reported.
    do
        local Plan, Warnings = Resolve({ Weapons = { Pistol = { Tier1 = "Ricochet", Alt_Fire = "Sniper" } } })
        Check("key case: Tier1", Fmt(Plan[PISTOL].Tier1) == "0,0,1", Fmt(Plan[PISTOL].Tier1))
        Check("key case: Alt_Fire", Fmt(Plan[PISTOL].AltFire) == "0,0,0,0,1,0,0,0,0,0,0", Fmt(Plan[PISTOL].AltFire))
        Check("key case: no warnings", #Warnings == 0, Warnings[1])
    end
    do
        local Plan, Warnings = Resolve({ weapon = { Pistol = { tier1 = "Ricochet" } } })
        Check("unknown setting keeps the game's chances", Fmt(Plan[PISTOL].Tier1) == "1,1,1", Fmt(Plan[PISTOL].Tier1))
        Check("unknown setting warns", AnyWarning(Warnings, '"weapon"'), Warnings[1])
    end
    do
        local T = {}
        local Norm, Warnings = Core.Normalize({ seeds = T })
        Check("seeds is a setting", Norm.seeds == T and not AnyWarning(Warnings, "unknown setting"), Warnings[1])
    end
    do
        local _, Warnings = Resolve({ weapons = { Pistol = { nevr = { "Shrapnel" } } } })
        Check("unknown weapon key warns", AnyWarning(Warnings, "nevr"), Warnings[1])
        _, Warnings = Resolve({ disable_locked_trait = true })
        Check("misspelt switch warns", AnyWarning(Warnings, '"disable_locked_trait"'), Warnings[1])
        local S = Core.Switches({ Trait_Level = 2 })
        Check("switch key case", S.force_trait_level == 2, S.force_trait_level)
    end
    do
        local Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = {} } } })
        Check("empty pool keeps the game's chances", Fmt(Plan[PISTOL].Tier1) == "1,1,1", Fmt(Plan[PISTOL].Tier1))
        Check("empty pool warns", AnyWarning(Warnings, "empty"), Warnings[1])
        Plan, Warnings = Resolve({ weapons = { Pistol = { tier1 = { [2] = "Ricochet" } } } })
        Check("pool without names keeps the game's chances", Fmt(Plan[PISTOL].Tier1) == "1,1,1", Fmt(Plan[PISTOL].Tier1))
        Check("pool without names warns", AnyWarning(Warnings, "no names"), Warnings[1])
    end
    do
        local Plan, Warnings = Resolve({ disabled_altfires = { Sniper = true } })
        Check("names as keys set to true", Fmt(Plan[PISTOL].AltFire) == "1,1,1,1,0,1,1,1,1,1,1", Fmt(Plan[PISTOL].AltFire))
        Check("names as keys: no warnings", #Warnings == 0, Warnings[1])
    end

    -- In-game names, per weapon. Carbine tier 1: Hardened, Critical Hit, Armor Piercing (internal Ricochet).
    do
        local Plan, Warnings = Resolve({ weapons = {
            ["Tachyomatic Carbine"] = { tier1 = "Armor Piercing", tier2 = "rising pitch", altfire = "Killsight" },
            ["Modified Sidearm"] = { tier1 = "Homing Missile" },
        } })
        Check("in-game trait name", Fmt(Plan[RIFLE].Tier1) == "0,0,1", Fmt(Plan[RIFLE].Tier1))
        Check("in-game name, any case", Fmt(Plan[RIFLE].Tier2) == "0,1", Fmt(Plan[RIFLE].Tier2))
        Check("in-game alt-fire name", Fmt(Plan[RIFLE].AltFire) == "0,0,0,0,1,0,0,0,0,0,0", Fmt(Plan[RIFLE].AltFire))
        Check("weapon alias", Fmt(Plan[PISTOL].Tier1) == "1,0,0", Fmt(Plan[PISTOL].Tier1))
        Check("in-game names: no warnings", #Warnings == 0, Warnings[1])
    end
    do
        -- Type 21 is "Payload Rounds" on the carbine but "Acid Clouds" on the Spitmaw Blaster (its tier 4).
        local Plan, Warnings = Resolve({ weapons = { BionicShotgun = { tier4 = "Payload Rounds" } } })
        Check("another weapon's name does not match", Fmt(Plan[SHOTGUN].Tier4) == "1,1", Fmt(Plan[SHOTGUN].Tier4))
        Check("another weapon's name warns", AnyWarning(Warnings, "Payload Rounds"), Warnings[1])
        Plan = Resolve({ weapons = { BionicShotgun = { tier4 = "Acid Clouds" } } })
        Check("this weapon's name matches", Fmt(Plan[SHOTGUN].Tier4) == "1,0", Fmt(Plan[SHOTGUN].Tier4))
    end

    -- Weapon names and pickup classes.
    do
        local function Row(Name)
            local W = Core.FindWeaponLoose(Name)
            return W and W.row or "none"
        end
        Check("spawn name: spitmaw", Row("spitmaw") == SHOTGUN, Row("spitmaw"))
        Check("spawn name: carbine", Row("carbine") == RIFLE, Row("carbine"))
        Check("spawn name: Modified Sidearm", Row("Modified Sidearm") == PISTOL, Row("Modified Sidearm"))
        Check("spawn name: pistol", Row("pistol") == PISTOL, Row("pistol"))
        Check("spawn name: start of a name", Row("thermo") == "BP_Player_RocketLauncher_WithTraits_C", Row("thermo"))
        Check("spawn name: too short", Row("co") == "none", Row("co"))
        Check("spawn name: unknown", Row("nope") == "none", Row("nope"))
        Check("pickup class", Core.PickupClass(SHOTGUN) == "/Game/Gameplay/Collectibles/Weapons/BP_ColWpn_BionicShotgun_WithTraits.BP_ColWpn_BionicShotgun_WithTraits_C",
            Core.PickupClass(SHOTGUN))
    end

    -- How many traits a weapon can roll under a plan.
    do
        local Plan = Resolve({ weapons = { Pistol = { tier1 = "Ricochet", tier2 = "Piercing" } } })
        local Total, PerTier = Core.Possible(Plan[PISTOL])
        Check("possible traits", Total == 6 and PerTier[1] == 1 and PerTier[2] == 1 and PerTier[3] == 2, Total)
    end

    -- srk_seeds, on a small made-up layout table: two Overgrown Ruins folders and one Citadel folder.
    if Seeds then
        local L = { generators = {
            AlienForest = { order = { "FirstPlay", "BladeIntro" }, folders = {
                ["00"] = { default = 20, count = 3, seeds = "0000000a" .. "00000014" .. "0000001e" },
                ["10"] = { default = 40, count = 1, seeds = "00000028" } } },
            Citadel = { order = { "CitadelFirstplay" }, folders = { ["0"] = { default = 7, count = 1, seeds = "00000007" } } } } }
        Check("seeds: folder", Seeds.Folder({ "FirstPlay", "BladeIntro" }, { BladeIntro = true, Other = true }) == "01")
        Check("seeds: folder without flags", Seeds.Folder({ "FirstPlay", "BladeIntro" }, {}) == "00")
        Check("seeds: contains", Seeds.Contains(L.generators.AlienForest.folders["00"].seeds, 30)
            and Seeds.Contains(L.generators.AlienForest.folders["00"].seeds, 10)
            and not Seeds.Contains("0000000a00000014", 15) and not Seeds.Contains("", 1))
        Check("seeds: folders of", table.concat(Seeds.FoldersOf(L, "AlienForest", 40), ",") == "10"
            and #Seeds.FoldersOf(L, "AlienForest", 99) == 0)
        local Found = Seeds.FindBiome("overgrown ruins")
        Check("seeds: biome by in-game name", Found ~= nil and Found.generator == "AlienForest")
        Found = Seeds.FindBiome("CrimsonDesert")
        Check("seeds: biome by internal name", Found ~= nil and Found.generator == "CrimsonDesert_TE")
        Check("seeds: no such biome", Seeds.FindBiome("nope") == nil)
        local OnBad, WhyBad = Seeds.Enabled({ enabled = "yes" })
        Check("seeds.enabled", Seeds.Enabled(nil) == false and Seeds.Enabled({}) == true and Seeds.Enabled({ enabled = true }) == true
            and Seeds.Enabled({ enabled = false }) == false and Seeds.Enabled({ Enabled = false }) == false
            and OnBad == false and type(WhyBad) == "string")
        Check("a biome by number or name", Seeds.BiomeArg("3") == Seeds.BIOMES[3] and Seeds.BiomeArg(" Derelict Citadel ") == Seeds.BIOMES[3]
            and Seeds.BiomeArg("BC_Citadel") == Seeds.BIOMES[3] and Seeds.BiomeArg("crimsondesert") == Seeds.BIOMES[2]
            and Seeds.BiomeArg("7") == nil and Seeds.BiomeArg("0") == nil and Seeds.BiomeArg("tower") == nil and Seeds.BiomeArg(nil) == nil)
        local Configs = {}
        for i, B in ipairs(Seeds.BIOMES) do Configs[i] = "BC_" .. B.internal end
        Check("the biome configs, in run order", table.concat(Configs, ",")
            == "BC_AlienForest,BC_CrimsonDesert,BC_Citadel,BC_Swamp,BC_IceComplex,BC_UnderwaterRuins", table.concat(Configs, ","))
        Found = Seeds.BiomeOfClass("BP_AngenLevelGen_CrimsonDesert_TE_C")
        Check("seeds: biome of class", Found ~= nil and Found.name == "Crimson Wastes")
        Check("seeds: no biome for another class", Seeds.BiomeOfClass("BP_AngenLevelGen_Nightmare_C") == nil)
        Found = Seeds.BiomeOfId(7)
        Check("seeds: biome of id", Found ~= nil and Found.name == "Fractured Wastes")
        Check("seeds: six biomes", #Seeds.BIOMES == 6, #Seeds.BIOMES)

        local N, W = Seeds.Normalize({ ["Overgrown Ruins"] = { 30, 40 }, others = "default" }, L)
        Check("seeds: normalize a list", N ~= nil and N.set.AlienForest["00"] == 30 and N.set.AlienForest["10"] == 40
            and N.others == "default" and #W == 0, W and W[1])
        N, W = Seeds.Normalize({ ["Overgrown Ruins"] = { 30, nil, 40 } }, L)
        Check("seeds: a hole in a list", N ~= nil and N.set.AlienForest["00"] == 30 and N.set.AlienForest["10"] == 40 and #W == 1
            and W[1]:find("entry 2 is empty", 1, true) ~= nil, W and W[1])
        -- Each ignored with a warning: a seed given twice, a seed in no folder, another biome's seed, a
        -- fraction, two out of range, a key that is no biome, and a bad others. 10 and 30 share a folder,
        -- so one of them is drawn (here the first).
        N, W = Seeds.Normalize({ ["Overgrown Ruins"] = { 10, 30, 10, 99, 7, 1.5, -3, 4294967296 }, Overgrwn = 1, others = "sometimes" },
            L, function() return 1 end)
        Check("seeds: normalize warnings", N ~= nil and N.set.AlienForest["00"] == 10 and N.others == "default" and #W == 8, W and #W)
        N, W = Seeds.Normalize({ ["Overgrown Ruins"] = { 10, 20, 30 } }, L, function() return 2 end)
        Check("seeds: a story state given several seeds draws one", N ~= nil and N.set.AlienForest["00"] == 20
            and Seeds.Drawn(N, "AlienForest", "00") == 3 and #W == 0, W and W[1])
        N = Seeds.Normalize({ ["Overgrown Ruins"] = { 10, 20, 30, 40 } }, L, function() return 3 end)
        Check("seeds: a list over two story states draws only where it gives several", N.set.AlienForest["00"] == 30
            and N.set.AlienForest["10"] == 40 and Seeds.Drawn(N, "AlienForest", "10") == nil)
        N = Seeds.Normalize({ ["Overgrown Ruins"] = { 10, 20 } }, L, function() return 99 end)
        Check("seeds: a draw out of range takes the first", N.set.AlienForest["00"] == 10)
        local Seen = {}
        for _ = 1, 40 do Seen[Seeds.Normalize({ ["Overgrown Ruins"] = { 10, 20, 30 } }, L).set.AlienForest["00"]] = true end
        Check("seeds: math.random draws each of three within 40 reads", Seen[10] and Seen[20] and Seen[30])
        Check("seeds: normalize nothing", Seeds.Normalize(nil, L) == nil)
        N, W = Seeds.Normalize("x", L)
        Check("seeds: normalize a non-table", N == nil and #W == 1)

        N = Seeds.Normalize({ ["Overgrown Ruins"] = 30 }, L)
        local S, Src = Seeds.Pick(N, L, "AlienForest", "00")
        Check("seeds: pick the set's", S == 30 and Src == "set", Src)
        S, Src = Seeds.Pick(N, L, "AlienForest", "10")
        Check("seeds: pick the default", S == 40 and Src == "default", Src)
        S, Src = Seeds.Pick(Seeds.Normalize({ others = "random" }, L), L, "AlienForest", "10")
        Check("seeds: pick random", S == nil and Src == "random", Src)
        S, Src = Seeds.Pick(N, L, "AlienForest", "11")
        Check("seeds: pick in an unknown folder", S == nil and Src == "unknown folder", Src)
        S, Src = Seeds.Pick(nil, L, "AlienForest", "00")
        Check("seeds: pick when off", S == nil and Src == "off", Src)

        -- The six layouts seen in game (F2, F3), an error, and nothing.
        for _, Case in ipairs({
            { "CrimsonDesert_TE_C/000/xx0/2513707001", "CrimsonDesert_TE", "000", "xx0", 2513707001 },
            { "Swamp_C/0/x01/1848330459", "Swamp", "0", "x01", 1848330459 },
            { "IceComplex_C/0/00/1499394565", "IceComplex", "0", "00", 1499394565 },
            { "UnderwaterRuins_C/00/x/118583376", "UnderwaterRuins", "00", "x", 118583376 },
            { "AlienForest_C/000000000000/x2x/1011824799", "AlienForest", "000000000000", "x2x", 1011824799 },
            { "Citadel_C/0/1139245447", "Citadel", "0", "", 1139245447 },
        }) do
            local P = Seeds.ParseStatus(Case[1])
            Check("seeds: status " .. Case[1], P ~= nil and P.generator == Case[2] and P.folder == Case[3]
                and P.variant == Case[4] and P.seed == Case[5])
        end
        local E = Seeds.ParseStatus("Error-F:no file")
        Check("seeds: status error", E ~= nil and E.error == "Error-F:no file")
        Check("seeds: status none", Seeds.ParseStatus("") == nil and Seeds.ParseStatus(nil) == nil)

        -- The game compares flag names without regard to case (review, finding 7).
        Check("seeds: folder ignores case", Seeds.Folder({ "CitadelFirstplay" }, { CitadelFirstPlay = true }) == "1")

        -- The Tower (0.9.0), on a small made-up table: phase 1 has folders 10 and 00, phase 3 folder 10.
        local TL = { generators = {
            TimelessTower_Phase1 = { order = { "TTPersistentStage1", "TT_Trailer_Run" }, folders = {
                ["00"] = { count = 1, seeds = "00000005" }, ["10"] = { count = 2, seeds = "0000000a" .. "00000014" } } },
            TimelessTower_Phase3 = { order = { "TTPersistentStage2", "TT_Trailer_Run" }, folders = {
                ["10"] = { count = 3, seeds = "0000001e" .. "00000028" .. "00000032" } } } } }
        Check("tower: generators by class", Seeds.TowerOfClass("BP_AngenLevelGen_TimelessTower_Phase2_C").generator == "TimelessTower_Phase2"
            and Seeds.TowerOfClass("BP_AngenLevelGen_AlienForest_C") == nil and Seeds.TowerOfClass(nil) == nil)
        Check("tower: generators by name", Seeds.TowerOfGenerator("TimelessTower_Phase3").ebiome == 14
            and Seeds.TowerOfGenerator("TimelessTower_Phase1").ebiome == 13 and Seeds.TowerOfGenerator("Citadel") == nil)
        local function Section(Last, Generator)
            local Phase, List = Seeds.TowerSection(Last, Generator)
            return tostring(Phase) .. " " .. List
        end
        Check("tower: phases 1 and 2 by their generators", Section(nil, "TimelessTower_Phase1") == "1 phase1"
            and Section(7, "TimelessTower_Phase1") == "1 phase1" and Section(1, "TimelessTower_Phase2") == "2 phase2")
        Check("tower: phase 3's generator after phase 2 is phase 3", Section(2, "TimelessTower_Phase3") == "3 phase3")
        Check("tower: phase 3's generator after phase 3 or later is the next phase", Section(3, "TimelessTower_Phase3") == "4 later"
            and Section(9, "TimelessTower_Phase3") == "10 later")
        Check("tower: phase 3's generator with no phase before it is later", Section(nil, "TimelessTower_Phase3") == "nil later"
            and Section(1, "TimelessTower_Phase3") == "nil later")
        local function Counted(Last, Counter)
            local Phase, List = Seeds.TowerSection(Last, "TimelessTower_Phase3", Counter)
            return tostring(Phase) .. " " .. List
        end
        Check("tower: with no phase before it, the game's counter tells", Counted(nil, 2) == "3 phase3" and Counted(nil, 5) == "6 later"
            and Counted(1, 3) == "4 later")
        Check("tower: a counter that doesn't fit phase 3's generator is not used", Counted(nil, 1) == "nil later"
            and Counted(nil, 0) == "nil later" and Counted(nil, 2.5) == "nil later")
        Check("tower: SpeedrunKit's count wins over the counter", Counted(2, 7) == "3 phase3" and Counted(4, 2) == "5 later")
        local TN, TW = Seeds.TowerNormalize({ phase1 = { 10, 5, 20 }, Later = 40 }, TL)
        Check("tower: layouts by folder, in the set's order", TN ~= nil and TN.on and #TW == 0
            and table.concat(TN.lists.phase1["10"], ",") == "10,20" and table.concat(TN.lists.phase1["00"], ",") == "5"
            and table.concat(TN.lists.later["10"], ",") == "40" and TN.lists.phase2 == nil, TW[1])
        TN, TW = Seeds.TowerNormalize({ phase1 = { 10, 10, 30, 99, 1.5, -1 }, phase3 = { 5 }, phase4 = { 30 }, phase2 = {} }, TL)
        Check("tower: what the layouts ignore", TN ~= nil and table.concat(TN.lists.phase1["10"], ",") == "10"
            and TN.lists.phase3["10"] == nil and #TW == 8
            and AnyWarning(TW, "phase1: 10 is given twice") and AnyWarning(TW, "phase1: 30 is not a layout of Tower phase 1 (it is one of Tower phase 3+)")
            and AnyWarning(TW, "phase1: 99 is not a layout of Tower phase 1; ignored") and AnyWarning(TW, "1.5 is not a whole number")
            and AnyWarning(TW, "-1 is not between 1") and AnyWarning(TW, "phase3: 5 is not a layout of Tower phase 3+ (it is one of Tower phase 1)")
            and AnyWarning(TW, "unknown key \"phase4\"") and AnyWarning(TW, "phase2 must be a seed or a list of seeds"), table.concat(TW, " | "))
        -- A nil in a list (an undefined name) is warned of, and the seeds after it are kept (the review, 25 Dec 2026).
        TN, TW = Seeds.TowerNormalize({ phase1 = { 10, nil, 20 } }, TL)
        Check("tower: a hole in a list", TN ~= nil and table.concat(TN.lists.phase1["10"], ",") == "10,20" and #TW == 1
            and AnyWarning(TW, "phase1: entry 2 is empty"), table.concat(TW, " | "))
        TN, TW = Seeds.TowerNormalize({ enabled = false, phase1 = 10 }, TL)
        Check("tower: layouts off", TN ~= nil and TN.on == false and #TW == 0 and table.concat(TN.lists.phase1["10"], ",") == "10")
        TN, TW = Seeds.TowerNormalize({ enabled = "no" }, TL)
        Check("tower: layouts off by a wrong switch", TN ~= nil and TN.on == false and AnyWarning(TW, "enabled must be true or false"))
        TN, TW = Seeds.TowerNormalize(7, TL)
        Check("tower: layouts that are no table", TN == nil and AnyWarning(TW, "tower.layouts must be a table"))
        Check("tower: no layouts", Seeds.TowerNormalize(nil, TL) == nil)
        Check("tower: a draw from one seed, none, or a missing list", Seeds.TowerDraw({ 7 }) == 7 and Seeds.TowerDraw({}) == nil
            and Seeds.TowerDraw(nil, {}) == nil)
        Check("tower: a draw by the random number", Seeds.TowerDraw({ 1, 2, 3 }, nil, function() return 3 end) == 3
            and Seeds.TowerDraw({ 1, 2, 3 }, nil, function() return 9 end) == 1)
        local Bag, Got = {}, {}
        for i = 1, 6 do Got[i] = Seeds.TowerDraw({ 1, 2, 3 }, Bag, function(N) return N end) end
        Check("tower: a bag hands out every seed once before any comes again", table.concat(Got, ",") == "3,2,1,3,2,1", table.concat(Got, ","))
        local Many = {}
        for i = 1, 48 do Many[i] = i end
        local Once, Repeats = {}, 0
        Bag = {}
        for _ = 1, 48 do
            local S = Seeds.TowerDraw(Many, Bag)
            if Once[S] then Repeats = Repeats + 1 end
            Once[S] = true
        end
        Check("tower: 48 seeds give 48 different layouts in a row", Repeats == 0 and #Bag == 0, Repeats)
        -- Avoid: the section before's seed does not come twice in a row while the list has another.
        Bag = { 1, 2, 3 }
        Check("tower: a draw passes over the seed to avoid", Seeds.TowerDraw({ 1, 2, 3 }, Bag, function(N) return N end, 3) == 2
            and table.concat(Bag, ",") == "1,3")
        Bag = { 3 }
        local Next = Seeds.TowerDraw({ 1, 2, 3 }, Bag, function() return 1 end, 3)
        Check("tower: with only the seed to avoid left, the next round starts with it still in", Next == 1
            and table.concat(Bag, ",") == "3,2", tostring(Next) .. " " .. table.concat(Bag, ","))
        Check("tower: a one-seed list gives its seed even to avoid", Seeds.TowerDraw({ 7 }, {}, nil, 7) == 7
            and Seeds.TowerDraw({ 7 }, nil, nil, 7) == 7)
        Check("tower: no bag, the seed to avoid is passed over", Seeds.TowerDraw({ 4, 5 }, nil, function(N) return N end, 5) == 4)
        Repeats, Bag = 0, {}
        local Last = nil
        for _ = 1, 200 do
            local S = Seeds.TowerDraw({ 1, 2, 3, 4 }, Bag, nil, Last)
            if S == Last then Repeats = Repeats + 1 end
            Last = S
        end
        Check("tower: never the same seed twice in a row from a longer list", Repeats == 0, Repeats)

        -- Outcome: when a load is over, and its log line (review, findings 1 to 4).
        local AF = Seeds.BiomeOfId(1)
        local F = { biome = AF, folder = "000000000000", seed = 1011824799, source = "set" }
        local S1 = "AlienForest_C/000000000000/x2x/1011824799"
        Check("outcome: under way", Seeds.Outcome(F, S1, S1, { biome = 1, state = 1 }) == nil)
        -- In game (23 Dec, the first load of a fresh profile): "Loading Generator" while the layout loads.
        Check("outcome: a loading status is under way", Seeds.Outcome(F, "Loading Generator", "", { biome = 1, state = 1 }) == nil)
        local OL = Seeds.Outcome(F, "Loading Generator", "", { biome = 1, state = 2 })
        Check("outcome: a loading status once running", OL ~= nil and OL.count == "problems"
            and OL.line:find("could not be read", 1, true) ~= nil, OL and OL.line)
        local O = Seeds.Outcome(F, S1, "AlienForest_C/000000000000/x0x/913796526", { biome = 1, state = 1 })
        Check("outcome: forced", O ~= nil and O.count == "forced"
            and O.line == "layout Overgrown Ruins: 000000000000/x2x/1011824799 (forced)", O and O.line)
        O = Seeds.Outcome(F, S1, S1, { biome = 1, state = 2 })
        Check("outcome: the same layout as the last load", O ~= nil and O.count == "forced"
            and O.line:find("the same layout as the last load", 1, true) ~= nil, O and O.line)
        Check("outcome: another biome running", Seeds.Outcome(F, S1, S1, { biome = 3, state = 2 }) == nil)
        O = Seeds.Outcome(F, "Error-F:no file", S1, nil)
        Check("outcome: a failed load", O ~= nil and O.count == "problems" and O.line:find("THE LOAD FAILED", 1, true) ~= nil
            and O.line:find("unchanged", 1, true) ~= nil, O and O.line)
        Check("outcome: another generator's status", Seeds.Outcome(F, "Citadel_C/0/1890367152", S1, nil) == nil)
        O = Seeds.Outcome({ biome = AF, folder = "000000000000", seed = nil, source = "random" },
            "AlienForest_C/000100000000/x0x/123", S1, nil)
        Check("outcome: another story state than expected", O ~= nil and O.count == "random"
            and O.line:find("expected the story state 000000000000", 1, true) ~= nil, O and O.line)
        O = Seeds.Outcome(F, "AlienForest_C/000000000000/x1x/2114882231", S1, nil)
        Check("outcome: not the forced seed", O ~= nil and O.count == "different"
            and O.line:find("different from the forced seed 1011824799", 1, true) ~= nil, O and O.line)
    end

    -- srk_overlay: the modes, times, fingerprint, levels, the lines, the timer's state and the settings.
    if Overlay then
        Check("overlay: modes", Overlay.NextMode("none") == "minimal" and Overlay.NextMode("minimal") == "extended"
            and Overlay.NextMode("extended") == "none" and Overlay.NextMode("x") == "none")
        Check("overlay: times", Overlay.FormatTime(0) == "00:00:00.0" and Overlay.FormatTime(59.95) == "00:00:59.9"
            and Overlay.FormatTime(3600) == "01:00:00.0" and Overlay.FormatTime(90000) == "25:00:00.0"
            and Overlay.FormatTime(nil) == "-" and Overlay.FormatTime(-1) == "-", Overlay.FormatTime(59.95))
        Check("overlay: fingerprint", Overlay.Fingerprint("") == "811c9dc5" and Overlay.Fingerprint("a") == "e40c292c"
            and Overlay.Fingerprint("foobar") == "bf9cf968", Overlay.Fingerprint("foobar"))
        local Lv = Overlay.Levels(4, 30)
        Check("overlay: levels at 4", Lv.next == 5 and Lv.improved[1] == 5 and Lv.improved[2] == 6 and Lv.shop == 7)
        Check("overlay: levels at the edges", Overlay.Levels(5, 30).next == 15 and Overlay.Levels(14, 30).next == 15
            and Overlay.Levels(15, 30).next == 25 and Overlay.Levels(25, 30).next == nil
            and Overlay.Levels(29, 30).improved[2] == 30 and Overlay.Levels(29, 30).shop == 30)
        local Full = { version = "0.3.0", set = "glitchless", fingerprint = "3fa9c1d2", state = "rules on",
            layout = "Overgrown Ruins 1011824799 (forced)", rta = 754.25,
            split = { biome = "Crimson Wastes", at = 662.1 } }
        local Min = Overlay.Compose("minimal", Full)
        Check("overlay: minimal", Min == "SpeedrunKit 0.3.0 | glitchless | 3fa9c1\nrules on\n"
            .. "layout Overgrown Ruins 1011824799 (forced)\nrun 00:12:34.2 | Crimson Wastes 00:11:02.1", Min)
        local Nothing = Overlay.Compose("minimal", {})
        Check("overlay: minimal, nothing known", Nothing == "SpeedrunKit - | - | -\n-\nlayout -\nrun - | - -", Nothing)
        Check("overlay: none", Overlay.Compose("none", Full) == "")
        -- Room versions (0.10.0): the set's rooms, and the weights set to 0 before a pick.
        local Tower5 = Seeds.FindRoom("SW_Boss_Tower_05")
        Check("rooms: by level name and by name", Tower5 ~= nil and Seeds.FindRoom("Echoing Ruins' boss tower") == Tower5
            and Seeds.FindRoom("sw boss tower 05") == Tower5 and Seeds.FindRoom("Nemesis") == nil and Seeds.FindRoom(nil) == nil)
        Check("rooms: by selector class", Seeds.RoomOfSelector("SW_Boss_Tower_05_Selector_C") == Tower5
            and Seeds.RoomOfSelector("SW_Boss_Tower_05") == nil)
        local RN, RW = Seeds.RoomsNormalize({ SW_Boss_Tower_05 = "H" })
        Check("rooms: one version", RN ~= nil and RN.on and table.concat(RN.rooms.SW_Boss_Tower_05, ",") == "H" and #RW == 0, RW[1])
        RN, RW = Seeds.RoomsNormalize({ ["Echoing Ruins' boss tower"] = { "h", "E", "E" } })
        Check("rooms: a list in the room's order", RN ~= nil and table.concat(RN.rooms.SW_Boss_Tower_05, ",") == "E,H" and #RW == 0, RW[1])
        RN, RW = Seeds.RoomsNormalize({ SW_Boss_Tower_05 = true })
        Check("rooms: true names no version", RN ~= nil and RN.rooms.SW_Boss_Tower_05 == nil and #RW == 1
            and AnyWarning(RW, "name its versions by letter (A, C, E, F, G, H)"), RW[1])
        RN, RW = Seeds.RoomsNormalize({ SW_Boss_Tower_05 = { "fastest", nil, "E", "B" }, Nemesis = "A" })
        Check("rooms: what they ignore", RN ~= nil and table.concat(RN.rooms.SW_Boss_Tower_05, ",") == "E" and #RW == 4
            and AnyWarning(RW, "fastest is not one of its versions") and AnyWarning(RW, "B is not one of its versions")
            and AnyWarning(RW, "entry 2 is empty") and AnyWarning(RW, "\"Nemesis\" is not a room"), table.concat(RW, " | "))
        RN, RW = Seeds.RoomsNormalize({ SW_Boss_Tower_05 = { "Q" } })
        Check("rooms: no version left is the game's own", RN ~= nil and RN.rooms.SW_Boss_Tower_05 == nil and AnyWarning(RW, "names none of its versions"))
        RN = Seeds.RoomsNormalize({ enabled = false, SW_Boss_Tower_05 = "H" })
        Check("rooms: off", RN ~= nil and RN.on == false and RN.rooms.SW_Boss_Tower_05 ~= nil)
        Check("rooms: none, false and a wrong type", Seeds.RoomsNormalize(nil) == nil and Seeds.RoomsNormalize(5) == nil
            and Seeds.RoomsNormalize({ SW_Boss_Tower_05 = false }).rooms.SW_Boss_Tower_05 == nil)
        Check("rooms: pieces by class", Seeds.PieceName("BP_ProtoHookShot_C") == "ledge hook" and Seeds.PieceName("BP_HookShotFloater_C") == "floater"
            and Seeds.PieceName("BP_SwampBlocker_Cube_C") == "BP_SwampBlocker_Cube" and Seeds.PieceName(nil) == "?")
        local Dress = {}
        for i, L in ipairs({ "A", "B", "C", "D", "E", "F", "G", "H", "I" }) do
            Dress[i] = { name = "SW_Boss_Tower_05_Path_" .. L, weight = (L == "B" or L == "D" or L == "I") and 0 or 1 }
        end
        Check("rooms: the others are zeroed", table.concat(Seeds.RoomZeros(Tower5, Dress, { "F" }), ",") == "1,3,5,7,8")
        Check("rooms: two kept", table.concat(Seeds.RoomZeros(Tower5, Dress, { "C", "F" }), ",") == "1,5,7,8")
        local NoZero, NoWhy = Seeds.RoomZeros(Tower5, Dress, { "B" })
        Check("rooms: never every version", NoZero == nil and type(NoWhy) == "string", NoWhy)
        Dress[6].weight = 0.004 -- below one ticket
        Check("rooms: a weight under one ticket is none", Seeds.RoomZeros(Tower5, Dress, { "F" }) == nil)

        local Plain = "-17833:4c0ebd"
        Check("overlay: s1", Overlay.Encode(Plain, "greek") == "ωβθιδδ·εναομξ", Overlay.Encode(Plain, "greek"))
        Check("overlay: s2", Overlay.Encode(Plain, "cyrillic") == "югпфжж·зщбышъ", Overlay.Encode(Plain, "cyrillic"))
        Check("overlay: s3", Overlay.Encode(Plain, "shapes") == "▬●▼◁■■▪△◊○◉▶◆", Overlay.Encode(Plain, "shapes"))
        Check("overlay: s4", Overlay.Encode(Plain, "box") == "═┓┻╋┛┛║┣╗┏╝╔╚", Overlay.Encode(Plain, "box"))
        Check("overlay: s5", Overlay.Encode(Plain, "digits") == Plain and Overlay.Encode(Plain, nil) == Plain)
        Check("overlay: s6", #Overlay.STAMP_ALPHABETS[1].list == 18 and #Overlay.STAMP_ALPHABETS[2].list == 18
            and #Overlay.STAMP_ALPHABETS[3].list == 18 and #Overlay.STAMP_ALPHABETS[4].list == 18)
        local SL, SR = Overlay.SplitParts(-17833, "4c0ebd")
        Check("overlay: s7", SL == "▬●▼◁■■" and SR == "  ┣╗┏╝╔╚", SL .. "|" .. SR)
        Check("overlay: s8", math.floor(10 * Overlay.SPLIT.ratio + 0.5) == 22
            and math.floor(8 * Overlay.SPLIT.ratio + 0.5) == 18)
        Check("overlay: s9", Overlay.Compose("stamp", { session = -17833, check = "4c0ebd", stampAlphabet = "split" })
            == "▬●▼◁■■  ┣╗┏╝╔╚")
        local Tested = Overlay.Compose("stamp", { session = -17833, check = "4c0ebd", stampAlphabet = "test" })
        Check("overlay: s10", Tested == "G ωβθιδδ·εναομξ\nC югпфжж·зщбышъ\nS ▬●▼◁■■▪△◊○◉▶◆\nB ═┓┻╋┛┛║┣╗┏╝╔╚", Tested)
        Check("overlay: short room names", Overlay.ShortRoom("TT_Combat_25") == "Combat25"
            and Overlay.ShortRoom("AF_MainpathLarge_00") == "MainpathLarge00" and Overlay.ShortRoom("TT_HospitalBlocker") == "HospitalBlocker"
            and Overlay.ShortRoom("CD_Asc_Large_01") == "AscLarge01" and Overlay.ShortRoom("Combat") == "Combat"
            and Overlay.ShortRoom("") == nil and Overlay.ShortRoom(nil) == nil, Overlay.ShortRoom("TT_Combat_25"))
        local Start = Overlay.SessionEpoch("56193300\n")
        Check("overlay: s11", Start == 1798185600 and Overlay.SessionEpoch(EpochText) == 1798185600,
            tostring(Start) .. " " .. tostring(Overlay.SessionEpoch(EpochText)))
        Check("overlay: s12", Overlay.SessionEpoch(nil) == nil and Overlay.SessionEpoch("") == nil
            and Overlay.SessionEpoch("x") == nil)
        Check("overlay: s13", Overlay.Session(1798185600, 1798185600) == 0 and Overlay.Session(1798185600 + 52342.7, 1798185600) == 52342
            and Overlay.Session(1798185595, 1798185600) == -5 and Overlay.Session(nil, 1798185600) == nil
            and Overlay.Session(0 / 0, 1798185600) == nil and Overlay.Session(1798185600, nil) == nil)
        Check("overlay: s14", Overlay.Check(52342, "869cab12", 1798185600) == "4ddd2e"
            and Overlay.Check(0, "869cab", 1798185600) == "ae9e76" and Overlay.Check(-5, "869CAB", 1798185600) == "3d62df",
            Overlay.Check(52342, "869cab12", 1798185600))
        Check("overlay: s15", Overlay.Check(nil, "869cab", 1) == nil and Overlay.Check(5, "-", 1) == nil
            and Overlay.Check(5, nil, 1) == nil and Overlay.Check(5.5, "869cab", 1) == nil and Overlay.Check(5, "86", 1) == nil
            and Overlay.Check(5, "869cab", nil) == nil)
        local Stamped = { version = "0.9.0", set = "glitchless", fingerprint = "869cab12", session = 52342, check = "4ddd2e",
            state = "rules on" }
        Check("overlay: s16", Overlay.Compose("minimal", Stamped):find("^SpeedrunKit 0%.9%.0 | glitchless | 869cab\n"
            .. "52342:4ddd2e\nrules on\n") ~= nil, Overlay.Compose("minimal", Stamped))
        Check("overlay: s17", Overlay.Compose("stamp", Stamped) == "52342:4ddd2e",
            Overlay.Compose("stamp", Stamped))
        Check("overlay: s18", Overlay.Compose("extended", Stamped)
            :find("^SpeedrunKit 0%.9%.0 | glitchless | 869cab\n52342:4ddd2e\nrules on | warnings ") ~= nil)
        Check("overlay: s19", Overlay.Compose("stamp", { session = "-" }) == "-:-",
            Overlay.Compose("stamp", { session = "-" }))
        Check("overlay: a rules file's error, without its folders",
            Overlay.ShortError("could not read C:\\Mods\\SpeedrunKit\\rules\\phase3.lua: C:\\Mods\\SpeedrunKit\\rules\\phase3.lua:101: unexpected symbol near <eof>")
                == "phase3.lua:101: unexpected symbol near <eof>"
            and Overlay.ShortError("error in /x/rules/mine.lua: /x/rules/mine.lua:7: attempt to index a nil value")
                == "mine.lua:7: attempt to index a nil value"
            and Overlay.ShortError("/x/rules/mine.lua must return a table") == "mine.lua must return a table"
            and Overlay.ShortError("could not find the SpeedrunKit folder") == "could not find the SpeedrunKit folder"
            and Overlay.ShortError(nil) == nil and Overlay.ShortError("") == nil)
        local Practising = { version = "0.4.0", set = "glitchless", fingerprint = "fc966b00", practice = 15 }
        Check("overlay: a practice start shows on the first line",
            Overlay.Compose("minimal", Practising):find("^SpeedrunKit 0%.4%.0 | glitchless | fc966b | practice P15\n") ~= nil,
            Overlay.Compose("minimal", Practising))
        local Ext = Overlay.Compose("extended", Full)
        local Count = select(2, Ext:gsub("\n", "\n")) + 1
        Check("overlay: extended has sixteen lines", Count == 16, Count)
        Check("overlay: kills and kills per minute", Overlay.Compose("extended", { kills = 30, killMinutes = 2.5 })
            :find("\nkills 30 | 12.0 per min\n", 1, true) ~= nil
            and Overlay.Compose("extended", { kills = 0, killMinutes = 0 }):find("\nkills 0 | - per min\n", 1, true) ~= nil
            and Overlay.Compose("extended", {}):find("\nkills -\n", 1, true) ~= nil)
        local InTower = Overlay.Compose("minimal", { version = "0.5.2", inTower = true, kills = 12, killMinutes = 4 })
        local function Ends(Text, Tail) return Text:sub(-#Tail) == Tail end
        Check("overlay: minimal shows the climb and the kills in the Tower only", select(2, InTower:gsub("\n", "\n")) == 5
            and Ends(InTower, "\nrun - | - -\nphase - | room - | section -\nkills 12 | 3.0 per min")
            and Overlay.Compose("minimal", { kills = 12, killMinutes = 4 }):find("kills", 1, true) == nil, InTower)
        -- The Tower progress overlay (0.9.0): phase, room and the section's time; splits and the game's counters.
        local Climb = { inTower = true, kills = 40, killMinutes = 5, tower = { phase = 3, room = 7, section = 151.25,
            splits = { { phase = 1, seconds = 252.5, kills = 18 }, { phase = 2, seconds = 363, kills = 22 } },
            time = 766.4, score = 123456, gameKills = 41, rooms = 23, step = 9 } }
        local Shown = Overlay.Compose("minimal", Climb)
        Check("overlay: the Tower's phase, room and section", Ends(Shown, "\nphase 3 | room 7 | section 00:02:31.2\nkills 40 | 8.0 per min"), Shown)
        Shown = Overlay.Compose("extended", Climb)
        Check("overlay: the Tower's splits and the game's counters", Shown:find("\nphase 3 | room 7 | section 00:02:31.2\n"
            .. "splits p1 00:04:12.5 18k, p2 00:06:03.0 22k\n", 1, true) ~= nil
            and Shown:find("\ngame 00:12:46.4 | score 123456 | kills 41 | rooms 23\n  step 9\ncycle ", 1, true) ~= nil, Shown)
        local Long = { inTower = true, tower = { splits = {} } }
        for i = 1, 9 do Long.tower.splits[i] = { phase = i, seconds = 60, kills = i } end
        Shown = Overlay.Compose("extended", Long)
        Check("overlay: the last six splits", Shown:find("\nsplits p4 00:01:00.0 4k, p5 00:01:00.0 5k, p6 00:01:00.0 6k,\n"
            .. "  p7 00:01:00.0 7k, p8 00:01:00.0 8k, p9 00:01:00.0 9k\n", 1, true) ~= nil and Shown:find("p3 ", 1, true) == nil, Shown)
        Shown = Overlay.Compose("extended", { inTower = true })
        Check("overlay: the Tower's lines with nothing known", Shown:find("\nphase - | room - | section -\nsplits -\n"
            .. "game - | score - | kills - | rooms - | step -\n", 1, true) ~= nil, Shown)
        Check("overlay: no Tower lines outside the Tower", Overlay.Compose("extended", { tower = Climb.tower }):find("phase ", 1, true) == nil
            and Overlay.Compose("minimal", { tower = Climb.tower }):find("phase ", 1, true) == nil)
        Check("overlay: extended keeps the order", Ext:find("^SpeedrunKit") ~= nil and Ext:find("\nhooks ", 1, true) ~= nil)
        local T = { start = 1766500000.25, splits = { { biome = "Crimson Wastes", at = 662.1 } } }
        local Back = Overlay.LoadTimer(Overlay.SaveTimer(T))
        Check("overlay: timer round trip", Back ~= nil and Back.start == T.start and Back.splits[1].biome == "Crimson Wastes"
            and Back.splits[1].at == 662.1)
        local Empty = Overlay.LoadTimer(Overlay.SaveTimer({ start = 1, splits = {} }))
        Check("overlay: timer without splits", Empty ~= nil and Empty.start == 1 and #Empty.splits == 0)
        Check("overlay: timer, broken files", Overlay.LoadTimer("") == nil and Overlay.LoadTimer("return 5") == nil
            and Overlay.LoadTimer("return {") == nil and Overlay.LoadTimer("os.exit()") == nil)
        local St, Wn = Overlay.Settings({ refresh_ms = 0, size = "big", corner = "middle", start = "loud" })
        Check("overlay: settings clamped", St.refresh_ms == 100 and St.size == 10 and St.corner == "upper-right"
            and St.start == "none" and St.key == "F6" and #Wn == 4, #Wn)
        St, Wn = Overlay.Settings(nil)
        Check("overlay: settings default", St.refresh_ms == 250 and St.size == 10 and St.corner == "upper-right" and #Wn == 0
            and St.seed_prefix == "" and St.stamp_corner == "under-map" and St.stamp_size == 10 and St.stamp_opacity == 1
            and St.stamp_alphabet == "split")
        St, Wn = Overlay.Settings({ stamp_alphabet = "cyrillic" })
        Check("overlay: s20", St.stamp_alphabet == "cyrillic" and #Wn == 0)
        St, Wn = Overlay.Settings({ stamp_alphabet = "klingon" })
        Check("overlay: s21", St.stamp_alphabet == "split" and #Wn == 1, Wn[1])
        St, Wn = Overlay.Settings({ stamp_corner = "upper-left", stamp_size = 12 })
        Check("overlay: s22", St.stamp_corner == "upper-left" and St.stamp_size == 12 and #Wn == 0)
        St, Wn = Overlay.Settings({ stamp_corner = "middle", stamp_size = 4 })
        Check("overlay: s23", St.stamp_corner == "under-map" and St.stamp_size == 8 and #Wn == 2, #Wn)
        St, Wn = Overlay.Settings({ stamp_opacity = 0.5, corner = "under-map" })
        Check("overlay: s24", St.stamp_opacity == 0.5 and St.corner == "under-map" and #Wn == 0)
        St, Wn = Overlay.Settings({ stamp_opacity = 0 })
        Check("overlay: s25", St.stamp_opacity == 0.05 and #Wn == 1)
        St, Wn = Overlay.Settings({ stamp_opacity = "dark" })
        Check("overlay: s26", St.stamp_opacity == 1 and #Wn == 1)
        St, Wn = Overlay.Settings({ seed_prefix = "speedrun.com " })
        Check("overlay: the seed's prefix, separator and all", St.seed_prefix == "speedrun.com " and #Wn == 0, St.seed_prefix)
        St, Wn = Overlay.Settings({ seed_prefix = "a\nb\t" })
        Check("overlay: the seed's prefix on one line", St.seed_prefix == "ab" and #Wn == 0, St.seed_prefix)
        St, Wn = Overlay.Settings({ seed_prefix = 5 })
        Check("overlay: a seed prefix that is no text", St.seed_prefix == "" and #Wn == 1, Wn[1])
        St, Wn = Overlay.Settings({ seed_prefix = string.rep("x", 50) })
        Check("overlay: a seed prefix too long", St.seed_prefix == string.rep("x", 40) and #Wn == 1, Wn[1])
        St, Wn = Overlay.Settings({ corner = "right" })
        Check("overlay: the middle of an edge", St.corner == "right" and #Wn == 0)
        St, Wn = Overlay.Settings({ corner = "upper-left" })
        Check("overlay: the upper part of an edge", St.corner == "upper-left" and #Wn == 0)
        Check("overlay: wrap", Overlay.Wrap("abc def", 10) == "abc def"
            and Overlay.Wrap("aaaa bbbb cccc", 9) == "aaaa bbbb\n  cccc"
            and Overlay.Wrap("aaaa | bbbb", 6) == "aaaa\n  bbbb" and Overlay.Wrap("aaaa | bbbb", 5) == "aaaa\n  bbbb"
            and Overlay.Wrap("abcdefghij", 4) == "abcdefghij" and Overlay.Wrap("aa bb, cc dd", 9) == "aa bb,\n  cc dd")
        -- The final review's checks (0.3.0): every line with values, the edges, and the timer's transitions.
        local All = { version = "0.3.0", set = "glitchless", fingerprint = "61ff42aa", state = "rules on", warnings = 0,
            layout = "Overgrown Ruins 1011824799 (forced)", where = "the tutorial 000000000000/x2x",
            upcoming = { { name = "Overgrown Ruins", seed = 1011824799 }, { name = "Crimson Wastes", seed = 2513707001 },
                { name = "Derelict Citadel" }, { name = "Echoing Ruins", seed = 7 }, { name = "Fractured Wastes", seed = 8 },
                { name = "Abyssal Scar", seed = 9 } },
            loadTime = 12.34, weapon = "Spitmaw Blaster, weapon level 12: Hollow Point 1",
            lastRoll = "Tachyomatic Carbine, weapon level 13: Rapid Fire 1 (rules)",
            level = 12, maxLevel = 30, hp = 199.6, maxHp = 250, obolites = 1234.4, roomIndex = 7, roomName = "Room_A",
            rta = 760.04, split = { biome = "Crimson Wastes", at = 662.1 }, cycleTime = 754.25, fps = 59.6,
            deathsSession = 2, deathsProfile = 41, cycles = 3, loads = 5, rollsApplied = 9, hooks = { "roll", "biome" }, hooksOf = 5,
            problems = 0 }
        local AllText = "SpeedrunKit 0.3.0 | glitchless | 61ff42\nrules on | warnings 0\n"
            .. "layout Overgrown Ruins 1011824799 (forced)\n"
            .. "the tutorial 000000000000/x2x | loaded in 12.3 s\n"
            .. "next B1 1011824799 | B2 2513707001 | B3 random\n"
            .. "next B4 7 | B5 8 | B6 9\n"
            .. "weapon Spitmaw Blaster L12: Hollow Point 1\n"
            .. "roll Tachyomatic Carbine L13: Rapid Fire 1 (rules)\n"
            .. "level 12 (next tier at 15) | improved 13-14 | shop 15\nintegrity 200/250 | obolites 1234\n"
            .. "room 7 Room_A\nrun 00:12:40.0 | Crimson Wastes 00:11:02.1\ncycle 00:12:34.2 | fps 60\nkills -\n"
            .. "deaths 2 (profile 41) | cycles 3 | loads 5 | rolls 9\nhooks 2/5 | problems 0"
        local Shown = Overlay.Compose("extended", All)
        Check("overlay: extended, every line", Shown == AllText, Shown)
        -- As in game (23 Dec): a roll's line longer than 60 characters wraps between its traits, indented.
        Shown = Overlay.Compose("extended",
            { lastRoll = "Spitmaw Blaster, weapon level 0: alt-fire Blast Shell 1; Slug Shot 1; Rapid Spitter 2 (rules)" })
        Check("overlay: a long line wraps", Shown:find(
            "\nroll Spitmaw Blaster L0: Blast Shell 1, Slug Shot 1,\n  Rapid Spitter 2 (rules)\n", 1, true) ~= nil, Shown)
        local L0, LMax = Overlay.Levels(0, 30), Overlay.Levels(30, 30)
        Check("overlay: levels at 0 and at the maximum", L0.next == 5 and L0.improved[1] == 1 and L0.improved[2] == 2
            and L0.shop == 3 and LMax.next == nil and LMax.improved[1] == 30 and LMax.improved[2] == 30 and LMax.shop == 30
            and Overlay.Compose("extended", { level = 30, maxLevel = 30 })
                :find("\nlevel 30 (all tiers) | improved 30-30 | shop 30\n", 1, true) ~= nil)
        Check("overlay: values that are not numbers show -", Overlay.FormatTime(1 / 0) == "-" and Overlay.FormatTime(0 / 0) == "-"
            and Overlay.Compose("extended", { fps = 1 / 0, hp = 0 / 0 }):find("\nintegrity -/- | obolites -\n", 1, true) ~= nil
            and Overlay.Compose("extended", { fps = 1 / 0 }):find("\ncycle - | fps -\n", 1, true) ~= nil)
        local Unprintable = setmetatable({}, { __tostring = function() error("unprintable") end })
        Shown = Overlay.Compose("minimal", { version = "0.3.0", split = { biome = Unprintable } })
        Check("overlay: a line that can't be shown is -, the others stay", Shown == "SpeedrunKit 0.3.0 | - | -\n-\nlayout -\n-", Shown)
        Check("overlay: rules fingerprint, line endings", Overlay.RulesFingerprint("a\r\nb\r\n") == Overlay.Fingerprint("a\nb\n")
            and Overlay.RulesFingerprint("foobar") == "bf9cf968" and Overlay.RulesFingerprint(nil) == nil)
        local Run, IsFresh = Overlay.CycleStarted(nil, 0.5, 1000.5, "Overgrown Ruins")
        Check("overlay: a fresh cycle starts the timer", IsFresh == true and Run.start == 1000 and #Run.splits == 0
            and Run.biome == "Overgrown Ruins" and Run.cycle == 0.5 and Run.saved == 1000.5)
        Check("overlay: a biome entered again adds no split", Overlay.Split(Run, "Overgrown Ruins", 1100, 99) == false
            and #Run.splits == 0)
        Check("overlay: a new biome adds a split", Overlay.Split(Run, "Crimson Wastes", 1600, 590) == true and #Run.splits == 1
            and Run.splits[1].biome == "Crimson Wastes" and Run.splits[1].at == 600 and Run.biome == "Crimson Wastes"
            and Run.cycle == 590 and Run.saved == 1600)
        local Kept = Overlay.LoadTimer(Overlay.SaveTimer(Run))
        Check("overlay: timer round trip, with its biome and cycle time", Kept ~= nil and Kept.start == 1000
            and Kept.biome == "Crimson Wastes" and Kept.cycle == 590 and Kept.saved == 1600 and Kept.splits[1].at == 600)
        local Resumed, Again = Overlay.CycleStarted(Kept, 700, 8920)
        Check("overlay: a resume keeps the timer, the time closed included", Resumed == Kept and Again == false
            and 8920 - Resumed.start == 7920)
        Check("overlay: a timer from another cycle is dropped", Overlay.CycleStarted(Kept, 300, 8920) == nil
            and Overlay.CycleStarted(Kept, 7915, 8920) == nil and Overlay.CycleStarted(Kept, 9000, 8920) == nil
            and Overlay.CycleStarted(Kept, nil, 8920) == nil and Overlay.CycleStarted(nil, 700, 8920) == nil)
        local New, NewFresh = Overlay.CycleStarted(Kept, 0, 9000)
        Check("overlay: a fresh cycle replaces the timer", NewFresh == true and New ~= Kept and New.start == 9000
            and #New.splits == 0 and New.biome == nil)
        local Tut = Overlay.CycleStarted(nil, 0, 100, "Overgrown Ruins", "the tutorial")
        Check("overlay: a timer started in the tutorial says so", Tut.tutorial == true and Tut.start == 100
            and Overlay.LoadTimer(Overlay.SaveTimer(Tut)).tutorial == true)
        local Left, LeftFresh = Overlay.CycleStarted(Tut, 0.2, 400, "Overgrown Ruins", "after the tutorial")
        Check("overlay: the restart that leaves the tutorial keeps the timer", Left == Tut and LeftFresh == true
            and Tut.tutorial == nil and Tut.start == 100 and Tut.cycle == 0.2 and Tut.saved == 400)
        local Later = Overlay.CycleStarted(Tut, 0, 900, "Overgrown Ruins", "after the tutorial")
        Check("overlay: a later restart starts it over", Later ~= Tut and Later.start == 900 and Later.tutorial == nil)
        Check("overlay: timer, values that are not times", Overlay.LoadTimer("return { start = 1, splits = {}, tutorial = 'yes' }") == nil
            and Overlay.LoadTimer("return { start = 1/0, splits = {} }") == nil
            and Overlay.LoadTimer("return { start = 0/0, splits = {} }") == nil
            and Overlay.LoadTimer("return { start = 1, splits = { { biome = 'x', at = -1 } } }") == nil
            and Overlay.LoadTimer("return { start = 1, splits = {}, cycle = 'soon' }") == nil)
    end

    -- The Tower part (0.6.0): the weapon's class, the part's keys and the decision.
    do
        local PYLON = "BP_Player_PylonLauncher_WithTraits_C"
        local Path, Asset = Core.WeaponClass(PYLON)
        Check("weapon class", Path == "/Game/Gameplay/PlayerWeapons/PylonLauncher/BP_Player_PylonLauncher_WithTraits.BP_Player_PylonLauncher_WithTraits_C"
            and Asset == "/Game/Gameplay/PlayerWeapons/PylonLauncher/BP_Player_PylonLauncher_WithTraits.BP_Player_PylonLauncher_WithTraits",
            tostring(Path) .. " " .. tostring(Asset))
        Check("weapon class: the sidearm", (Core.WeaponClass(PISTOL)) == "/Game/Gameplay/PlayerWeapons/Pistol/BP_Player_Pistol_WithTraits.BP_Player_Pistol_WithTraits_C")
        Check("weapon class: unknown row", Core.WeaponClass("BP_Nope_C") == nil)
        local None, NoneW = Core.TowerPart(nil)
        Check("tower: none", None == nil and #NoneW == 0)
        local P, PW = Core.TowerPart({ start_weapon = "Electropylon Driver" })
        Check("tower: defaults", P ~= nil and P.enabled == true and P.only == false and P.start == PYLON and #PW == 0, PW[1])
        local Q, QW = Core.TowerPart({ Enabled = false, ONLY = true, StartWeapon = "PylonLauncher" })
        Check("tower: keys like names", Q ~= nil and Q.enabled == false and Q.only == true and Q.start == PYLON and #QW == 0, QW[1])
        local R, RW = Core.TowerPart({ start_weapon = "Nope Gun", only = "yes", extra = 1 })
        Check("tower: warnings", R ~= nil and R.start == nil and R.only == false and R.enabled == true and #RW == 3
            and AnyWarning(RW, "is not a weapon") and AnyWarning(RW, "must be true or false") and AnyWarning(RW, "unknown key"), RW[1])
        local E, EW = Core.TowerPart({ start_weapon = "" })
        Check("tower: no start weapon", E ~= nil and E.start == nil and #EW == 0)
        local Bad, BadW = Core.TowerPart(true)
        Check("tower: not a table", Bad == nil and AnyWarning(BadW, "must be a table"))
        local Norm, NW = Core.Normalize({ tower = { only = true } })
        Check("tower: a setting", type(Norm.tower) == "table" and Norm.tower.only == true and #NW == 0, NW[1])
        local On, Only, Off = { enabled = true, only = false }, { enabled = true, only = true }, { enabled = false, only = true }
        Check("tower decision: main game, no part", Core.TowerDecision(nil, false, nil) == true)
        Check("tower decision: main game, a set for the Tower", Core.TowerDecision(Only, false, false) == false)
        Check("tower decision: main game, a set for the Tower that is off", Core.TowerDecision(Off, false, false) == false)
        Check("tower decision: main game, a set with a Tower part", Core.TowerDecision(On, false, true) == true)
        Check("tower decision: Tower, no part", Core.TowerDecision(nil, true, false) == false)
        Check("tower decision: Tower, offline", Core.TowerDecision(On, true, false) == true)
        Check("tower decision: Tower, online", Core.TowerDecision(On, true, true) == false)
        Check("tower decision: Tower, not checked", Core.TowerDecision(On, true, nil) == false)
        Check("tower decision: Tower, part off", Core.TowerDecision(Off, true, false) == false)
        local _, Why = Core.TowerDecision(On, true, true)
        Check("tower decision: says why", type(Why) == "string" and Why:find("online", 1, true) ~= nil, Why)
    end

    -- Consumables (0.6.1): names, classes, and the Disgorgers' replacement.
    do
        local ABS, QUAD, BLIGHT, DIRE = "BP_ColCon_SuperWeapon_DetonatingBlast", "BP_ColCon_SuperWeapon_Minigun",
            "BP_ColCon_SuperWeapon_MissileSwarm", "BP_ColCon_SuperWeapon_OverdriveBeam"
        Check("consumables: 35 by in-game name", #Core.CONSUMABLES == 35, #Core.CONSUMABLES)
        local Q, Q2, Vial = Core.FindConsumable("Quad-Swarm Disgorger"), Core.FindConsumable("quad-swarm"), Core.FindConsumable("Silphium Vial")
        Check("consumables: found by name", Q ~= nil and Q.row == QUAD and Q2 ~= nil and Q2.row == QUAD and Vial ~= nil
            and Vial.row == "BP_ColCon_HPSmall" and Core.FindConsumable("Nope") == nil)
        Check("consumables: a Disgorger's class", (Core.ConsumableClass(QUAD))
            == "/Game/Gameplay/Collectibles/Consumables/SuperWeapons/BP_ColCon_SuperWeapon_Minigun.BP_ColCon_SuperWeapon_Minigun_C",
            tostring((Core.ConsumableClass(QUAD))))
        Check("consumables: a vial's class", (Core.ConsumableClass("BP_ColCon_HPSmall"))
            == "/Game/Gameplay/Collectibles/Health/BP_ColCon_HPSmall.BP_ColCon_HPSmall_C", tostring((Core.ConsumableClass("BP_ColCon_HPSmall"))))
        Check("consumables: names from rows and classes", Core.ConsumableName(DIRE) == "Dire-Beam Disgorger"
            and Core.ConsumableName(DIRE .. "_C") == "Dire-Beam Disgorger")
        local R, RW = Core.ConsumableRules({ "Quad-Swarm Disgorger", "Blight-Wave Disgorger" })
        Check("consumables: two Disgorgers replaced in turn", R.swap[QUAD] == ABS and R.swap[BLIGHT] == DIRE
            and R.swap[ABS] == nil and R.swap[DIRE] == nil and #RW == 0, RW[1])
        local A, AC = Core.AltarList({ ABS .. "_C", QUAD .. "_C", BLIGHT .. "_C", DIRE .. "_C" }, R.swap)
        Check("consumables: an altar's list keeps four, half each", AC == 2 and A[1] == ABS and A[2] == ABS and A[3] == DIRE
            and A[4] == DIRE, table.concat(A, ","))
        local All, AllW = Core.ConsumableRules({ "Absolution", "Quad-Swarm", "Blight-Wave", "Dire-Beam" })
        Check("consumables: all four left out keeps them", next(All.swap) == nil and AnyWarning(AllW, "all four Disgorgers"), AllW[1])
        local V, VW = Core.ConsumableRules({ "Silphium Vial" })
        Check("consumables: other consumables still appear, with a warning", next(V.swap) == nil and V.left[1] == "Silphium Vial"
            and AnyWarning(VW, "only the Disgorgers"), VW[1])
        local U, UW = Core.ConsumableRules({ "Nope" })
        Check("consumables: an unknown name warns", next(U.swap) == nil and AnyWarning(UW, "is not a consumable"), UW[1])
        local N, NW = Core.Normalize({ disabled_consumables = { "Quad-Swarm Disgorger" } })
        Check("consumables: a setting", type(N.disabled_consumables) == "table" and #NW == 0, NW[1])
        Check("consumables: one name alone", Core.ConsumableRules("Quad-Swarm Disgorger").swap[QUAD] == ABS)
        Check("consumables: none", next(Core.ConsumableRules(nil).swap) == nil)
    end

    -- The shipped rules sets, when given (from the command line; in game your files may differ).
    if Sets then
        -- Blast Shell, Shockstream, Shieldbreaker, Proximity Mine, Killsight, Tendrilpod, Voidbeam,
        -- Doombringer, Trackerswarm, Horizontal Barrage, Vertical Barrage: five of them off.
        local ALT = "1,0,0,1,0,1,1,1,0,0,1"
        for _, Name in ipairs({ "default", "template" }) do
            local Set = Sets[Name]
            if Set then
                local Plan, Warnings = Resolve(Set)
                Check(Name .. ": no warnings", #Warnings == 0, Warnings[1])
                local Changed = 0
                for _, W in ipairs(Core.WEAPONS) do
                    for _, Pool in ipairs(Core.POOLS) do
                        for _, C in ipairs(Plan[W.row][Pool]) do
                            if C ~= 1 then Changed = Changed + 1 end
                        end
                    end
                end
                Check(Name .. ": nothing changed", Changed == 0, Changed)
                local S, SW = Core.Switches(Set)
                Check(Name .. ": the game's switches", S.disable_locked_traits == false and S.force_trait_level == -1
                    and S.one_kill_level_up == false and #SW == 0)
            end
        end
        -- Each weapon's tier-1 pick in glitched and glitchless, as positions in its tier-1 pool.
        local T1 = {
            BP_Player_Pistol_WithTraits_C = "0,1,0",          -- Snubnose Barrel
            BP_Player_BionicShotgun_WithTraits_C = "0,1,0",   -- Slug Shot
            BP_Player_GooGun_WithTraits_C = "0,1,0",          -- Trailing Rot
            BP_Player_KineticRifle_WithTraits_C = "0,1,0",    -- Critical Hit
            BP_Player_PinPointer_WithTraits_C = "0,0,1",      -- Waves
            BP_Player_ShellCaster_WithTraits_C = "0,1,0",     -- Secondary Explosion
            BP_Player_PylonLauncher_WithTraits_C = "1,0,0",   -- Silphium Extractor
            BP_Player_RocketLauncher_WithTraits_C = "0,0,1",  -- Critical Rockets
            BP_Player_DiscLauncher_WithTraits_C = "0,1,0",    -- Shattering Discs
            BP_Player_CrystalGun_WithTraits_C = "1,0,0",      -- Fourth Shard
        }
        for _, Case in ipairs({ { "glitched", "1,0" }, { "glitchless", "0,1" } }) do
            local Name, Tier2 = Case[1], Case[2]
            local Set = Sets[Name]
            if Set then
                local Plan, Warnings = Resolve(Set)
                Check(Name .. ": no warnings", #Warnings == 0, Warnings[1])
                Check(Name .. ": Spitmaw Blaster tier 2", Fmt(Plan[SHOTGUN].Tier2) == Tier2, Fmt(Plan[SHOTGUN].Tier2))
                local Others = 0
                for _, W in ipairs(Core.WEAPONS) do
                    -- The weapons' own rules (the runners): the Spitmaw Blaster's Trackerswarm, even though the others
                    -- may not roll it, and the Electropylon Driver's Tendrilpod.
                    local WantAlt = (W.row == SHOTGUN and "0,0,0,0,0,0,0,0,1,0,0")
                        or (W.row == "BP_Player_PylonLauncher_WithTraits_C" and "0,0,0,0,0,1,0,0,0,0,0") or ALT
                    Check(Name .. ": alt-fires of " .. W.short, Fmt(Plan[W.row].AltFire) == WantAlt, Fmt(Plan[W.row].AltFire))
                    Check(Name .. ": tier 1 of " .. W.short, Fmt(Plan[W.row].Tier1) == T1[W.row], Fmt(Plan[W.row].Tier1))
                    for _, Pool in ipairs({ "Tier2", "Tier3", "Tier4" }) do
                        if not (W.row == SHOTGUN and Pool == "Tier2") then
                            for _, C in ipairs(Plan[W.row][Pool]) do
                                if C ~= 1 then Others = Others + 1 end
                            end
                        end
                    end
                end
                Check(Name .. ": every other tier unchanged", Others == 0, Others)
                local S, SW = Core.Switches(Set)
                Check(Name .. ": locks and levels as in the game", S.disable_locked_traits == false
                    and S.force_trait_level == -1 and S.one_kill_level_up == false and #SW == 0)
            end
        end
        -- The layouts: glitched and glitchless draw Derelict Citadel's first visit from the 103 fast
        -- towers and leave every other layout to the game; default and the template fix nothing.
        if Seeds and Layouts then
            for _, Name in ipairs({ "glitched", "glitchless" }) do
                local Set = Sets[Name]
                if Set then
                    local N, W = Seeds.Normalize(Set.seeds, Layouts, function() return 1 end)
                    Check(Name .. ": seeds without warnings", N ~= nil and #W == 0, W[1])
                    Check(Name .. ": seeds on, every other layout to the game", Seeds.Enabled(Set.seeds) == true
                        and N ~= nil and N.others == "random")
                    for _, B in ipairs(Seeds.BIOMES) do
                        local First = string.rep("0", #Layouts.generators[B.generator].order)
                        local S, Src = Seeds.Pick(N, Layouts, B.generator, First)
                        if B.generator == "Citadel" then
                            Check(Name .. ": Derelict Citadel's first visit draws from the 103 fast towers", Src == "set"
                                and Seeds.Drawn(N, "Citadel", First) == 103, tostring(S) .. " " .. tostring(Src))
                        else
                            Check(Name .. ": first visit of " .. B.name .. " left to the game", S == nil and Src == "random",
                                tostring(S) .. " " .. tostring(Src))
                        end
                    end
                    local After, AfterSrc = Seeds.Pick(N, Layouts, "AlienForest", "100100000000")
                    Check(Name .. ": Overgrown Ruins after the tutorial left to the game", After == nil and AfterSrc == "random",
                        tostring(After) .. " " .. tostring(AfterSrc))
                end
            end
            for _, Name in ipairs({ "default", "template" }) do
                if Sets[Name] then Check(Name .. ": fixes no layout", Sets[Name].seeds == nil) end
            end
            if TowerLayouts then
                local Want = { TimelessTower_Phase1 = { ["10"] = 9000, ["00"] = 300 }, TimelessTower_Phase2 = { ["10"] = 6000, ["00"] = 600 },
                    TimelessTower_Phase3 = { ["10"] = 9600, ["00"] = 2400 } }
                for _, T in ipairs(Seeds.TOWER) do
                    local G = TowerLayouts.generators[T.generator]
                    local Stage = T.generator == "TimelessTower_Phase1" and "TTPersistentStage1" or "TTPersistentStage2"
                    Check("the Tower's layout table: " .. T.generator .. "'s flags", G ~= nil
                        and table.concat(G.order, ",") == Stage .. ",TT_Trailer_Run")
                    for Folder, Count in pairs(Want[T.generator]) do
                        local F = G and G.folders[Folder]
                        Check("the Tower's layout table: " .. T.generator .. "/" .. Folder, F ~= nil and F.count == Count
                            and #F.seeds == Count * 8, F and F.count)
                    end
                end
            end
            Check("the forest's flag order matches the layout table",
                table.concat(Seeds.FOREST_ORDER, ",") == table.concat(Layouts.generators.AlienForest.order, ","))
            Check("the tutorial's stages from the flags", Seeds.Stage({}) == "the tutorial"
                and Seeds.Stage({ FirstPlay = true, ChaserIntro = true }) == "after the tutorial"
                and Seeds.Stage({ FirstPlay = true, ChaserIntro = true, FirstTimeSecondPlay = true }) == nil
                and Seeds.Stage(nil) == nil)
            Check("the tutorial's story states have names", Seeds.StateName("AlienForest", "000000000000") == "the tutorial"
                and Seeds.StateName("AlienForest", "100100000000") == "after the tutorial"
                and Seeds.StateName("AlienForest", "100110011000") == nil and Seeds.StateName("Swamp", "0") == nil)
        end
    end

    -- Forced lockdowns only (R25 to R33): the room table, the setting, and the switch for each room.
    if Lockdowns then
        Check("lockdowns: a relay room is random", Lockdowns.Class("AlienForest", "AF_Mainpath_03") == "random")
        Check("lockdowns: the fixed rooms are forced", Lockdowns.Class("AlienForest", "AF_MainpathLarge_00") == "forced"
            and Lockdowns.Class("AlienForest", "AF_Flat_00") == "forced" and Lockdowns.Class("AlienForest", "AF_Well_00") == "forced")
        Check("lockdowns: a room name in another biome", Lockdowns.Class("Swamp", "AF_MainpathLarge_00") == "random")
        Check("lockdowns: the shotgun's room, the towers, the room that always locks",
            Lockdowns.Class("AlienForest", "AF_Prologue_02") == "forced" and Lockdowns.Class("Citadel", "CI_Climb_End_01") == "forced"
            and Lockdowns.Class("CrimsonDesert", "CD_Asc_Large_01") == "forced"
            and Lockdowns.Class("CrimsonDesert", "CD_Asc_Large_02") == "random")
        Check("lockdowns: the arenas, in any biome", Lockdowns.Class("IceComplex", "IC_Cave_Arena_01") == "forced"
            and Lockdowns.Class("UnderwaterRuins", "UR_Arena_00") == "forced" and Lockdowns.Class(nil, "AF_Arena_00") == "forced")
        Check("lockdowns: rooms that never lock", Lockdowns.Class("AlienForest", "AF_Reward_opened") == nil
            and Lockdowns.Class("Citadel", "AF_Mainpath_03") == nil and Lockdowns.Class("AlienForest", nil) == nil)
        Check("lockdowns: 55 random rooms", Lockdowns.Count("AlienForest") == 13 and Lockdowns.Count("CrimsonDesert") == 13
            and Lockdowns.Count("Swamp") == 15 and Lockdowns.Count("IceComplex") == 14 and Lockdowns.Count("Citadel") == 0
            and Lockdowns.Count("UnderwaterRuins") == 0)
        local Bad, Why = Lockdowns.Mode("no")
        Check("lockdowns: the setting", Lockdowns.Mode(nil) == "all" and Lockdowns.Mode(true) == "all"
            and Lockdowns.Mode(false) == "forced" and Bad == "all" and type(Why) == "string")
        Check("lockdowns: only the big rooms before Overgrown Ruins' teleporter are opened",
            Lockdowns.Open("AlienForest", "AF_MainpathLarge_00") and Lockdowns.Open("AlienForest", "AF_MainpathLarge_01")
            and not Lockdowns.Open("AlienForest", "AF_Flat_00") and not Lockdowns.Open("AlienForest", "AF_Well_00")
            and not Lockdowns.Open("AlienForest", "AF_Prologue_02") and not Lockdowns.Open("AlienForest", "AF_Arena_00")
            and not Lockdowns.Open("Swamp", "AF_MainpathLarge_00") and not Lockdowns.Open(nil, "AF_MainpathLarge_00"))
        local O1, P1, H1 = Lockdowns.Decide("forced", "forced", true, false)
        local O2, P2, H2 = Lockdowns.Decide("forced", nil, false, true)
        local O3, P3, H3 = Lockdowns.Decide("forced", "forced", false, true)
        local O4, P4, H4 = Lockdowns.Decide("forced", "random", false, true)
        local O5, P5, H5 = Lockdowns.Decide("forced", nil, false, false)
        Check("lockdowns: an opened room gets 1 at once and starts a hold", O1 == 1 and P1 == true and H1 == true)
        Check("lockdowns: the hold keeps a room of no class at 1, so the relay's enemy can't lock it",
            O2 == 1 and P2 == true and H2 == true)
        Check("lockdowns: a forced room ends the hold and locks", O3 == 0 and P3 == true and H3 == false)
        Check("lockdowns: a random room keeps the hold", O4 == 1 and P4 == true and H4 == true)
        Check("lockdowns: without a hold, a room of no class is as before", O5 == 0 and P5 == false and H5 == false
            and Lockdowns.Decide("all", "forced", true, true) == nil)
        Check("lockdowns: labels", Lockdowns.Label("AlienForest", "AF_MainpathLarge_01", "forced") == "forced, open"
            and Lockdowns.Label("AlienForest", "AF_Flat_00", "forced") == "forced"
            and Lockdowns.Label("Citadel", "CI_Climb_End_01", "forced") == "forced"
            and Lockdowns.Label("AlienForest", "AF_Mainpath_03", "random") == "random"
            and Lockdowns.Label("AlienForest", "AF_Reward_opened", nil) == nil)
        local V1, N1 = Lockdowns.Decide("forced", "random")
        local V2, N2 = Lockdowns.Decide("forced", "forced")
        local V3, N3 = Lockdowns.Decide("forced", nil)
        Check("lockdowns: the switch for each room", V1 == 1 and N1 == true and V2 == 0 and N2 == true
            and V3 == 0 and N3 == false and Lockdowns.Decide("all", "random") == nil)
        Check("lockdowns: srk_lockdowns' word", Lockdowns.Word("forced") == "forced" and Lockdowns.Word("ALL") == "all"
            and Lockdowns.Word("off") == "off" and Lockdowns.Word("random") == nil and Lockdowns.Word(nil) == nil)
        if Sets then
            for _, Name in ipairs({ "glitched", "glitchless" }) do
                if Sets[Name] then Check(Name .. ": random lockdowns off", Sets[Name].random_lockdowns == false) end
            end
            if Sets.default then Check("default: lockdowns as in the game", Sets.default.random_lockdowns == nil) end
        end
    end
    if Overlay then
        Check("overlay: the room's class with forced lockdowns", Overlay.Compose("extended",
            { roomIndex = 7, roomName = "AF_Mainpath_03", roomClass = "random" }):find("\nroom 7 AF_Mainpath_03 (random)\n", 1, true) ~= nil)
    end
    -- The set tower (0.6.0): the Tower only, with the runners' picks from their phase3 file (24 Dec 2026).
    if Sets and Sets.tower then
        local Part, PW = Core.TowerPart(Sets.tower.tower)
        Check("tower set: its Tower part", Part ~= nil and Part.enabled == true and Part.only == true and Part.start == nil
            and #PW == 0, PW[1])
        local Plan, Warnings = Resolve(Sets.tower)
        Check("tower set: no warnings", #Warnings == 0, Warnings[1])
        -- A pick: the one entry of its pool that can roll.
        local Pools = Core.ShippedPools()
        local function Only(Row, Pool, Name)
            local Hits = 0
            for i, E in ipairs(Pools[Row][Pool]) do
                if Plan[Row][Pool][i] ~= 0 then
                    if Core.NameOf(Row, E.type) ~= Name then return false end
                    Hits = Hits + 1
                end
            end
            return Hits == 1
        end
        local DREADBOUND = "BP_Player_CrystalGun_WithTraits_C"
        Check("tower set: the sidearm's picks", Only(PISTOL, "Tier1", "Homing Missile") and Only(PISTOL, "Tier2", "Piercing")
            and Only(PISTOL, "Tier3", "Shrapnel") and Only(PISTOL, "AltFire", "Voidbeam"))
        Check("tower set: Dreadbound's picks", Only(DREADBOUND, "Tier1", "Fourth Shard") and Only(DREADBOUND, "Tier2", "Expanding Shards")
            and Only(DREADBOUND, "Tier3", "Explosive Shards") and Only(DREADBOUND, "Tier4", "Damage Steal")
            and Only(DREADBOUND, "AltFire", "Shieldbreaker"))
        Check("tower set: the Spitmaw Blaster's picks", Only(SHOTGUN, "Tier1", "Slug Shot") and Only(SHOTGUN, "Tier2", "Explosive Spit")
            and Only(SHOTGUN, "AltFire", "Trackerswarm"))
        local CR, CW = Core.ConsumableRules(Sets.tower.disabled_consumables)
        Check("tower set: Quad-Swarm and Blight-Wave Disgorgers replaced", CR.swap.BP_ColCon_SuperWeapon_Minigun == "BP_ColCon_SuperWeapon_DetonatingBlast"
            and CR.swap.BP_ColCon_SuperWeapon_MissileSwarm == "BP_ColCon_SuperWeapon_OverdriveBeam" and #CW == 0, CW[1])
        local TS, TW = Core.Switches(Sets.tower)
        Check("tower set: levels by the weapon's level, nothing locked", TS.level_by_weapon == true and TS.force_trait_level == -1
            and TS.disable_locked_traits == true and TS.one_kill_level_up == false and #TW == 0, TW[1])
        -- Its fixed Tower layouts (0.9.0): phases 1 to 3 one seed for each folder, later one of each of phase 3's 48 kinds.
        if Seeds and TowerLayouts then
            local LN, LW = Seeds.TowerNormalize(Part and Part.layouts, TowerLayouts)
            Check("tower set: layouts without warnings", LN ~= nil and LN.on == true and #LW == 0, LW[1])
            local Picks = { phase1 = { ["10"] = 4183399820, ["00"] = 909153734 }, phase2 = { ["10"] = 1951375291, ["00"] = 3631335892 },
                phase3 = { ["10"] = 3907283739, ["00"] = 4049318425 } }
            for _, Key in ipairs({ "phase1", "phase2", "phase3" }) do
                for _, Folder in ipairs({ "10", "00" }) do
                    local Pool = LN and LN.lists[Key] and LN.lists[Key][Folder] or {}
                    Check("tower set: " .. Key .. "'s layout for folder " .. Folder, #Pool == 1 and Pool[1] == Picks[Key][Folder],
                        table.concat(Pool, ","))
                end
            end
            for _, Folder in ipairs({ "10", "00" }) do
                local Pool = LN and LN.lists.later and LN.lists.later[Folder] or {}
                Check("tower set: later's 48 layouts for folder " .. Folder, #Pool == 48, #Pool)
            end
        end
    end
    if Nemesis then
        -- Floor pieces with whoever listens to their end-play: one platform holder each, in no fixed order,
        -- and the boss, which is not SpeedrunKit's to remove.
        local function Arena(HolderCount, PieceCount)
            local Holders, Pieces = {}, {}
            for i = 1, HolderCount do Holders[i] = { "holder " .. i } end
            for i = 1, PieceCount do
                Pieces[i] = { boss = true }
                local Holder = Holders[PieceCount + 1 - i]
                if Holder then Pieces[i][Holder] = true end
            end
            return Holders, Pieces
        end
        local function Unbind(Holder, Piece) Piece[Holder] = nil end
        local function Listening(Holders, Pieces)
            local N = 0
            for _, Piece in ipairs(Pieces) do
                for _, Holder in ipairs(Holders) do
                    if Piece[Holder] then N = N + 1 end
                end
            end
            return N
        end
        do
            local Holders, Pieces = Arena(3, 3)
            local Problem = Nemesis.Release(Holders, Pieces, Unbind)
            Check("nemesis: no holder is left listening to a floor piece", Listening(Holders, Pieces) == 0,
                Listening(Holders, Pieces) .. " still listen")
            Check("nemesis: other listeners stay", Pieces[1].boss and Pieces[2].boss and Pieces[3].boss)
            Check("nemesis: a whole arena is no problem", Problem == nil, Problem)
        end
        do
            local Holders, Pieces = Arena(3, 3)
            local Problem = Nemesis.Release(Holders, Pieces, function(Holder, Piece)
                if Holder == Holders[1] then error("no such function", 0) end
                Unbind(Holder, Piece)
            end)
            Check("nemesis: a failing unbind is reported", Problem == "the game's unbind failed: no such function", Problem)
            Check("nemesis: a failing unbind doesn't stop the others", Listening(Holders, Pieces) == 1,
                Listening(Holders, Pieces) .. " still listen")
        end
        do
            local _, Lost = nil, Nemesis.Release((Arena(1, 3)), select(2, Arena(1, 3)), Unbind)
            Check("nemesis: lost holders are reported",
                Lost == "only 1 of 3 platform holders is left, so the platform will not split in phase 2", Lost)
            local Bare = Nemesis.Release((Arena(3, 2)), select(2, Arena(3, 2)), Unbind)
            Check("nemesis: missing floor pieces are reported", Bare == "only 2 of 3 floor pieces were found", Bare)
        end
        Check("nemesis: only the arena's own room", Nemesis.IsArena("CI_Boss_00") == true
            and Nemesis.IsArena("CI_PreBoss_00") == false and Nemesis.IsArena(nil) == false)
        Check("nemesis: srk_status without the arena", Nemesis.Now(0, 0) == "the arena is not loaded", Nemesis.Now(0, 0))
        Check("nemesis: srk_status with a whole platform", Nemesis.Now(3, 3) == "3 of 3 platform holders", Nemesis.Now(3, 3))
        Check("nemesis: srk_status with the game's bug",
            Nemesis.Now(0, 3) == "0 of 3 platform holders, so the platform will not split in phase 2", Nemesis.Now(0, 3))
    end
    if Switch then
        local S = Switch
        Check("switch: a 0 line is off", S.State("SpeedrunKit : 0\n", "SpeedrunKit") == false)
        Check("switch: a 1 line is on", S.State("SpeedrunKit : 1\n", "SpeedrunKit") == true)
        Check("switch: no line", S.State("TowerCoop : 0\n", "SpeedrunKit") == nil and S.State(nil, "SpeedrunKit") == nil)
        local Notepad = "\239\187\191SpeedrunKit:0\r\nTowerCoop : 1\r\n"
        Check("switch: spaces, CRLF and a BOM", S.State(Notepad, "SpeedrunKit") == false and S.State(Notepad, "TowerCoop") == true)
        Check("switch: a line with ; is skipped", S.State("SpeedrunKit : 0 ; testing\n", "SpeedrunKit") == nil
            and S.State("; SpeedrunKit : 0\n", "SpeedrunKit") == nil)
        Check("switch: 4 characters or fewer is skipped", S.State("AB:0\n", "AB") == nil and S.State("AB : 0\n", "AB") == false)
        Check("switch: names match exactly", S.State("speedrunkit : 0\n", "SpeedrunKit") == nil)
        Check("switch: any 1 line wins", S.State("SpeedrunKit : 0\nSpeedrunKit : 1\n", "SpeedrunKit") == true
            and S.State("SpeedrunKit : 1\nSpeedrunKit : 0\n", "SpeedrunKit") == true)
        Check("switch: an empty value is off", S.State("SpeedrunKit :\n", "SpeedrunKit") == false)
        local Folder, Name, Mods, Sep = S.FolderOf("@S:\\Returnal\\ue4ss\\Mods\\SpeedrunKit\\Scripts\\main.lua")
        Check("switch: a Windows path", Folder == "S:\\Returnal\\ue4ss\\Mods\\SpeedrunKit" and Name == "SpeedrunKit"
            and Mods == "S:\\Returnal\\ue4ss\\Mods" and Sep == "\\", Folder)
        Folder, Name, Mods, Sep = S.FolderOf("/home/x/Mods/SpeedrunKit-main/scripts/mods_switch.lua")
        Check("switch: a renamed folder", Name == "SpeedrunKit-main" and Mods == "/home/x/Mods" and Sep == "/", Name)
        Check("switch: no path", S.FolderOf("=[C]") == nil and S.FolderOf(nil) == nil)
        local T = S.Parse('SpeedrunKit = { rules = "glitched" }\nTowerCoop = { tether_off = false }\n')
        Check("switch: settings as lines", T and T.SpeedrunKit.rules == "glitched" and T.TowerCoop.tether_off == false)
        T = S.Parse('return { SpeedrunKit = { rules = "tower" } }')
        Check("switch: settings as a returned table", T and T.SpeedrunKit.rules == "tower")
        local B = S.Parse('\239\187\191SpeedrunKit = { rules = "glitched" }')
        Check("switch: settings with a BOM", B ~= nil and B.SpeedrunKit.rules == "glitched")
        local Bad, Err = S.Parse("SpeedrunKit = {")
        Check("switch: a syntax error", Bad == nil and type(Err) == "string")
        Bad, Err = S.Parse("local T = type(1)")
        Check("switch: the file can't call anything", Bad == nil and type(Err) == "string")
        local Shipped = { rules = "default", overlay = { key = "F6", size = 12 }, list = { 1, 2, 3 } }
        local M = S.Merge(Shipped, { rules = "glitched", overlay = { key = "F7" }, list = { 4 } })
        Check("switch: a key replaces the shipped value", M.rules == "glitched")
        Check("switch: tables merge key by key", M.overlay.key == "F7" and M.overlay.size == 12)
        Check("switch: a list replaces the shipped list", #M.list == 1 and M.list[1] == 4)
        Check("switch: the shipped table is unchanged", Shipped.rules == "default" and Shipped.overlay.key == "F6" and #Shipped.list == 3)
        local C = S.Merge(Shipped, nil)
        Check("switch: no section copies the shipped settings", C ~= Shipped and C.overlay ~= Shipped.overlay and C.overlay.size == 12)
        local L = S.Merge({ { "a", 1 }, { "b", 2 } }, { { "c", 3 } })
        Check("switch: a list section replaces a list file", #L == 1 and L[1][1] == "c")
        local Loop = {} Loop.self = Loop
        local A, AW = S.Apply({ rules = "default" }, Loop, "SpeedrunKit")
        Check("switch: a section that refers to itself gives the shipped settings and a warning", A.rules == "default" and #AW == 1, AW[1])
        A, AW = S.Apply({ rules = "default" }, { "glitched" }, "SpeedrunKit")
        Check("switch: a list section for named settings is ignored with a warning", A.rules == "default" and A[1] == nil and #AW == 1, AW[1])
        A, AW = S.Apply({ rules = "default" }, 5, "SpeedrunKit")
        Check("switch: a section that isn't a table gives a warning", A.rules == "default" and #AW == 1, AW[1])
        A, AW = S.Apply({ { "a", 1 } }, { { "b", 2 } }, "CrossoverTweaks")
        Check("switch: a list section for list settings replaces them", A[1][1] == "b" and #AW == 0)
        A, AW = S.Apply({ rules = "default" }, { rules = "glitched" }, "SpeedrunKit")
        Check("switch: a section merges with no warning", A.rules == "glitched" and #AW == 0)
    end
    if ModsCore then
        local C = ModsCore
        Check("core: no challenge only when both answers say no", C.ScoredFrom(false, false, false) == false)
        Check("core: either answer saying yes is a challenge", C.ScoredFrom(true, false, false) and C.ScoredFrom(false, true, false))
        Check("core: an unreadable answer counts as a challenge", C.ScoredFrom(nil, false, false) and C.ScoredFrom(false, nil, false) and C.ScoredFrom(nil, nil, false))
        Check("core: a challenge started this session counts", C.ScoredFrom(false, false, true) == true)
        local Calls = {}
        local function Rec(Name) return function(...) Calls[#Calls + 1] = { Name, ... } return #Calls, #Calls + 1000 end end
        local function Count(Name) local N = 0 for _, Call in ipairs(Calls) do if Call[1] == Name then N = N + 1 end end return N end
        -- The last call of that name and its place I in Calls; a Rec call at place I returned I and I + 1000.
        local function Last(Name) for I = #Calls, 1, -1 do if Calls[I][1] == Name then return Calls[I], I end end return nil, nil end
        local Env = { RegisterHook = Rec("RegisterHook"), UnregisterHook = Rec("UnregisterHook"), NotifyOnNewObject = Rec("NotifyOnNewObject"),
            RegisterKeyBind = Rec("RegisterKeyBind"), RegisterConsoleCommandHandler = Rec("RegisterConsoleCommandHandler"),
            ExecuteInGameThreadWithDelay = Rec("Delay"), ExecuteWithDelay = Rec("Delay"), ExecuteInGameThread = function(F) F() end,
            print = function() end }
        local M = C.Mod("Test", "1.0", { env = Env })
        local FRan = 0
        local F = M.Feature("f", false):Hook("/Script/A.B:C", function() FRan = FRan + 1 end):Watch("Thing_C", function() end)
        Check("core: a feature that is off registers nothing", Count("RegisterHook") == 0 and Count("NotifyOnNewObject") == 0 and M.Counts().hooks == 0)
        F:Set(true)
        Check("core: turning it on registers its hook and watcher", Count("RegisterHook") == 1 and Count("NotifyOnNewObject") == 1 and M.Counts().hooks == 1)
        local HookCall, HookAt = Last("RegisterHook")
        F:Set(false)
        local Unhook = Last("UnregisterHook")
        Check("core: turning it off removes the hook", Count("UnregisterHook") == 1 and M.Counts().hooks == 0 and M.Counts().watchers == 1
            and HookCall ~= nil and Unhook ~= nil and Unhook[2] == "/Script/A.B:C" and Unhook[3] == HookAt and Unhook[4] == HookAt + 1000)
        F:Set(true)
        Check("core: on, off and on again", Count("RegisterHook") == 2 and Count("NotifyOnNewObject") == 1 and M.Counts().hooks == 1)
        do
            -- The first registration's wrapper, after the hook was removed and registered again, belongs to a
            -- registration that is gone: it runs nothing, while the live one runs the mod's function.
            local Again = Last("RegisterHook")
            local OldOk = HookCall ~= nil and pcall(HookCall[3])
            local OldRan = FRan
            local NewOk = Again ~= nil and Again ~= HookCall and pcall(Again[3])
            Check("core: an earlier registration's wrapper runs nothing once the hook is registered again",
                OldOk and OldRan == 0 and NewOk and FRan == 1)
        end
        local Ran = 0
        local Env2 = { RegisterHook = Rec("RegisterHook2"), print = function() end }
        local M2 = C.Mod("Test2", "1.0", { env = Env2 })
        local F2 = M2.Feature("g", true):Hook("/Script/A.B:D", function() Ran = Ran + 1 end)
        F2:Set(true)
        local Hook2 = Last("RegisterHook2")
        local Pre = Hook2 and Hook2[3]
        local OnOk = Pre ~= nil and pcall(Pre)
        Check("core: while on, a hook's wrapper calls the mod's function", OnOk and Ran == 1 and Count("RegisterHook2") == 1)
        F2:Set(false)
        local OffOk = Pre ~= nil and pcall(Pre)
        Check("core: without UnregisterHook a hook stays and does nothing while off", OffOk and Ran == 1 and M2.Counts().hooks == 1)
        M.Command("test_cmd", function() error("boom") end)
        local Handler = nil
        for _, Call in ipairs(Calls) do if Call[1] == "RegisterConsoleCommandHandler" then Handler = Call[3] end end
        local Ok, Returned = pcall(Handler, "test_cmd", {}, nil)
        Check("core: a failing command is caught", Ok and Returned == true and M.Counts().commands == 1)
        local Late = false
        local M3 = C.Mod("Test3", "1.0", { env = { ExecuteInGameThreadWithDelay = function(_, Fn) Fn() end, print = function() end } })
        local Ok2 = pcall(M3.Later, 0, function() Late = true error("late") end)
        Check("core: a failing delayed function is caught", Ok2 and Late)
        local Ticks = 0
        local T = M.Feature("t", false):Each(100, function() Ticks = Ticks + 1 end)
        T:Set(true)
        local Delays = Count("Delay")
        local Delay = Last("Delay")
        local TickOk = Delay ~= nil and Delay[2] == 100 and pcall(Delay[3])
        Check("core: a timer runs only while its feature is on", M.Counts().timers == 1 and TickOk and Ticks == 1 and Count("Delay") == Delays + 1)
        T:Set(false)
        local Pending = Last("Delay")
        local PendingOk = Pending ~= nil and pcall(Pending[3])
        Check("core: and stops when it turns off", M.Counts().timers == 0 and PendingOk and Ticks == 1 and Count("Delay") == Delays + 1)
        local Quiet = function() end
        Check("core: no statics, manager or player is a challenge",
            C.Mod("T4", "1", { env = { print = Quiet, RegisterHook = function() return 1, 1001 end } }).Scored() == true)
        -- Both answers no, from test objects that env.Valid accepts, unless Mode or Active answers instead. T5 to T8
        -- don't declare changesGame, so their latch is only what M.Scored registers.
        local World = {}
        local function Answers(RegisterHook, Mode, Active)
            local Statics = { IsChallengeMode = Mode or function() return false end }
            local Manager = { IsChallengeModeActive = Active or function() return false end }
            return { print = Quiet, Valid = function(O) return type(O) == "table" end, RegisterHook = RegisterHook,
                StaticFindObject = function() return Statics end, FindFirstOf = function() return Manager end }
        end
        local function Hooked() return 1, 1001 end
        local function Unreadable() error("unreadable") end
        Check("core: both answers no, with the latch in, is no challenge",
            C.Mod("T5", "1", { env = Answers(Hooked) }).Scored(World) == false)
        Check("core: both answers no without the latch is a challenge",
            C.Mod("T6", "1", { env = Answers(function() error("no hook") end) }).Scored(World) == true)
        Check("core: the statics' answer alone unreadable is a challenge",
            C.Mod("T7", "1", { env = Answers(Hooked, Unreadable) }).Scored(World) == true)
        Check("core: the manager's answer alone unreadable is a challenge",
            C.Mod("T8", "1", { env = Answers(Hooked, nil, Unreadable) }).Scored(World) == true)
        -- A RegisterHook that fails its first Fails calls on the latch's function, as before the game's classes
        -- exist, and records the others in Calls, as Rec does; and the last call of a name on a path.
        local LATCH, RESTART = "/Script/Returnal.SocialChallengeManager:StartChallenge", "/Script/Engine.PlayerController:ClientRestart"
        local function Flaky(Name, Fails)
            local Record = Rec(Name)
            return function(Path, ...)
                if Path == LATCH and Fails > 0 then
                    Fails = Fails - 1
                    error("no such function yet")
                end
                return Record(Path, ...)
            end
        end
        local function LastOn(Name, Path) for I = #Calls, 1, -1 do if Calls[I][1] == Name and Calls[I][2] == Path then return Calls[I] end end return nil end
        do
            -- The latch fails at load and is registered at the game's first tick; nothing is missing then, so no
            -- ClientRestart retry is registered, and Scored answers from the game's two answers.
            local Tick = nil
            local E = Answers(Flaky("RegisterHook9", 1))
            E.ExecuteInGameThread = function(Fn) Tick = Fn end
            local M9 = C.Mod("T9", "1", { changesGame = true, env = E })
            local AtLoad = M9.Counts().hooks
            local Ticked = Tick ~= nil and pcall(Tick)
            Check("core: a latch that fails at load is registered at the first tick, and Scored then answers from the game",
                AtLoad == 0 and Ticked and M9.Counts().hooks == 1 and LastOn("RegisterHook9", RESTART) == nil
                and M9.Scored(World) == false and Count("RegisterHook9") == 1)
        end
        do
            -- The latch fails at load and at the first tick: the core hooks ClientRestart, a restart registers the
            -- latch, and the ClientRestart hook is removed a tick after its own callback has returned.
            local Tick = nil
            local E = Answers(Flaky("RegisterHook10", 2))
            E.ExecuteInGameThread = function(Fn) Tick = Fn end
            E.UnregisterHook = Rec("UnregisterHook10")
            E.ExecuteInGameThreadWithDelay = Rec("Delay10")
            local M10 = C.Mod("T10", "1", { changesGame = true, env = E })
            if Tick then pcall(Tick) end
            local Retry = LastOn("RegisterHook10", RESTART)
            local Before = M10.Counts().hooks
            local Restarted = Retry ~= nil and pcall(Retry[3])
            local During = Count("UnregisterHook10")
            local Later = Last("Delay10")
            local Released = Later ~= nil and Later[2] == 0 and pcall(Later[3])
            local Unhooked = Last("UnregisterHook10")
            Check("core: a latch still out after the first tick is registered at a restart, and the restart hook then removed",
                Retry ~= nil and Before == 0 and Restarted and M10.Counts().hooks == 1 and During == 0 and Released
                and Count("UnregisterHook10") == 1 and Unhooked[2] == RESTART and M10.Scored(World) == false)
        end
        do
            -- A feature turned off in its own hook: UnregisterHook waits until the hook has returned, and comes a
            -- tick later.
            local Own = M.Feature("own", true)
            Own:Hook("/Script/A.B:E", function() Own:Set(false) end)
            local Registered = Last("RegisterHook")
            local Unhooks = Count("UnregisterHook")
            local Called = Registered ~= nil and Registered[2] == "/Script/A.B:E" and pcall(Registered[3])
            local Inside = Count("UnregisterHook") - Unhooks
            local Later = Last("Delay")
            local Released = Later ~= nil and Later[2] == 0 and pcall(Later[3])
            local Unhooked = Last("UnregisterHook")
            Check("core: a feature turned off in its own hook loses the hook a tick after the hook returns",
                Called and not Own.on and Inside == 0 and Released and Count("UnregisterHook") == Unhooks + 1
                and Unhooked[2] == "/Script/A.B:E" and M.Counts().hooks == 1)
        end
        do
            -- A key with a modifier is registered with UE4SS's ModifierKey value; one without, with none.
            local MK = C.Mod("T11", "1", { env = { Key = { F8 = 119 }, ModifierKey = { SHIFT = 16 },
                RegisterKeyBind = Rec("RegisterKeyBind11"), print = Quiet } })
            MK.Key("F8", function() end)
            local Plain = Last("RegisterKeyBind11")
            MK.Key("F8", function() end, { "SHIFT" })
            local Shifted = Last("RegisterKeyBind11")
            Check("core: a key's modifiers are registered with it, and a key without any has none",
                Plain ~= nil and Plain[2] == 119 and type(Plain[3]) == "function" and Plain[4] == nil
                and Shifted ~= Plain and Shifted[2] == 119 and type(Shifted[3]) == "table" and #Shifted[3] == 1
                and Shifted[3][1] == 16 and type(Shifted[4]) == "function" and MK.Counts().keys == 2)
        end
    end
    return Passed, Failed
end
