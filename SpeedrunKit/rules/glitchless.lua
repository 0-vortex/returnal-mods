-- SpeedrunKit rules set "glitchless", for the glitchless categories (the user, 23 Dec 2026).
-- Everything not named here rolls as in the shipped game.
return {
    -- No trait ever comes locked, whatever your profile has unlocked, so the picks below appear on a
    -- fresh save too. This applies to every weapon: any trait of a tier can roll. Its level is drawn
    -- from 1 up to your profile's level for it, within the weapon level's limits, and one draw per
    -- weapon may go a level higher (RE-064, RE-077).
    disable_locked_traits = true,

    -- These alt-fires never roll, on any weapon. On a profile that has never entered another biome,
    -- Blast Shell is then the only alt-fire; each biome's first visit adds its own for good (RE-077).
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    -- Tier 1 of every weapon is its best trait (the user, 23 Dec 2026), so it never rolls by chance.
    weapons = {
        ["Modified Sidearm SD-M8"] = {
            tier1 = "Homing Missile",           -- not: Snubnose Barrel, Ricochet
        },
        ["Spitmaw Blaster"] = {
            tier1 = "Slug Shot",                -- not: Narrow Maw, Wide Maw
            tier2 = "Explosive Spit",           -- not: Rapid Spitter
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
            tier1 = "Pylon Web",                -- not: Silphium Extractor, Obolite Extractor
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
