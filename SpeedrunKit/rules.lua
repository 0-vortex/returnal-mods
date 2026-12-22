-- SpeedrunKit rules: which weapon traits and alt-fires can roll. Edit this file, save it, then type
-- srk_apply in the console (or restart the game). srk_status shows what is in effect.
--
-- How a weapon rolls (read in the game's code, RE-064 to RE-068):
--   * one alt-fire, and one trait per tier its weapon level reaches: tier 1 always, tier 2 from
--     weapon level 5, tier 3 from 15, tier 4 from 25;
--   * each tier draws from its own short list (below), weighted by each entry's chance, all 1 in the
--     shipped game. A chance of 0 means the entry never rolls.
--
-- For each weapon, a pool (altfire, tier1 ... tier4) can be:
--   left out                       the game's own chances
--   "Name"                         only that one
--   { "A", "B" }                   only those, equally likely
--   { ["A"] = 1, ["B"] = 0.5 }     only those, with these chances (B half as likely as A)
-- and never = { "Name", ... } removes entries from whichever of the weapon's pools has them.
--
-- Names are the in-game names (or the game's internal ones), without regard to case or spaces. A
-- trait's name is the one it has on that weapon: the same trait can be called differently on another.
-- A name that is not in the pool is ignored with a warning (srk_status lists warnings); if none of a
-- pool's names match, that pool keeps the game's chances. Unknown keys are reported the same way.
--
-- With disable_locked_traits = false, a trait your profile has not unlocked can only come as the
-- weapon's one locked trait, so a tier whose only allowed trait is not unlocked may give nothing.
--
-- THIS BASELINE IS A PLACEHOLDER: it keeps the first trait of each tier as the game's table lists
-- it, so that every weapon has at most four possible traits and none rolls by chance. It says nothing
-- about which traits are good. Replace the picks with your own.

return {
    -- The game's own switches. They apply to every weapon.
    -- true: no trait ever comes locked, whatever your profile has unlocked, so the picks below
    -- appear on a fresh save too.
    disable_locked_traits = true,
    -- Every trait and alt-fire gets this level, 1 to 3. -1: the game's rules (your profile's levels,
    -- capped by the weapon level). 1 is the only level every weapon level allows.
    trait_level = 1,
    -- true: a locked trait unlocks after one kill. Only matters with disable_locked_traits = false,
    -- and may do nothing: it is set only for the instant of a roll (untested).
    one_kill_level_up = false,

    -- Alt-fires that never roll, on any weapon, e.g. { "Killsight", "Proximity Mine" }. The pool:
    -- Blast Shell, Shockstream, Trackerswarm, Horizontal Barrage; and, once their biome has been
    -- entered, Shieldbreaker and Voidbeam (Crimson Wastes), Killsight and Vertical Barrage (Derelict
    -- Citadel), Tendrilpod (Echoing Ruins), Doombringer (Abyssal Scar), Proximity Mine (Fractured Wastes).
    disabled_altfires = {},

    weapons = {
        ["Modified Sidearm SD-M8"] = {
            tier1 = "Homing Missile",           -- or: Snubnose Barrel, Ricochet
            tier2 = "Burst Fire",               -- or: Piercing
            tier3 = "Charging Shot",            -- or: Shrapnel
            tier4 = "Serrated Projectiles",     -- or: Hit Reload
            -- altfire = "Blast Shell",            -- one alt-fire, or a pool: { "Blast Shell", "Shockstream" }
        },
        ["Spitmaw Blaster"] = {
            tier1 = "Narrow Maw",               -- or: Slug Shot, Wide Maw
            tier2 = "Rapid Spitter",            -- or: Explosive Spit
            tier3 = "Backsplash",               -- or: Critical Stagger
            tier4 = "Acid Clouds",              -- or: Piercing Spit
        },
        ["Rotgland Lobber"] = {
            tier1 = "Bouncing Rot",             -- or: Trailing Rot, Durable Rot
            tier2 = "Explosive Rot",            -- or: Enlarged Chamber
            tier3 = "Caustic Rot",              -- or: Protective Rot
            tier4 = "Portal Rot",               -- or: Tendril Rot
        },
        ["Tachyomatic Carbine"] = {
            tier1 = "Hardened",                 -- or: Critical Hit, Armor Piercing
            tier2 = "High Caliber",             -- or: Rising Pitch
            tier3 = "Leech Rounds",             -- or: Payload Rounds
            tier4 = "Hyper-accurate",           -- or: Accelerated
        },
        ["Hollowseeker"] = {
            tier1 = "Phasing Rounds",           -- or: Retarget, Waves
            tier2 = "Serrated Projectiles",     -- or: Shrapnel
            tier3 = "Portal Beam",              -- or: Split Stream
            tier4 = "Oscillator",               -- or: Portal Turret
        },
        ["Pyroshell Caster"] = {
            tier1 = "Streamlined Chamber",      -- or: Secondary Explosion, Bouncy Projectiles
            tier2 = "Seeking Flares",           -- or: Sticky Bonus
            tier3 = "Enlarged Chamber",         -- or: Anti-gravity Projectiles
            tier4 = "Auxiliary Projectiles",    -- or: Simmering Explosion
        },
        ["Electropylon Driver"] = {
            tier1 = "Silphium Extractor",       -- or: Obolite Extractor, Pylon Web
            tier2 = "Finisher",                 -- or: Streamlined Chamber
            tier3 = "Enlarged Chamber",         -- or: Blade Harmonizer
            tier4 = "Blade Pulse",              -- or: Protective Pylons
        },
        ["Thermogenic Launcher"] = {
            tier1 = "Obolite Magnet",           -- or: Easy to Use, Critical Rockets
            tier2 = "Enlarged Chamber",         -- or: Replicating Hits
            tier3 = "Mega Rocket",              -- or: Full Auto
            tier4 = "Thermite Rockets",         -- or: Tail Fire
        },
        ["Coilspine Shredder"] = {
            tier1 = "Adrenaline Discs",         -- or: Shattering Discs, Alt-Fire Cooling
            tier2 = "Twin Discs",               -- or: Enlarged Chamber
            tier3 = "Splitting Discs",          -- or: Retarget
            tier4 = "Negating Discs",           -- or: Enhanced Charge
        },
        ["Dreadbound"] = {
            tier1 = "Fourth Shard",             -- or: Obolite Magnet, Staggering
            tier2 = "Protection Steal",         -- or: Expanding Shards
            tier3 = "Returning Damage",         -- or: Explosive Shards
            tier4 = "Damage Steal",             -- or: Obolite Generator
        },
    },
}
