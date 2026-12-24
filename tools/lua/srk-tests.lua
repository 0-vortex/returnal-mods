-- SpeedrunKit's tests outside the game (compose.yaml: docker compose run --rm srk-tests), from the
-- SpeedrunKit folder: srk_tests with the shipped rules sets and the layout table, then srk_ui_tests (0.8.0)
-- with the shipped settings.lua, which must be the form the Settings page writes. The same checks run in
-- game with srk_selftest. Exits 1 if any test fails.

package.path = "Scripts/?.lua;" .. package.path

local Sets = {}
for _, Name in ipairs({ "default", "glitched", "glitchless", "template", "tower" }) do
    Sets[Name] = dofile("rules/" .. Name .. ".lua")
end

local Core, Seeds, Overlay = require("srk_core"), require("srk_seeds"), require("srk_overlay")
local Passed, Failed = require("srk_tests")(Core, print, Sets, Seeds, require("srk_layouts"), Overlay,
    require("srk_lockdowns"), require("srk_nemesis"))
print(string.format("srk_tests: %d passed, %d failed", Passed, Failed))

local HasUi = pcall(require, "srk_ui")
if HasUi then
    local File = assert(io.open("settings.lua", "rb"))
    Sets.settingsText = File:read("a")
    File:close()
    local UiPassed, UiFailed = require("srk_ui_tests")(Core, print, Sets, Seeds, Overlay, require("srk_ui"))
    print(string.format("srk_ui_tests: %d passed, %d failed", UiPassed, UiFailed))
    Passed, Failed = Passed + UiPassed, Failed + UiFailed
end

print(string.format("SpeedrunKit %s: %d passed, %d failed", Core.VERSION, Passed, Failed))
os.exit(Failed == 0 and 0 or 1)
