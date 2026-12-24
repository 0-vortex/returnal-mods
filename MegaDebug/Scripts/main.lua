-- MegaDebug 0.1.1 (23 Dec 2026): shows Returnal's own in-game developer menu, "Mega Debug". NOT RUN YET.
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

local function Hide(Ar)
    local Player = Controller()
    pcall(function() Menu:RemoveFromParent() end)
    Menu = nil
    if Player then
        local Library = Find(WIDGET_LIBRARY)
        if Library then pcall(function() Library:SetInputMode_GameOnly(Player) end) end
        pcall(function() Player.bShowMouseCursor = false end)
    end
    Out(Ar, "menu removed")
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

print(TAG .. " loaded: megadebug (F2), megadebug_info\n")
