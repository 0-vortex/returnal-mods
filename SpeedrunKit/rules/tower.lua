-- SpeedrunKit rules set "tower": the Tower of Sisyphus, offline only (SpeedrunKit 0.6.1), with the
-- runners' picks (24 Dec 2026).
--
-- To use it: srk_use tower in the console, or rules = "tower" in settings.lua. To make your own, copy this
-- file to another name in this folder, for example mytower.lua, and type srk_use mytower.
--
-- While the game says it is offline:
--   - the Tower's door hands out the Modified Sidearm SD-M8, as in the game (the runners' choice). A
--     weapon's in-game name in start_weapon hands out that gun instead, at every restart inside the
--     Tower too. The gun the door hands out comes with its alt-fire only (its weapon's altfire below);
--     the tier picks show on weapons that drop;
--   - every weapon in the Tower rolls with the picks below;
--   - the Disgorgers are only Absolution and Dire-Beam (disabled_consumables below);
--   - the main game is left to the game.
-- Online, the Tower is left to the game. Keep Steam offline until a run is over: the game sends a Tower
-- score when the run ends.
return {
    tower = {
        enabled = true,
        only = true,                            -- true: the main game is left to the game
        start_weapon = "",                      -- "" keeps the sidearm; or a weapon's in-game name, as below
    },

    -- These alt-fires never roll; a weapon's own altfire below wins over this list. Blast Shell,
    -- Shockstream, Trackerswarm and Horizontal Barrage need no biome; the others roll only once your
    -- profile has entered their biome (Shieldbreaker also needs the sword). A weapon whose only allowed
    -- alt-fire your profile doesn't have yet comes with none.
    disabled_altfires = { "Shockstream", "Trackerswarm", "Horizontal Barrage", "Shieldbreaker", "Killsight" },

    -- Consumables that never appear (0.6.1): each is replaced by an allowed one of its kind. So far only
    -- the Disgorgers, which come only in the Tower: these two become Absolution and Dire-Beam.
    disabled_consumables = { "Quad-Swarm Disgorger", "Blight-Wave Disgorger" },

    -- One trait per tier, by in-game name; a tier left out rolls as in the game. A trait your profile
    -- hasn't unlocked yet comes as the weapon's one locked trait. template.lua lists every option, and the
    -- switches for trait levels and locked traits.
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
