-- AtropianBlade's shipped settings. Yours go in Mods/mods-settings.lua, beside mods.txt, under
-- AtropianBlade = { ... }; then type "blade reload" in the console (or restart the game).
-- Most lines can also be changed while you play, from the console: blade speed 3, blade hop, ...
-- enabled, keys and probe count only when the game starts.
return {
    enabled = true,      -- the move is on at start-up; F4 switches it (off is the game's own melee)
    mode = "fan",        -- "fan", "hop" or "circle"; F3 steps through them
    swings = 3,          -- slashes from one melee press: 1 (the game's own), 2 or 3
    speed = 2,           -- how fast each slash plays: 1 (the game's own) to 4
    angle = 15,          -- fan: the second slash turns this far left, the third this far right
    reach = 1000,        -- hop and circle: how far away an enemy may be
    radius = 250,        -- hop and circle: how far from the enemy you appear
    gap = 2,             -- frames between cutting a slash and starting the next: 1 to 12
    camera = "free",     -- "locked": the view turns with each slash
    iframes = true,      -- you can't be hurt from the first slash to the end of the last

    keys = { toggle = "F4", mode = "F3" },
    probe = false,       -- true loads the test probe in place of the move
    melee_key = "auto",  -- the probe's: the key's Unreal name, such as "N"
}
