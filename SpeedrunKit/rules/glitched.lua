-- SpeedrunKit rules set "glitched", for the glitched categories (the user, 23 Dec 2026).
-- Everything not named here rolls as in the shipped game.
return {
    -- Locked traits come as in the shipped game: a trait your profile hasn't unlocked comes only as the
    -- weapon's one locked trait (the runners, 23 Dec 2026). true would let any trait of a tier roll
    -- unlocked, so the picks below would appear on a fresh save too (RE-064, RE-077).
    disable_locked_traits = false,

    -- Trait levels are the game's own: drawn up to what your profile has unlocked and the weapon level
    -- allows (the runners, 23 Dec 2026). 1 to 3 would give every trait and alt-fire that level, through
    -- the game's own switch (RE-068).
    trait_level = -1,

    -- Only the lockdowns that come every time close the doors (the user and the runners, 24 Dec 2026):
    -- Overgrown Ruins' shotgun room and healer obelisk rooms, Crimson Wastes' CD_Asc_Large_01, Derelict
    -- Citadel's towers and the arenas. Overgrown Ruins' big rooms before the teleporter to the boss keep
    -- their doors open too, since their lock was not the same each time (the user and the runners, 24
    -- Dec 2026). A room whose lockdown comes from its enemy draw keeps its doors open; its enemies still
    -- come. true, or left out, keeps every lockdown as in the game.
    random_lockdowns = false,

    -- These alt-fires never roll, on any weapon. On a profile that has never entered another biome,
    -- Blast Shell is then the only alt-fire; each biome's first visit adds its own for good (RE-077).
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    -- Tier 1 of every weapon is its best trait (the user's picks, 23 Dec 2026), so it never rolls by chance.
    weapons = {
        ["Modified Sidearm SD-M8"] = {
            tier1 = "Snubnose Barrel",          -- not: Homing Missile, Ricochet
        },
        ["Spitmaw Blaster"] = {
            tier1 = "Slug Shot",                -- not: Narrow Maw, Wide Maw
            tier2 = "Rapid Spitter",            -- not: Explosive Spit
            -- The speedrunner's first shotgun (23 Dec 2026). Every Spitmaw Blaster gets it: a weapon
            -- rolls when its pickup appears, so "the first one" can't be told apart. This weapon's own
            -- rule wins over disabled_altfires above.
            altfire = "Trackerswarm",           -- the runners' pick (23 Dec 2026)
        },
        ["Rotgland Lobber"] = {
            tier1 = "Trailing Rot",             -- not: Bouncing Rot, Durable Rot
        },
        ["Tachyomatic Carbine"] = {
            tier1 = "Critical Hit",             -- not: Hardened, Armor Piercing
        },
        ["Hollowseeker"] = {
            tier1 = "Waves",                    -- not: Phasing Rounds, Retarget
        },
        ["Pyroshell Caster"] = {
            tier1 = "Secondary Explosion",      -- not: Streamlined Chamber, Bouncy Projectiles
        },
        ["Electropylon Driver"] = {
            tier1 = "Silphium Extractor",       -- not: Obolite Extractor, Pylon Web
            altfire = "Tendrilpod",             -- the runners' pick (23 Dec 2026); wins over disabled_altfires
        },
        ["Thermogenic Launcher"] = {
            tier1 = "Critical Rockets",         -- not: Obolite Magnet, Easy to Use
        },
        ["Coilspine Shredder"] = {
            tier1 = "Shattering Discs",         -- not: Adrenaline Discs, Alt-Fire Cooling
        },
        ["Dreadbound"] = {
            tier1 = "Fourth Shard",             -- not: Obolite Magnet, Staggering
        },
    },

    -- The layouts. A biome takes one seed or a list of seeds. When a list gives one story state several
    -- seeds, SpeedrunKit draws one of them at random each time it reads the rules (at start-up, with
    -- srk_apply or srk_use), and that one is the layout until the next read; the log and srk_status say
    -- which. Seeds of other story states in the list go to theirs. Room dressing, enemies and loot stay
    -- random. The editor's Layout section and the layout viewer list every seed.
    --
    -- Derelict Citadel's first visit draws from the 103 layouts whose central tower is the fast one,
    -- with six grapple hooks and a floater on its lower floor, CI_CentralTower_Floor_05 (the runners, 24
    -- Dec 2026; the layout viewer's Tower column). Every other biome and story state is left to the game
    -- (others = "random").
    --
    -- The single picks of SpeedrunKit 0.2.0 are kept below to switch back on: the shortest route to the
    -- boss of their state, through every stop its door needs (the user): Echoing Ruins' two key altars,
    -- Fractured Wastes' three keys and then its door, Abyssal Scar's Delphic Visor, its key and the key's
    -- altar. Lockdowns count too: each expected lockdown on the route weighs 250 m (about 30 s; RE-134 to
    -- RE-137 and the runners). For Overgrown Ruins it is the cycle after the tutorial (story state
    -- 100100000000), the whole way to the boss: AF_Altar_00 before the xeno device at AF_Reward_opened,
    -- the item at AF_Reward_Sacrifice, the sword at AF_ExitDesert_00, then AF_Altar_BossKey_01 and the
    -- boss, teleporting instead of walking back (a teleport weighed as 60 m, 5 to 10 s); AF_Flat_00, a
    -- lockdown room, is not on it. With others = "default", every other story state gets the layout
    -- table's default for that state.
    seeds = {
        -- true: the seeds below apply; false keeps them here and leaves every layout to the game.
        enabled = true,
        ["Derelict Citadel"] = { -- the fast central tower; one is drawn at each read of the rules
            13089526, 56406143, 103694459, 107925861, 165300214, 184210106,
            272740897, 321139748, 392940879, 411138350, 412273575, 457677329,
            527968271, 608273147, 640892127, 700559823, 700714906, 756356043,
            787239034, 929423210, 973341336, 976017942, 1027960162, 1126883239,
            1139245447, 1166200110, 1217377491, 1281849698, 1285949161, 1332741892,
            1340255965, 1548776800, 1589549111, 1592508117, 1600425190, 1631930183,
            1672879850, 1758476871, 1824260009, 1826248269, 1845299137, 1876927809,
            1908101649, 1935433847, 1943444332, 1954534527, 1963470711, 1973752148,
            1975527541, 2193382656, 2194963896, 2304342458, 2389095599, 2393274565,
            2401055745, 2524643694, 2645023859, 2646723303, 2701840406, 2754668938,
            2756280914, 2757671348, 2776788798, 2795830557, 2829003358, 2851444221,
            2878694487, 2894665752, 2905229367, 2981954890, 3064581390, 3111498178,
            3129071930, 3159864830, 3164451466, 3173885075, 3176051945, 3241410586,
            3244349371, 3251648767, 3253947694, 3305044563, 3396444956, 3397508375,
            3436005313, 3476263568, 3489915361, 3500008848, 3510102017, 3720394300,
            3727440764, 3856522740, 3925005376, 3939126999, 3947276490, 4026189478,
            4096890668, 4105049108, 4121723271, 4152078233, 4159134678, 4251440850,
            4274285586,
        },
        -- ["Overgrown Ruins"]  = 3273257192, -- after the tutorial: 4,167 m walked and 2 teleports, every stop
        -- ["Crimson Wastes"]   = 1061790627, -- 2,237 m, 1.1 expected lockdowns
        -- ["Derelict Citadel"] = 3397508375, -- the fast central tower (hooks on Floor_05); same route as 1890367152
        -- ["Echoing Ruins"]    = 2570108076, -- both key altars, then the red door: 2,631 m walked, 2 teleports, 1 lockdown expected
        -- ["Fractured Wastes"] = 2261624291, -- the three keys, then the door: 3,513 m walked, 3 teleports, 4.5 lockdowns expected
        -- ["Abyssal Scar"]     = 2947551009, -- the Delphic Visor, the key, its altar, the boss: 7,073 m
        others = "random",
    },

    -- Room versions: the rooms whose version the game draws as they first load, by the letters the layout
    -- viewer gives. Echoing Ruins' boss tower, the room before Hyperion, loads version H only, the runners'
    -- pick (the user, 25 Dec 2026); a list would let the game draw one of several.
    rooms = {
        SW_Boss_Tower_05 = "H",
    },
}
