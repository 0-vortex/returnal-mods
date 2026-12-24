-- MegaDebug 0.2.1 (24 Dec 2026): shows Returnal's own in-game developer menu, "Mega Debug", and four of
-- its dead buttons as console commands.
--   0.2.1: closing gives input back. In 0.2.0 the menu went, but the player was left stuck (24 Dec, in
--          game): the menu's Tick stops the player's movement every frame (RE-105), and that stayed.
--          Closing now undoes the usual ways, logs what it found, and md_unstuck does the same alone.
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
--   md_unstuck       give input and movement back, and take any copy of the menu off the screen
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

local Menu = nil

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
    Out(Ar, "menu: " .. (Valid(Menu) and "shown" or "not shown"))
    if Player then
        local Ok, Cheats = pcall(function() return Player.CheatManager end)
        Out(Ar, "cheat manager: " .. ((Ok and Valid(Cheats)) and Cheats:GetFullName() or "none (the menu's console-command buttons will do nothing)"))
    end
    return Player
end

-- What the menu may have left behind. Its Tick stops the player's movement every frame (RE-105); which
-- call it makes is not read yet, so the usual ways are undone: the input mode and cursor, the
-- controller's move and look ignore counters, the pawn's input, and a movement mode of None. The log
-- says what was found, so the next run tells which one it was.
local function GiveBack(Ar, Player)
    if not Player then
        Out(Ar, "no player controller: nothing to give back")
        return
    end
    local Library = Find(WIDGET_LIBRARY)
    if Library then pcall(function() Library:SetInputMode_GameOnly(Player) end) end
    pcall(function() Player.bShowMouseCursor = false end)
    local Ignored = nil
    pcall(function() Ignored = Player:IsMoveInputIgnored() end)
    pcall(function() Player:ResetIgnoreMoveInput() end)
    pcall(function() Player:ResetIgnoreLookInput() end)
    local Pawn, Mode = nil, nil
    pcall(function() Pawn = Player.Pawn end)
    if Valid(Pawn) then
        pcall(function() Pawn:EnableInput(Player) end)
        pcall(function() Mode = tonumber(Pawn.CharacterMovement.MovementMode) end)
        if Mode == 0 then pcall(function() Pawn.CharacterMovement:SetMovementMode(1, 0) end) end
    end
    Out(Ar, string.format("input given back: move input was %s; movement mode was %s",
        Ignored == nil and "unreadable" or (Ignored and "ignored" or "not ignored"),
        Mode == nil and "unreadable" or (Mode == 0 and "0, None (set to walking)" or tostring(Mode))))
end

-- Every copy of the menu on the screen, ours and any other; a copy inside the HUD's own hidden debug
-- screen is not on the screen and is left alone. One that can't be removed is collapsed.
local function TakeOff(Ar)
    local Count = 0
    pcall(function()
        for _, W in ipairs(FindAllOf("WBP_MegaDebug_C") or {}) do
            if Valid(W) and W:IsInViewport() then
                Count = Count + 1
                local Removed, Err = pcall(function() W:RemoveFromParent() end)
                if not Removed then
                    Out(Ar, "RemoveFromParent failed: " .. tostring(Err) .. "; collapsed instead")
                    pcall(function() W:SetVisibility(1) end)
                end
            end
        end
    end)
    return Count
end

local function Hide(Ar)
    local Player = Controller()
    if Valid(Menu) then
        local Removed, Err = pcall(function() Menu:RemoveFromParent() end)
        if not Removed then Out(Ar, "RemoveFromParent failed: " .. tostring(Err)) end
    end
    local Others = TakeOff(Ar)
    Menu = nil
    GiveBack(Ar, Player)
    Out(Ar, "menu removed" .. (Others > 0 and string.format("; %d more on the screen taken off", Others) or ""))
end

local function Show(Ar)
    local Player = Info(Ar)
    if not Player then
        Out(Ar, "no player controller yet: start a cycle first")
        return
    end
    local Library = Find(WIDGET_LIBRARY)
    local Class = MenuClass()
    if not Library or not Class then
        Out(Ar, "cannot create the menu: " .. (Library and "its class is not loaded" or "the widget library was not found"))
        return
    end
    local Ok, Widget = pcall(function() return Library:Create(Player, Class, Player) end)
    if not Ok or not Valid(Widget) then
        Out(Ar, "Create failed: " .. tostring(Widget))
        return
    end
    Menu = Widget
    local Added, Error = pcall(function() Widget:AddToViewport(100) end)
    if not Added then
        Out(Ar, "AddToViewport failed: " .. tostring(Error))
        Menu = nil
        return
    end
    -- The debug screen calls this when it becomes visible: it fills the spin boxes and gives
    -- the first button the focus.
    local Notified, NotifyError = pcall(function() Widget:NotifyBecomeVisible() end)
    if not Notified then Out(Ar, "NotifyBecomeVisible failed: " .. tostring(NotifyError)) end
    pcall(function() Player.bShowMouseCursor = true end)
    -- Mouse lock mode 0 is DoNotLock; false keeps the cursor visible while a button is held.
    local Mode, ModeError = pcall(function() Library:SetInputMode_GameAndUIEx(Player, Widget, 0, false) end)
    if not Mode then Out(Ar, "SetInputMode_GameAndUIEx failed: " .. tostring(ModeError)) end
    Out(Ar, "menu shown: " .. Widget:GetFullName())
end

local function Toggle(Ar)
    if Valid(Menu) then Hide(Ar) else Show(Ar) end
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

-- The way out if the menu ever leaves you stuck: allowed anywhere, since it only gives back.
RegisterConsoleCommandHandler("md_unstuck", function(FullCommand, Parameters, Ar)
    Hide(Ar)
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

-- Key callbacks run off the game thread; the calls themselves must happen on it.
RegisterKeyBind(Key.F2, function()
    ExecuteInGameThread(function()
        Toggle(nil)
    end)
end)

print(TAG .. " 0.2.1 loaded: megadebug (F2), megadebug_info, md_god, md_demigod, md_killall, md_slow, md_unstuck\n")
