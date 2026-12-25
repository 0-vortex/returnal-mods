-- SpeedrunKit rules set template. Copy this file to a new name in this folder, uncomment what you
-- want, then pick the set in settings.lua or with srk_use NAME in the console. As it is, it changes
-- nothing.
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
-- A trait your profile has not unlocked can only come as the weapon's one locked trait, so a tier
-- whose only allowed trait is not unlocked may give nothing; disable_locked_traits = true avoids that.
-- Alt-fires: seven join the pool only after your first visit to their biome, so keep at least one of
-- Blast Shell, Shockstream, Trackerswarm, Horizontal Barrage allowed, or early weapons get none.
-- Before the alt-fire tutorial (the flag AltFireIntroduced), the game gives every weapon Trackerswarm
-- by itself, whatever the rules say.

return {
    -- The game's own switches, for every weapon these rules apply to (all false / -1 in the game):
    -- disable_locked_traits = true,  -- no trait comes locked, whatever your profile has unlocked
    -- trait_level = 0,               -- every trait and alt-fire at the level for the weapon's level, as in
    --                                   speedrun.com's table: 1 below weapon level 10, 2 below 20, then 3.
    --                                   Or 1, 2 or 3: always that level; -1: the game's rules
    -- one_kill_level_up = true,      -- a locked trait unlocks after one kill (may do nothing: untested)

    -- Alt-fires that never roll, on any weapon. The pool: Blast Shell, Shockstream, Trackerswarm,
    -- Horizontal Barrage; and, once their biome has been entered, Shieldbreaker and Voidbeam (Crimson
    -- Wastes), Killsight and Vertical Barrage (Derelict Citadel), Tendrilpod (Echoing Ruins),
    -- Doombringer (Abyssal Scar), Proximity Mine (Fractured Wastes).
    -- A weapon's own altfire rule (below) wins over this list.
    -- disabled_altfires = { "Proximity Mine" },

    weapons = {
        ["Modified Sidearm SD-M8"] = {
            -- tier1 = "Homing Missile",            -- options: Homing Missile, Snubnose Barrel, Ricochet
            -- tier2 = "Burst Fire",                -- options: Burst Fire, Piercing
            -- tier3 = "Charging Shot",             -- options: Charging Shot, Shrapnel
            -- tier4 = "Serrated Projectiles",      -- options: Serrated Projectiles, Hit Reload
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Homing Missile" },
        },
        ["Spitmaw Blaster"] = {
            -- tier1 = "Narrow Maw",                -- options: Narrow Maw, Slug Shot, Wide Maw
            -- tier2 = "Rapid Spitter",             -- options: Rapid Spitter, Explosive Spit
            -- tier3 = "Backsplash",                -- options: Backsplash, Critical Stagger
            -- tier4 = "Acid Clouds",               -- options: Acid Clouds, Piercing Spit
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Narrow Maw" },
        },
        ["Rotgland Lobber"] = {
            -- tier1 = "Bouncing Rot",              -- options: Bouncing Rot, Trailing Rot, Durable Rot
            -- tier2 = "Explosive Rot",             -- options: Explosive Rot, Enlarged Chamber
            -- tier3 = "Caustic Rot",               -- options: Caustic Rot, Protective Rot
            -- tier4 = "Portal Rot",                -- options: Portal Rot, Tendril Rot
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Bouncing Rot" },
        },
        ["Tachyomatic Carbine"] = {
            -- tier1 = "Hardened",                  -- options: Hardened, Critical Hit, Armor Piercing
            -- tier2 = "High Caliber",              -- options: High Caliber, Rising Pitch
            -- tier3 = "Leech Rounds",              -- options: Leech Rounds, Payload Rounds
            -- tier4 = "Hyper-accurate",            -- options: Hyper-accurate, Accelerated
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Hardened" },
        },
        ["Hollowseeker"] = {
            -- tier1 = "Phasing Rounds",            -- options: Phasing Rounds, Retarget, Waves
            -- tier2 = "Serrated Projectiles",      -- options: Serrated Projectiles, Shrapnel
            -- tier3 = "Portal Beam",               -- options: Portal Beam, Split Stream
            -- tier4 = "Oscillator",                -- options: Oscillator, Portal Turret
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Phasing Rounds" },
        },
        ["Pyroshell Caster"] = {
            -- tier1 = "Streamlined Chamber",       -- options: Streamlined Chamber, Secondary Explosion, Bouncy Projectiles
            -- tier2 = "Seeking Flares",            -- options: Seeking Flares, Sticky Bonus
            -- tier3 = "Enlarged Chamber",          -- options: Enlarged Chamber, Anti-gravity Projectiles
            -- tier4 = "Auxiliary Projectiles",     -- options: Auxiliary Projectiles, Simmering Explosion
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Streamlined Chamber" },
        },
        ["Electropylon Driver"] = {
            -- tier1 = "Silphium Extractor",        -- options: Silphium Extractor, Obolite Extractor, Pylon Web
            -- tier2 = "Finisher",                  -- options: Finisher, Streamlined Chamber
            -- tier3 = "Enlarged Chamber",          -- options: Enlarged Chamber, Blade Harmonizer
            -- tier4 = "Blade Pulse",               -- options: Blade Pulse, Protective Pylons
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Silphium Extractor" },
        },
        ["Thermogenic Launcher"] = {
            -- tier1 = "Obolite Magnet",            -- options: Obolite Magnet, Easy to Use, Critical Rockets
            -- tier2 = "Enlarged Chamber",          -- options: Enlarged Chamber, Replicating Hits
            -- tier3 = "Mega Rocket",               -- options: Mega Rocket, Full Auto
            -- tier4 = "Thermite Rockets",          -- options: Thermite Rockets, Tail Fire
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Obolite Magnet" },
        },
        ["Coilspine Shredder"] = {
            -- tier1 = "Adrenaline Discs",          -- options: Adrenaline Discs, Shattering Discs, Alt-Fire Cooling
            -- tier2 = "Twin Discs",                -- options: Twin Discs, Enlarged Chamber
            -- tier3 = "Splitting Discs",           -- options: Splitting Discs, Retarget
            -- tier4 = "Negating Discs",            -- options: Negating Discs, Enhanced Charge
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Adrenaline Discs" },
        },
        ["Dreadbound"] = {
            -- tier1 = "Fourth Shard",              -- options: Fourth Shard, Obolite Magnet, Staggering
            -- tier2 = "Protection Steal",          -- options: Protection Steal, Expanding Shards
            -- tier3 = "Returning Damage",          -- options: Returning Damage, Explosive Shards
            -- tier4 = "Damage Steal",              -- options: Damage Steal, Obolite Generator
            -- altfire = { "Blast Shell", "Voidbeam" },     -- one alt-fire, or a pool
            -- never = { "Fourth Shard" },
        },
    },

    -- The layouts of biomes 1 to 6, through the game's own forced seed. Leave seeds out to keep the
    -- game's own layouts (the default set does). A biome takes one seed, or a list of seeds, one for
    -- each story state you want fixed (for example a fresh save's first visit and a full-unlock save):
    -- a seed belongs to one story state (one Overgrown Ruins seed to two), and SpeedrunKit finds which.
    -- Several seeds for the same story state are a draw: each read of the rules (start-up, srk_apply,
    -- srk_use) picks one of them at random, as glitched and glitchless do for Derelict Citadel's fast
    -- towers. The editor's Layout section lists every layout with its seed. A seed that is no layout of
    -- its biome is ignored with a warning. Room dressing, enemies and loot stay random whatever the seed.
    -- Lockdowns: false keeps only the ones that come every time, except Overgrown Ruins' big rooms
    -- before the teleporter (README, "Forced lockdowns only").
    -- random_lockdowns = false,

    -- seeds = {
    --     enabled = true,                                  -- false keeps the seeds below but leaves the layouts to the game
    --     ["Overgrown Ruins"]  = 3273257192,               -- after the tutorial; or { 3273257192, 398916269 }
    --     ["Crimson Wastes"]   = 1061790627,
    --     ["Derelict Citadel"] = 3397508375,
    --     ["Echoing Ruins"]    = 2570108076,
    --     ["Fractured Wastes"] = 2261624291,
    --     ["Abyssal Scar"]     = 2947551009,
    --     others = "default",                              -- the story states not named above; or "random". Left out: "default"
    -- },

    -- Consumables that never appear (0.6.1), by in-game name, wherever this set applies: each is replaced
    -- by an allowed one of its kind. So far only the Disgorgers (Absolution, Quad-Swarm, Blight-Wave,
    -- Dire-Beam), which come only in the Tower; at least one of the four must stay. Others warn and stay.
    -- disabled_consumables = { "Quad-Swarm Disgorger", "Blight-Wave Disgorger" },

    -- Room versions (0.10.0): rooms whose version the game draws as they first load, so no seed fixes it. A
    -- room takes one of its types by name, a version letter, or a list of them; it is steered as the room first
    -- loads, and left to the game after a daily challenge (README, "Room versions").
    -- rooms = {
    --     SW_Boss_Tower_05 = "fastest",                    -- Echoing Ruins' boss tower: E or H, two ledge hooks
    --     -- SW_Boss_Tower_05 = "parasite skip",          -- C or F; "teleporter" is A or G
    --     -- SW_Boss_Tower_05 = { "E" },                  -- or versions by letter
    -- },

    -- The Tower of Sisyphus (0.6.0). Left out, the Tower is left to the game. With it, while the game says
    -- it is offline, this set's weapon picks apply in the Tower too, and the Tower's door (and every restart
    -- inside the Tower) hands out start_weapon instead of the Modified Sidearm SD-M8. Online, or when
    -- SpeedrunKit can't tell, the Tower is left to the game (README, "The Tower of Sisyphus").
    -- tower = {
    --     enabled = true,                                  -- false keeps the part but leaves the Tower to the game
    --     only = false,                                    -- true: the main game is left to the game (the set tower)
    --     start_weapon = "Electropylon Driver",            -- an in-game name; "" keeps the game's own
    --     -- Fixed layouts (0.9.0): a seed or a list for each phase, from the Tower layout viewer. A seed goes
    --     -- to its folder (10 once the SuperWeapon room's orb was shot, 00 before), and a section whose
    --     -- folder has none gets the game's own draw. A list hands out each seed once before any comes
    --     -- again. The set tower has its picks (README, "Fixed Tower layouts").
    --     layouts = {
    --         enabled = true,                              -- false keeps the seeds but leaves the layouts to the game
    --         phase1 = { 4183399820, 909153734 },          -- folder 10, folder 00
    --         phase2 = 1951375291,
    --         phase3 = { 3907283739 },
    --         later = { 2929453093, 3062010274 },          -- every phase from 4 on
    --     },
    -- },
}
