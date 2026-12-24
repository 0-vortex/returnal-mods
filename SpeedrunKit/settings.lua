-- SpeedrunKit settings. Edit, save, and restart the game. SpeedrunKit's page in the game's Settings
-- menu (Settings, Gameplay, SPEEDRUNKIT) writes this file too, with these comments.
return {
    -- The rules set used from start-up: the name of a file in the rules folder, without ".lua".
    -- Shipped: "default" (the game's own rolls and layouts), "glitched" and "glitchless" (their
    -- weapon rules and fixed layouts for biomes 1 to 6), and "tower" (the Tower of Sisyphus only,
    -- offline only, with the runners' weapon picks, no locked traits, speedrun.com's trait levels and
    -- only Absolution and Dire-Beam Disgorgers). "ui" is the set the Settings page writes. In game,
    -- srk_use NAME switches to another set until the game is restarted.
    rules = "default",

    -- The on-screen overlay: its key cycles none, minimal and extended. Uncomment to change a default.
    -- overlay = {
    --     key = "F6",          -- a UE4SS key name
    --     start = "none",      -- the mode at start-up: none, minimal or extended
    --     corner = "upper-right", -- the right edge, a fifth of the way down; or upper-left, right, left,
    --                             -- top-right, top-left, bottom-right, bottom-left
    --     size = 10,           -- font size, 8 to 48
    --     refresh_ms = 250,    -- how often the values are read, 100 to 2000
    -- },

    -- SpeedrunKit's page in the game's Settings menu. false leaves the menu as the game makes it.
    -- page = false,
}
