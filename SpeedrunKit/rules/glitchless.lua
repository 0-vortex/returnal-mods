-- SpeedrunKit rules set "glitchless", for the glitchless categories (the user, 23 Dec 2026).
-- Everything not named here rolls as in the shipped game.
return {
    -- No trait ever comes locked, whatever your profile has unlocked, so the Spitmaw Blaster's tier 2
    -- below appears on a fresh save too. This applies to every weapon: any trait of a tier can roll,
    -- at your profile's level for it (level 1 if never unlocked).
    disable_locked_traits = true,

    -- These alt-fires never roll, on any weapon. Blast Shell is then the only alt-fire available
    -- before your first visit to another biome.
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    weapons = {
        ["Spitmaw Blaster"] = {
            tier2 = "Explosive Spit",  -- not Rapid Spitter
        },
    },
}
