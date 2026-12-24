-- AtropianBlade settings. Edit, save, and type "blade reload" in the console (or restart the game).
-- Every level starts at 0, the game's own. See DESIGN.md, "Settings".
-- This build (0.1.0-probe) only reads the file and shows it with "blade": the upgrades are not built yet.
return {
    enabled = true,       -- at start-up; F4 switches it
    speed = 0,            -- start-up levels, 0 to 4; 0 is the game's own
    rate = 0,
    cleave = 0,
    hold = true,          -- holding melee repeats
    hit_stop = true,      -- false: no freeze on a hit of this blade
    camera = "locked",    -- or "free"

    levels = {            -- the numbers behind levels 0 to 4
        speed = { 1, 1.5, 2, 3, 4 },           -- times the game's speed
        cooldown = { 1.0, 0.5, 0.25, 0.1, 0 }, -- seconds; 0 is none at all
    },
    air_swings = 99,      -- swings per jump from rate level 1 on; the game's is 1
    patterns = {          -- cleave levels 1 to 3, in degrees; minus is left
        { 0, -15, 15 },
        { 0, -15, 15, -30, 30 },
        { 0, 45, 90, 135, 180, 225, 270, 315 },
    },
    chain = { swings = 12, range = 2000 },     -- cleave level 4

    kit = {
        at_cycle_start = true,
        items = { "Blade Balancer", "Emergency Melee", "Melee Response", "Execution Bolts",
                  "Execution Blast", "Execution Rush", "Execution Coolant" },
    },
    items = {             -- scaled items; a line left out keeps the game's number
        -- emergency_melee_cooldown = 0.4,
        -- melee_response_damage = 2,
        -- adrenaline_fury_cooldown = 0.5,
        -- adrenaline_fury_damage = 2,
    },
    repair = { on = false, hold_at = 0.99 },

    melee_key = "auto",   -- or the key's Unreal name, such as "N", "LeftMouseButton" or "SpaceBar"; the probe's key read needs one
    keys = { toggle = "F4", cleave = "F3" },   -- Shift + the cleave key switches the camera
}
