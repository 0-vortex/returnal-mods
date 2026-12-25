-- TowerCoop's tests outside the game (compose.yaml: docker compose run --rm tc-tests), from the TowerCoop
-- folder: Scripts/tc_tests.lua on Scripts/tc_core.lua, with the shipped settings.lua. Exits 1 if any fails.

package.path = "Scripts/?.lua;" .. package.path

local Core = require("tc_core")
local Passed, Failed = require("tc_tests")(Core, print)
print(string.format("TowerCoop %s: %d passed, %d failed", Core.VERSION, Passed, Failed))
os.exit(Failed == 0 and 0 or 1)
