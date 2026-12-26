-- DMJKey's shipped settings. Yours go in Mods/mods-settings.lua, beside mods.txt, under
-- DMJKey = { ... }; then type `dmj reload` in the console or restart the game.
-- A wrong value is replaced by its default, and UE4SS.log says so.
return {
    -- The key: one of UE4SS's key names (README.md, "Keys"). XBUTTON_ONE is the mouse's back thumb button,
    -- which the game's default keys leave unbound (they bind the forward one, XBUTTON_TWO, to alt-fire).
    -- Pick a key the game doesn't use: a key also bound to a game action would do both.
    key = "XBUTTON_ONE",

    -- false: off at every launch, until `dmj on` in the console. true: on at every launch, with its tag.
    start_on = false,

    -- When each step comes, in milliseconds after the first engine tick after your key press (0 to 2000;
    -- a release can't come before its press). These are dilirity's returnal-dmj macro's: dash, melee and
    -- jump pressed 10 ms apart, melee and dash let go 10 ms apart after that, the jump held until 540 ms.
    -- Any other timing shows ", custom timing" in the tag.
    timing = {
        dash_press = 0,
        melee_press = 10,
        jump_press = 20,
        melee_release = 30,
        dash_release = 40,
        jump_release = 540,
    },

    -- Where the tag shows while the key is on: "top", "top-left", "top-right", "bottom-left" or "bottom-right".
    tag = "top",
}
