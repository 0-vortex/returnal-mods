-- SpeedrunKit rules set "glitchless", for the glitchless categories (the user, 23 Dec 2026).
-- Everything not named here rolls as in the shipped game.
return {
    -- Locked traits come as in the shipped game: a trait your profile hasn't unlocked comes only as the
    -- weapon's one locked trait (the runners, 23 Dec 2026). true would let any trait of a tier roll
    -- unlocked, so the picks below would appear on a fresh save too (RE-064, RE-077).
    disable_locked_traits = false,

    -- Trait levels are the game's own: drawn up to what your profile has unlocked and the weapon level
    -- allows (the runners, 23 Dec 2026). 1 to 3 would give every trait and alt-fire that level, through
    -- the game's own switch (RE-068); srk_level 1|2|3 does that while you test.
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
            tier2 = "Explosive Spit",           -- not: Rapid Spitter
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

    -- The layouts of biomes 1 to 6 (SpeedrunKit 0.2.0): one seed per biome, for its first visit in a
    -- run. For Overgrown Ruins that is the cycle after the tutorial (story state 100100000000): every run
    -- restarts the cycle at the tutorial's first brute, so the tutorial is left to the layout table's
    -- default (the user, 23 Dec 2026). Every other story state, such as the cycle after a death, gets the
    -- layout table's default for that state; others = "random" leaves those to the game instead. The
    -- picks are the shortest route to the boss of their state, through every stop its door needs (the
    -- user): Echoing Ruins' two key altars, Fractured Wastes' three keys and then its door, Abyssal Scar's
    -- Delphic Visor, its key and the key's altar. Lockdowns count too: each expected lockdown on the route
    -- weighs 250 m (about 30 s; RE-134 to RE-137 and the runners). For Overgrown Ruins the route is the whole way to the boss:
    -- AF_Altar_00 before the xeno device at AF_Reward_opened, the item at AF_Reward_Sacrifice, the
    -- sword at AF_ExitDesert_00, then AF_Altar_BossKey_01 and the boss, teleporting instead of walking
    -- back (a teleport weighed as 60 m, 5 to 10 s); and AF_Flat_00, a lockdown room, is not on it.
    -- Room dressing, enemies and loot stay random. The editor's Layout section lists every seed.
    seeds = {
        -- Off as shipped (the runners, 23 Dec 2026): the game picks every layout. true fixes biomes 1 to 6
        -- with the seeds below.
        enabled = false,
        ["Overgrown Ruins"]  = 3273257192, -- after the tutorial: 4,167 m walked and 2 teleports, every stop
        ["Crimson Wastes"]   = 1061790627, -- 2,237 m, 1.1 expected lockdowns
        ["Derelict Citadel"] = 3397508375, -- the fast central tower (hooks on Floor_05); same route as 1890367152
        ["Echoing Ruins"]    = 2570108076, -- both key altars, then the red door: 2,631 m walked, 2 teleports, 1 lockdown expected
        ["Fractured Wastes"] = 2261624291, -- the three keys, then the door: 3,513 m walked, 3 teleports, 4.5 lockdowns expected
        ["Abyssal Scar"]     = 2947551009, -- the Delphic Visor, the key, its altar, the boss: 7,073 m
        others = "default",
    },
}
