-- MegaDebug 0.5.0 (24 Dec 2026): shows Returnal's own in-game developer menu, "Mega Debug", and its dead
-- buttons as console commands, spawning included.
--   0.5.0: md_biome, SpeedrunKit's srk_biome, now that SpeedrunKit keeps only what a run needs; md_spawn
--          stands in for srk_spawn (a weapon pickup rolls with SpeedrunKit's rules when it is installed).
--   0.4.4: switches the game's developer keys off on the cheat manager (Space's stat displays, M's debug
--          mouse aim; RE-163), after each pawn restart and before each cheat command.
--   0.4.3: delays run on the game thread (ExecuteInGameThreadWithDelay), so no Lua runs on UE4SS's own
--          thread (a threading risk Str4ng3 found in UE4SS).
--   0.4.2: xN is applied as soon as the spawn returns again: the enemy has its AI controller and its
--          settings by then, and nothing in the game puts its health back (RE-P022), so 0.4.1's wait for
--          the controller, from a wrong reading of RE-129, is gone. UE4SS's log gets each scaled enemy's
--          full name and its raw maximum, maximum and current health before and after, and 3 s later. A
--          relay logs its countdown when placed and the real and game time until its enemy (RE-P023).
--   0.4.1: after 0.4.0's first test: relays load their class by its object path (0.4.0 gave LoadAsset the
--          package path, so only relays already in memory worked); xN goes up to x100; md_spawn catches
--          its enemies as they are made instead of searching all objects; the console says the player's
--          room, the lockdown switch and the fields that could not be set.
--   0.4.0: md_relay places the game's own enemy materializer, red or purple, which counts down and then
--          brings the enemy (RE-P001 to RE-P003); xN multiplies a spawned enemy's health and damage through
--          the game's own scaling (RE-P005, RE-P008). Not run yet.
--   0.3.0: md_spawn and md_spawnlist: enemies, weapons, pickups and artifacts by in-game name, through the
--          cheat manager's SpawnActor (RE-155, RE-169), from megadebug_spawnlist.lua. Not run yet.
--   0.2.2: closing collapses the menu and keeps it, so the next open has no 10 s build. It gives focus back
--          the game's way and logs what can hold the player (RE-166), but undoes nothing: md_unstuck does
--          that (the controller id, first person, the control flags, the input holds). F2 presses queued
--          while the menu builds are dropped. Not run yet.
--   0.2.1: closing also gives input back, logs what it found, and md_unstuck does the same alone. In 0.2.0
--          the player was left stuck after a close (24 Dec, in game). The cause is not known: the menu's
--          Tick only calls StopMovementImmediately while it is up and leaves nothing behind (RE-166).
--   0.2.0: md_god, md_demigod, md_killall and md_slow, built on functions that still work (not run yet).
--          0.1.1 ran in game on 24 Dec: the menu opens, takes input, and a lot of its buttons work.
--   0.1.1: the key is F2. F9 is CutRooms' "back to base" key; F5, F7, F8 and F6 belong to CutRooms, TheiaFight
--          and SpeedrunKit's overlay.
--   0.1.0: megadebug, megadebug_info (never run).
--
-- The menu ships as the widget UI/DebugUI/WBP_MegaDebug, inside the HUD's debug screen
-- UI/DebugUI/WBP_DebugUIBase. In development F6, or both sticks held, ran the cheat command
-- OpenDebugMenu, which asked the HUD to toggle that screen. In the retail build the engine no longer
-- runs debug key bindings and the HUD's ToggleDebugHUD is an empty function, so nothing shows it
-- (returnal-save-editor, research/reverse-engineering/README.md, RE-105). This mod creates the widget with the engine's
-- stock widget functions and adds it to the viewport. It changes nothing else: no hooks, no files.
--
--   megadebug        show the menu, or take it away again (console command, or F2)
--   megadebug_info   print what the mod can see; changes nothing
--   md_god           god mode on or off: you take no damage
--   md_demigod       demigod on or off: you take damage but don't die
--   md_killall       kill every enemy there is now
--   md_slow [x]      the game's speed: 1, 0.5, 0.25, then 1 again; or the factor given (0.05 to 2)
--   md_spawn NAME [COUNT] [xN] [anyway]  spawn an enemy, weapon, pickup or artifact in front of you (up to 10);
--                    "anyway" for a pickup that writes to your profile when collected
--   md_spawnlist [enemies|weapons|pickups|artifacts] [WORDS]  what md_spawn knows, with filters
--   md_relay NAME [SECONDS] [xN]  the game's materializer for that enemy 6 m ahead: a countdown, then the enemy
--   xN, after md_spawn or md_relay for an enemy: its health and damage times N (0.1 to 100)
--   md_biome 1-6|NAME  that biome, the way a biome door does (a real switch: back up your save first)
--   md_unstuck       every copy of the menu off the screen, and every hold on your input undone
-- The menu's own buttons for these call functions that are empty in this build (RE-105, RE-106). God
-- mode and demigod use the player's health component, which has its own switches (seen working by a
-- community mod's author); kill all and the speed use the cheat manager's KillAllEnemies and
-- SetTimeDilation, which kept their code (RE-106). Both cheat commands need a cheat manager.
--
-- The menu's controls are the game's own. Many are empty in this build, and some write to the save:
-- Reset Save, the developer-save buttons, Max/Reset abilities, the ciphers box, Start Challenge.
-- Use a separate save folder (-saveddirsuffix=<name>) and keep Steam offline. RE-105 lists every control.

local TAG = "[MegaDebug]"
local MENU_CLASS = "/Game/UI/DebugUI/WBP_MegaDebug.WBP_MegaDebug_C"
local MENU_PACKAGE = "/Game/UI/DebugUI/WBP_MegaDebug"
local WIDGET_LIBRARY = "/Script/UMG.Default__WidgetBlueprintLibrary"

local Menu = nil    -- the one menu widget, kept between opens once built
local Shown = false -- whether it is showing now

local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function Find(Path)
    local Ok, Object = pcall(function() return StaticFindObject(Path) end)
    if Ok and Valid(Object) then return Object end
    return nil
end

local function First(Names)
    for _, Name in ipairs(Names) do
        local Ok, Object = pcall(function() return FindFirstOf(Name) end)
        if Ok and Valid(Object) then return Object end
    end
    return nil
end

-- Kept while it is valid, since FindFirstOf searches the game's objects each time.
local ControllerCache = nil
local function Controller()
    local Player = nil
    if Valid(ControllerCache) then pcall(function() Player = ControllerCache.Player end) end
    if not Valid(Player) then
        ControllerCache = First({ "BP_PlayerController_C", "TouristPlayerController", "PlayerController" })
    end
    return ControllerCache
end

-- The menu's class. It is loaded with the HUD's Blueprint, which names the debug screen as its
-- DebugHUDWidgetClass; LoadAsset is the fallback where it is not.
local function MenuClass()
    local Class = Find(MENU_CLASS)
    if Class then return Class end
    pcall(LoadAsset, MENU_PACKAGE .. ".WBP_MegaDebug")
    return Find(MENU_CLASS)
end

local function Info(Ar)
    local Player = Controller()
    Out(Ar, "player controller: " .. (Player and Player:GetFullName() or "none"))
    Out(Ar, "menu class: " .. (Find(MENU_CLASS) and "loaded" or "not loaded"))
    Out(Ar, "menu: " .. ((Shown and Valid(Menu)) and "shown" or (Valid(Menu) and "kept, hidden" or "not built")))
    if Player then
        local Ok, Cheats = pcall(function() return Player.CheatManager end)
        Out(Ar, "cheat manager: " .. ((Ok and Valid(Cheats)) and Cheats:GetFullName() or "none (the menu's console-command buttons will do nothing)"))
    end
    return Player
end

local GAMEPLAY_STATICS = "/Script/Engine.Default__GameplayStatics"
local VISIBLE, COLLAPSED = 0, 1 -- ESlateVisibility

-- The game's own screen stack (module HMQScreen), which owns input in this game (RE-166).
local function ScreenManager()
    local Manager = nil
    pcall(function()
        for _, M in ipairs(FindAllOf("HMQScreenManager") or {}) do
            if Valid(M) and not M:GetFullName():find("Default__", 1, true) then
                Manager = M
                break
            end
        end
    end)
    return Manager
end

local function TextOf(Value)
    if type(Value) == "string" then return Value end
    local Ok, Text = pcall(function() return Value:ToString() end)
    return Ok and Text or tostring(Value)
end

-- Every copy of the menu still showing: on the screen and not collapsed.
local function MenusShowing()
    local Count = 0
    pcall(function()
        for _, W in ipairs(FindAllOf("WBP_MegaDebug_C") or {}) do
            if Valid(W) and W:IsInViewport() and W:GetVisibility() ~= COLLAPSED then Count = Count + 1 end
        end
    end)
    return Count
end

-- What can hold the player after the menu (RE-166), logged at every close and by md_unstuck: the
-- controller's id (Set controller), the pawn's class and first person, the pawn's control flags (a
-- teleport sets them), the top game screen and the pause, the input holds, and the menus showing.
local function Report(Ar, Player, Label)
    local Parts = {}
    local function Add(Key, F)
        local Ok, Value = pcall(F)
        Parts[#Parts + 1] = Key .. " " .. ((Ok and Value ~= nil) and tostring(Value) or "unreadable")
    end
    local Pawn, Manager = nil, ScreenManager()
    pcall(function() Pawn = Player.Pawn end)
    Add("controller id", function() return Find(GAMEPLAY_STATICS):GetPlayerControllerID(Player) end)
    Add("pawn", function() return TextOf(Pawn:GetClass():GetFName()) end)
    Add("first person", function() return Player:IsInFirstPerson() end)
    Add("control flags", function() return Pawn:GetControlFlags() end)
    Add("top screen", function() return TextOf(Manager:GetTopmostScreenName()) end)
    Add("paused", function() return Manager:IsGamePaused() end)
    Add("move input ignored", function() return Player:IsMoveInputIgnored() end)
    Add("look input ignored", function() return Player:IsLookInputIgnored() end)
    Add("movement mode", function() return Pawn.CharacterMovement.MovementMode end)
    Add("menus showing", MenusShowing)
    Out(Ar, Label .. ": " .. table.concat(Parts, "; "))
end

-- Focus back the game's way: the top screen of its screen stack applies its own input mode (RE-166),
-- so a game screen opened under the menu, such as the system menu, gets it; with no screen there, the
-- game's input only.
local function GiveFocus(Ar, Player)
    if not Player then return end
    pcall(function() Player.bShowMouseCursor = false end)
    local Top = nil
    pcall(function() Top = ScreenManager():K2_GetTopmostScreen() end)
    if Valid(Top) and pcall(function() Top:FocusToScreen() end) then
        Out(Ar, "focus to the game's top screen, " .. TextOf(Top:GetFName()))
        return
    end
    local Library = Find(WIDGET_LIBRARY)
    if Library then pcall(function() Library:SetInputMode_GameOnly(Player) end) end
end

-- The holds md_unstuck undoes, and only it: each may be the game's own on purpose, such as a
-- cinematic's movement mode (RE-166), so closing the menu leaves them alone. The controller id goes back
-- to 0, first person ends, the pawn's control flags are cleared (not tried in game), the move and look
-- ignore counters are reset, the pawn's input is enabled, and a movement mode of None becomes walking.
local function GiveBack(Ar, Player)
    if not Player then
        Out(Ar, "no player controller: nothing to give back")
        return
    end
    pcall(function()
        local Statics = Find(GAMEPLAY_STATICS)
        if Statics:GetPlayerControllerID(Player) ~= 0 then Statics:SetPlayerControllerID(Player, 0) end
    end)
    pcall(function() if Player:IsInFirstPerson() then Player:DestroyFirstPersonPawn() end end)
    pcall(function() Player:ResetIgnoreMoveInput() end)
    pcall(function() Player:ResetIgnoreLookInput() end)
    local Pawn = nil
    pcall(function() Pawn = Player.Pawn end)
    if Valid(Pawn) then
        pcall(function() if Pawn:GetControlFlags() ~= 0 then Pawn:MulticastControlFlagsChanged(0) end end)
        pcall(function() Pawn:EnableInput(Player) end)
        pcall(function()
            if tonumber(Pawn.CharacterMovement.MovementMode) == 0 then Pawn.CharacterMovement:SetMovementMode(1, 0) end
        end)
    end
end

-- Every copy of the menu on the screen, ours and any other, taken off; a copy inside the HUD's own
-- hidden debug screen is not on the screen and is left alone. One that can't be removed is collapsed.
local function TakeOff(Ar)
    local Count = 0
    pcall(function()
        for _, W in ipairs(FindAllOf("WBP_MegaDebug_C") or {}) do
            if Valid(W) and W:IsInViewport() then
                Count = Count + 1
                local Removed, Err = pcall(function() W:RemoveFromParent() end)
                if not Removed then
                    Out(Ar, "RemoveFromParent failed: " .. tostring(Err) .. "; collapsed instead")
                    pcall(function() W:SetVisibility(COLLAPSED) end)
                end
            end
        end
    end)
    return Count
end

-- Closing collapses the menu and keeps it: a collapsed widget isn't painted, so it shouldn't tick, and
-- the next open shows the same one again without the 10 s build (RE-166; not tried in game). Focus goes
-- back the game's way, and what can hold the player is logged, not undone.
local function Hide(Ar)
    local Player = Controller()
    if Valid(Menu) then
        local Ok, Err = pcall(function() Menu:SetVisibility(COLLAPSED) end)
        if not Ok then
            Out(Ar, "collapsing the menu failed (" .. tostring(Err) .. "); removed instead")
            pcall(function() Menu:RemoveFromParent() end)
            Menu = nil
        end
    end
    Shown = false
    GiveFocus(Ar, Player)
    Report(Ar, Player, "menu closed")
end

local function Show(Ar)
    local Player = Info(Ar)
    if not Player then
        Out(Ar, "no player controller yet: start a cycle first")
        return
    end
    local Library = Find(WIDGET_LIBRARY)
    if not Library then
        Out(Ar, "cannot show the menu: the widget library was not found")
        return
    end
    local Again = false
    pcall(function() Again = Valid(Menu) and Menu:IsInViewport() end)
    if Again and not pcall(function() Menu:SetVisibility(VISIBLE) end) then Again = false end
    if not Again then
        local Class = MenuClass()
        if not Class then
            Out(Ar, "cannot create the menu: its class is not loaded")
            return
        end
        local Ok, Widget = pcall(function() return Library:Create(Player, Class, Player) end)
        if not Ok or not Valid(Widget) then
            Out(Ar, "Create failed: " .. tostring(Widget))
            return
        end
        local Added, Error = pcall(function() Widget:AddToViewport(100) end)
        if not Added then
            Out(Ar, "AddToViewport failed: " .. tostring(Error))
            return
        end
        Menu = Widget
    end
    -- The debug screen calls this when it becomes visible: it fills the spin boxes and gives
    -- the first button the focus.
    local Notified, NotifyError = pcall(function() Menu:NotifyBecomeVisible() end)
    if not Notified then Out(Ar, "NotifyBecomeVisible failed: " .. tostring(NotifyError)) end
    pcall(function() Player.bShowMouseCursor = true end)
    -- Mouse lock mode 0 is DoNotLock; false keeps the cursor visible while a button is held.
    local Mode, ModeError = pcall(function() Library:SetInputMode_GameAndUIEx(Player, Menu, 0, false) end)
    if not Mode then Out(Ar, "SetInputMode_GameAndUIEx failed: " .. tostring(ModeError)) end
    Shown = true
    Out(Ar, (Again and "menu shown again: " or "menu built and shown: ") .. Menu:GetFullName())
end

local LastToggle = -10 -- os.clock() at the end of the last open or close

local function Toggle(Ar)
    if Shown and Valid(Menu) then Hide(Ar) else Show(Ar) end
    LastToggle = os.clock()
end

-- The dead buttons, built again ---------------------------------------------------------------

local KISMET = "/Script/Engine.Default__KismetSystemLibrary"

-- The daily challenge and the Tower submit scores to leaderboards (RE-156 for the Tower), so these
-- commands are refused in both, as SpeedrunKit refuses srk_spawn: the Tower is biomes 13 and 14,
-- TimelessTower and TimelessTower_Open (RE-076). A biome that can't be read is refused too.
local TOWER_BIOMES = { [13] = true, [14] = true }
local HELPERS = "/Script/Returnal.Default__TouristHelperLibrary"

local function CurrentBiome(Player)
    local Biome = nil
    pcall(function() Biome = tonumber(Find(HELPERS):GetBiomeManager(Player):GetCurrentBiome()) end)
    if Biome == nil then pcall(function() Biome = tonumber(FindFirstOf("BiomeManager"):GetCurrentBiome()) end) end
    return Biome
end

local ChallengeCache = nil
local function Refused(Ar)
    if not Valid(ChallengeCache) then ChallengeCache = First({ "SocialChallengeManager" }) end
    local Ok, Active = pcall(function() return ChallengeCache:IsChallengeModeActive() end)
    if Ok and Active == true then
        Out(Ar, "refused in the daily challenge")
        return true
    end
    local Biome = CurrentBiome(Controller())
    if Biome == nil then
        Out(Ar, "refused: the biome could not be read (are you in a cycle?)")
        return true
    end
    if TOWER_BIOMES[Biome] then
        Out(Ar, "refused in the Tower")
        return true
    end
    return false
end

local function Health(Ar)
    local Player = Controller()
    local Ok, H = pcall(function() return Player.Pawn.HealthComponent end)
    if not Player or not Ok or not Valid(H) then
        Out(Ar, "no player in a cycle yet: start a cycle first")
        return nil
    end
    return H
end

-- A switch of the player's health component: flip it, then read it back, so a call that does
-- nothing in this build says so.
local function HealthSwitch(Ar, Label, Flag, Change)
    if Refused(Ar) then return end
    local H = Health(Ar)
    if not H then return end
    local Before = nil
    pcall(function() Before = H[Flag] end)
    local Want = Before ~= true
    local Ok, Err = pcall(function() H[Change](H, Want) end)
    local After = nil
    pcall(function() After = H[Flag] end)
    if not Ok then
        Out(Ar, Label .. ": " .. Change .. " failed: " .. tostring(Err))
    elseif After == Want then
        Out(Ar, Label .. ": " .. (Want and "on" or "off"))
    else
        Out(Ar, Label .. ": " .. Change .. " ran, but " .. Flag .. " reads " .. tostring(After) .. " (it may do nothing in this build)")
    end
end

-- A cheat command through the console, the way the menu's own buttons run theirs.
-- The game's developer keys (RE-163). UE4SS's CheatManagerEnablerMod, which md_spawn, md_killall and
-- md_slow need, gives the player controller a cheat manager with its debug key switch on: Space, which
-- also jumps, then toggles the stat fps and stat unit displays, M a debug mouse aim, and the digits a
-- debug enemy type. MegaDebug switches it off after each pawn restart and before each cheat command; the
-- cheat commands keep working. True when the controller has a cheat manager.
local function DebugKeysOff(PC)
    local Cheats = nil
    pcall(function() Cheats = PC.CheatManager end)
    if not Valid(Cheats) then return false end
    local On = nil
    pcall(function() On = Cheats.bDebugKeysEnabled end)
    if On == true then
        local Ok = pcall(function() Cheats.bDebugKeysEnabled = false end)
        Out(nil, "developer keys: " .. (Ok and "switched off (Space no longer toggles stat fps and stat unit, M no longer a debug mouse aim)"
            or "could not be switched off"))
    end
    return true
end

local function Cheat(Ar, Line)
    if Refused(Ar) then return false end
    local Player = Controller()
    local Kismet = Find(KISMET)
    if not Player or not Kismet then
        Out(Ar, "no player controller yet: start a cycle first")
        return false
    end
    if not DebugKeysOff(Player) then
        Out(Ar, "no cheat manager: turn on UE4SS's CheatManagerEnablerMod")
        return false
    end
    local Ran, Err = pcall(function() Kismet:ExecuteConsoleCommand(Player, Line, Player) end)
    if not Ran then Out(Ar, Line .. " failed: " .. tostring(Err)) end
    return Ran
end

local SPEEDS = { 1, 0.5, 0.25 }
local Speed = 1

local function Slow(Ar, Given)
    local Factor = tonumber(Given)
    if Given ~= nil and not Factor then
        Out(Ar, "md_slow takes a factor such as 0.5, or nothing to cycle 1, 0.5, 0.25")
        return
    end
    if not Factor then
        local Next = 1
        for i, S in ipairs(SPEEDS) do
            if S == Speed then Next = SPEEDS[i % #SPEEDS + 1] end
        end
        Factor = Next
    end
    Factor = math.max(0.05, math.min(2, Factor))
    if Cheat(Ar, "SetTimeDilation " .. tostring(Factor)) then
        Speed = Factor
        Out(Ar, "game speed: " .. tostring(Factor))
    end
end

local function Arg(FullCommand, Parameters)
    local Value = type(Parameters) == "table" and Parameters[1] or nil
    if Value == nil and type(FullCommand) == "string" then Value = FullCommand:match("^%S+%s+(%S+)") end
    return Value
end

RegisterConsoleCommandHandler("md_god", function(FullCommand, Parameters, Ar)
    HealthSwitch(Ar, "god mode", "bGodMode", "ChangeGodMode")
    return true
end)

RegisterConsoleCommandHandler("md_demigod", function(FullCommand, Parameters, Ar)
    HealthSwitch(Ar, "demigod", "bDemigodMode", "ChangeDemigodMode")
    return true
end)

RegisterConsoleCommandHandler("md_killall", function(FullCommand, Parameters, Ar)
    if Cheat(Ar, "KillAllEnemies") then Out(Ar, "KillAllEnemies sent") end
    return true
end)

RegisterConsoleCommandHandler("md_slow", function(FullCommand, Parameters, Ar)
    Slow(Ar, Arg(FullCommand, Parameters))
    return true
end)

-- Spawning ----------------------------------------------------------------------------------
-- What md_spawn knows (megadebug_spawnlist.lua, derived from RE-169): an enemy, weapon pickup, other
-- pickup or artifact by its in-game name or its class. The cheat manager's SpawnActor puts it in front
-- of you after a line trace; the list's Blueprint'...' form loads a class that isn't in memory yet
-- (RE-169). A spawned enemy gets its AI by itself, and its kills count like any kill, so spawning is
-- refused in the daily challenge and the Tower, like the other commands.

local SpawnList = nil

-- The list, from the Scripts folder: require first, then the file next to this one.
local function List()
    if SpawnList then return SpawnList end
    local Ok, Loaded = pcall(require, "megadebug_spawnlist")
    if not (Ok and type(Loaded) == "table") then
        Loaded = nil
        pcall(function()
            local Source = debug.getinfo(1, "S").source:gsub("^@", "")
            local Folder = Source:match("^(.*[/\\])[^/\\]+$")
            local Chunk = Folder and loadfile(Folder .. "megadebug_spawnlist.lua")
            if Chunk then Loaded = Chunk() end
        end)
    end
    if type(Loaded) ~= "table" then
        Out(nil, "the spawn list (megadebug_spawnlist.lua) could not be loaded")
        Loaded = {}
    end
    SpawnList = Loaded
    return SpawnList
end

local KINDS = { enemy = "enemy", enemies = "enemy", weapon = "weapon", weapons = "weapon", pickup = "pickup",
    pickups = "pickup", item = "pickup", items = "pickup", artifact = "artifact", artifacts = "artifact",
    artefact = "artifact", artefacts = "artifact" }

local function Plain(Text) return (tostring(Text):lower():gsub("[^%w]", "")) end

-- The entries a name or class means: the exact ones if there are any, else those containing it.
local function Matches(Query)
    local Q = Plain(Query)
    local Exact, Partial = {}, {}
    if Q == "" then return Exact end
    for _, E in ipairs(List()) do
        local N, C = Plain(E.name), Plain(E.class)
        if N == Q or C == Q then Exact[#Exact + 1] = E
        elseif N:find(Q, 1, true) or C:find(Q, 1, true) then Partial[#Partial + 1] = E end
    end
    return #Exact > 0 and Exact or Partial
end

-- Strength. The main game has no enemy level (RE-P004); a spawned enemy's health and damage are scaled
-- by the call the game uses for co-op, EnemyManager:DoApplyMultiplayerScalingToActor, which multiplies
-- the damage it deals and its raw maximum and current health in one go (RE-P008, RE-P022). The enemy has
-- its AI controller and its settings when the spawn call returns, for the cheat's SpawnActor and for a
-- materializer alike, and no path the game has puts a regular enemy's maximum back afterwards (RE-P022).
local XN_MAX = 100
local ManagerCache = nil

-- F on the game thread after Ms milliseconds. UE4SS runs ExecuteWithDelay's callback on its own thread,
-- without the lock its game-thread hooks take, so even a callback that only hands work back runs some
-- Lua beside the game thread's (Str4ng3's reading of UE4SS's threads, relayed by the community-mods
-- session, 24 Dec 2026). ExecuteInGameThreadWithDelay, which the installed UE4SS 4.0.0 has, counts the
-- delay on the game thread instead; ExecuteWithDelay is only the fallback.
local function Later(Ms, F)
    local function Run()
        local Ok, Err = pcall(F)
        if not Ok then Out(nil, "later: " .. tostring(Err)) end
    end
    if type(ExecuteInGameThreadWithDelay) == "function" then
        ExecuteInGameThreadWithDelay(Ms, Run)
    else
        ExecuteWithDelay(Ms, function() ExecuteInGameThread(Run) end)
    end
end

local function NotDefault(Object)
    if not Valid(Object) then return false end
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    return Ok and not tostring(Name):find("Default__", 1, true)
end

-- The enemy manager, kept while it is valid: a search of all objects costs a moment's stutter.
local function EnemyManager()
    if Valid(ManagerCache) then return ManagerCache end
    ManagerCache = nil
    local Found = nil
    pcall(function() Found = FindFirstOf("EnemyManager") end)
    if NotDefault(Found) then
        ManagerCache = Found
        return ManagerCache
    end
    pcall(function()
        for _, M in ipairs(FindAllOf("EnemyManager") or {}) do
            if NotDefault(M) then
                ManagerCache = M
                break
            end
        end
    end)
    return ManagerCache
end

-- An enemy's raw maximum, maximum and current health (RE-P022: GetMaxHealth is the adjusted maximum).
local function HealthOf(Enemy)
    local Raw, Max, Now = nil, nil, nil
    pcall(function() Raw = tonumber(Enemy.HealthComponent:GetRawMaxHealth()) end)
    pcall(function() Max = tonumber(Enemy.HealthComponent:GetMaxHealth()) end)
    pcall(function() Now = tonumber(Enemy.HealthComponent:GetHealth()) end)
    return Raw, Max, Now
end

local function Num(Value)
    if type(Value) ~= "number" then return "?" end
    if Value == math.floor(Value) then return string.format("%d", Value) end
    return string.format("%.2f", Value)
end

local function HealthText(Raw, Max, Now)
    return string.format("raw max %s, max %s, health %s", Num(Raw), Num(Max), Num(Now))
end

local function FullName(Object)
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    return Ok and tostring(Name) or "?"
end

-- xN on one enemy, at once. Only an enemy whose raw maximum is still the health component's own default
-- of 1 (its settings not applied yet, which RE-P022 says never happens after the spawn call) is waited
-- for, up to 2 s. UE4SS's log gets the enemy's full name and its health before and after, and again 3 s
-- later, applied again (health only) if anything lowered its maximum.
local function Strengthen(Enemy, Mult, Label, Waited)
    Waited = Waited or 0
    if not Valid(Enemy) then
        Out(nil, Label .. ": gone before x" .. tostring(Mult) .. " was applied")
        return
    end
    local Raw = HealthOf(Enemy)
    if (Raw == nil or Raw <= 1) and Waited < 2000 then
        Later(100, function() Strengthen(Enemy, Mult, Label, Waited + 100) end)
        return
    end
    local Manager = EnemyManager()
    if not Manager then
        Out(nil, Label .. ": x" .. tostring(Mult) .. " failed: the enemy manager was not found")
        return
    end
    local Name = FullName(Enemy)
    local R1, M1, H1 = HealthOf(Enemy)
    local Ok, Err = pcall(function() Manager:DoApplyMultiplayerScalingToActor(Enemy, Mult, Mult) end)
    if not Ok then
        Out(nil, Label .. ": x" .. tostring(Mult) .. " failed: " .. tostring(Err))
        return
    end
    local R2, M2, H2 = HealthOf(Enemy)
    Out(nil, string.format("%s x%s (%s): before %s; after %s%s", Label, tostring(Mult), Name, HealthText(R1, M1, H1),
        HealthText(R2, M2, H2), Waited > 0 and string.format(" (waited %.1f s for its settings)", Waited / 1000) or ""))
    Later(3000, function()
        if not Valid(Enemy) then
            Out(nil, Label .. ", 3 s later: gone")
            return
        end
        local R3, M3, H3 = HealthOf(Enemy)
        local Again = EnemyManager()
        if M3 and M2 and M3 > 0 and M3 < M2 * 0.99 and Again then
            local Redone = pcall(function() Again:DoApplyMultiplayerScalingToActor(Enemy, M2 / M3, 1) end)
            Out(nil, string.format("%s, 3 s later: lowered to %s; %s", Label, HealthText(R3, M3, H3),
                Redone and ("applied again: " .. HealthText(HealthOf(Enemy))) or "applying it again failed"))
        else
            Out(nil, string.format("%s, 3 s later: %s", Label, HealthText(R3, M3, H3)))
        end
    end)
end

-- "x2", "x1.5": a multiplier, or nil.
local function Multiplier(Word)
    return tonumber(tostring(Word):lower():match("^x(%d+%.?%d*)$"))
end

-- The enemies a spawn makes, caught as each is made: NotifyOnNewObject's callback runs during the
-- object's construction, on the game thread, so no search of all objects is needed (0.4.0 searched up
-- to three times per md_spawn, which made the game stutter). A class keeps its watch for the session;
-- outside a spawn of ours it does nothing.
local Catching = nil -- { seen = {}, ... } during a spawn of ours, else nil
local Watching = {} -- [class path] = whether its watch is registered

local function Watch(ClassPath)
    if Watching[ClassPath] ~= nil then return Watching[ClassPath] end
    local Ok, Err = pcall(NotifyOnNewObject, ClassPath, function(Made)
        if not Catching then return end
        pcall(function()
            if not Made:GetFullName():find("Default__", 1, true) then
                local Address = Made:GetAddress()
                if not Catching.seen[Address] then
                    Catching.seen[Address] = true
                    Catching[#Catching + 1] = Made
                end
            end
        end)
    end)
    Watching[ClassPath] = Ok
    if not Ok then Out(nil, "NotifyOnNewObject " .. ClassPath .. ": " .. tostring(Err)) end
    return Ok
end

local function ClassPathOf(E)
    local Package = E.blueprint:match("^Blueprint'([^%.']+)%.")
    return Package and (Package .. "." .. E.class .. "_C") or nil
end

local function Describe(E)
    return string.format("%s: %s (%s)%s", E.kind, E.name, E.class,
        E.refuse and (" - never spawned: " .. E.refuse) or (E.profile and (" - writes your profile: " .. E.profile) or ""))
end

local function Spawn(Ar, Rest)
    local Words = {}
    for W in tostring(Rest or ""):gmatch("%S+") do Words[#Words + 1] = W end
    local Count, Anyway, Mult = 1, false, nil
    while #Words > 1 do
        local Last = Words[#Words]
        if Last:lower() == "anyway" then
            Anyway = true
        elseif Multiplier(Last) then
            Mult = Multiplier(Last)
        elseif tonumber(Last) and math.floor(tonumber(Last)) == tonumber(Last) then
            Count = math.floor(tonumber(Last))
        else
            break
        end
        table.remove(Words)
    end
    local Name = table.concat(Words, " ")
    if Name == "" then
        Out(Ar, "md_spawn NAME [COUNT] [xN] [anyway]; md_spawnlist shows the names")
        return
    end
    if Count < 1 or Count > 10 then
        Out(Ar, "md_spawn spawns 1 to 10 at once")
        return
    end
    local Found = Matches(Name)
    if #Found == 0 then
        Out(Ar, "nothing called \"" .. Name .. "\"; md_spawnlist shows the names")
        return
    end
    if #Found > 1 then
        Out(Ar, string.format("\"%s\" means %d entries; give one's name or class:", Name, #Found))
        for i = 1, math.min(#Found, 12) do Out(Ar, "  " .. Describe(Found[i])) end
        if #Found > 12 then Out(Ar, string.format("  and %d more", #Found - 12)) end
        return
    end
    local E = Found[1]
    if E.refuse then
        Out(Ar, E.name .. " is never spawned: " .. E.refuse)
        return
    end
    if E.profile and not Anyway then
        Out(Ar, E.name .. " writes to your profile when you collect it (" .. E.profile .. "); add \"anyway\" to spawn it")
        return
    end
    if Mult and (E.kind ~= "enemy" or Mult < 0.1 or Mult > XN_MAX) then
        Out(Ar, E.kind ~= "enemy" and "xN is for enemies only" or string.format("xN takes 0.1 to %d", XN_MAX))
        return
    end
    local Path = E.kind == "enemy" and ClassPathOf(E) or nil
    Catching = (Path and Watch(Path)) and { seen = {} } or nil
    local Asked = 0
    for i = 1, Count do
        if not Cheat(Ar, "SpawnActor " .. E.blueprint) then break end
        Asked = i
    end
    local Caught = Catching
    Catching = nil
    if Asked == 0 then return end
    if not Caught then
        Out(Ar, string.format("spawned %d %s (%s) in front of you", Asked, E.name, E.class))
        if Mult then Out(Ar, "x" .. tostring(Mult) .. " not applied: the new enemies could not be watched for") end
        return
    end
    if #Caught == 0 then
        Out(Ar, string.format("SpawnActor ran, but MegaDebug saw no %s (%s) being made%s", E.name, E.class,
            Mult and "; x" .. tostring(Mult) .. " not applied" or ""))
        return
    end
    Out(Ar, string.format("spawned %d %s (%s) in front of you%s", #Caught, E.name, E.class,
        #Caught < Asked and string.format(" (%d asked for)", Asked) or ""))
    if Mult then
        Out(Ar, string.format("x%s applied; UE4SS's log has each one's health before, after and 3 s later", tostring(Mult)))
        for _, Enemy in ipairs(Caught) do Strengthen(Enemy, Mult, E.name) end
    end
end

local function ShowList(Ar, Rest)
    local Words = {}
    for W in tostring(Rest or ""):gmatch("%S+") do Words[#Words + 1] = W end
    local Kind = Words[1] and KINDS[Words[1]:lower()] or nil
    if Kind then table.remove(Words, 1) end
    local Filter = Plain(table.concat(Words, " "))
    local Shown = 0
    for _, E in ipairs(List()) do
        if (not Kind or E.kind == Kind)
            and (Filter == "" or Plain(E.name):find(Filter, 1, true) or Plain(E.class):find(Filter, 1, true)) then
            Out(Ar, Describe(E))
            Shown = Shown + 1
        end
    end
    Out(Ar, string.format("%d of %d entries", Shown, #List()))
end

-- Relays ------------------------------------------------------------------------------------
-- md_relay places the game's own enemy materializer, the red portal (or the purple one for a Malformed
-- enemy) that counts down with a growing glow and sound and then brings its enemy (RE-P001). It is placed
-- the game's own way, a deferred spawn with the enemy and the countdown set before it begins (RE-P002).
-- Its timer starts at once (bOnlySpawnIfPlayerIsInRoom off), so a spot outside the room's volume works
-- too. Like the game's, it locks the room when you are in its room and it has a clear line to you, the
-- doors can lock and the room allows it; not in Derelict Citadel or Abyssal Scar, not for a few classes,
-- and not while the game's lockdown switch is off (RE-143; SpeedrunKit's forced lockdowns turn it off in
-- random rooms). The enemy holds the lock until it dies (RE-P003).
local RELAY_BASE = "/Game/Gameplay/GameplayModifiers/EnemyMaterializer/BP_EnemyMaterializerBase"
local RELAY_ELITE = "/Game/Gameplay/GameplayModifiers/EnemyMaterializer/Elite/BP_EliteMaterializer"
local RELAY_EVENT = RELAY_BASE .. ".BP_EnemyMaterializerBase_C:OnActorMaterialized"
local LOCK_EVENT = "/Script/Returnal.ProgressManager:MulticastLockdownChanged"
local TOURIST_STATICS = "/Script/Returnal.Default__TouristGameplayStatics"
local NO_LOCK_BIOMES = { [3] = "Derelict Citadel", [5] = "Abyssal Scar" } -- EnabledInBiomes, RE-P003
local Pending = {} -- [materializer address] = { mult, name, placed }, until its enemy appears
local RelayHookDone, LockHookDone = false, false
local LastRelay = nil -- os.time() of the last relay placed; lockdowns are logged for 5 minutes after it

-- Game time (stops in a pause and slows with time dilation) and real time, in seconds (RE-P023: the
-- countdown is an engine timer in game time).
local function Times()
    local Game, Real = nil, nil
    pcall(function() Game = tonumber(Find(GAMEPLAY_STATICS):GetTimeSeconds(Controller())) end)
    pcall(function() Real = tonumber(Find(GAMEPLAY_STATICS):GetRealTimeSeconds(Controller())) end)
    return Game, Real
end

-- A Blueprint class by its package path, loaded when it isn't in memory yet. LoadAsset looks the asset
-- up by its object path, /Game/A/BP_X.BP_X; 0.4.0 gave it the package path, which it never finds.
local function ClassOf(Package)
    local Name = Package:match("([^/]+)$")
    local Path = Package .. "." .. Name .. "_C"
    local Class = Find(Path)
    if Class then return Class, nil end
    local Why = nil
    for _, Asset in ipairs({ Package .. "." .. Name, Path }) do
        local Ok, Object, Found, Loaded = pcall(LoadAsset, Asset)
        Class = Find(Path)
        if Class then return Class, nil end
        Why = Why or (Ok and string.format("LoadAsset %s: found %s, loaded %s", Asset, tostring(Found), tostring(Loaded))
            or tostring(Object))
    end
    return nil, Why
end

-- The player's room, by index and name, and the game's lockdown switch: above 0, no room locks.
local function RoomInfo(Player)
    local Index, Name, Switch = nil, nil, nil
    pcall(function() Index = tonumber(Find(TOURIST_STATICS):GetLocalPlayerRoomIndex(Player)) end)
    if Index and Index >= 0 then
        pcall(function() Name = Find(HELPERS):GetRoomNameByIndex(Player, Index):ToString() end)
    end
    pcall(function() Switch = tonumber(Find(HELPERS):GetProgressManager(Player).ManualLockdownDisableRequests) end)
    return Index, Name, Switch
end

-- Every lockdown that starts or ends within 5 minutes of the last relay, in UE4SS's log, so a test
-- shows whether the room locked.
local function RegisterLockHook(Ar)
    if LockHookDone then return end
    local Ok, Err = pcall(RegisterHook, LOCK_EVENT, function(Context, RoomIndex, NewLock)
        pcall(function()
            if not LastRelay or os.time() - LastRelay > 300 then return end
            local Index = tonumber(RoomIndex:get())
            local Name = nil
            pcall(function() Name = Find(HELPERS):GetRoomNameByIndex(Controller(), Index):ToString() end)
            Out(nil, string.format("room %s (%s) %s", tostring(Index), tostring(Name or "?"),
                NewLock:get() == true and "locked" or "unlocked"))
        end)
    end)
    LockHookDone = Ok
    if not Ok then Out(Ar, "hook " .. LOCK_EVENT .. " failed: " .. tostring(Err) .. " (lockdowns won't be logged)") end
end

-- One field of the relay before it begins; a field that cannot be written is named afterwards.
local function SetField(Actor, Field, Value, Failed)
    if not pcall(function() Actor[Field] = Value end) then Failed[#Failed + 1] = Field end
end

-- The moment a relay's enemy appears (RE-P002): the multiplier asked for, if any.
local function RegisterRelayHook(Ar)
    if RelayHookDone then return end
    local Ok, Err = pcall(RegisterHook, RELAY_EVENT, function(Context, Materialized)
        local Okay, Problem = pcall(function()
            local Placed = Context:get()
            local Want = Pending[Placed:GetAddress()]
            if not Want then return end
            Pending[Placed:GetAddress()] = nil
            local Enemy = Materialized:get()
            local Game, Real = Times()
            Out(nil, string.format("%s materialized: %s s of game time and %s s of real time after its relay was placed"
                .. " (countdown then: %s s)", Want.name,
                (Game and Want.game) and string.format("%.1f", Game - Want.game) or "?",
                (Real and Want.real) and string.format("%.1f", Real - Want.real) or tostring(os.time() - Want.placed),
                Want.left and string.format("%.1f", Want.left) or "?"))
            if Want.mult then Strengthen(Enemy, Want.mult, Want.name) end
        end)
        if not Okay then Out(nil, "after a relay: " .. tostring(Problem)) end
    end)
    RelayHookDone = Ok
    if not Ok then Out(Ar, "hook " .. RELAY_EVENT .. " failed: " .. tostring(Err) .. " (the multiplier won't apply to relays)") end
end

local function Relay(Ar, Rest)
    if Refused(Ar) then return end
    local Words = {}
    for W in tostring(Rest or ""):gmatch("%S+") do Words[#Words + 1] = W end
    local Seconds, Mult = nil, nil
    while #Words > 1 do
        local Last = Words[#Words]
        if Multiplier(Last) then
            Mult = Multiplier(Last)
        elseif tonumber(Last) then
            Seconds = tonumber(Last)
        else
            break
        end
        table.remove(Words)
    end
    local Name = table.concat(Words, " ")
    if Name == "" then
        Out(Ar, "md_relay NAME [SECONDS] [xN]; md_spawnlist enemies shows the names")
        return
    end
    if Seconds and (Seconds < 1 or Seconds > 120) then
        Out(Ar, "md_relay counts down 1 to 120 seconds")
        return
    end
    if Mult and (Mult < 0.1 or Mult > XN_MAX) then
        Out(Ar, string.format("xN takes 0.1 to %d", XN_MAX))
        return
    end
    local Found = {}
    for _, E in ipairs(Matches(Name)) do
        if E.kind == "enemy" then Found[#Found + 1] = E end
    end
    if #Found ~= 1 then
        Out(Ar, #Found == 0 and ("no enemy called \"" .. Name .. "\"; md_spawnlist enemies shows the names")
            or string.format("\"%s\" means %d enemies; give one's name or class", Name, #Found))
        for i = 1, math.min(#Found, 12) do Out(Ar, "  " .. Describe(Found[i])) end
        return
    end
    local E = Found[1]
    if E.refuse then
        Out(Ar, E.name .. " is never spawned: " .. E.refuse)
        return
    end
    local Player = Controller()
    local Pawn = nil
    pcall(function() Pawn = Player.Pawn end)
    local Statics = Find(GAMEPLAY_STATICS)
    if not (Valid(Pawn) and Statics) then
        Out(Ar, "no player in a cycle yet: start a cycle first")
        return
    end
    local Elite = E.class:find("_Elite", 1, true) ~= nil
    local Package = E.relay or (Elite and RELAY_ELITE or RELAY_BASE)
    local Shell, ShellWhy = ClassOf(Package)
    local Enemy, EnemyWhy = ClassOf(E.blueprint:match("^Blueprint'([^%.']+)%."))
    if not (Shell and Enemy) then
        Out(Ar, string.format("cannot place the relay: %s did not load (%s)", Shell and ("the class of " .. E.name)
            or ("the relay " .. Package:match("([^/]+)$")), tostring(Shell and EnemyWhy or ShellWhy)))
        return
    end
    RegisterRelayHook(Ar)
    RegisterLockHook(Ar)
    local Spot = nil
    pcall(function()
        local Here, Ahead = Pawn:K2_GetActorLocation(), Pawn:GetActorForwardVector()
        Spot = { X = Here.X + Ahead.X * 600, Y = Here.Y + Ahead.Y * 600, Z = Here.Z }
    end)
    if not Spot then
        Out(Ar, "cannot place the relay: your position could not be read")
        return
    end
    local Transform = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = Spot, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local Ok, Actor = pcall(function() return Statics:BeginDeferredActorSpawnFromClass(Player, Shell, Transform, 1, nil) end)
    if not Ok or not Valid(Actor) then
        Out(Ar, "placing the relay failed: " .. tostring(Actor))
        return
    end
    local Failed = {}
    SetField(Actor, "SpawnActorClass", Enemy, Failed)
    if Seconds then
        SetField(Actor, "MaterializeMinTime", Seconds, Failed)
        SetField(Actor, "MaterializeMaxTime", Seconds, Failed)
    end
    if Elite then SetField(Actor, "bIsEliteEnemy", true, Failed) end
    SetField(Actor, "bForceAggroOnEnemyWhenSpawned", true, Failed)
    SetField(Actor, "bOnlySpawnIfPlayerIsInRoom", false, Failed)
    local Finished, Err = pcall(function() Statics:FinishSpawningActor(Actor, Transform) end)
    if not Finished then
        Out(Ar, "finishing the relay failed: " .. tostring(Err))
        return
    end
    LastRelay = os.time()
    local Left = nil
    pcall(function() Left = tonumber(Actor.TimeLeftUntilMaterialize) end)
    local Game, Real = Times()
    pcall(function()
        Pending[Actor:GetAddress()] = { mult = Mult, name = E.name, placed = LastRelay, game = Game, real = Real, left = Left }
    end)
    Out(Ar, string.format("%s relay placed 6 m ahead (%s): %s comes in %s%s", Elite and "purple" or "red",
        Package:match("([^/]+)$"), E.name,
        Seconds and (tostring(Seconds) .. " s") or ((E.relaytime or (Elite and "3" or "15 to 30")) .. " s (the game's own)"),
        Mult and string.format(", with health and damage x%s", tostring(Mult)) or ""))
    if Left then
        Out(Ar, Left > 0 and string.format("its countdown runs: %.0f s left", Left)
            or "its countdown has not started: it waits until you enter its room")
    end
    local Index, Room, Switch = RoomInfo(Player)
    local Biome = CurrentBiome(Player)
    if E.relaylock == false then
        Out(Ar, "this relay never locks the room, as in the game")
    elseif Biome and NO_LOCK_BIOMES[Biome] then
        Out(Ar, "no lockdown: relays don't lock rooms in " .. NO_LOCK_BIOMES[Biome])
    elseif Switch and Switch > 0 then
        Out(Ar, string.format("no lockdown here: the game's lockdown switch is off (ManualLockdownDisableRequests %d; "
            .. "SpeedrunKit's forced lockdowns do this in random rooms)", Switch))
    else
        Out(Ar, string.format("you are in room %s (%s): it locks once it has a clear line to you, if this room can lock",
            tostring(Index or "?"), tostring(Room or "?")))
    end
    if #Failed > 0 then Out(Ar, "could not set: " .. table.concat(Failed, ", ")) end
end

-- Biomes -------------------------------------------------------------------------------------
-- md_biome takes you to a biome the way a biome door does: BiomeTransitionManager:EnterBiome_Async with
-- the biome's config (RE-079; SpeedrunKit's srk_biome until SpeedrunKit 0.5.0 kept only what a run
-- needs). It is a real biome switch, so the game may write story progress into your save.
local BIOMES = {
    { name = "Overgrown Ruins", internal = "AlienForest" },
    { name = "Crimson Wastes", internal = "CrimsonDesert" },
    { name = "Derelict Citadel", internal = "Citadel" },
    { name = "Echoing Ruins", internal = "Swamp" },
    { name = "Fractured Wastes", internal = "IceComplex" },
    { name = "Abyssal Scar", internal = "UnderwaterRuins" },
}
local TRANSITION_RESULTS = { [0] = "done", [1] = "ignored by the game", [2] = "delayed by the game" }

-- A biome by its number in run order (1 to 6), its name or its internal name, "BC_" or not.
local function BiomeOf(Words)
    local W = Plain(Words or "")
    if W == "" then return nil end
    local N = tonumber(W)
    if N then return BIOMES[N] end
    for _, B in ipairs(BIOMES) do
        if W == Plain(B.name) or W == Plain(B.internal) or W == Plain("BC_" .. B.internal) then return B end
    end
    return nil
end

local function GoToBiome(Ar, Rest)
    local B = BiomeOf(Rest)
    if not B then
        local List = {}
        for i, X in ipairs(BIOMES) do List[i] = i .. " " .. X.name end
        Out(Ar, "md_biome 1-6 or a name takes you to that biome, the way a biome door does: " .. table.concat(List, ", "))
        return
    end
    if Refused(Ar) then return end
    local Player = Controller()
    local Path = "/Game/Gameplay/Biomes/BC_" .. B.internal .. ".BC_" .. B.internal
    local Config = Find(Path)
    if not Config then
        pcall(LoadAsset, Path)
        Config = Find(Path)
    end
    if not Config then
        Out(Ar, "not switched: the biome config " .. Path .. " could not be loaded")
        return
    end
    local Transition = nil
    pcall(function() Transition = Find(HELPERS):GetBiomeManager(Player):GetBiomeTransitionManager() end)
    if not Valid(Transition) then
        Out(Ar, "not switched: the biome transition manager was not found")
        return
    end
    local Ok, Result = pcall(function() return tonumber(Transition:EnterBiome_Async(Config, 2, NAME_None)) end)
    Out(Ar, string.format("md_biome %s (BC_%s): %s", B.name, B.internal,
        Ok and (TRANSITION_RESULTS[Result] or tostring(Result)) or ("failed: " .. tostring(Result))))
end

local function RestOf(FullCommand)
    return type(FullCommand) == "string" and (FullCommand:match("^%S+%s+(.-)%s*$") or "") or ""
end

RegisterConsoleCommandHandler("md_spawn", function(FullCommand, Parameters, Ar)
    Spawn(Ar, RestOf(FullCommand))
    return true
end)

RegisterConsoleCommandHandler("md_relay", function(FullCommand, Parameters, Ar)
    Relay(Ar, RestOf(FullCommand))
    return true
end)

RegisterConsoleCommandHandler("md_spawnlist", function(FullCommand, Parameters, Ar)
    ShowList(Ar, RestOf(FullCommand))
    return true
end)

-- The way out if you are ever left stuck: every copy of the menu off the screen, every hold undone,
-- focus back, and the state logged before and after. Allowed anywhere, since it only gives back.
RegisterConsoleCommandHandler("md_biome", function(FullCommand, Parameters, Ar)
    GoToBiome(Ar, RestOf(FullCommand))
    return true
end)

RegisterConsoleCommandHandler("md_unstuck", function(FullCommand, Parameters, Ar)
    local Player = Controller()
    Report(Ar, Player, "before md_unstuck")
    local Count = TakeOff(Ar)
    Menu, Shown = nil, false
    GiveBack(Ar, Player)
    GiveFocus(Ar, Player)
    Report(Ar, Player, string.format("after md_unstuck (%d menu%s taken off)", Count, Count == 1 and "" or "s"))
    return true
end)

RegisterConsoleCommandHandler("megadebug", function(FullCommand, Parameters, Ar)
    Toggle(Ar)
    return true
end)

RegisterConsoleCommandHandler("megadebug_info", function(FullCommand, Parameters, Ar)
    Info(Ar)
    return true
end)

-- Key callbacks run off the game thread; the calls themselves must happen on it. The game stands still
-- about 10 s while the menu builds, and F2 presses in that time queue up: one within a second of the
-- last open or close is one of those, and is dropped.
RegisterKeyBind(Key.F2, function()
    ExecuteInGameThread(function()
        if os.clock() - LastToggle < 1 then return end
        Toggle(nil)
    end)
end)

-- After each pawn restart, and 2 s later if the cheat manager wasn't made yet (UE4SS's enabler makes it
-- in a ClientRestart hook of its own).
local OkRestart, ErrRestart = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context)
    local PC = nil
    pcall(function() PC = Context:get() end)
    if not DebugKeysOff(PC) then Later(2000, function() DebugKeysOff(PC) end) end
end)
if not OkRestart then print(TAG .. " hook ClientRestart failed: " .. tostring(ErrRestart) .. "\n") end

print(TAG .. " delays: " .. (type(ExecuteInGameThreadWithDelay) == "function" and "on the game thread (ExecuteInGameThreadWithDelay)"
    or "ExecuteWithDelay, then the game thread (this UE4SS has no ExecuteInGameThreadWithDelay)") .. "\n")
print(TAG .. " 0.5.0 loaded: megadebug (F2), megadebug_info, md_god, md_demigod, md_killall, md_slow, md_spawn, md_relay, md_spawnlist, md_biome, md_unstuck\n")
