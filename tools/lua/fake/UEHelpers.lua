-- The stand-in for UE4SS's UEHelpers module, for tools/lua/srk-page-sim.lua: a player controller, and no
-- world or game state, as at the title screen.
local Fake = require("ue4ss")

return {
    GetPlayerController = function() return Fake.PC end,
    GetWorld = function() return nil end,
    GetGameStateBase = function() return nil end,
}
