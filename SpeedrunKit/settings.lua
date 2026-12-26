-- SpeedrunKit's shipped settings. Don't edit them here: yours go in Mods/mods-settings.lua, beside mods.txt,
-- under SpeedrunKit, with the names used below, as in
--     SpeedrunKit = { rules = "glitched" }
-- Then restart the game.
return {
    -- The rules set used from start-up: the name of a file in the rules folder, without ".lua".
    -- Shipped: "default" (the game's own rolls and layouts), "glitched" and "glitchless" (their
    -- weapon rules and fixed layouts for biomes 1 to 6), and "tower" (the Tower of Sisyphus only,
    -- offline only, with the runners' weapon picks, no locked traits, speedrun.com's trait levels and
    -- only Absolution and Dire-Beam Disgorgers). In game, srk_use NAME switches to another set until the
    -- game is restarted.
    rules = "default",

    -- The on-screen overlay: its key cycles none, minimal and extended. The defaults:
    -- overlay = {
    --     key = "F6",          -- a UE4SS key name
    --     start = "none",      -- the mode at start-up: none, minimal or extended
    --     corner = "upper-right", -- the right edge, a fifth of the way down; or upper-left, right, left,
    --                             -- top-right, top-left, bottom-right, bottom-left
    --     size = 10,           -- font size, 8 to 48
    --     refresh_ms = 250,    -- how often the values are read, 100 to 2000
    --     seed_prefix = "",    -- the text before each layout's seed in its popup, the separator included:
    --                          -- "speedrun.com " shows "speedrun.com 1951375291"; "" shows the seed alone
    -- },

    -- SpeedrunKit's page in the game's Settings menu (Settings, Gameplay, SPEEDRUNKIT) writes neither this file
    -- nor mods-settings.lua: its rules set and overlay settings go to state/page.lua and apply over both until
    -- you change the SpeedrunKit section of mods-settings.lua. page = false leaves the game's menu as the game
    -- makes it.
    -- page = false,
}
