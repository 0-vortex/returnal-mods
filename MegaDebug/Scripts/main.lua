-- MegaDebug 0.3.0 (24 Dec 2026): shows Returnal's own in-game developer menu, "Mega Debug", and its dead
-- buttons as console commands, spawning included.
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
--   md_spawn NAME [COUNT] [anyway]  spawn an enemy, weapon, pickup or artifact in front of you (up to 10);
--                    "anyway" for a pickup that writes to your profile when collected
--   md_spawnlist [enemies|weapons|pickups|artifacts] [WORDS]  what md_spawn knows, with filters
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

local function Controller()
    return First({ "BP_PlayerController_C", "TouristPlayerController", "PlayerController" })
end

-- The menu's class. It is loaded with the HUD's Blueprint, which names the debug screen as its
-- DebugHUDWidgetClass; LoadAsset is the fallback where it is not.
local function MenuClass()
    local Class = Find(MENU_CLASS)
    if Class then return Class end
    pcall(function() LoadAsset(MENU_PACKAGE) end)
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

local function Refused(Ar)
    local Ok, Active = pcall(function() return FindFirstOf("SocialChallengeManager"):IsChallengeModeActive() end)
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
local function Cheat(Ar, Line)
    if Refused(Ar) then return false end
    local Player = Controller()
    local Kismet = Find(KISMET)
    if not Player or not Kismet then
        Out(Ar, "no player controller yet: start a cycle first")
        return false
    end
    local Ok, Cheats = pcall(function() return Player.CheatManager end)
    if not Ok or not Valid(Cheats) then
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

local function Describe(E)
    return string.format("%s: %s (%s)%s", E.kind, E.name, E.class,
        E.refuse and (" - never spawned: " .. E.refuse) or (E.profile and (" - writes your profile: " .. E.profile) or ""))
end

local function Spawn(Ar, Rest)
    local Words = {}
    for W in tostring(Rest or ""):gmatch("%S+") do Words[#Words + 1] = W end
    local Count, Anyway = 1, false
    while #Words > 1 do
        local Last = Words[#Words]
        if Last:lower() == "anyway" then
            Anyway = true
        elseif tonumber(Last) and math.floor(tonumber(Last)) == tonumber(Last) then
            Count = math.floor(tonumber(Last))
        else
            break
        end
        table.remove(Words)
    end
    local Name = table.concat(Words, " ")
    if Name == "" then
        Out(Ar, "md_spawn NAME [COUNT] [anyway]; md_spawnlist shows the names")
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
    for i = 1, Count do
        if not Cheat(Ar, "SpawnActor " .. E.blueprint) then return end
    end
    Out(Ar, string.format("spawned %d %s (%s) in front of you", Count, E.name, E.class))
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

local function RestOf(FullCommand)
    return type(FullCommand) == "string" and (FullCommand:match("^%S+%s+(.-)%s*$") or "") or ""
end

RegisterConsoleCommandHandler("md_spawn", function(FullCommand, Parameters, Ar)
    Spawn(Ar, RestOf(FullCommand))
    return true
end)

RegisterConsoleCommandHandler("md_spawnlist", function(FullCommand, Parameters, Ar)
    ShowList(Ar, RestOf(FullCommand))
    return true
end)

-- The way out if you are ever left stuck: every copy of the menu off the screen, every hold undone,
-- focus back, and the state logged before and after. Allowed anywhere, since it only gives back.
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

print(TAG .. " 0.3.0 loaded: megadebug (F2), megadebug_info, md_god, md_demigod, md_killall, md_slow, md_spawn, md_spawnlist, md_unstuck\n")
