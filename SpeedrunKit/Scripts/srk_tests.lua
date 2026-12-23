-- Tests for srk_core.lua. They use no UE4SS call.
--   In game:   srk_selftest (in the console)
--   Elsewhere: from the SpeedrunKit folder, with any Lua 5.4:
--     lua -e 'package.path="Scripts/?.lua;"..package.path; local S={}; for _,n in ipairs({"default","glitched","glitchless","template"}) do S[n]=dofile("rules/"..n..".lua") end; local p,f=require("srk_tests")(require("srk_core"), print, S); print(p.." passed, "..f.." failed"); os.exit(f==0 and 0 or 1)'
--
-- Returns function(Core, Print, Sets) -> passed, failed. Sets, when given, holds the tables the shipped
-- rules sets return, by name (default, glitched, glitchless, template); their tests run only then.

return function(Core, Print, Sets)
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
        Check("switch defaults", S.disable_locked_traits == false and S.force_trait_level == -1 and S.one_kill_level_up == false)
        Check("switch defaults: no warnings", #W == 0, W[1])
        S, W = Core.Switches({ disable_locked_traits = true, trait_level = 2, one_kill_level_up = true })
        Check("switch values", S.disable_locked_traits == true and S.force_trait_level == 2 and S.one_kill_level_up == true)
        S, W = Core.Switches({ trait_level = 7, disable_locked_traits = "yes" })
        Check("bad level falls back to -1", S.force_trait_level == -1)
        Check("bad switches warn", AnyWarning(W, "trait_level") and AnyWarning(W, "disable_locked_traits"), table.concat(W, " | "))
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

    -- srk_spawn's weapon names and pickup classes.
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
                    -- The Spitmaw Blaster's own rule: Horizontal Barrage, even though the others may not roll it.
                    local WantAlt = W.row == SHOTGUN and "0,0,0,0,0,0,0,0,0,1,0" or ALT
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
                Check(Name .. ": no locked traits, the game's levels", S.disable_locked_traits == true
                    and S.force_trait_level == -1 and S.one_kill_level_up == false and #SW == 0)
            end
        end
    end

    return Passed, Failed
end
