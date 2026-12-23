-- SpeedrunKit settings. Edit, save, and restart the game.
return {
    -- The rules set used from start-up: the name of a file in the rules folder, without ".lua".
    -- Shipped: "default" (the game's own rolls and layouts), "glitched" and "glitchless" (their
    -- weapon rules and fixed layouts for biomes 1 to 6). In game, srk_use NAME switches to another
    -- set until the game is restarted.
    rules = "default",

    -- The on-screen overlay: its key cycles none, minimal and extended. Uncomment to change a default.
    -- overlay = {
    --     key = "F6",          -- a UE4SS key name
    --     start = "none",      -- the mode at start-up: none, minimal or extended
    --     corner = "left",     -- the middle of the left edge; or right, top-left, top-right, bottom-left, bottom-right
    --     size = 12,           -- font size, 8 to 48
    --     refresh_ms = 250,    -- how often the values are read, 100 to 2000
    -- },
}
