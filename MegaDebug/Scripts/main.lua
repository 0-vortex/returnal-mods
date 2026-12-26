-- MegaDebug 0.8.0 (26 Dec 2026): shows Returnal's own in-game developer menu, "Mega Debug", as the game's own
-- screen, and its dead buttons and more as console commands.
--   0.8.0: a line "MegaDebug : 0" in Mods/mods.txt switches the mod off (common/mods_switch.lua).
--   0.7.0: md_spawn also takes an enemy's class path, /Game/.../BP_X.BP_X_C (or /Game/.../BP_X, or the
--          list's Blueprint'...' form), for the enemies md_spawnlist doesn't have, among them the seventeen
--          classes the game never spawns (RE-P059). The class is loaded and checked first: it is spawned
--          only when its class chain reaches the game's enemy base, EnemyBase, and no boss class (the eight,
--          or BP_BossBase); a class whose chain can't be read is not spawned. The developer menu's enemy
--          blacklist, which md_spawnlist keeps for BP_CD_Turret, only filters the menu's own dropdown
--          (RE-P059), so a class path passes it. The spawn is the cheat manager's SpawnActor, as for a name.
--          On the stand-in only (md-tests); none of the seventeen has been spawned in game yet.
--   0.6.1: md_killall and md_onehit never end or drain a boss. A boss's own death handler unlocks its
--          trophy and adds to the profile's Stats whoever killed it (RE-P039), and 0.6.0 left alone only
--          the enemies the game's IsBoss called bosses, and ended an enemy when that call failed. The
--          Judge's turrets were open to both: BP_JudgeTurret's own IsBoss says no, and the game's boss
--          fight test never counts them, nor Theia, nor a story boss before its combat starts. Now an
--          enemy is also a boss by its class: one of the eight boss classes, or any class derived from
--          BP_BossBase, by IsA or by its class chain; an enemy whose class can't be checked is left alone
--          too. md_killall names the bosses it left alone, and megadebug_info tries the check on your own
--          character, so a launch shows whether this UE4SS answers it. tools/lua/md-tests.lua runs the three
--          on a stand-in for UE4SS (docker compose run --rm md-tests); none of it has run in game yet.
--   0.6.0: the menu is the game's debug screen WBP_DebugUIBase, pushed on the game's own screen stack (RE-167),
--          the route Str4ng3's "a Str4ng3 MOD" (Nexus 111) takes: the stack sets UI-only input, the cursor and
--          the focus while the screen is up, and gives game input back when it is popped. F2 and megadebug
--          pop it, and so does the screen's own close (F6, or pad B held), which ends in an empty HUD function
--          in this build (RE-166) and now reaches MegaDebug through a hook. Between opens the HUD's own
--          DebugScreen slot keeps the screen (RE-P040), and pushed again it skips the menu's set-up, so only
--          the first open in a world stands the game still for long (RE-P035). The menu doesn't open in the
--          daily challenge or the Tower. 0.5.0's own copy of the menu is the fallback when the screen can't
--          be pushed. md_unstuck pops the screen too, and "md_unstuck all" pops every screen. New, after
--          Str4ng3's techniques: md_give, md_money, md_ability, md_invisible, md_duodemigod, md_enemygod,
--          md_onehit, each kept from writing the profile's statistics or an achievement (RE-P037, RE-P039):
--          md_money writes the obolites without AddMoney; md_give and md_spawn clear a pickup's statistics
--          switch, and neither hands out what unlocks a trophy however it is reached (what raises maximum
--          health, a parasite) or ether; there is no ether command. md_killall and md_slow did nothing: the
--          cheats KillAllEnemies and SetTimeDilation end in an empty function in this build (RE-194).
--          md_killall now ends each enemy through its health component, and md_slow adds a request to the
--          game's own time dilation manager (RE-P036, RE-P041); neither needs a cheat manager any more.
--          md_spawn loads a class before watching for it, so xN also works for an enemy not in memory yet.
--          Ran in game on 25 Dec: the screen route, the instant reopens, the menu's own close key, md_slow,
--          md_money, md_give, md_spawn's cleared switch, md_ability and md_killall, by the log (README).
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
-- The menu ships as the widget UI/DebugUI/WBP_MegaDebug, inside the debug screen UI/DebugUI/WBP_DebugUIBase,
-- the one of the 16 widgets there that is a screen of the game's screen stack (module HMQScreen; RE-164). In
-- development F6, or both sticks held, ran the cheat command OpenDebugMenu, which asked the HUD to toggle
-- that screen. In the retail build the engine no longer runs debug key bindings and the HUD's ToggleDebugHUD
-- is an empty function, so nothing shows it (returnal-save-editor, research/reverse-engineering/README.md,
-- RE-105). MegaDebug asks the game's screen manager to push the screen by its class and to pop it again, as
-- the game does with its own menus (RE-167). It writes no files.
--
--   megadebug        show the menu, or take it away again (console command, or F2)
--   megadebug_info   print what the mod can see; changes nothing
--   md_god           god mode on or off: you take no damage
--   md_demigod       demigod on or off: you take damage but don't die
--   md_duodemigod    the co-op demigod switch on or off
--   md_invisible     enemies can't see you, or can again (until your character is replaced)
--   md_killall       end every enemy there is now but the bosses, and name the bosses left alone
--   md_enemygod      enemies take no damage, new ones too, until you give the command again
--   md_onehit        enemies drop to 0.01 health, new ones too, until you give the command again
--   md_slow [x]      the game's speed: 1, 0.5, 0.25, then 1 again; or the factor given (0.05 to 2)
--   md_money [N]     N obolites (1000 if none given)
--   md_ability [NAME [LEVEL] | all | reset]  your abilities' levels, kept after a death or a new biome
--   md_give NAME [COUNT] [anyway]  a pickup or artifact straight into your inventory (up to 10)
--   md_spawn NAME [COUNT] [xN] [anyway]  spawn an enemy, weapon, pickup or artifact in front of you (up to 10);
--                    "anyway" for a pickup that writes to your profile when collected; NAME can also be an
--                    enemy's class path, /Game/.../BP_X.BP_X_C, for one md_spawnlist doesn't have
--   md_spawnlist [enemies|weapons|pickups|artifacts] [WORDS]  what md_spawn and md_give know, with filters
--   md_relay NAME [SECONDS] [xN]  the game's materializer for that enemy 6 m ahead: a countdown, then the enemy
--   xN, after md_spawn or md_relay for an enemy: its health and damage times N (0.1 to 100)
--   md_biome 1-6|NAME  that biome, the way a biome door does (a real switch: back up your save first)
--   md_unstuck [all]  the menu's screen popped (every screen with "all"), MegaDebug's own copies of the menu
--                    off the screen, and every hold on your input undone
-- Every command but megadebug_info and md_unstuck is refused in the daily challenge and in the Tower, which
-- both submit scores, and the menu doesn't open there. No command writes a score, a statistic or an
-- achievement itself; what you do next counts as in normal play: an enemy md_spawn or md_relay brings
-- counts as a kill when you end it, and a pickup marks itself found when collected.
--
-- The menu's controls are the game's own. Many are empty in this build, and some write to the save:
-- Reset Save, the developer-save buttons, Max/Reset abilities, the ciphers box, Start Challenge.
-- Use a separate save folder (-saveddirsuffix=<name>) and keep Steam offline. RE-105 lists every control.
--
-- Credits: the screen route, the walk-over give, and the calls behind md_money, md_ability, md_invisible,
-- md_duodemigod, md_enemygod, md_onehit and the new md_killall are Str4ng3us's findings, from
-- their "a Str4ng3 MOD" (Nexus 111), described here in our own words; none of their code is used.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local TAG = "[MegaDebug]"
local VERSION = "0.8.0"
-- The debug screen: of the 16 widgets under UI/DebugUI only this one is a screen of the game's stack (RE-164).
local SCREEN_PACKAGE = "/Game/UI/DebugUI/WBP_DebugUIBase"
local SCREEN_CLASS = SCREEN_PACKAGE .. ".WBP_DebugUIBase_C"
local SCREEN_NAME = "MegaDebug" -- its ScreenName, which a pop looks for (RE-167)
local SCREEN_LIBRARY = "/Script/HMQScreen.Default__HMQScreenBlueprintLibrary"
-- The menu inside it, which 0.5.0 created and showed by itself; the fallback now.
local MENU_CLASS = "/Game/UI/DebugUI/WBP_MegaDebug.WBP_MegaDebug_C"
local MENU_PACKAGE = "/Game/UI/DebugUI/WBP_MegaDebug"
local WIDGET_LIBRARY = "/Script/UMG.Default__WidgetBlueprintLibrary"
local GAMEPLAY_STATICS = "/Script/Engine.Default__GameplayStatics"
local KISMET = "/Script/Engine.Default__KismetSystemLibrary"
local HELPERS = "/Script/Returnal.Default__TouristHelperLibrary"
local TOURIST_STATICS = "/Script/Returnal.Default__TouristGameplayStatics"
local SERVER_RELAY = "/Script/Returnal.Default__ServerRelay"
local ENEMY_MANAGER = "/Script/Returnal.Default__EnemyManager"
local DAMAGE_TYPE = "/Script/Returnal.TouristDamageType"
local VISIBLE, COLLAPSED = 0, 1 -- ESlateVisibility

-- Small helpers ------------------------------------------------------------------------------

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

local function NotDefault(Object)
    if not Valid(Object) then return false end
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    return Ok and not tostring(Name):find("Default__", 1, true)
end

local function FullName(Object)
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    return Ok and tostring(Name) or "?"
end

local function TextOf(Value)
    if type(Value) == "string" then return Value end
    local Ok, Text = pcall(function() return Value:ToString() end)
    return Ok and Text or tostring(Value)
end

local function Num(Value)
    if type(Value) ~= "number" then return "?" end
    if Value == math.floor(Value) then return string.format("%d", Value) end
    return string.format("%.2f", Value)
end

local function Plain(Text) return (tostring(Text):lower():gsub("[^%w]", "")) end

-- What follows a command's name on its line, and the same as words.
local function RestOf(FullCommand)
    return type(FullCommand) == "string" and (FullCommand:match("^%S+%s+(.-)%s*$") or "") or ""
end

local function Split(Rest)
    local Words = {}
    for W in tostring(Rest or ""):gmatch("%S+") do Words[#Words + 1] = W end
    return Words
end

local function Arg(FullCommand, Parameters)
    local Value = type(Parameters) == "table" and Parameters[1] or nil
    if Value == nil and type(FullCommand) == "string" then Value = FullCommand:match("^%S+%s+(%S+)") end
    return Value
end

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

local function PawnOf(Player)
    local Pawn = nil
    pcall(function() Pawn = Player.Pawn end)
    return Valid(Pawn) and Pawn or nil
end

-- Where the commands are refused ---------------------------------------------------------------

-- The daily challenge and the Tower submit scores to leaderboards (RE-156 for the Tower), so the commands
-- that change play are refused in both, as SpeedrunKit refuses srk_spawn: the Tower is biomes 13 and 14,
-- TimelessTower and TimelessTower_Open (RE-076). A biome that can't be read is refused too.
local TOWER_BIOMES = { [13] = true, [14] = true }

local function CurrentBiome(Player)
    local Biome = nil
    pcall(function() Biome = tonumber(Find(HELPERS):GetBiomeManager(Player):GetCurrentBiome()) end)
    if Biome == nil then pcall(function() Biome = tonumber(FindFirstOf("BiomeManager"):GetCurrentBiome()) end) end
    return Biome
end

-- The challenge manager, kept. When it isn't there, the enemy switches' sweep, which asks every second,
-- looks for it again at most every 30 s; a command always looks.
local ChallengeCache, ChallengeLooked = nil, -100
local function ChallengeManager(Throttle)
    if Valid(ChallengeCache) then return ChallengeCache end
    if Throttle and os.clock() - ChallengeLooked < 30 then return nil end
    ChallengeLooked = os.clock()
    ChallengeCache = First({ "SocialChallengeManager" })
    return ChallengeCache
end

-- Why a command that changes play is refused here, and what kind of place it is: "challenge", "tower",
-- or "unknown" when the biome can't be read (loading, the main menu). Nil where nothing is refused.
local function ScoredMode(Throttle)
    local Ok, Active = pcall(function() return ChallengeManager(Throttle):IsChallengeModeActive() end)
    if Ok and Active == true then return "refused in the daily challenge", "challenge" end
    local Biome = CurrentBiome(Controller())
    if Biome == nil then return "refused: the biome could not be read (are you in a cycle?)", "unknown" end
    if TOWER_BIOMES[Biome] then return "refused in the Tower", "tower" end
    return nil, nil
end

local function Refused(Ar)
    local Why = ScoredMode()
    if Why then Out(Ar, Why) end
    return Why ~= nil
end

-- The game's screens ----------------------------------------------------------------------------

-- The game's own screen stack (module HMQScreen), which owns input in this game (RE-166, RE-167): asked
-- of the screen library for the player, as Str4ng3's mod does, then looked for among the objects without
-- the default one; kept while it is valid (it hangs off the game's viewport).
local ScreensCache = nil
local function ScreenManager(Player)
    if Valid(ScreensCache) then return ScreensCache end
    ScreensCache = nil
    Player = Player or Controller()
    local Library = Find(SCREEN_LIBRARY)
    if Library and Player then
        local Context = PawnOf(Player) or Player
        pcall(function()
            local Manager = Library:GetScreenManager(Context)
            if NotDefault(Manager) then ScreensCache = Manager end
        end)
    end
    if not ScreensCache then
        pcall(function()
            for _, Manager in ipairs(FindAllOf("HMQScreenManager") or {}) do
                if NotDefault(Manager) then
                    ScreensCache = Manager
                    break
                end
            end
        end)
    end
    return ScreensCache
end

-- The stack holds one push or pop request at a time and carries it out at the end of its next tick
-- (RE-167).
local function ScreenPending(Manager)
    local Pending = false
    pcall(function() Pending = Manager:HasScreenPending() == true end)
    return Pending
end

local function TopScreenName(Manager)
    local Name = nil
    pcall(function() Name = TextOf(Manager:GetTopmostScreenName()) end)
    return Name
end

-- The debug screen is kept between opens in the HUD's DebugScreen, the developers' own slot for this
-- screen, which nothing in this build reads or writes (RE-P040): the collector follows it for as long as
-- the HUD lives, while the stack holds its screens only by weak pointer (RE-P035). Pushed again, the kept
-- screen skips the menu's 10 s build, since the menu does its set-up once per widget (RE-P035). It is
-- read off the live HUD each time, so MegaDebug never holds a screen the collector may have taken; a new
-- world brings a new HUD, and the next open builds the menu again.
local AskedAt = nil     -- os.clock() of the push request, until the screen is entered
local Reused = false    -- whether that push was of the kept screen
local EnteredAt = -10   -- os.clock() when the screen was last entered
local ExitArmed = false -- the screen's own close counts only from a moment after its enter
local LastToggle = -10  -- os.clock() at the last open or close request
local HookedClass = nil -- the address of the screen class whose two hooks are in

local function HudOf(Player)
    local Hud = nil
    pcall(function() Hud = Player.MyHUD end)
    if not Valid(Hud) then pcall(function() Hud = Player:GetHUD() end) end
    return Valid(Hud) and Hud or nil
end

local function KeptScreen(Player)
    local Kept = nil
    pcall(function() Kept = HudOf(Player or Controller()).DebugScreen end)
    if not Valid(Kept) then return nil end
    local Ours = false
    pcall(function() Ours = TextOf(Kept:GetClass():GetFName()) == "WBP_DebugUIBase_C" end)
    return Ours and Kept or nil
end

-- The screen into the HUD's slot, or nil to let go of it. True when the HUD took it.
local function KeepScreen(Player, NewScreen)
    local Hud = HudOf(Player)
    return Hud ~= nil and pcall(function() Hud.DebugScreen = NewScreen end)
end

-- The screen is up once the stack has entered it: its enter adds it to the viewport, and popping takes it
-- off again (RE-167). The stack's top screen being the debug screen counts too, so F2 never pushes a
-- second one if the first isn't reported in the viewport.
local function ScreenUp()
    local Up = false
    pcall(function()
        local Kept = KeptScreen()
        Up = Kept ~= nil and Kept:IsInViewport() == true
    end)
    if not Up and Valid(ScreensCache) then Up = TopScreenName(ScreensCache) == SCREEN_NAME end
    return Up
end

local Menu = nil    -- 0.5.0's way, the fallback: the menu widget of MegaDebug's own, kept between opens
local Shown = false -- whether that widget is showing now

-- Every copy of the menu MegaDebug added to the screen itself (the fallback), still showing: in the
-- viewport and not collapsed. The menu inside the debug screen is not in the viewport itself.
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
    local Pawn, Manager = PawnOf(Player), ScreenManager(Player)
    Add("controller id", function() return Find(GAMEPLAY_STATICS):GetPlayerControllerID(Player) end)
    Add("pawn", function() return TextOf(Pawn:GetClass():GetFName()) end)
    Add("first person", function() return Player:IsInFirstPerson() end)
    Add("control flags", function() return Pawn:GetControlFlags() end)
    Add("top screen", function() return TextOf(Manager:GetTopmostScreenName()) end)
    Add("paused", function() return Manager:IsGamePaused() end)
    Add("move input ignored", function() return Player:IsMoveInputIgnored() end)
    Add("look input ignored", function() return Player:IsLookInputIgnored() end)
    Add("movement mode", function() return Pawn.CharacterMovement.MovementMode end)
    Add("menu screen up", ScreenUp)
    Add("menus of MegaDebug's own showing", MenusShowing)
    Out(Ar, Label .. ": " .. table.concat(Parts, "; "))
end

-- Focus back the game's way: the top screen of its screen stack applies its own input mode (RE-166),
-- so a game screen opened under the menu, such as the system menu, gets it; with no screen there, the
-- game's input only.
local function GiveFocus(Ar, Player)
    if not Player then return end
    pcall(function() Player.bShowMouseCursor = false end)
    local Top = nil
    pcall(function() Top = ScreenManager(Player):K2_GetTopmostScreen() end)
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
    local Pawn = PawnOf(Player)
    if Pawn then
        pcall(function() if Pawn:GetControlFlags() ~= 0 then Pawn:MulticastControlFlagsChanged(0) end end)
        pcall(function() Pawn:EnableInput(Player) end)
        pcall(function()
            if tonumber(Pawn.CharacterMovement.MovementMode) == 0 then Pawn.CharacterMovement:SetMovementMode(1, 0) end
        end)
    end
end

-- Every copy of the menu that MegaDebug or another mod added to the screen itself, taken off; the menu
-- inside a debug screen is not in the viewport itself and is left to the screen's pop. One that can't be
-- removed is collapsed.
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

-- The menu as the game's screen (0.6.0) ---------------------------------------------------------

local SpeedAfterClose -- md_slow's, below: the game's speed in the close report while md_slow holds one

local function AfterClose()
    if ScreenUp() then
        Out(nil, "the menu is still on the screen after closing (top screen " .. tostring(TopScreenName(ScreenManager()) or "?")
            .. "); md_unstuck takes it off")
    end
    SpeedAfterClose()
    Report(nil, Controller(), "menu closed")
end

-- A pop is a request too, carried out at the end of the stack's next tick. It takes the debug screen off
-- the viewport and leaves game-only input with the mouse capture released (RE-167). ('MegaDebug', -1) pops
-- down to and including the debug screen, so a screen the game opened above it goes too.
local function CloseScreen(Ar, Why)
    local Manager = ScreenManager()
    if not Manager then
        Out(Ar, "cannot close the menu: the game's screen manager was not found; md_unstuck takes it off")
        return
    end
    if ScreenPending(Manager) then
        Out(Ar, "the game is changing screens: try again in a moment")
        return
    end
    local Ok, Err = pcall(function() Manager:PopScreenUntilName(FName(SCREEN_NAME), -1) end)
    if not Ok then
        Out(Ar, "closing the menu failed (PopScreenUntilName: " .. tostring(Err) .. "); md_unstuck takes it off")
        return
    end
    LastToggle = os.clock()
    Out(Ar, "menu closing" .. (Why and (" (" .. Why .. ")") or ""))
    Later(300, AfterClose)
end

-- The two events of the screen MegaDebug listens to, hooked once its class is loaded (and again if the
-- class is loaded anew): its enter, to time the build and to drop the F2 presses queued while the game
-- stood still; and ExitTriggered, the screen's own close (F6 released, or its close key, pad B, held for
-- 0.3 s), which only calls the HUD's ToggleDebugHUD, empty in this build (RE-166), so MegaDebug pops it.
local function HookScreen(Class)
    local Address = nil
    pcall(function() Address = Class:GetAddress() end)
    if Address == nil or Address == HookedClass then return end
    HookedClass = Address
    local OkEnter, ErrEnter = pcall(RegisterHook, SCREEN_CLASS .. ":ReceiveEnterScreen", function()
        EnteredAt, ExitArmed = os.clock(), false
        -- A delay on the game thread runs only once the game moves again, so a close key pressed while it
        -- stood still for the build is not taken for a close (the key reaches the screen before this runs).
        Later(250, function() ExitArmed = true end)
        if AskedAt then
            Out(nil, string.format("menu on the screen, %.1f s after it was asked for", EnteredAt - AskedAt))
            AskedAt = nil
        end
    end)
    if not OkEnter then Out(nil, "hook ReceiveEnterScreen failed: " .. tostring(ErrEnter)) end
    local OkExit, ErrExit = pcall(RegisterHook, SCREEN_CLASS .. ":ExitTriggered", function()
        if not ExitArmed then return end
        ExitArmed = false
        CloseScreen(nil, "the menu's own close key")
    end)
    if not OkExit then
        Out(nil, "hook ExitTriggered failed: " .. tostring(ErrExit) .. " (the menu's own close key does nothing)")
    end
end

-- In case the enter hook isn't in: the screen seen in the viewport, checked every second for 10 s. A kept
-- screen that doesn't come back is let go of, so the next open builds a new one.
local function CheckShown(Try)
    if not AskedAt then return end
    if ScreenUp() then
        EnteredAt = os.clock()
        Out(nil, string.format("menu on the screen (seen %.1f s after it was asked for)", EnteredAt - AskedAt))
        AskedAt = nil
        return
    end
    if Try < 10 then
        Later(1000, function() CheckShown(Try + 1) end)
        return
    end
    local Manager = ScreenManager()
    Out(nil, string.format("the game has not shown the menu after %d s (top screen %s; a screen change pending: %s); "
        .. "F2 asks again, md_unstuck clears it", Try, tostring(Manager and TopScreenName(Manager) or "?"),
        tostring(Manager and ScreenPending(Manager))))
    if Reused then
        KeepScreen(Controller(), nil)
        Out(nil, "the kept menu didn't come back, so it is let go of: the next open builds a new one")
    end
    AskedAt = nil
end

-- A push is a request: the stack carries it out at the end of its next tick. Entered, the screen draws at
-- 128, above the game's menus, applies UI-only input (so no key reaches the game, the console aside), shows
-- the cursor, and does not pause (RE-167). The first time, PushScreenByClass makes the screen and the game
-- stands still while the menu builds; after that the kept screen is pushed again with PushScreen, and its
-- enter re-arms as on the first (RE-167). False, and why, when the route can't start.
local function OpenScreen(Ar)
    local Player = Controller()
    if not Player then
        Out(Ar, "no player controller yet: start a cycle first")
        return true
    end
    local Manager = ScreenManager(Player)
    if not Manager then return false, "the game's screen manager was not found" end
    local Class, Why = ClassOf(SCREEN_PACKAGE)
    if not Class then return false, "the debug screen's class did not load (" .. tostring(Why) .. ")" end
    if ScreenPending(Manager) then
        Out(Ar, "the game is changing screens: try again in a moment")
        return true
    end
    HookScreen(Class)
    local Kept = KeptScreen(Player)
    if Kept then
        local Ok, Err = pcall(function() Manager:PushScreen(Kept) end)
        if Ok then
            AskedAt, Reused = os.clock(), true
            LastToggle = AskedAt
            Out(Ar, "menu asked for again: the game shows it at its next frame (no build this time)")
            Later(1000, function() CheckShown(1) end)
            return true
        end
        Out(Ar, "pushing the kept menu again failed (" .. tostring(Err) .. "); building a new one")
    end
    local Ok, Pushed = pcall(function() return Manager:PushScreenByClass(Class, Player) end)
    if not (Ok and Valid(Pushed)) then
        if ScreenPending(Manager) then
            AskedAt, Reused = os.clock(), false
            LastToggle = AskedAt
            Out(Ar, "the push is on its way though PushScreenByClass gave no screen, so this one can't be kept for a quick reopen")
            Later(1000, function() CheckShown(1) end)
            return true
        end
        return false, Ok and "PushScreenByClass gave no screen" or ("PushScreenByClass failed: " .. tostring(Pushed))
    end
    if not KeepScreen(Player, Pushed) then Out(Ar, "the HUD could not keep the menu, so each open builds it again") end
    AskedAt, Reused = os.clock(), false
    LastToggle = AskedAt
    Out(Ar, "menu asked for: the game shows it at its next frame, and stands still while the menu builds (about 10 s)")
    Later(1000, function() CheckShown(1) end)
    return true
end

-- The fallback: the menu shown 0.5.0's way -------------------------------------------------------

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
    local Manager = ScreenManager(Player)
    Out(Ar, "screen manager: " .. (Manager and FullName(Manager) or "not found"))
    if Manager then
        Out(Ar, "top screen: " .. tostring(TopScreenName(Manager) or "none") .. (ScreenPending(Manager) and "; a screen change pending" or ""))
    end
    Out(Ar, "debug screen class: " .. (Find(SCREEN_CLASS) and "loaded" or "not loaded yet (MegaDebug loads it when you open the menu)"))
    Out(Ar, "menu: " .. (ScreenUp() and "on the screen, as the game's screen" or (AskedAt and "asked for"
        or ((Shown and Valid(Menu)) and "shown 0.5.0's way" or (KeptScreen(Player) and "closed, kept for a quick reopen"
        or (Valid(Menu) and "0.5.0's copy kept, hidden" or "closed"))))))
    if Player then
        local Ok, Cheats = pcall(function() return Player.CheatManager end)
        Out(Ar, "cheat manager: " .. ((Ok and Valid(Cheats)) and Cheats:GetFullName()
            or "none (md_spawn and the menu's console-command buttons will do nothing)"))
    end
    return Player
end

-- Closing collapses the menu and keeps it: a collapsed widget isn't painted, so it shouldn't tick, and
-- the next open shows the same one again without the 10 s build (seen in game with 0.2.2). Focus goes
-- back the game's way, and what can hold the player is logged, not undone.
local function HideWidget(Ar)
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

local function ShowWidget(Ar)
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

-- Open or close: the game's screen first; 0.5.0's own copy only when the screen route can't start.
-- Closing works anywhere; opening is refused in the daily challenge and the Tower, like the commands:
-- the menu's money, clarity, keys and teleport change a scored run.
local function Toggle(Ar)
    if ScreenUp() then
        CloseScreen(Ar)
    elseif Shown and Valid(Menu) then
        HideWidget(Ar)
    else
        local Refusal, Kind = ScoredMode()
        if Kind == "challenge" or Kind == "tower" then
            Out(Ar, "the menu is " .. Refusal .. ": its buttons can change a scored run")
            return
        end
        local Ok, Why = OpenScreen(Ar)
        if not Ok then
            Out(Ar, "the game's screen route failed (" .. tostring(Why) .. "): showing the menu 0.5.0's way instead")
            ShowWidget(Ar)
        end
    end
    LastToggle = os.clock()
end

-- The dead buttons, built again ---------------------------------------------------------------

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

-- The game's developer keys (RE-163). UE4SS's CheatManagerEnablerMod, which md_spawn needs, gives the
-- player controller a cheat manager with its debug key switch on: Space, which also jumps, then toggles
-- the stat fps and stat unit displays, M a debug mouse aim, and the digits a debug enemy type. MegaDebug
-- switches it off after each pawn restart and before each cheat command; the cheat commands keep working.
-- True when the controller has a cheat manager.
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

-- A cheat command through the console, the way the menu's own buttons run theirs.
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

-- Enemies --------------------------------------------------------------------------------------

-- The enemy manager, kept while it is valid: the game's own static Get first, then a search of the
-- objects, which costs a moment's stutter. The manager is replaced in every biome (Str4ng3's report).
local ManagerCache = nil
local function EnemyManager()
    if Valid(ManagerCache) then return ManagerCache end
    ManagerCache = nil
    pcall(function()
        local Manager = Find(ENEMY_MANAGER):Get(Controller())
        if NotDefault(Manager) then ManagerCache = Manager end
    end)
    if ManagerCache then return ManagerCache end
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

-- The enemies there are now, from the enemy manager's own list (its Enemies array, GetEnemies() as the
-- fallback), so no search of all objects. Nil without an enemy manager.
local function EnemiesNow()
    local Manager = EnemyManager()
    if not Manager then return nil end
    local List = {}
    local function Take(Array)
        Array:ForEach(function(_, Element)
            local Ok, Enemy = pcall(function() return Element:get() end)
            if not Ok then Enemy = Element end
            if Valid(Enemy) then List[#List + 1] = Enemy end
        end)
    end
    if not pcall(function() Take(Manager.Enemies) end) or #List == 0 then
        List = {}
        pcall(function() Take(Manager:GetEnemies()) end)
    end
    return List
end

-- An enemy's health component and the health it has left.
local function HealthLeft(Enemy)
    local H, Left = nil, nil
    pcall(function() H = Enemy.HealthComponent end)
    if not Valid(H) then return nil, nil end
    pcall(function() Left = tonumber(H:GetHealth()) end)
    return H, Left
end

-- Bosses: no command ends or drains one. A boss's own death handler, BP_BossBase.NotifyonDeath, bound to
-- its health component's OnDeath, doesn't look at who killed it: it adds to the profile's Stats and, on
-- the host, unlocks the boss's trophy (RE-P039). Every boss is of a class derived from BP_BossBase; the
-- game's files have eight: the five story bosses, the Judge's turrets, Theia and the Tower's boss. An
-- enemy is a boss when its class is one of them, when the game's own IsBoss says so, or when it is a
-- BP_BossBase by IsA or by the names up its class chain. While the base class isn't loaded no class
-- derived from it is, so the eight names and IsBoss are enough then. An enemy whose class can't be read,
-- or that neither class check can be made on, is left alone as well: a check that fails never ends one
-- (0.6.0 asked IsBoss alone and ended an enemy when that call failed).
local BOSS_BASE = "/Game/Gameplay/Enemies/00_Shared/Bosses/BP_BossBase.BP_BossBase_C"
-- The eight, by the names md_spawnlist has (RE-169); the two it doesn't list by class.
local BOSS_CLASSES = { BP_FogBoss_C = "Phrike", BP_ReaperBoss_C = "Ixion", BP_JudgeBoss_C = "Nemesis",
    BP_JudgeTurret_C = "BP_JudgeTurret", BP_Musician_C = "Hyperion", BP_Guardian_C = "Ophion",
    BP_TheiaBoss_C = "BP_TheiaBoss", BP_TTBoss_C = "Algos", BP_BossBase_C = "BP_BossBase" }

-- For an enemy to leave alone, the name to show and true for a boss, false when it couldn't be checked;
-- nil for any other enemy. Base is the BP_BossBase class, Find(BOSS_BASE), looked up once by the caller:
-- nil while it isn't loaded.
local function BossName(Enemy, Base)
    local Class, Name = nil, nil
    pcall(function()
        Class = Enemy:GetClass()
        Name = TextOf(Class:GetFName())
    end)
    if type(Name) ~= "string" or Name == "" then return "unreadable", false end
    if BOSS_CLASSES[Name] then return BOSS_CLASSES[Name], true end
    local Short = (Name:gsub("_C$", ""))
    local Said = false
    pcall(function() Said = Enemy:IsBoss() == true end)
    if Said then return Short, true end
    if not Base then return nil end
    local Ok, Is = pcall(function() return Enemy:IsA(Base) end)
    if Ok and type(Is) == "boolean" then
        if Is then return Short, true end
        return nil
    end
    local Derived = nil -- true or false once the chain is read to its end
    pcall(function()
        local K = Class
        for _ = 1, 64 do
            if not Valid(K) then
                Derived = false
                return
            end
            if TextOf(K:GetFName()) == "BP_BossBase_C" then
                Derived = true
                return
            end
            K = K:GetSuperStruct()
        end
    end)
    if Derived == nil then return Short, false end
    if Derived then return Short, true end
    return nil
end

-- "A, B x2": each name once, in the order first seen, with its count when more than one.
local function Tally(Names)
    local Order, Count = {}, {}
    for _, N in ipairs(Names) do
        if not Count[N] then Order[#Order + 1] = N end
        Count[N] = (Count[N] or 0) + 1
    end
    for i, N in ipairs(Order) do
        if Count[N] > 1 then Order[i] = N .. " x" .. Count[N] end
    end
    return table.concat(Order, ", ")
end

-- What a command left alone, for the end of its console line.
local function LeftAlone(Bosses, Unchecked)
    local Text = ""
    if #Bosses > 0 then Text = string.format("; %s left alone: %s", #Bosses == 1 and "boss" or "bosses", Tally(Bosses)) end
    if #Unchecked > 0 then Text = Text .. "; not ended, the class could not be checked: " .. Tally(Unchecked) end
    return Text
end

-- For megadebug_info: the boss check's two class checks tried on your own character, which is no boss,
-- so a launch shows whether this UE4SS answers them without a boss in reach: IsA against the
-- character's own class, and its class chain read to its end.
local function BossProbe(Ar)
    local Pawn = PawnOf(Controller())
    if not Pawn then
        Out(Ar, "boss check: no character to try it on (start a cycle)")
        return
    end
    local Class = nil
    pcall(function() Class = Pawn:GetClass() end)
    local Ok, Is = pcall(function() return Pawn:IsA(Class) end)
    local Steps = nil
    pcall(function()
        local K = Class
        for i = 1, 64 do
            if not Valid(K) then
                Steps = i - 1
                return
            end
            K = K:GetSuperStruct()
        end
    end)
    local Base = Find(BOSS_BASE)
    Out(Ar, string.format("boss check: BP_BossBase %s; IsA %s; class chain %s; your character %s",
        Base and "loaded" or "not loaded (so no boss class is)", (Ok and Is == true) and "works" or "doesn't answer",
        (Steps and Steps > 0) and string.format("read, %d classes", Steps) or "not readable",
        BossName(Pawn, Base) and "counts as a boss or unchecked: md_killall and md_onehit would leave enemies alone"
            or "is no boss"))
end

-- KillAllEnemies, the cheat 0.2.0 to 0.5.0 sent, works out a room index and passes it to an empty
-- function (RE-194), so it never killed anything. Each live enemy's health component's Die ends it
-- instead, as Str4ng3's mod does. Bosses are left alone (BossName), and nothing happens during a boss
-- fight. Die makes the enemy its own killer, so the player's kill handler doesn't run: no kill
-- statistics, and no EliteKill or co-op elite flag (RE-P039). In the Tower a room emptied this way would
-- set the profile flags CleanRoom, CleanRoomMelee, QuickKill or BossSurviver (RE-P039); md_killall is
-- refused there, as every command that changes play is.
local function KillAll(Ar)
    if Refused(Ar) then return end
    local Manager = EnemyManager()
    if not Manager then
        Out(Ar, "md_killall: the enemy manager was not found (are you in a cycle?)")
        return
    end
    local Fight = false
    pcall(function() Fight = Manager:IsBossFightInProgress() == true end)
    if Fight then
        Out(Ar, "md_killall: not during a boss fight (a boss's death unlocks its trophy and writes your profile's statistics)")
        return
    end
    local Base = Find(BOSS_BASE)
    local Killed, Failed, Bosses, Unchecked = 0, 0, {}, {}
    for _, Enemy in ipairs(EnemiesNow() or {}) do
        local H, Left = HealthLeft(Enemy)
        if H and Left and Left > 0 then
            local Name, Boss = BossName(Enemy, Base)
            if Name then
                local Into = Boss and Bosses or Unchecked
                Into[#Into + 1] = Name
            elseif pcall(function() H:Die() end) then
                Killed = Killed + 1
            else
                Failed = Failed + 1
            end
        end
    end
    Out(Ar, string.format("md_killall: %d enem%s ended%s%s", Killed, Killed == 1 and "y" or "ies",
        Failed > 0 and string.format(", %d failed (Die)", Failed) or "", LeftAlone(Bosses, Unchecked)))
end

-- md_enemygod and md_onehit: one runs at a time, over the enemies there are now and, every second, over
-- the ones that came since, from the enemy manager's list. Enemy god mode is the health component's own
-- switch (ChangeGodMode), the one md_god uses on you; one-hit drains each enemy to 0.01 health
-- (HealthComponent:Drain with the game's own damage type), so the next hit ends it. Both are Str4ng3's
-- way. One-hit leaves bosses alone, as md_killall does (BossName): its next hit would end one. Both stop
-- by themselves in the daily challenge and the Tower.
local EnemyMode = nil   -- "god" or "onehit" while one runs
local GodGiven = {}     -- [address] = true for an enemy md_enemygod gave god mode; only addresses are kept
local SweepRunning = false

local function SweepOnce()
    local List = EnemiesNow() or {}
    local DamageType = Find(DAMAGE_TYPE)
    local Base = Find(BOSS_BASE)
    local Changed, Bosses, Unchecked = 0, {}, {}
    for _, Enemy in ipairs(List) do
        local H, Left = HealthLeft(Enemy)
        if H and Left and Left > 0 then
            if EnemyMode == "god" then
                local On = nil
                pcall(function() On = H.bGodMode end)
                if On ~= true and pcall(function() H:ChangeGodMode(true) end) then
                    pcall(function() GodGiven[Enemy:GetAddress()] = true end)
                    Changed = Changed + 1
                end
            elseif EnemyMode == "onehit" and DamageType and Left > 0.011 then
                local Name, Boss = BossName(Enemy, Base)
                local Raw = nil
                if Name then
                    local Into = Boss and Bosses or Unchecked
                    Into[#Into + 1] = Name
                else
                    pcall(function() Raw = tonumber(H:GetRawMaxHealth()) end)
                end
                -- A raw maximum of 1 is the component's own default: the enemy's settings aren't in yet.
                if Raw and Raw > 1 and pcall(function() H:Drain(Left - 0.01, DamageType) end) then
                    Changed = Changed + 1
                end
            end
        end
    end
    return Changed, #List, Bosses, Unchecked
end

-- Off again on the enemies there are now; the ones that died are gone, and no enemy object is kept.
local function TakeGodOff()
    local Count = 0
    for _, Enemy in ipairs(EnemiesNow() or {}) do
        local Address = nil
        pcall(function() Address = Enemy:GetAddress() end)
        if Address and GodGiven[Address] and pcall(function() Enemy.HealthComponent:ChangeGodMode(false) end) then
            Count = Count + 1
        end
    end
    GodGiven = {}
    return Count
end

local function Sweep()
    if not EnemyMode then
        SweepRunning = false
        return
    end
    local Why, Kind = ScoredMode(true)
    if Why and Kind ~= "unknown" then
        Out(nil, (EnemyMode == "god" and "md_enemygod" or "md_onehit") .. " switched off: " .. Why)
        if EnemyMode == "god" then TakeGodOff() end
        EnemyMode = nil
        SweepRunning = false
        return
    end
    if not Why then SweepOnce() end -- while the biome can't be read (a load), the tick is skipped
    Later(1000, Sweep)
end

local function EnemySwitch(Ar, Mode)
    local Command = Mode == "god" and "md_enemygod" or "md_onehit"
    if EnemyMode == Mode then
        EnemyMode = nil
        if Mode == "god" then
            Out(Ar, string.format("enemies invulnerable: off (god mode taken off %d)", TakeGodOff()))
        else
            Out(Ar, "one-hit kills: off (enemies keep the health they have now)")
        end
        return
    end
    if Refused(Ar) then return end
    if not EnemyManager() then
        Out(Ar, Command .. ": the enemy manager was not found (are you in a cycle?)")
        return
    end
    if EnemyMode == "god" then TakeGodOff() end
    if EnemyMode then Out(Ar, (EnemyMode == "god" and "md_enemygod" or "md_onehit") .. " switched off for " .. Command) end
    EnemyMode = Mode
    local Changed, Total, Bosses, Unchecked = SweepOnce()
    if Mode == "god" then
        Out(Ar, string.format("enemies invulnerable: on, %d of %d now; new ones too, every second, until md_enemygod again", Changed, Total))
    else
        Out(Ar, string.format("one-hit kills: on, %d of %d enemies drained to 0.01 health now, never a boss; new ones too, "
            .. "every second, until md_onehit again%s", Changed, Total, LeftAlone(Bosses, Unchecked)))
    end
    if not SweepRunning then
        SweepRunning = true
        Later(1000, Sweep)
    end
end

-- You: speed, money, visibility ----------------------------------------------------------------

-- The cheat SetTimeDilation, which 0.2.0 to 0.5.0 sent, sets nothing in this build (RE-194), and setting
-- the world's time dilation directly doesn't hold either: the game state's time dilation manager writes it
-- every tick from its requests (RE-P036). md_slow adds a request of its own to that manager, the way the
-- Reflex Stimulant does: HMQGameBlueprintLibrary:PushTimeDilation on the world track, held until popped
-- (DurationStay -1), changed with UpdateTimeDilation and ended with PopTimeDilation at speed 1. Requests
-- on a track multiply (RE-P041): the menu's own leaves it alone, the Reflex Stimulant's 0.4 with a 0.5 makes
-- 0.2. A new world has a new manager, so the request is forgotten there. The speed is read back from the world.
local HMQ_GAME_LIBRARY = "/Script/HMQGame.Default__HMQGameBlueprintLibrary"
local SPEEDS = { 1, 0.5, 0.25 }
local Speed = 1
local SlowRequest = nil -- { id = the request's id } while md_slow holds a speed other than 1

local function GetSpeed()
    local Player, Value = Controller(), nil
    pcall(function() Value = tonumber(Find(TOURIST_STATICS):TouristGetGlobalTimeDilation(Player)) end)
    if Value == nil then pcall(function() Value = tonumber(Find(GAMEPLAY_STATICS):GetGlobalTimeDilation(Player)) end) end
    return Value
end

-- After a restart: a new world (a new cycle, another biome) has a new manager without md_slow's request
-- and runs at normal speed, so a world speed of 1 while md_slow holds another means the request is gone.
-- It is forgotten, not popped: its id means nothing to the new manager.
local function CheckSlowAfterRestart()
    if not SlowRequest then return end
    local Now = GetSpeed()
    if Now and math.abs(Now - 1) < 0.01 then
        SlowRequest, Speed = nil, 1
        Out(nil, "md_slow's speed ended with the world it was set in")
    end
end

-- True, or false and why. A failed update or pop keeps the request, so md_slow 1 can still end it.
local function SetSpeed(Factor)
    local Library, Player = Find(HMQ_GAME_LIBRARY), Controller()
    if not (Library and Player) then return false, "the game's time dilation library was not found" end
    if SlowRequest then
        if Factor == 1 then
            local Ok, Err = pcall(function() Library:PopTimeDilation(Player, SlowRequest.id) end)
            if not Ok then return false, "PopTimeDilation: " .. tostring(Err) end
            SlowRequest = nil
            return true
        end
        local Ok, Err = pcall(function() Library:UpdateTimeDilation(Player, SlowRequest.id, Factor) end)
        if not Ok then return false, "UpdateTimeDilation: " .. tostring(Err) end
        return true
    end
    if Factor == 1 then return true end
    local Ok, Id = pcall(function()
        return Library:PushTimeDilation(Player, {
            TrackName = Library:GetTimeDilationWorldTrackName(), TimeDilation = Factor,
            DurationIn = 0.1, DurationStay = -1, DurationOut = 0.1,
            InverseTrackName = NAME_None, TagName = NAME_None, bAllowStackingOfSameTag = false,
        })
    end)
    if not Ok then return false, "PushTimeDilation: " .. tostring(Id) end
    if Id == nil then return false, "PushTimeDilation gave no request id" end
    SlowRequest = { id = Id }
    return true
end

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
    if Refused(Ar) then return end
    local Ok, Why = SetSpeed(Factor)
    if not Ok then
        Out(Ar, "md_slow: " .. tostring(Why))
        return
    end
    Speed = Factor
    Out(Ar, string.format("game speed: %s%s", tostring(Factor), Factor == 1 and " (md_slow's request ended)"
        or (SlowRequest and string.format(" (the game's time dilation manager, request %s)", tostring(SlowRequest.id)) or "")))
    Later(500, function()
        local Now = GetSpeed()
        Out(nil, string.format("game speed, half a second later: %s (md_slow asked for %s)", Now and string.format("%.2f", Now) or "?",
            tostring(Factor)))
    end)
end

SpeedAfterClose = function()
    if Speed == 1 then return end
    local Now = GetSpeed()
    Out(nil, string.format("game speed after the menu closed: %s (md_slow holds %s)", Now and string.format("%.2f", Now) or "?",
        tostring(Speed)))
end

local function InventoryOf(Ar)
    local Pawn = PawnOf(Controller())
    local Inventory = nil
    pcall(function() Inventory = Pawn.Inventory end)
    if not Valid(Inventory) then
        Out(Ar, "no player in a cycle yet: start a cycle first")
        return nil
    end
    return Inventory, Pawn
end

-- Obolites. The inventory's AddMoney, Str4ng3's way and the cheat ModifyMoney's, adds what it gives to the
-- profile's statistics, MoneyCollected and the thing statistic Currency (RE-P039), so md_money doesn't call
-- it: it writes the amount into the inventory's Keys at Currency (EInventoryKeyType 5) and calls
-- OnRep_SetKeys, which only tells the HUD (the priority session's reading, not tried). Read back with
-- GetMoney. They last for the cycle.
local CURRENCY_KEY = 5
local MONEY_MAX = 100000

-- A value read out of an array: a number, or a value to get.
local function ValueOf(V)
    if type(V) == "number" then return V end
    local Ok, X = pcall(function() return V:get() end)
    return Ok and tonumber(X) or nil
end

local function Money(Ar, Given)
    local Amount = tonumber(Given or "1000")
    if not Amount or Amount ~= math.floor(Amount) or Amount < 1 or Amount > MONEY_MAX then
        Out(Ar, string.format("md_money N gives N obolites, 1 to %d (1000 if you give none)", MONEY_MAX))
        return
    end
    if Refused(Ar) then return end
    local Inventory = InventoryOf(Ar)
    if not Inventory then return end
    local function Read() local V = nil; pcall(function() V = tonumber(Inventory:GetMoney()) end); return V end
    local Before = Read()
    if not Before then
        Out(Ar, "md_money: the obolites could not be read (GetMoney)")
        return
    end
    if Before >= MONEY_MAX then
        Out(Ar, string.format("md_money: you carry %s obolites already, the most md_money gives", Num(Before)))
        return
    end
    local Want = math.min(MONEY_MAX, Before + Amount)
    local Index = CURRENCY_KEY + 1 -- Lua counts from 1
    local Keys, Old = nil, nil
    pcall(function() Keys = Inventory.Keys end)
    pcall(function() Old = ValueOf(Keys[Index]) end)
    if Old ~= Before then
        Out(Ar, string.format("md_money: the inventory's Keys at Currency reads %s, not the %s obolites you carry, so nothing was written",
            Num(Old), Num(Before)))
        return
    end
    local Ok, Err = pcall(function() Keys[Index] = Want end)
    if not Ok then
        Out(Ar, "md_money: writing the obolites failed (" .. tostring(Err) .. ")")
        return
    end
    local After = Read()
    if After ~= Want then
        pcall(function() Keys[Index] = Old end)
        Out(Ar, string.format("md_money: the count didn't take (it reads %s after MegaDebug wrote %d), so it was put back", Num(After), Want))
        return
    end
    pcall(function() Inventory:OnRep_SetKeys() end)
    Out(Ar, string.format("obolites: %s, now %s", Num(Before), Num(After)))
end

-- Invisible to enemies: the player character's own DebugToggleEnemiesCanSee (Str4ng3's way), read back
-- from bCanBeSeenByEnemies. It lasts until the character is replaced (a death, a new biome).
local function Invisible(Ar)
    if Refused(Ar) then return end
    local Pawn = PawnOf(Controller())
    if not Pawn then
        Out(Ar, "no player in a cycle yet: start a cycle first")
        return
    end
    local function Seen()
        local Value = nil
        pcall(function() Value = Pawn.bCanBeSeenByEnemies end)
        return Value
    end
    local Before = Seen()
    local Ok, Err = pcall(function() Pawn:DebugToggleEnemiesCanSee() end)
    local After = Seen()
    if not Ok then
        Out(Ar, "md_invisible: DebugToggleEnemiesCanSee failed: " .. tostring(Err))
    elseif type(After) ~= "boolean" or After == Before then
        Out(Ar, "md_invisible: ran, but bCanBeSeenByEnemies reads " .. tostring(After) .. " (it may do nothing in this build)")
    else
        Out(Ar, "invisible to enemies: " .. (After and "off" or "on (until your character is replaced: a death, a new biome)"))
    end
end

-- Abilities -------------------------------------------------------------------------------------
-- The suit's abilities have levels on the player's ability system: 0 not owned, 1 owned, 2 the improved
-- form where there is one. Picking up an ability's pickup sets the level the same way (RE-162, RE-164).
-- MegaDebug sets it with TouristAbilitySystemComponent:SetAbilityLevel (Str4ng3's way) and writes nothing to
-- the profile, so a new character (a death, a new biome) starts with the profile's levels again: MegaDebug
-- gives its levels again after each respawn, until "md_ability reset" or the game closes. The names are
-- those of the abilities' pickups (RE-165's text table). Level 2 of the blade, the Blade Charger, only
-- unlocks a charged attack that the player's blade doesn't have, so it changes nothing (RE-162).
local ABILITY_FOLDER = "/Game/Gameplay/Abilities/"
local ABILITIES = {
    { key = "blade", class = "GA_Melee", top = 1, levels = { "Atropian Blade", "Blade Charger (changes nothing on the player's blade, RE-162)" },
      words = { sword = 1, melee = 1, atropianblade = 1, bladecharger = 2 } },
    { key = "dash", class = "GA_Dash", top = 2, levels = { "Thrustpack", "Fog Scatter, the phasing dash" },
      words = { thrustpack = 1, phasing = 2, phasingdash = 2, fogscatter = 2 } },
    { key = "hook", class = "GA_HookShot", top = 2, levels = { "Icarian Grapnel", "TR-021 \"Barbed Trail Hook\"" },
      words = { grapnel = 1, icariangrapnel = 1, hookshot = 1, barbed = 2, barbedtrailhook = 2 } },
    { key = "ballasts", class = "GA_GravitySuit", top = 1, levels = { "Hadal Ballasts" },
      words = { ballast = 1, hadalballasts = 1, gravitysuit = 1 } },
    { key = "insulators", class = "GA_EnvResistanceSuit", top = 1, levels = { "Promethean Insulators" },
      words = { prometheaninsulators = 1, envresistancesuit = 1 } },
    { key = "pressure", class = "GA_PressureSuit", top = 1, levels = { "Pressure Suit" }, words = { pressuresuit = 1 } },
    { key = "visor", class = "GA_EyeOfTruth", top = 1, levels = { "Delphic Visor" }, words = { delphicvisor = 1, eyeoftruth = 1 } },
}
local Wanted = {}      -- [ability class] = the level MegaDebug keeps on the player
local LevelBefore = {} -- [ability class] = { level, pawn }: the game's own level on that character

local function AbilityOf(Word)
    local W = Plain(Word)
    for _, A in ipairs(ABILITIES) do
        if W == A.key then return A, nil end
        if A.words[W] then return A, A.words[W] end
    end
    return nil, nil
end

local function LevelOf(Pawn, Class)
    local Level = nil
    pcall(function() Level = tonumber(Pawn.AbilitySystemComponent:GetAbilityLevel(Class)) end)
    return Level
end

-- True when the game took it: SetAbilityLevel answers false when the character's ability system has no
-- such ability at all (RE-P039).
local function SetLevel(Pawn, Class, Level)
    local Ok, Took = pcall(function() return Pawn.AbilitySystemComponent:SetAbilityLevel(Class, Level, true) end)
    if not Ok then return false, tostring(Took) end
    if Took == false then return false, "the character has no such ability (SetAbilityLevel answered false)" end
    return true
end

local function LevelName(A, Level)
    if Level == 0 then return "none" end
    return A.levels[Level] or "?"
end

-- One ability to one level, on the character now; kept for the next ones unless Keep is false.
local function ApplyAbility(Ar, Pawn, A, Level, Keep)
    local Class, Why = ClassOf(ABILITY_FOLDER .. A.class)
    if not Class then
        Out(Ar, A.key .. ": the ability's class did not load (" .. tostring(Why) .. ")")
        return false
    end
    local Old = LevelOf(Pawn, Class)
    local Here = FullName(Pawn)
    if Old ~= nil and (not LevelBefore[A.class] or LevelBefore[A.class].pawn ~= Here) then
        LevelBefore[A.class] = { level = Old, pawn = Here }
    end
    local Ok, Err = SetLevel(Pawn, Class, Level)
    local New = LevelOf(Pawn, Class)
    if not Ok then
        Out(Ar, A.key .. ": not set: " .. tostring(Err))
        return false
    end
    if Keep == false then Wanted[A.class] = nil else Wanted[A.class] = Level end
    Out(Ar, string.format("%s: level %s, now %s (%s)%s", A.key, Num(Old), Num(New), LevelName(A, New or Level),
        New ~= Level and " - the game did not take it" or ""))
    return true
end

local function ListAbilities(Ar, Pawn)
    for _, A in ipairs(ABILITIES) do
        local Class = ClassOf(ABILITY_FOLDER .. A.class)
        local Level = Class and LevelOf(Pawn, Class) or nil
        local Choices = {}
        for L, Name in ipairs(A.levels) do Choices[#Choices + 1] = L .. " " .. Name end
        Out(Ar, string.format("%s: level %s%s [0 none, %s]", A.key, Num(Level),
            Wanted[A.class] and string.format(", kept at %d by MegaDebug", Wanted[A.class]) or "", table.concat(Choices, ", ")))
    end
    Out(Ar, "md_ability NAME [LEVEL] sets one (level 1 if you give none), md_ability all gives each its top level, "
        .. "md_ability reset puts back the levels the game gave")
end

local function Ability(Ar, Rest)
    local Words = Split(Rest)
    local Pawn = PawnOf(Controller())
    if not Pawn then
        Out(Ar, "no player in a cycle yet: start a cycle first")
        return
    end
    if #Words == 0 then
        ListAbilities(Ar, Pawn)
        return
    end
    if Refused(Ar) then return end
    local Word = Words[1]:lower()
    if Word == "all" then
        for _, A in ipairs(ABILITIES) do ApplyAbility(Ar, Pawn, A, A.top) end
        return
    end
    if Word == "reset" then
        local Any = false
        for _, A in ipairs(ABILITIES) do
            if Wanted[A.class] ~= nil then
                Any = true
                local Before = LevelBefore[A.class]
                if Before and Before.pawn == FullName(Pawn) then
                    ApplyAbility(Ar, Pawn, A, Before.level, false)
                else
                    Wanted[A.class] = nil
                    Out(Ar, A.key .. ": no longer kept; this character keeps its level until it is replaced")
                end
                LevelBefore[A.class] = nil
            end
        end
        if not Any then Out(Ar, "md_ability reset: MegaDebug keeps no ability") end
        return
    end
    local Given = tonumber(Words[#Words])
    if Given then table.remove(Words) end
    local A, Implied = AbilityOf(table.concat(Words, ""))
    if not A then
        Out(Ar, "no ability called \"" .. table.concat(Words, " ") .. "\"; md_ability lists them")
        return
    end
    local Level = Given or Implied or 1
    if Level ~= math.floor(Level) or Level < 0 or Level > #A.levels then
        Out(Ar, string.format("%s takes level 0 to %d", A.key, #A.levels))
        return
    end
    ApplyAbility(Ar, Pawn, A, Level)
end

-- After a respawn: the kept levels again, unless in the daily challenge or the Tower.
local function ReapplyAbilities()
    if next(Wanted) == nil then return end
    local Pawn = PawnOf(Controller())
    if not Pawn then return end
    local Why = ScoredMode()
    if Why then
        Out(nil, "abilities not given again: " .. Why)
        return
    end
    local Done = {}
    for _, A in ipairs(ABILITIES) do
        local Level = Wanted[A.class]
        if Level then
            local Class = ClassOf(ABILITY_FOLDER .. A.class)
            local Own = Class and LevelOf(Pawn, Class) or nil
            if Own ~= nil and Own ~= Level then
                LevelBefore[A.class] = { level = Own, pawn = FullName(Pawn) }
                if SetLevel(Pawn, Class, Level) then Done[#Done + 1] = A.key .. " " .. Level end
            end
        end
    end
    if #Done > 0 then Out(nil, "abilities given again to the new character: " .. table.concat(Done, ", ")) end
end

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

-- An enemy's raw maximum, maximum and current health (RE-P022: GetMaxHealth is the adjusted maximum).
local function HealthOf(Enemy)
    local Raw, Max, Now = nil, nil, nil
    pcall(function() Raw = tonumber(Enemy.HealthComponent:GetRawMaxHealth()) end)
    pcall(function() Max = tonumber(Enemy.HealthComponent:GetMaxHealth()) end)
    pcall(function() Now = tonumber(Enemy.HealthComponent:GetHealth()) end)
    return Raw, Max, Now
end

local function HealthText(Raw, Max, Now)
    return string.format("raw max %s, max %s, health %s", Num(Raw), Num(Max), Num(Now))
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

-- The objects a spawn or a give of ours makes, caught as each is made: NotifyOnNewObject's callback runs
-- during the object's construction, on the game thread, so no search of all objects is needed (0.4.0
-- searched up to three times per md_spawn, which made the game stutter). A class keeps its watch for the
-- session; outside a spawn or give of ours, or for another class than the one being made, it does nothing.
-- NotifyOnNewObject looks the class up when the watch is registered, so the class is loaded first, and a
-- watch that could not be registered is tried again the next time (0.4.1 to 0.5.0 kept the failure).
local Catching = nil -- { path = class path, seen = {}, ... } during a spawn or give of ours, else nil
local Watching = {} -- [class path] = true once its watch is registered

local function Watch(ClassPath)
    if Watching[ClassPath] then return true end
    local Ok, Err = pcall(NotifyOnNewObject, ClassPath, function(Made)
        if not Catching or Catching.path ~= ClassPath then return end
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
    if Ok then
        Watching[ClassPath] = true
    else
        Out(nil, "NotifyOnNewObject " .. ClassPath .. ": " .. tostring(Err))
    end
    return Ok
end

local function PackageOf(E)
    return E.blueprint:match("^Blueprint'([^%.']+)%.")
end

local function ClassPathOf(E)
    local Package = PackageOf(E)
    return Package and (Package .. "." .. E.class .. "_C") or nil
end

-- Pickups never spawned nor given, since collecting them writes the profile's statistics or an
-- achievement: ether raises the ether, which adds to the statistic clarity_gained and, once that totals
-- 3, writes the achievement GainClarity (RE-P037).
local STATS_WRITERS = {
    BP_ColCur_Clarity = "collecting ether adds to the profile's statistic clarity_gained and can write the achievement GainClarity (RE-P037)",
}

-- Never spawned nor given either, since collecting them unlocks a trophy however they are reached
-- (RE-P039): what raises your maximum health, since twice the base unlocks MaxHP (the resins, the
-- Integrity Augments, the Upgrade Mechanoid, the Resin Enhancer), and a parasite, since the fifth one
-- carried unlocks MaxParasites (md_spawnlist has none, only artifacts about parasites).
local MAX_HEALTH_WORDS = { "MaxHP", "HPMax", "MaxHealth", "HealthUpgrade" }
local function TrophyRisk(E)
    for _, W in ipairs(MAX_HEALTH_WORDS) do
        if E.class:find(W, 1, true) then
            return "it raises your maximum health, and twice the base unlocks the trophy MaxHP (RE-P039)"
        end
    end
    if E.class:lower():find("parasite", 1, true) and not E.class:find("^BP_ColArt_") then
        return "it is a parasite, and the fifth one you carry unlocks the trophy MaxParasites (RE-P039)"
    end
    return nil
end

local function Never(E)
    return E.refuse or STATS_WRITERS[E.class] or TrophyRisk(E)
end

local function Describe(E)
    local Reason = Never(E)
    return string.format("%s: %s (%s)%s", E.kind, E.name, E.class,
        Reason and (" - never spawned: " .. Reason) or (E.profile and (" - writes your profile: " .. E.profile) or ""))
end

-- An enemy by its class path (0.7.0), for the classes md_spawnlist doesn't have: the seventeen the game
-- never spawns, among them (RE-P059). It takes /Game/A/BP_X.BP_X_C (the class), /Game/A/BP_X.BP_X (the
-- Blueprint), /Game/A/BP_X (its package) and the list's own Blueprint'/Game/A/BP_X.BP_X' form. The
-- package and the Blueprint's name; nil and why for a /Game/ path that doesn't fit; nil for other text.
local function PathParts(Text)
    local T = tostring(Text):match("^%s*(.-)%s*$")
    T = T:match("^%a+'(.*)'$") or T
    if T:sub(1, 6) ~= "/Game/" then return nil end
    local Package, Object = T:match("^(/Game/[%w_/]+)%.([%w_]+)$")
    if not Package then Package = T:match("^(/Game/[%w_/]+)$") end
    if not Package or Package:find("//", 1, true) or Package:sub(-1) == "/" then
        return nil, "\"" .. T .. "\" is not a class path: /Game/<folders>/BP_X.BP_X_C"
    end
    local Name = Package:match("([^/]+)$")
    if Object and Object ~= Name and Object ~= Name .. "_C" then
        return nil, string.format("%s.%s: a Blueprint's class is named after its package, %s.%s_C", Package, Object, Package, Name)
    end
    return Package, Name
end

-- Why a class is not spawned by its path, or nil. Only an enemy is: its class chain, read as the boss
-- check reads it, reaches the game's enemy base, EnemyBase, the class the developer menu fills its own
-- spawn list from (RE-P059). And no boss: none of the eight boss classes nor BP_BossBase, whose death
-- handler unlocks a trophy whoever ends the boss (RE-P039). A chain that can't be read to its end is no.
local function NotSpawnable(Class)
    local Chain, Ended = {}, false
    pcall(function()
        local K = Class
        for _ = 1, 64 do
            if not Valid(K) then
                Ended = true
                return
            end
            Chain[#Chain + 1] = TextOf(K:GetFName())
            K = K:GetSuperStruct()
        end
    end)
    if not Ended or #Chain == 0 then return "its class chain could not be read, so it can't be checked" end
    local Enemy = false
    for _, N in ipairs(Chain) do
        if BOSS_CLASSES[N] then
            return "a boss (" .. BOSS_CLASSES[N] .. "): a boss's own death handler unlocks its trophy whoever ends it (RE-P039)"
        end
        if N == "EnemyBase" then Enemy = true end
    end
    if not Enemy then return "not an enemy: its class chain (" .. table.concat(Chain, " < ") .. ") has no EnemyBase" end
    return nil
end

-- md_spawn's entry for a class path: the class loaded and checked, named as md_spawnlist names it when
-- the list has it (BP_CD_Turret, refused there by name for the menu's blacklist), and the Blueprint'...'
-- form the cheat manager's SpawnActor takes. Nil and why not.
local function PathEntry(Package, Name)
    local Class, Why = ClassOf(Package)
    if not Class then
        return nil, string.format("%s.%s_C could not be loaded%s", Package, Name, Why and ("; " .. Why) or "")
    end
    local No = NotSpawnable(Class)
    if No then return nil, Name .. " is not spawned: " .. No end
    local Display = Name
    for _, E in ipairs(List()) do
        if E.class == Name then
            Display = E.name
            break
        end
    end
    return { kind = "enemy", name = Display, class = Name, bypath = true, blueprint = "Blueprint'" .. Package .. "." .. Name .. "'" }
end

local function Spawn(Ar, Rest)
    local Words = Split(Rest)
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
        Out(Ar, "md_spawn NAME [COUNT] [xN] [anyway], or an enemy's class path for NAME; md_spawnlist shows the names")
        return
    end
    if Count < 1 or Count > 10 then
        Out(Ar, "md_spawn spawns 1 to 10 at once")
        return
    end
    local E
    local Package, PathName = PathParts(Name)
    if Package then
        local Why
        E, Why = PathEntry(Package, PathName)
        if not E then
            Out(Ar, Why)
            return
        end
        Out(nil, string.format("md_spawn by class path: %s (%s.%s_C), not from md_spawnlist; whether it works is what this "
            .. "spawn shows (RE-P059), and it may act oddly outside its own biome", E.name, Package, E.class))
    elseif PathName then
        Out(Ar, PathName)
        return
    else
        local Found = Matches(Name)
        if #Found == 0 then
            Out(Ar, "nothing called \"" .. Name .. "\"; md_spawnlist shows the names, or give an enemy's class path")
            return
        end
        if #Found > 1 then
            Out(Ar, string.format("\"%s\" means %d entries; give one's name or class:", Name, #Found))
            for i = 1, math.min(#Found, 12) do Out(Ar, "  " .. Describe(Found[i])) end
            if #Found > 12 then Out(Ar, string.format("  and %d more", #Found - 12)) end
            return
        end
        E = Found[1]
        if Never(E) then
            Out(Ar, E.name .. " is never spawned: " .. Never(E))
            return
        end
        if E.profile and not Anyway then
            Out(Ar, E.name .. " writes to your profile when you collect it (" .. E.profile .. "); add \"anyway\" to spawn it")
            return
        end
    end
    if Mult and (E.kind ~= "enemy" or Mult < 0.1 or Mult > XN_MAX) then
        Out(Ar, E.kind ~= "enemy" and "xN is for enemies only" or string.format("xN takes 0.1 to %d", XN_MAX))
        return
    end
    local Path = ClassPathOf(E)
    if Path and not Find(Path) then ClassOf(PackageOf(E)) end
    Catching = (Path and Watch(Path)) and { path = Path, seen = {} } or nil
    local Asked = 0
    for i = 1, Count do
        if not Cheat(Ar, "SpawnActor " .. E.blueprint) then break end
        Asked = i
    end
    local Caught = Catching
    Catching = nil
    if Asked == 0 then return end
    if not Caught then
        Out(Ar, string.format("spawned %d %s (%s) in front of you%s", Asked, E.name, E.class, E.kind == "enemy" and ""
            or "; it could not be watched for, so collecting it books its statistic as a found one does"))
        if Mult then Out(Ar, "x" .. tostring(Mult) .. " not applied: the new enemies could not be watched for") end
        return
    end
    if E.kind ~= "enemy" and #Caught > 0 then
        -- A pickup books a thing statistic when collected while its bStatsUpdate is set (RE-P039).
        local Kept = 0
        for _, Item in ipairs(Caught) do
            local Off = nil
            pcall(function() Item.bStatsUpdate = false end)
            pcall(function() Off = Item.bStatsUpdate end)
            if Off ~= false then Kept = Kept + 1 end
        end
        Out(Ar, string.format("spawned %d %s (%s) in front of you%s; %s", #Caught, E.name, E.class,
            #Caught < Asked and string.format(" (%d asked for)", Asked) or "",
            Kept == 0 and "collecting it books no statistic"
                or string.format("%d kept their statistics switch, so collecting those books it as a found one does", Kept)))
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
    local Words = Split(Rest)
    local Kind = Words[1] and KINDS[Words[1]:lower()] or nil
    if Kind then table.remove(Words, 1) end
    local Filter = Plain(table.concat(Words, " "))
    local Listed = 0
    for _, E in ipairs(List()) do
        if (not Kind or E.kind == Kind)
            and (Filter == "" or Plain(E.name):find(Filter, 1, true) or Plain(E.class):find(Filter, 1, true)) then
            Out(Ar, Describe(E))
            Listed = Listed + 1
        end
    end
    Out(Ar, string.format("%d of %d entries", Listed, #List()))
end

-- Giving ----------------------------------------------------------------------------------------
-- md_give puts a pickup or an artifact from md_spawnlist straight into your inventory, the way Str4ng3
-- found and saw working (21 Dec): the inventory's Server_CollectItem(class, class, nil) makes the pickup,
-- and the player's server relay's ServerCollectibleProcessCollect(pickup, you, false) collects it, the
-- server's own collect, the same steps as walking over it (RE-164, RE-157). The pickup is caught as it is
-- made, not searched for. Items go one about every 1.1 s: Str4ng3 saw 23 grants in one second crash the game.
-- That collect adds 1 to the profile's thing statistic for the pickup's class while the pickup's
-- bStatsUpdate is set (RE-P039), so md_give clears it first, and collects nothing it couldn't clear; the
-- profile flag that marks the pickup as found is still written, as for one walked over. Never given,
-- besides what md_spawn never spawns: a weapon (it is picked up by hand: md_spawn puts one in front of
-- you), and the three mode artifacts (a profile holding all three at once took Str4ng3's game down).
-- Each item is checked again before it is made: a give stops in the daily challenge and the Tower, and
-- when your character is replaced (a death, a new biome).
local GIVE_NEVER = {
    BP_ColArt_EasyMode = "it sets the run's difficulty, and a profile holding all three such artifacts crashed a community mod's game",
    BP_ColArt_HardMode = "it sets the run's difficulty, and a profile holding all three such artifacts crashed a community mod's game",
    BP_ColArt_NightmareMode = "it sets the run's difficulty, and a profile holding all three such artifacts crashed a community mod's game",
}
local function GiveRefusal(E)
    return GIVE_NEVER[E.class]
end
local GIVE_COLLECT = 500 -- from making a pickup to collecting it, as Str4ng3 waits
local GIVE_GAP = 600     -- from one collect to the next pickup
local Giving = nil -- os.clock() while a give runs

local function GiveOne(E, Class, Path, Owner, Done)
    local Inventory = InventoryOf(nil)
    if not Inventory then return Done(false, "no player in a cycle") end
    local Watched = Watch(Path)
    Catching = Watched and { path = Path, seen = {} } or nil
    local Ok, Err = pcall(function() Inventory:Server_CollectItem(Class, Class, nil) end)
    local Caught = Catching
    Catching = nil
    if not Ok then return Done(false, "Server_CollectItem failed: " .. tostring(Err)) end
    local Item = Caught and Caught[#Caught] or nil
    if not Valid(Item) then
        return Done(false, Watched and "the game made no pickup" or "the pickup could not be watched for")
    end
    local Off = nil
    pcall(function() Item.bStatsUpdate = false end)
    pcall(function() Off = Item.bStatsUpdate end)
    if Off ~= false then
        return Done(false, "its statistics switch could not be cleared, so it was not collected; it lies at your feet, "
            .. "and walking over it books it like a found one")
    end
    Later(GIVE_COLLECT, function()
        if not Valid(Item) then return Done(false, "the pickup was gone before it could be collected") end
        local Still = nil
        pcall(function() Still = Item.bStatsUpdate end)
        if Still ~= false then
            return Done(false, "its statistics switch came back on, so it was not collected; it lies at your feet")
        end
        local Now = PawnOf(Controller())
        if not Now or FullName(Now) ~= Owner then
            return Done(false, "your character was replaced; the pickup lies where you were")
        end
        local Relay = nil
        pcall(function() Relay = Find(SERVER_RELAY):Get(Now) end)
        if not Valid(Relay) then return Done(false, "no server relay; the pickup lies at your feet") end
        local Collected, Problem = pcall(function() Relay:ServerCollectibleProcessCollect(Item, Now, false) end)
        Done(Collected, Collected and "collected" or ("collecting failed (" .. tostring(Problem) .. "); the pickup lies at your feet"))
    end)
end

local function Give(Ar, Rest)
    local Words = Split(Rest)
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
        Out(Ar, "md_give NAME [COUNT] [anyway]: a pickup or an artifact straight into your inventory; "
            .. "md_spawnlist pickups and md_spawnlist artifacts show the names")
        return
    end
    if Count < 1 or Count > 10 then
        Out(Ar, "md_give gives 1 to 10 at once")
        return
    end
    local All, Found = Matches(Name), {}
    for _, E in ipairs(All) do
        if E.kind == "pickup" or E.kind == "artifact" then Found[#Found + 1] = E end
    end
    if #Found == 0 then
        Out(Ar, #All > 0 and ("\"" .. Name .. "\" is not a pickup or an artifact; a weapon is picked up by hand: md_spawn puts one in front of you")
            or ("nothing called \"" .. Name .. "\"; md_spawnlist pickups shows the names"))
        return
    end
    if #Found > 1 then
        Out(Ar, string.format("\"%s\" means %d entries; give one's name or class:", Name, #Found))
        for i = 1, math.min(#Found, 12) do Out(Ar, "  " .. Describe(Found[i])) end
        if #Found > 12 then Out(Ar, string.format("  and %d more", #Found - 12)) end
        return
    end
    local E = Found[1]
    if Never(E) then
        Out(Ar, E.name .. " is never given: " .. Never(E))
        return
    end
    if GiveRefusal(E) then
        Out(Ar, E.name .. " is never given: " .. GiveRefusal(E))
        return
    end
    if E.profile and not Anyway then
        Out(Ar, E.name .. " writes to your profile when you collect it (" .. E.profile .. "); add \"anyway\" to give it")
        return
    end
    if Refused(Ar) then return end
    if Giving and os.clock() - Giving < 30 then
        Out(Ar, "md_give is still giving the last items: try again in a moment")
        return
    end
    if not InventoryOf(Ar) then return end
    local Class, Why = ClassOf(PackageOf(E))
    if not Class then
        Out(Ar, "cannot give " .. E.name .. ": its class did not load (" .. tostring(Why) .. ")")
        return
    end
    local Path = ClassPathOf(E)
    Giving = os.clock()
    Out(Ar, string.format("giving %d %s (%s)%s; UE4SS's log says how each went", Count, E.name, E.class,
        Count > 1 and string.format(", one about every %.1f s", (GIVE_COLLECT + GIVE_GAP) / 1000) or ""))
    local Given = 0
    local Owner = FullName(PawnOf(Controller()))
    local function Step(i)
        local Stop = ScoredMode()
        local Now = PawnOf(Controller())
        if Stop or not Now or FullName(Now) ~= Owner then
            Giving = nil
            Out(nil, string.format("md_give %s: stopped after %d of %d (%s)", E.name, i - 1, Count,
                Stop or "your character was replaced"))
            return
        end
        GiveOne(E, Class, Path, Owner, function(Ok, Detail)
            if Ok then Given = Given + 1 end
            Out(nil, string.format("md_give %s %d of %d: %s", E.name, i, Count, Detail))
            if i < Count then
                Later(GIVE_GAP, function() Step(i + 1) end)
            else
                Giving = nil
                if Count > 1 then Out(nil, string.format("md_give %s: %d of %d given", E.name, Given, Count)) end
            end
        end)
    end
    Step(1)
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
    local Words = Split(Rest)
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
    local Pawn = PawnOf(Player)
    local Statics = Find(GAMEPLAY_STATICS)
    if not (Pawn and Statics) then
        Out(Ar, "no player in a cycle yet: start a cycle first")
        return
    end
    local Elite = E.class:find("_Elite", 1, true) ~= nil
    local Package = E.relay or (Elite and RELAY_ELITE or RELAY_BASE)
    local Shell, ShellWhy = ClassOf(Package)
    local Enemy, EnemyWhy = ClassOf(PackageOf(E))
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
        local Names = {}
        for i, X in ipairs(BIOMES) do Names[i] = i .. " " .. X.name end
        Out(Ar, "md_biome 1-6 or a name takes you to that biome, the way a biome door does: " .. table.concat(Names, ", "))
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

-- md_unstuck ----------------------------------------------------------------------------------
-- The way out if you are ever left stuck: the menu's screen popped (with "all", every screen of the game's
-- stack, at once: PopAllScreens, which the game itself calls at a death, RE-167) and let go of, every copy
-- of the menu MegaDebug added to the screen itself taken off, every hold undone, focus back, and the state
-- logged before and after. Allowed anywhere, since it only gives back.
local function Unstuck(Ar, Rest)
    local All = Plain(Rest) == "all"
    local Player = Controller()
    Report(Ar, Player, "before md_unstuck")
    local Manager = ScreenManager(Player)
    local Popped = "no screen popped"
    if not Manager then
        Popped = "the game's screen manager was not found, so no screen popped"
    elseif All then
        local Ok, Err = pcall(function() Manager:PopAllScreens(false) end)
        Popped = Ok and "every screen of the game's stack popped" or ("PopAllScreens failed: " .. tostring(Err))
    elseif ScreenUp() or TopScreenName(Manager) == SCREEN_NAME then
        local Ok, Err = pcall(function() Manager:PopScreenUntilName(FName(SCREEN_NAME), -1) end)
        Popped = Ok and "the menu's screen popped" or ("PopScreenUntilName failed: " .. tostring(Err))
    end
    local Count = TakeOff(Ar)
    KeepScreen(Player, nil)
    Menu, Shown, AskedAt = nil, false, nil
    GiveBack(Ar, Player)
    Out(Ar, string.format("md_unstuck: %s; %d menu%s of MegaDebug's own taken off; UE4SS's log has the state after",
        Popped, Count, Count == 1 and "" or "s"))
    Later(300, function()
        GiveFocus(nil, Player)
        Report(nil, Player, "after md_unstuck")
    end)
end

-- Commands ------------------------------------------------------------------------------------

local function Command(Name, F)
    RegisterConsoleCommandHandler(Name, function(FullCommand, Parameters, Ar)
        F(Ar, RestOf(FullCommand), FullCommand, Parameters)
        return true
    end)
end

Command("md_god", function(Ar) HealthSwitch(Ar, "god mode", "bGodMode", "ChangeGodMode") end)
Command("md_demigod", function(Ar) HealthSwitch(Ar, "demigod", "bDemigodMode", "ChangeDemigodMode") end)
Command("md_duodemigod", function(Ar) HealthSwitch(Ar, "duo demigod", "bDuoDemigodMode", "ChangeDuoDemigodMode") end)
Command("md_invisible", function(Ar) Invisible(Ar) end)
Command("md_killall", function(Ar) KillAll(Ar) end)
Command("md_enemygod", function(Ar) EnemySwitch(Ar, "god") end)
Command("md_onehit", function(Ar) EnemySwitch(Ar, "onehit") end)
Command("md_slow", function(Ar, Rest, FullCommand, Parameters) Slow(Ar, Arg(FullCommand, Parameters)) end)
Command("md_money", function(Ar, Rest, FullCommand, Parameters) Money(Ar, Arg(FullCommand, Parameters)) end)
Command("md_ability", function(Ar, Rest) Ability(Ar, Rest) end)
Command("md_give", function(Ar, Rest) Give(Ar, Rest) end)
Command("md_spawn", function(Ar, Rest) Spawn(Ar, Rest) end)
Command("md_spawnlist", function(Ar, Rest) ShowList(Ar, Rest) end)
Command("md_relay", function(Ar, Rest) Relay(Ar, Rest) end)
Command("md_biome", function(Ar, Rest) GoToBiome(Ar, Rest) end)
Command("md_unstuck", function(Ar, Rest) Unstuck(Ar, Rest) end)
Command("megadebug", function(Ar) Toggle(Ar) end)
Command("megadebug_info", function(Ar)
    Info(Ar)
    BossProbe(Ar)
end)

-- Key callbacks run off the game thread; the calls themselves must happen on it (closing the menu from a
-- key callback crashed Str4ng3's game until it moved there). The game stands still while the menu builds,
-- and F2 presses in that time queue up: a press that waited more than a quarter of a second for the game
-- thread is one of those, and so is one while the push is still on its way, within a second of the
-- screen's enter, or within a second of the last open or close; it is dropped.
RegisterKeyBind(Key.F2, function()
    local PressedAt = os.clock()
    ExecuteInGameThread(function()
        local Now = os.clock()
        if Now - PressedAt > 0.25 or Now - LastToggle < 1 or Now - EnteredAt < 1 or (AskedAt and Now - AskedAt < 30) then return end
        Toggle(nil)
    end)
end)

-- After each pawn restart (a death, a new biome): the developer keys off again, 2 s later if the cheat
-- manager wasn't made yet (UE4SS's enabler makes it in a ClientRestart hook of its own); the abilities
-- md_ability keeps, given again after 1.5 s and checked once more after 5 s; and an md_slow request of a
-- world that has been left, forgotten.
local OkRestart, ErrRestart = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context)
    local PC = nil
    pcall(function() PC = Context:get() end)
    if not DebugKeysOff(PC) then Later(2000, function() DebugKeysOff(PC) end) end
    if next(Wanted) ~= nil then
        Later(1500, ReapplyAbilities)
        Later(5000, ReapplyAbilities)
    end
    if SlowRequest then Later(1000, CheckSlowAfterRestart) end
end)
if not OkRestart then print(TAG .. " hook ClientRestart failed: " .. tostring(ErrRestart) .. "\n") end

print(TAG .. " delays: " .. (type(ExecuteInGameThreadWithDelay) == "function" and "on the game thread (ExecuteInGameThreadWithDelay)"
    or "ExecuteWithDelay, then the game thread (this UE4SS has no ExecuteInGameThreadWithDelay)") .. "\n")
print(TAG .. " " .. VERSION .. " loaded: megadebug (F2), megadebug_info, md_god, md_demigod, md_duodemigod, md_invisible, "
    .. "md_killall, md_enemygod, md_onehit, md_slow, md_money, md_ability, md_give, md_spawn, md_spawnlist, "
    .. "md_relay, md_biome, md_unstuck\n")
