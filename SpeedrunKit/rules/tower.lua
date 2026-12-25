-- SpeedrunKit rules set "tower": the Tower of Sisyphus, offline only, with the runners' picks, their two
-- Disgorgers, speedrun.com's trait levels and fixed layouts (SpeedrunKit 0.9.0, 25 Dec 2026).
--
-- To use it: srk_use tower in the console, or rules = "tower" in settings.lua. To make your own, copy this
-- file to another name in this folder, for example mytower.lua, and type srk_use mytower.
--
-- While the game says it is offline:
--   - the Tower's door hands out the Modified Sidearm SD-M8, as in the game (the runners' choice). A
--     weapon's in-game name in start_weapon hands out that gun instead, at every restart inside the
--     Tower too. The gun the door hands out comes with its alt-fire only (its weapon's altfire below);
--     the tier picks show on weapons that drop;
--   - every weapon in the Tower rolls with the trait levels and the picks below;
--   - the Disgorgers are only Absolution and Dire-Beam (disabled_consumables below);
--   - phases 1 to 3 have fixed layouts, and every later phase one of 48 (tower.layouts below);
--   - the main game is left to the game.
-- Online, the Tower is left to the game. Keep Steam offline until a run is over: the game sends a Tower
-- score when the run ends.
return {
    tower = {
        enabled = true,
        only = true,                            -- true: the main game is left to the game
        start_weapon = "",                      -- "" keeps the sidearm; or a weapon's in-game name, as below

        -- Fixed layouts (0.9.0). Each section of the climb gets a seed of its phase's list below, for the
        -- folder your profile loads: 10 once the SuperWeapon room's orb was shot (for phase 2 and up, its
        -- second orb), 00 before; a completed profile loads 10. A list names seeds of both folders, and a
        -- seed of another phase or folder is never forced. A list of several seeds hands out each once
        -- before any comes again. Room dressing, enemies and loot stay random. The seeds and the counts
        -- below are the Tower layout viewer's, of the climb's rooms; the log and srk_status say which seed
        -- each section got.
        layouts = {
            -- true: the seeds below apply; false keeps them here and leaves the Tower's layouts to the game.
            enabled = true,

            -- Phases 1 to 3: the most rewards on the climb (Silphium, resin, calibrators, consumables and
            -- chests count 1 each, a pickup of Obolites 1/4; ties: the shorter climb), with the Elite
            -- midpoint, the one sign of an elite a layout has: the Tower rolls its enemies in play. A
            -- layout's kind is its templates; each kind's best is listed under its phase, to put in instead.
            --
            -- Phase 1: 3 kinds, by the midpoint room. Picked:
            --   10: 4183399820, Elite, route 1,934 m (12: 2 Silphium, 1 resin, 2 calibrators, 5 chests, 8 Obolites);
            --   00: 909153734, Elite, route 1,920 m (12: 2 Silphium, 1 resin, 2 calibrators, 5 chests, 8 Obolites).
            -- Each kind's best, folder 10 / 00 (rewards):
            --   Elite: 4183399820 / 909153734 (12 / 12)
            --   Arena: 2017688590 / 1650278638 (12 / 12)
            --   Pylons: 3650756708 / 843818743 (12 / 12)
            phase1 = { 4183399820, 909153734 },

            -- Phase 2: 3 kinds, by the midpoint room. Picked:
            --   10: 1951375291, Elite, route 5,107 m (20.5: 2 Silphium, 1 resin, 6 calibrators, 8 chests, 14
            --       Obolites);
            --   00: 3631335892, Elite, route 6,079 m (19.5: 1 Silphium, 1 resin, 6 calibrators, 8 chests, 14
            --       Obolites).
            -- Each kind's best, folder 10 / 00 (rewards):
            --   Elite: 1951375291 / 3631335892 (20.5 / 19.5)
            --   Arena: 4260400751 / 2873146597 (20.5 / 19.5)
            --   Pylons: 482149687 / 1282415547 (20.5 / 19.5)
            phase2 = { 1951375291, 3631335892 },

            -- Phase 3: 48 kinds, by the variety, the midpoint and the starter room. Picked:
            --   10: 3907283739, Normal, Elite, Pacebreaker, route 5,968 m (27.25: 2 Silphium, 1 resin, 9
            --       calibrators, 10 chests, 21 Obolites);
            --   00: 4049318425, Health Dominant, Elite, Pacebreaker, route 6,172 m (28.25: 3 Silphium, 1 resin, 9
            --       calibrators, 10 chests, 21 Obolites).
            -- Each kind's best, folder 10 / 00 (rewards):
            --   AB Dominant, Elite, Combat: 3375325093 / 248525450 (19.5 / 19.5)
            --   AB Dominant, Elite, Pacebreaker: 2222370671 / 480300450 (24 / 26.25)
            --   AB Dominant, Elite, RewardAB: 3751803009 / 1768080633 (19.5 / 19.5)
            --   AB Dominant, Elite, RoomAB: 2879105118 / 2159825864 (19.5 / 19.5)
            --   Growth Dominant, Elite, Combat: 3939315962 / 2141044351 (19.5 / 19.5)
            --   Growth Dominant, Elite, Pacebreaker: 988323323 / 3807340452 (26.25 / 26.25)
            --   Growth Dominant, Elite, RewardAB: 788581174 / 809532441 (19.5 / 18.75)
            --   Growth Dominant, Elite, RoomAB: 2291884436 / 2851260975 (19.5 / 19.5)
            --   Health Dominant, Elite, Combat: 48773906 / 3302107470 (22.5 / 21.5)
            --   Health Dominant, Elite, Pacebreaker: 2233791169 / 4049318425 (27 / 28.25)
            --   Health Dominant, Elite, RewardAB: 1291179640 / 250641773 (22.5 / 21.5)
            --   Health Dominant, Elite, RoomAB: 2413672855 / 3253843807 (22.5 / 21.5)
            --   Normal, Elite, Combat: 4095653961 / 3016919237 (20.5 / 18.75)
            --   Normal, Elite, Pacebreaker: 3907283739 / 4070488914 (27.25 / 26.25)
            --   Normal, Elite, RewardAB: 3933339120 / 3744951102 (20.5 / 19.5)
            --   Normal, Elite, RoomAB: 4117682203 / 2706506837 (20.5 / 18.75)
            --   AB Dominant, Arena, Combat: 2119963863 / 624116990 (19.5 / 17)
            --   AB Dominant, Arena, Pacebreaker: 2323614679 / 306236513 (26.25 / 24)
            --   AB Dominant, Arena, RewardAB: 1856251440 / 3816476019 (19.5 / 18.75)
            --   AB Dominant, Arena, RoomAB: 959777164 / 3322272787 (19.5 / 19.5)
            --   AB Dominant, Pylons, Combat: 2905024853 / 3998350624 (19.5 / 19.5)
            --   AB Dominant, Pylons, Pacebreaker: 1022319808 / 267295873 (26.25 / 23.25)
            --   AB Dominant, Pylons, RewardAB: 599184252 / 3497887000 (19.5 / 18.75)
            --   AB Dominant, Pylons, RoomAB: 3151998302 / 2749466539 (19.5 / 19.5)
            --   Growth Dominant, Arena, Combat: 957211154 / 1720636260 (19.5 / 19.5)
            --   Growth Dominant, Arena, Pacebreaker: 1286901082 / 3804419257 (26.25 / 24.5)
            --   Growth Dominant, Arena, RewardAB: 3556802430 / 654802558 (19.5 / 19.5)
            --   Growth Dominant, Arena, RoomAB: 170962878 / 3358855722 (19.5 / 19.5)
            --   Growth Dominant, Pylons, Combat: 2827987706 / 677064919 (19.5 / 19.5)
            --   Growth Dominant, Pylons, Pacebreaker: 3387945779 / 750610042 (26.25 / 24)
            --   Growth Dominant, Pylons, RewardAB: 2069106298 / 2627509527 (19.5 / 18.75)
            --   Growth Dominant, Pylons, RoomAB: 3324136781 / 269807944 (19.5 / 19.5)
            --   Health Dominant, Arena, Combat: 826361516 / 3250474101 (22.5 / 20.25)
            --   Health Dominant, Arena, Pacebreaker: 2036162942 / 1367017477 (29.25 / 28.25)
            --   Health Dominant, Arena, RewardAB: 3888961121 / 3773226378 (22.5 / 21.5)
            --   Health Dominant, Arena, RoomAB: 3100504935 / 3821451236 (22.5 / 21.5)
            --   Health Dominant, Pylons, Combat: 3019136892 / 3004046396 (22.5 / 21.5)
            --   Health Dominant, Pylons, Pacebreaker: 2998876421 / 1580114281 (29.25 / 28.25)
            --   Health Dominant, Pylons, RewardAB: 3703152763 / 4227655886 (22.5 / 20.75)
            --   Health Dominant, Pylons, RoomAB: 4127494005 / 2738810777 (22.5 / 21.5)
            --   Normal, Arena, Combat: 2129021477 / 2267613027 (20.5 / 19.5)
            --   Normal, Arena, Pacebreaker: 2027722774 / 3718743699 (27.25 / 24)
            --   Normal, Arena, RewardAB: 793280300 / 1088262418 (20.5 / 19.5)
            --   Normal, Arena, RoomAB: 2774194136 / 447212333 (20.5 / 18.75)
            --   Normal, Pylons, Combat: 3773933135 / 682488241 (20.5 / 19.5)
            --   Normal, Pylons, Pacebreaker: 3183319413 / 3548462016 (27.25 / 24)
            --   Normal, Pylons, RewardAB: 1394322433 / 1078422689 (20.5 / 18.75)
            --   Normal, Pylons, RoomAB: 3775605709 / 1031550343 (20.5 / 19.5)
            phase3 = { 3907283739, 4049318425 },

            -- Phase 4 and later: one layout of each of phase 3's 48 kinds for each folder, the one with the
            -- fewest reward and puzzle rooms (Platforming, Thinkfast) on its climb; ties: the shorter climb,
            -- then fewer enemy spawn points.
            later = {
                2929453093, 3062010274, 1244773555, 2316930960, 1758577053, 2279894516,
                1384529932, 943138101, 4201793066, 2240327446, 2264024849, 480300450,
                3751803009, 1768080633, 2879105118, 2159825864, 2738331417, 1310812314,
                1022319808, 267295873, 599184252, 3486883491, 4023094092, 2749466539,
                3743340438, 849628609, 732820226, 863648562, 1683779187, 405592011,
                2504514300, 1765531965, 3939315962, 3361648729, 988323323, 2021161616,
                3945788849, 809532441, 175193612, 2185769276, 2827987706, 60965340,
                3067479021, 1440868642, 3268769463, 2627509527, 3324136781, 930246406,
                826361516, 3371191143, 1668269045, 2392894793, 275112134, 3185744320,
                3100504935, 3821451236, 992316475, 3302107470, 1890020818, 3385149626,
                1291179640, 666495843, 2675856227, 3253843807, 437671259, 3609815270,
                2825128582, 1580114281, 1531517007, 1614813840, 1941165794, 921933269,
                3512736305, 2267613027, 790771646, 3865090853, 3858041870, 338763334,
                1863182315, 447212333, 2919839870, 3016919237, 3907283739, 3129469145,
                2514857209, 3744951102, 4117682203, 2706506837, 413697038, 682488241,
                3505231003, 3765648203, 379787910, 1078422689, 3775605709, 3654051276,
            },
        },
    },

    -- How many traits a weapon has, and their level, by speedrun.com's "Proficiency Requirements":
    --   weapon level    traits    level of every trait and of the alt-fire
    --    0 to  4          1         1
    --    5 to  9          2         1
    --   10 to 14          2         2
    --   15 to 19          3         2
    --   20 to 24          3         3
    --   25 and up         4         3
    -- A weapon's level is your proficiency; an improved pickup has 1 or 2 more, a shop's weapon 3 more.
    trait_level = 0,                            -- 0: by the table; 1, 2 or 3: always that level; -1: the game draws it
    disable_locked_traits = true,               -- true: no trait comes locked and no tier comes empty, on any
                                                -- profile; false: by what your profile has unlocked, as in the game

    -- These alt-fires never roll; a weapon's own altfire below wins over this list. Blast Shell,
    -- Shockstream, Trackerswarm and Horizontal Barrage need no biome; the others roll only once your
    -- profile has entered their biome (Shieldbreaker also needs the sword). A weapon whose only allowed
    -- alt-fire your profile doesn't have yet comes with none.
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    -- Consumables that never appear (0.6.1): each is replaced by an allowed one of its kind. So far only
    -- the Disgorgers, which come only in the Tower: these two become Absolution and Dire-Beam.
    disabled_consumables = { "Quad-Swarm Disgorger", "Blight-Wave Disgorger" },

    -- One trait per tier, by in-game name; in a tier left out the game draws one. template.lua lists every
    -- option.
    weapons = {
        ["Modified Sidearm SD-M8"] = {
            tier1 = "Homing Missile",         -- not: Snubnose Barrel, Ricochet
            tier2 = "Piercing",               -- not: Burst Fire
            tier3 = "Shrapnel",               -- not: Charging Shot
            altfire = "Voidbeam",
        },
        ["Spitmaw Blaster"] = {
            tier1 = "Slug Shot",              -- not: Narrow Maw, Wide Maw
            tier2 = "Explosive Spit",         -- not: Rapid Spitter
            altfire = "Trackerswarm",
        },
        ["Rotgland Lobber"] = {
            tier1 = "Trailing Rot",           -- not: Bouncing Rot, Durable Rot
        },
        ["Tachyomatic Carbine"] = {
            tier1 = "Critical Hit",           -- not: Hardened, Armor Piercing
        },
        ["Hollowseeker"] = {
            tier1 = "Waves",                  -- not: Phasing Rounds, Retarget
        },
        ["Pyroshell Caster"] = {
            tier1 = "Secondary Explosion",    -- not: Streamlined Chamber, Bouncy Projectiles
        },
        ["Electropylon Driver"] = {
            tier1 = "Silphium Extractor",     -- not: Obolite Extractor, Pylon Web
            altfire = "Tendrilpod",
        },
        ["Thermogenic Launcher"] = {
            tier1 = "Critical Rockets",       -- not: Obolite Magnet, Easy to Use
        },
        ["Coilspine Shredder"] = {
            tier1 = "Shattering Discs",       -- not: Adrenaline Discs, Alt-Fire Cooling
        },
        ["Dreadbound"] = {
            tier1 = "Fourth Shard",           -- not: Obolite Magnet, Staggering
            tier2 = "Expanding Shards",       -- not: Protection Steal
            tier3 = "Explosive Shards",       -- not: Returning Damage
            tier4 = "Damage Steal",           -- not: Obolite Generator
            altfire = "Shieldbreaker",
        },
    },
}
