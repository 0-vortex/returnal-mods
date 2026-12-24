-- SpeedrunKit rules set "tower": practice in the Tower of Sisyphus, offline only (0.6.0).
--
-- The main game is left to the game (tower.only = true): no trait picks, no fixed layouts and the game's
-- own lockdowns. In the Tower, while the game says it is offline:
--   - the Tower's door hands out start_weapon instead of the Modified Sidearm SD-M8, and so does every
--     restart inside the Tower;
--   - that gun, and every weapon picked up in the Tower, rolls with the picks below.
-- Online, or when SpeedrunKit can't tell, the Tower is left to the game. Keep Steam offline until a run is
-- over: the game sends a Tower score when the run ends (README, "The Tower of Sisyphus", has what that
-- covers and what isn't known yet).
--
-- start_weapon takes a weapon's in-game name: Modified Sidearm SD-M8, Spitmaw Blaster, Rotgland Lobber,
-- Tachyomatic Carbine, Hollowseeker, Pyroshell Caster, Electropylon Driver, Thermogenic Launcher,
-- Coilspine Shredder, Dreadbound. "" keeps the game's own. The picks are glitchless's (the runners',
-- 23 Dec 2026); template.lua explains every key.
return {
    tower = {
        enabled = true,
        only = true,
        start_weapon = "Electropylon Driver",
    },
    disable_locked_traits = false,
    trait_level = -1,
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },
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
}
