-- SpeedrunKit rules set "glitchless", for the glitchless categories (the user, 23 Dec 2026).
-- Everything not named here rolls as in the shipped game.
return {
    -- These alt-fires never roll, on any weapon. Blast Shell is then the only alt-fire available
    -- before your first visit to another biome.
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    weapons = {
        ["Spitmaw Blaster"] = {
            tier2 = "Explosive Spit",  -- not Rapid Spitter
        },
    },
}
