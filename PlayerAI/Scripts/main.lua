-- PlayerAI 0.2.0 (26 Dec 2026): switches Returnal's built-in automated player on and off.
--   0.2.0: on the shared core (mods_core.lua); refuses to switch the bot on while a daily challenge may be
--   on, and switches it off when one starts. Not run yet.
--   0.1.1: a line "PlayerAI : 0" in Mods/mods.txt switches the mod off (mods_switch.lua). Not run yet.
--   0.1.0: playerai, playerai_info (ran in game on 25 Dec 2026, RE-273).
--
-- The game ships a developer bot inside the player character: it walks the biome room by room, picks
-- up collectibles, shoots and swings at enemies, and teleports itself when it is stuck
-- (RE-273, in returnal-save-editor's research/reverse-engineering/README.md). One registered tweakable turns it on:
-- tourist__player__ai__enabled. The player's tick reads that tweakable every frame.
--
-- This mod sets that one tweakable through the game's own Blueprint function and reads it back. It
-- changes nothing else: no keys, no files written, and hooks on one game function only, the start of a
-- daily challenge: the core's, which remembers it, and while the bot is on, one that switches the bot off.
-- At start it reads Mods/mods.txt once, to see whether it is switched off
-- there. What the bot then does is real play, and the game saves it like play. Use a backed-up save
-- folder, keep Steam offline, and stay out of the daily challenge and co-op. The mod refuses to switch the
-- bot on while a daily challenge may be on (M.Scored), which includes when the game can't be asked.
--
--   playerai         switch the automated player (console command)
--   playerai on      switch it on
--   playerai off     switch it off
--   playerai_info    print the tweakable's value; changes nothing
--
-- The next line is the mods.txt check every mod of ours starts with (common/mods_switch.lua).
-- Keep it the first statement and exactly as it is.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local M = require("mods_core").Mod("PlayerAI", "0.2.0", { changesGame = true })

local TWEAK_CDO = "/Script/Returnal.Default__HMQTweakableBlueprintLibrary"
local TWEAKABLE = "tourist__player__ai__enabled"

local function TweakLib()
    local Cdo = nil
    pcall(function() Cdo = StaticFindObject(TWEAK_CDO) end)
    if not M.Valid(Cdo) then return nil, TWEAK_CDO .. " was not found" end
    return Cdo
end

local function OutText(Values)
    local Parts = {}
    for K, V in pairs(Values or {}) do Parts[#Parts + 1] = tostring(K) .. "=" .. tostring(V) end
    return #Parts > 0 and ("{" .. table.concat(Parts, ", ") .. "}") or "{}"
end

-- The value the game reports (or nil) and a text with the out state or the error.
local function Read()
    local Cdo, Err = TweakLib()
    if not Cdo then return nil, Err end
    local OutState = {}
    local Ok, Value = pcall(function()
        return Cdo:GetTweakableValueBool(FName(TWEAKABLE), false, OutState)
    end)
    if not Ok then return nil, tostring(Value) end
    return Value, OutText(OutState)
end

local function Write(Value)
    local Cdo, Err = TweakLib()
    if not Cdo then return false, Err end
    local OutState = {}
    local Ok, Problem = pcall(function()
        Cdo:SetTweakableValueBool(FName(TWEAKABLE), Value, OutState)
    end)
    if not Ok then return false, tostring(Problem) end
    return true, OutText(OutState)
end

-- On while the bot is on by our command, so the hook on a challenge's start is in only then.
local Bot = M.Feature("bot", false)
Bot:Hook("/Script/Returnal.SocialChallengeManager:StartChallenge", function()
    local Ok, Text = Write(false)
    if not Ok then
        M.Out(nil, "a daily challenge started and the bot could not be switched off: " .. Text)
        return
    end
    M.Out(nil, "switched the bot off: a daily challenge started")
    -- Turning the feature off removes this hook, so that waits until the hook has returned.
    M.Later(0, function() Bot:Set(false) end)
end)

local function Info(Ar)
    local Value, Text = Read()
    if Value == nil then
        M.Status(Ar, { TWEAKABLE .. " could not be read: " .. Text })
    else
        M.Status(Ar, { TWEAKABLE .. " = " .. tostring(Value) .. " (out state " .. Text .. ")" })
    end
    return Value
end

local function Switch(Ar, Wanted)
    if Wanted == nil then
        local Now = Read()
        if Now == nil then
            M.Out(Ar, "the tweakable could not be read, so nothing was changed; use 'playerai on' or 'playerai off'")
            return
        end
        Wanted = not Now
    end
    -- The bot plays for real, so it is not switched on in a daily challenge. Switching it off always is.
    if Wanted and M.Scored() then
        M.Out(Ar, "refused: a daily challenge may be on")
        return
    end
    local Ok, Text = Write(Wanted)
    if not Ok then
        M.Out(Ar, "SetTweakableValueBool failed: " .. Text)
        return
    end
    Bot:Set(Wanted)
    M.Out(Ar, "asked for " .. tostring(Wanted) .. " (out state " .. Text .. ")")
    Info(Ar)
end

M.Command("playerai", function(Ar, Words)
    local Word = string.lower(Words[1] or "")
    if Word == "on" or Word == "1" or Word == "true" then
        Switch(Ar, true)
    elseif Word == "off" or Word == "0" or Word == "false" then
        Switch(Ar, false)
    elseif Word == "" then
        Switch(Ar, nil)
    else
        M.Out(Ar, "usage: playerai [on|off]")
    end
end)

M.Command("playerai_info", function(Ar)
    Info(Ar)
end)

M.Started()
