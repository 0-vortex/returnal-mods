-- SpeedrunKit rules set "glitchless", for the glitchless categories (the user, 23 Dec 2026).
-- Everything not named here rolls as in the shipped game.
return {
    -- No trait ever comes locked, whatever your profile has unlocked, so the Spitmaw Blaster's tier 2
    -- below appears on a fresh save too. This applies to every weapon: any trait of a tier can roll.
    -- Its level is drawn from 1 up to your profile's level for it, within the weapon level's limits,
    -- and one draw per weapon may go a level higher (RE-064, RE-077).
    disable_locked_traits = true,

    -- These alt-fires never roll, on any weapon. On a profile that has never entered another biome,
    -- Blast Shell is then the only alt-fire; each biome's first visit adds its own for good (RE-077).
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    weapons = {
        ["Spitmaw Blaster"] = {
            tier2 = "Explosive Spit",  -- not Rapid Spitter
        },
    },
}
