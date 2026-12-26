-- SpeedrunKit: weapon traits and alt-fires from your own rules file, fixed layouts for biomes 1 to 6,
-- forced lockdowns only, practice starts and an on-screen overlay, on PC. UE4SS Lua mod, 0.5.0: only
-- what a speedrun needs; the testing and travel commands (srk_spawn, srk_biome) went to MegaDebug. The layouts are the
-- "Layouts" section below (DESIGN-0.2.0.md), the overlay the "Overlay records" and "The overlay"
-- sections (DESIGN-0.3.0.md), the lockdowns "Forced lockdowns only" (RESEARCH.md, R25 to R33), and the
-- Tower of Sisyphus's start weapon and rolls "The Tower of Sisyphus (0.6.0)" (RESEARCH.md, R47).
--
-- Every weapon rolls its alt-fire and traits once, when its pickup appears. Each draw picks from a
-- short pool in the game's table GunTraitSpawnDataTable, weighted by each entry's Chance; a Chance
-- of 0 never rolls (RE-064, RE-069). The daily challenge builds its loadout from the same table at
-- moments of its own (RE-076), so the table is never left edited: the rules are written into the
-- weapon's row just before its roll, in the callback before the native
-- PlayerWeapon:MulticastSetupWeaponForPlayer that every roll runs inside, and the game's own chances
-- are put back in the callback after it (RE-074, RE-076). The game's trait switches (RE-068) are set
-- and put back the same way; with trait_level = 0 the level's switch also follows the weapon's level inside
-- the roll ("Trait levels by the weapon's level", DESIGN-0.7.0.md). Nothing is changed in the daily
-- challenge, nor in the Tower unless a set's Tower part says so and the game is offline (0.6.0). The mod
-- writes no saves or flags, and files only in state/: the overlay's run timer (state/timer.lua) and the
-- Settings page's set ui and choices (state/ui.lua, state/ui-backup.lua, state/page.lua; 0.8.0).
--
--   srk_status     rules set, switches, what each weapon's roll will use, and what the last rolls did
--   srk_use NAME   use the rules set rules/NAME.lua until the game is restarted (at start-up the
--                  set is mods-settings.lua's or settings.lua's: "default", "glitched", "glitchless", or yours)
--   srk_apply      read the rules set's file again
--   srk_off        the game's own rolls until srk_apply, srk_use or a restart
--   srk_weapons    every weapon that exists right now (in your hand and on pickups) with its traits
--   srk_proficiency 0-30|off  practice starts: cycles begin at that proficiency
--   srk_overlay [none|minimal|extended]  the overlay's mode; without a name it cycles, like its key (F6)
--   srk_lockdowns forced|all|off  forced lockdowns only, or every lockdown as in the game; off: the set's own
--   srk_selftest   the tests of the rules, layout, overlay, lockdown and Nemesis logic
--
-- Status: the rolls (0.1.0) and the layouts (0.2.0) tested in game on 23 Dec 2026; the overlay (0.3.0)
-- seen in game on 24 Dec, left-justified and outlined; forced lockdowns only (0.4.0): its hooks and the
-- room switch seen running on 24 Dec, a random room not seen yet. Their names and calls are read in the
-- game's code (RE-101 to RE-104, RE-143 to RE-147) and UE4SS's docs.
-- Research: returnal-mods/SpeedrunKit/RESEARCH.md; returnal-save-editor research/reverse-engineering.

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end
local UEHelpers = require("UEHelpers")

local TAG = "[SpeedrunKit]"
local TABLE_PATH = "/Game/Gameplay/PlayerWeapons/TraitData/GunTraitSpawnDataTable.GunTraitSpawnDataTable"
local WEAPON_CLASS = "BP_PlayerWeaponWithTraits_C"
local ROLL_FUNCTION = "/Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer"
local TWEAK_CDO = "/Script/Returnal.Default__HMQTweakableBlueprintLibrary"
local STATICS_CDO = "/Script/Returnal.Default__TouristGameplayStatics"
local HELPERS_CDO = "/Script/Returnal.Default__TouristHelperLibrary"
local CHALLENGE_START = "/Script/Returnal.SocialChallengeManager:StartChallenge"
local TOWER_BIOMES = { [13] = true, [14] = true } -- TimelessTower, TimelessTower_Open (RE-076)

-- Fixed layouts (DESIGN-0.2.0.md, RE-079 to RE-083).
local BIOME_CHANGED = "/Script/Returnal.TouristGameState:OnBiomeChanged"
local GENERATOR_CLASS = "/Script/Returnal.LevelGenBaseActor"
local LEVELGEN_CACHE = "/Script/Returnal.Default__LevelGenCache"
local KISMET_CDO = "/Script/Engine.Default__KismetSystemLibrary"
local FORCED_SEED = "HMQ.LevelGenCacheForcedSeed"
local FALLBACK = "HMQ.LevelGenFlagFallback"
local WATCH_MS, WATCH_TRIES = 500, 120 -- the check after a layout load: every 0.5 s, for up to 60 s

-- The overlay (DESIGN-0.3.0.md, RE-101 to RE-104).
local BIOME_STATE_CHANGED = "/Script/Returnal.TouristHUD:BiomeStateChanged"
local GAMEPLAY_STARTED = "/Script/Returnal.TouristHUD:GameplayStarted"
local DEATH_RECORDED = "/Script/Returnal.TouristPlayerState:MulticastRecordLastCharacterDeath"
-- Every enemy a player kills: the native function yakuzadeso's kill counters hook (Nexus 53 and 59).
local ENEMY_KILLED = "/Script/Returnal.AdrenalineComponent:OnEnemyKilled"
local MATH_CDO = "/Script/Engine.Default__KismetMathLibrary"
local WIDGET_CLASS = "/Game/UI/Common/WBP_BorderHeadingText.WBP_BorderHeadingText_C"
local WIDGET_LIB = "/Script/UMG.Default__WidgetBlueprintLibrary"
local LAYOUT_LIB = "/Script/UMG.Default__WidgetLayoutLibrary"
local FONT_PATH = "/Game/UI/Fonts/SourceCodePro-SemiBold_Font.SourceCodePro-SemiBold_Font"
local HUD_CDO = "/Script/Returnal.Default__TouristHUD"
local GAMEPLAY_STATICS_CDO = "/Script/Engine.Default__GameplayStatics"

-- The members of the game's Blueprint structs, with their number and GUID (RE-073).
local ROW_FIELDS = {
    AltFire = "AltFire_54_E5FC4CA44A9A1C1F2479A3993B2BCB2D",
    Tier1 = "Tier1_60_2B91BA78473475FC7DDF28A28DCF51F9",
    Tier2 = "Tier2_61_A065DCD74178C53C12DB08932F3CE03B",
    Tier3 = "Tier3_62_C1E698914E58844FA60019AE38E25F0F",
    Tier4 = "Tier4_63_7E7108A14440B92E3D548B87598E0EB7",
}
local ENTRY_FIELDS = {
    Type = "Type_29_2B91BA78473475FC7DDF28A28DCF51F9",
    Chance = "Chance_30_5B4338324767B2AE38D7448AF4982353",
}
local TRAIT_FIELDS = {
    TraitType = "TraitType_7_998D77C74288F868908BB094AC1CCB1A",
    Slot = "Slot_15_DB6BB1F34B25472F20A608947CA61696",
    Level = "Level_10_D9E7A39B447E7DE780005CACAD5C037A",
    UnlockGoal = "UnlockGoal_36_4F22F7454D7CC9107555F6888A15AFDB",
    UnlockProgress = "UnlockProgress_37_6E4F6CD44F1D0BEC63F798B250115592",
}

local SWITCH_ORDER = { "disable_locked_traits", "force_trait_level", "one_kill_level_up" }
local SWITCHES = {
    disable_locked_traits = { name = "tourist__weapons__traits__disable_locked_traits", kind = "Bool", default = false },
    force_trait_level = { name = "tourist__weapons__traits__force_trait_level", kind = "Int", default = -1 },
    one_kill_level_up = { name = "tourist__weapons__traits__one_kill_level_up", kind = "Bool", default = false },
}

-- Ar is the console's output device for one command: write to it only inside the command handler.
-- Without it, a message goes to UE4SS.log and UE4SS's own console window only.
local function Out(Ar, Message)
    print(TAG .. " " .. Message .. "\n")
    if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then
        Ar:Log(TAG .. " " .. Message)
    end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function NameOf(Object)
    local Ok, Name = pcall(function() return Object:GetFName():ToString() end)
    return Ok and Name or nil
end

local function FullName(Object)
    local Ok, Name = pcall(function() return Object:GetFullName() end)
    return Ok and Name or "?"
end

-- The SpeedrunKit folder, from this file's own path, and the path separator it uses.
local function ModFolder()
    local Source = nil
    pcall(function() Source = debug.getinfo(1, "S").source end)
    if type(Source) == "string" then
        Source = Source:gsub("^@", "")
        local Folder = Source:match("^(.*)[/\\][Ss]cripts[/\\][^/\\]+$")
        if Folder then return Folder, (Source:find("\\", 1, true) and "\\" or "/") end
    end
    for Entry in tostring(package.path):gmatch("[^;]+") do
        local Folder = Entry:match("^(.*[/\\]SpeedrunKit)[/\\][Ss]cripts[/\\]%?%.lua$")
        if Folder then return Folder, (Entry:find("\\", 1, true) and "\\" or "/") end
    end
    return nil, "/"
end

-- A module from the Scripts folder.
local function Load(Module)
    local Ok, Result = pcall(require, Module)
    if Ok then return Result end
    local Folder, Sep = ModFolder()
    if Folder then
        local Chunk = loadfile(Folder .. Sep .. "Scripts" .. Sep .. Module .. ".lua")
        if Chunk then return Chunk() end
    end
    error("cannot load " .. Module .. ": " .. tostring(Result))
end

local Core = Load("srk_core")
local Seeds = Load("srk_seeds")
-- A rules set's list of seeds for one story state draws one at each rules load (srk_seeds' Normalize),
-- so the draws must differ between start-ups.
pcall(math.randomseed, os.time())
local Overlay = Load("srk_overlay")
local Lockdowns = Load("srk_lockdowns")
local Nemesis = Load("srk_nemesis")
-- The page in the game's Settings menu (0.8.0), and through it srk_ui, the rules set "ui" (Menu.UI). If
-- either can't be loaded, SpeedrunKit runs without the page, and "ui" is a set like any other.
local Menu = (function()
    local Ok, M = pcall(Load, "srk_menu")
    local Inited, Err = false, M
    if Ok and type(M) == "table" then Inited, Err = pcall(M.Init, Core, Seeds, Overlay, Load) end
    if Inited then return M end
    Out(nil, "Settings page: srk_menu or srk_ui could not be loaded, so there is no page: " .. tostring(Err))
    return {
        UI = { SET = "ui", BACKUP = "ui-backup", PAGE = "state/page.lua", ReadMeta = function() return nil end,
            Label = function(Name) return tostring(Name) end, Changed = function() return false end,
            RulesPrint = function() return "-" end, Canonical = function(R) return R end,
            SetPath = function(Name)
                if Name == "ui" or Name == "ui-backup" then return "state/" .. Name .. ".lua" end
                return "rules/" .. tostring(Name) .. ".lua"
            end,
            Effective = function(S) return type(S) == "table" and S or {}, false end,
            SectionText = function() return "" end },
        Start = function() end, StatusLines = function(Line) Line("Settings page: not loaded: " .. tostring(Err)) end,
    }
end)()

local RulesPath = nil
local SetName = nil

-- What the console commands do, shared with the Settings page (srk_menu.lua). One table, so it costs one
-- local of the main chunk, which is near Lua's limit of 200.
local Actions = {}

-- A file Actions.Write was moving when the game stopped, left only as NAME.old: moved back, before the file is
-- read or written again (the review, 25 Dec 2026).
function Actions.Restore(Path)
    if type(Path) ~= "string" or type(io) ~= "table" or not io.open or type(os) ~= "table" or not os.rename then return end
    local F = io.open(Path, "rb")
    if F then F:close() return end
    local Old = io.open(Path .. ".old", "rb")
    if not Old then return end
    Old:close()
    os.rename(Path .. ".old", Path)
end

-- A Lua file of the SpeedrunKit folder that returns a table.
local function LoadTable(Relative)
    local Folder, Sep = ModFolder()
    if not Folder then return nil, "could not find the SpeedrunKit folder", nil end
    local Path = Folder .. Sep .. Relative:gsub("/", Sep)
    Actions.Restore(Path)
    local Chunk, Err = loadfile(Path)
    if not Chunk then return nil, "could not read " .. Path .. ": " .. tostring(Err), Path end
    local Ok, Result = pcall(Chunk)
    if not Ok then return nil, "error in " .. Path .. ": " .. tostring(Result), Path end
    if type(Result) ~= "table" then return nil, Path .. " must return a table", Path end
    return Result, nil, Path
end

-- A set name is a file name in the rules folder, without ".lua".
local function ValidSetName(Name)
    return type(Name) == "string" and Name:match("^[%w_%-]+$") ~= nil
end

-- A file's whole text, or nil when it can't be read (or UE4SS gives no io).
local function FileText(Path)
    if type(Path) ~= "string" or type(io) ~= "table" or not io.open then return nil end
    Actions.Restore(Path)
    local F = io.open(Path, "rb")
    if not F then return nil end
    local Text = F:read("a")
    F:close()
    return Text
end

-- A file of the SpeedrunKit folder, written whole: to NAME.tmp, then moved over the old one. Where a move
-- can't replace a file (Windows), the old one is moved aside first and put back if the move fails, so a
-- failed write never loses it (the review, 25 Dec 2026). True, or false and why.
function Actions.Write(Relative, Text)
    local Folder, Sep = ModFolder()
    if not Folder then return false, "could not find the SpeedrunKit folder" end
    if type(io) ~= "table" or not io.open or type(os) ~= "table" or not os.rename then return false, "UE4SS gives no file access" end
    local Path = Folder .. Sep .. (Relative:gsub("/", Sep))
    local Tmp, Aside = Path .. ".tmp", Path .. ".old"
    Actions.Restore(Path) -- so a lone NAME.old is never removed below while NAME is missing
    local F, Err = io.open(Tmp, "wb")
    if not F then return false, "could not write " .. Tmp .. ": " .. tostring(Err) end
    local Wrote, WriteErr = F:write(Text)
    local Closed, CloseErr = F:close()
    if not (Wrote and Closed) then
        os.remove(Tmp)
        return false, "could not write " .. Tmp .. ": " .. tostring(WriteErr or CloseErr)
    end
    if os.rename(Tmp, Path) then return true end
    os.remove(Aside)
    local Had = os.rename(Path, Aside)
    local Moved, MoveErr = os.rename(Tmp, Path)
    if Moved then
        if Had then os.remove(Aside) end
        return true
    end
    local Back = Had and os.rename(Aside, Path)
    os.remove(Tmp)
    return false, "could not move " .. Tmp .. " to " .. Path .. ": " .. tostring(MoveErr)
        .. ((Had and not Back) and ("; the old file is kept as " .. Aside) or "")
end

-- settings.lua, the shipped settings, with the SpeedrunKit section of Mods/mods-settings.lua over them
-- (mods_switch); LoadTable's error and path for settings.lua; the section's text, for srk_ui's Effective;
-- mods_switch's warnings; and the section (nil when none is in effect). Without mods_switch, the shipped settings
-- and a warning.
function Actions.Settings()
    local Shipped, Err, SettingsPath = LoadTable("settings.lua")
    local Ok, Switch = pcall(Load, "mods_switch")
    if not Ok then return Shipped, Err, SettingsPath, "", { "mods-settings.lua not read: " .. tostring(Switch) }, nil end
    local Settings, Warnings, Section = Switch.Settings(Shipped)
    return Settings, Err, SettingsPath, Menu.UI.SectionText(Section), Warnings, Section
end

-- The set named in the settings (Actions.Settings), or "default"; the Settings page's choice (state/page.lua)
-- wins, unless mods-settings.lua's SpeedrunKit section was changed after it (srk_ui's Effective).
local function StartSet()
    local Settings, Err, _, SectionText, Warnings = Actions.Settings()
    for _, Warning in ipairs(Warnings) do Out(nil, Warning) end
    if Err then Out(nil, tostring(Err) .. (Settings and "" or "; using the rules set \"default\"")) end
    if not Settings then return "default" end
    local Page = LoadTable(Menu.UI.PAGE)
    local OkPage, Effective, FromPage = pcall(Menu.UI.Effective, Settings, SectionText, Page)
    if OkPage then
        Menu.fromPage = Page ~= nil and FromPage or nil
        if FromPage and Effective.rules ~= Settings.rules then
            Out(nil, "the rules set \"" .. tostring(Effective.rules) .. "\" from the Settings page (" .. Menu.UI.PAGE .. ")")
        elseif Page and not FromPage then
            Out(nil, "mods-settings.lua's SpeedrunKit section was changed after the Settings page's last change, so it is used ("
                .. Menu.UI.PAGE .. " is left as it was)")
        end
        Settings = Effective
    end
    if Settings.rules == nil then return "default" end
    if not ValidSetName(Settings.rules) then
        Out(nil, "the rules setting must be the name of a file in the rules folder, not " .. tostring(Settings.rules)
            .. "; using the rules set \"default\"")
        return "default"
    end
    return Settings.rules
end

-- The rules set's table, or nil and why; with the fingerprint of the file it came from (overlay line
-- 1), taken as it is loaded, so the overlay names the rules in effect, and the file's text (the set "ui"
-- names in it the set it was copied from).
local function LoadRules()
    SetName = SetName or StartSet()
    local Rules, Err, Path = LoadTable(Menu.UI.SetPath(SetName)) -- rules/NAME.lua; the Settings page's ui in state/
    local Print, Text = nil, nil
    if Rules then
        RulesPath = Path
        Text = FileText(Path)
        Print = Overlay.RulesFingerprint(Text)
    end
    return Rules, Err, Print, Text
end

-- The table -----------------------------------------------------------------------------------

local function FindTable(AllowLoad)
    local Table = nil
    pcall(function() Table = StaticFindObject(TABLE_PATH) end)
    if Valid(Table) then return Table end
    if AllowLoad then
        pcall(function() Table = LoadAsset(TABLE_PATH) end)
        if not Valid(Table) then pcall(function() Table = StaticFindObject(TABLE_PATH) end) end
        if Valid(Table) then return Table end
    end
    return nil
end

-- A member of a Blueprint struct is named "Chance" or "Chance_<n>_<GUID>".
local function Matches(Name, Wanted)
    return Name == Wanted or Name:match("^" .. Wanted .. "_%d+_%x+$") ~= nil
end

-- The properties of Struct named in Wanted: Found[wanted] = { name = actual name, prop = Property }.
local function FindProps(Struct, Wanted)
    local Found = {}
    if not Valid(Struct) then return Found end
    pcall(function()
        Struct:ForEachProperty(function(Prop)
            local Name = NameOf(Prop)
            if Name then
                for _, W in ipairs(Wanted) do
                    if not Found[W] and Matches(Name, W) then Found[W] = { name = Name, prop = Prop } end
                end
            end
        end)
    end)
    return Found
end

-- The names of the row's pools and of an entry's Type and Chance: RE-073's, or the names the game
-- reports if they differ (a game update).
local function DiscoverFields(Table)
    local Fields = { pools = {}, type = ENTRY_FIELDS.Type, chance = ENTRY_FIELDS.Chance, source = "RE-073" }
    for _, Pool in ipairs(Core.POOLS) do Fields.pools[Pool] = ROW_FIELDS[Pool] end
    local RowStruct = nil
    pcall(function() RowStruct = Table:GetRowStruct() end)
    local Pools = FindProps(RowStruct, Core.POOLS)
    local Sample = Pools.Tier1 or Pools.AltFire
    local EntryStruct = nil
    if Sample then pcall(function() EntryStruct = Sample.prop:GetInner():GetStruct() end) end
    local Entry = FindProps(EntryStruct, { "Type", "Chance" })
    if Pools.Tier1 and Entry.Chance then
        local Differ = false
        for _, Pool in ipairs(Core.POOLS) do
            if Pools[Pool] then
                if Pools[Pool].name ~= Fields.pools[Pool] then Differ = true end
                Fields.pools[Pool] = Pools[Pool].name
            end
        end
        if Entry.Type then
            if Entry.Type.name ~= Fields.type then Differ = true end
            Fields.type = Entry.Type.name
        end
        if Entry.Chance.name ~= Fields.chance then Differ = true end
        Fields.chance = Entry.Chance.name
        Fields.source = Differ and "the game (they differ from RE-073)" or "RE-073, confirmed by the game"
    end
    return Fields
end

-- One row as plain data: R[pool] = { { type =, chance = }, ... }.
local function ReadRowStruct(Row, Fields)
    local R = {}
    for _, Pool in ipairs(Core.POOLS) do
        local Array = Row[Fields.pools[Pool]]
        local List = {}
        for i = 1, Array:GetArrayNum() do
            local E = Array[i]
            List[i] = { type = tonumber(E[Fields.type]), chance = tonumber(E[Fields.chance]) }
        end
        R[Pool] = List
    end
    return R
end

-- The live table as plain data: Pools[row][pool] = { { type =, chance = }, ... }.
local function ReadPools(Table, Fields)
    local Pools, Problems = {}, {}
    local Ok, Err = pcall(function()
        Table:ForEachRow(function(RowName, Row)
            local Okay, Result = pcall(ReadRowStruct, Row, Fields)
            if Okay then Pools[tostring(RowName)] = Result
            else Problems[#Problems + 1] = tostring(RowName) .. ": " .. tostring(Result) end
        end)
    end)
    if not Ok then Problems[#Problems + 1] = "reading the table: " .. tostring(Err) end
    return Pools, Problems
end

-- Writes Chances[pool][i] into one row. Returns the number of entries written.
local function WriteRow(Table, Fields, RowName, Chances)
    local Row = Table:FindRow(RowName)
    if not Row then error("no row " .. tostring(RowName)) end
    local Written = 0
    for _, Pool in ipairs(Core.POOLS) do
        local List = Chances[Pool]
        if List then
            local Array = Row[Fields.pools[Pool]]
            for i = 1, math.min(Array:GetArrayNum(), #List) do
                local E = Array[i]
                E[Fields.chance] = List[i]
                Written = Written + 1
            end
        end
    end
    return Written
end

-- Entries of a live read that differ from Want[row][pool][i], a chance or an entry with .chance.
local function Differences(Live, Want)
    local Differ = 0
    for Row, RowWant in pairs(Want) do
        for Pool, List in pairs(RowWant) do
            local Entries = Live[Row] and Live[Row][Pool] or {}
            for i, W in ipairs(List) do
                local Target = type(W) == "table" and W.chance or W
                local Got = Entries[i] and Entries[i].chance
                if not Got or not Target or math.abs(Got - Target) > 1e-4 then Differ = Differ + 1 end
            end
        end
    end
    return Differ
end

-- The game's switches (RE-073: static functions with an FName, the value, and an out state) -----

local function TweakLib()
    local Cdo = nil
    pcall(function() Cdo = StaticFindObject(TWEAK_CDO) end)
    if not Valid(Cdo) then return nil, TWEAK_CDO .. " was not found" end
    return Cdo
end

local function OutText(Values)
    local Parts = {}
    for K, V in pairs(Values or {}) do Parts[#Parts + 1] = tostring(K) .. "=" .. tostring(V) end
    return #Parts > 0 and ("{" .. table.concat(Parts, ", ") .. "}") or "{}"
end

local function SetSwitch(Spec, Value)
    local Cdo, Err = TweakLib()
    if not Cdo then return false, Err end
    local OutState = {}
    local Ok, Problem = pcall(function()
        if Spec.kind == "Bool" then
            Cdo:SetTweakableValueBool(FName(Spec.name), Value, OutState)
        else
            Cdo:SetTweakableValueInt(FName(Spec.name), Value, OutState)
        end
    end)
    if not Ok then return false, tostring(Problem) end
    return true, OutText(OutState)
end

-- Returns the value the game reports (or nil) and a text with the out state or the error.
local function ReadSwitch(Spec)
    local Cdo, Err = TweakLib()
    if not Cdo then return nil, Err end
    local OutState = {}
    local Ok, Value = pcall(function()
        if Spec.kind == "Bool" then return Cdo:GetTweakableValueBool(FName(Spec.name), Spec.default, OutState) end
        return Cdo:GetTweakableValueInt(FName(Spec.name), Spec.default, OutState)
    end)
    if not Ok then return nil, tostring(Value) end
    return Value, OutText(OutState)
end

-- Where the game is: the daily challenge and the Tower are left alone (RE-076) -----------------

-- true, false, or nil when it could not be asked.
local function InChallenge(WorldContext)
    local Statics, Result = nil, nil
    pcall(function() Statics = StaticFindObject(STATICS_CDO) end)
    if not Valid(Statics) then return nil end
    local Ok = pcall(function() Result = Statics:IsChallengeMode(WorldContext) end)
    if not Ok or type(Result) ~= "boolean" then return nil end
    return Result
end

-- SocialChallengeManager:IsChallengeModeActive(), which also covers a start in progress.
-- true, false, or nil when it could not be asked. The manager always exists (RE-076).
local ChallengeManager = nil
local function ChallengeActive()
    if not Valid(ChallengeManager) then
        ChallengeManager = nil
        pcall(function() ChallengeManager = FindFirstOf("SocialChallengeManager") end)
    end
    if not Valid(ChallengeManager) then return nil end
    local Ok, Result = pcall(function() return ChallengeManager:IsChallengeModeActive() end)
    if not Ok or type(Result) ~= "boolean" then return nil end
    return Result
end

local function BiomeManager()
    local Manager = nil
    pcall(function()
        local Controller = UEHelpers.GetPlayerController()
        local Helpers = StaticFindObject(HELPERS_CDO)
        if Valid(Helpers) and Valid(Controller) then Manager = Helpers:GetBiomeManager(Controller) end
    end)
    if not Valid(Manager) then pcall(function() Manager = FindFirstOf("BiomeManager") end) end
    return Valid(Manager) and Manager or nil
end

local function CurrentBiome()
    local Manager = BiomeManager()
    if not Manager then return nil end
    local Biome = nil
    pcall(function() Biome = tonumber(Manager:GetCurrentBiome()) end)
    return Biome
end

-- EBiomeState: 0 Incomplete, 1 Booting, 2 Running, 3 Shutdown (RE-079). nil if it can't be read.
local function CurrentBiomeState()
    local Manager = BiomeManager()
    if not Manager then return nil end
    local Value = nil
    pcall(function() Value = tonumber(Manager:GetCurrentBiomeState()) end)
    return Value
end

-- The rules and the plan ------------------------------------------------------------------------

local State = {
    rules = nil, rulesError = nil, off = false, plan = nil, warnings = {}, switches = nil,
    tableAddress = nil, originals = nil, fields = nil,
    fingerprint = nil, -- of the rules file in effect, for the overlay; nil when the rules are off
}

-- Set when a daily challenge has been started in this game session: from then on every roll is
-- left alone, until the game is restarted (RE-076).
local ChallengeStarted = false

-- What every roll counted since start-up.
local Rolls = { applied = 0, off = 0, challenge = 0, tower = 0, unchecked = 0, unknown = 0, failed = 0, kept = 0, last = "none yet",
    noAltFire = 0, noAltFireLast = nil, -- weapons that rolled with the rules and came with no alt-fire
    towerOnly = 0, -- main-game rolls left alone by a set for the Tower only (tower.only = true)
    inTower = 0, towerRoll = false } -- rolls with the set in the Tower; whether the roll under way is one
-- The alt-fire unlock SpeedrunKit runs again after each respawn (RunAltFireUnlock, near the end).
local AltFix = { runs = 0, problems = 0, last = "not run yet" }
local function AltFixLine()
    return string.format("%d times, %d problems; last: %s", AltFix.runs, AltFix.problems, AltFix.last)
end

-- The row edited for the roll under way, with what to put back: { table, row, saved }.
local Pending = nil

-- Puts the three switches back to their defaults. The game's shipped Tweakables.xml sets none of
-- them (RE-061), so between rolls they are at their defaults.
local function ResetSwitches(Why)
    for _, Key in ipairs(SWITCH_ORDER) do
        local Ok, Detail = SetSwitch(SWITCHES[Key], SWITCHES[Key].default)
        if not Ok then
            Rolls.failed = Rolls.failed + 1
            Out(nil, "could not put switch " .. Key .. " back to its default (" .. Why .. "): " .. tostring(Detail))
        end
    end
end

local function Restore(Why)
    if not Pending then return end
    local P = Pending
    Pending = nil
    local Ok, Err = pcall(WriteRow, P.table, State.fields, P.row, P.saved)
    if Ok then
        local Okay, Back = pcall(function() return ReadRowStruct(P.table:FindRow(P.row), State.fields) end)
        if not Okay then
            Ok, Err = false, "reading it back: " .. tostring(Back)
        elseif Differences({ [P.row] = Back }, { [P.row] = P.saved }) > 0 then
            Ok, Err = false, "the row read back differs from the game's chances"
        end
    end
    ResetSwitches(Why)
    if not Ok then
        Rolls.failed = Rolls.failed + 1
        Out(nil, "could not put the game's chances back for " .. Core.WeaponName(P.row) .. " (" .. Why .. "): " .. tostring(Err))
    elseif Why ~= "after the roll" then
        Out(nil, "put the game's chances back for " .. Core.WeaponName(P.row) .. " " .. Why)
    end
end

-- In case the callback after the roll never comes: put this roll's edit back at the next engine
-- tick. Only this roll's: a later roll keeps its own.
local function RestoreSoon(Mine)
    local function Later()
        if Pending == Mine then Restore("at the next tick, without the callback after the roll") end
    end
    local Ok = false
    if EGameThreadMethod and EGameThreadMethod.EngineTick then
        Ok = pcall(ExecuteInGameThread, Later, EGameThreadMethod.EngineTick)
    end
    if not Ok then
        ExecuteWithDelay(100, function() ExecuteInGameThread(Later) end)
    end
end

-- A roll SpeedrunKit does not touch: the game's own chances, and the switches at their defaults.
-- The overlay's tag for a roll left alone (line 8), by its counter.
local ROLL_TAGS = {
    off = "rules off", challenge = "daily challenge, left alone", unchecked = "not checked, left alone",
    tower = "Tower, left alone", failed = "table unreadable, left alone", unknown = "not in the table",
    towerOnly = "main game, left alone (a set for the Tower)",
}

local function LeaveAlone(Counter, Text)
    Rolls[Counter] = Rolls[Counter] + 1
    Rolls.last = Text
    Rolls.reason = ROLL_TAGS[Counter] or Counter
    ResetSwitches(Text)
end

-- Reads the game's own chances (the table is never left edited, so a read between rolls is the
-- game's) and resolves the rules against them. Returns true when a plan is ready.
local function EnsurePlan(Table, Ar)
    if not Table then return false end
    if Pending then Restore("before reading the table") end
    local Address = Table:GetAddress()
    if State.plan and State.tableAddress == Address then return true end
    local Fields = DiscoverFields(Table)
    local Pools, Problems = ReadPools(Table, Fields)
    local Unreadable = #Problems
    for _, R in pairs(Pools) do
        for _, List in pairs(R) do
            for _, E in ipairs(List) do
                if E.type == nil or E.chance == nil then Unreadable = Unreadable + 1 end
            end
        end
    end
    if next(Pools) == nil or Unreadable > 0 then
        Out(Ar, string.format("could not read the trait table (%d problems with the names %s, %s)%s; rolls stay the game's own",
            Unreadable, Fields.type, Fields.chance, Problems[1] and (": " .. Problems[1]) or ""))
        return false
    end
    local Warnings = {}
    for _, W in ipairs(Core.CompareShipped(Pools)) do Warnings[#Warnings + 1] = W end
    local Plan, PlanWarnings = Core.Resolve(State.rules, Pools)
    for _, W in ipairs(PlanWarnings) do Warnings[#Warnings + 1] = W end
    local Switches, SwitchWarnings = Core.Switches(State.rules)
    for _, W in ipairs(SwitchWarnings) do Warnings[#Warnings + 1] = W end
    State.tableAddress, State.fields, State.originals = Address, Fields, Pools
    State.plan, State.switches, State.warnings = Plan, Switches, Warnings
    Out(Ar, string.format("rules %s for the next rolls: %d warnings%s",
        State.off and "off" or ("set \"" .. tostring(SetName) .. "\" ready"), #Warnings,
        #Warnings > 0 and " (srk_status lists them)" or ""))
    for i = 1, math.min(#Warnings, 5) do Out(Ar, "  " .. Warnings[i]) end
    return true
end

-- Trait levels by the weapon's level (trait_level = 0) -------------------------------------------
-- With trait_level = 0 (0.7.0) every trait and alt-fire comes at the level speedrun.com's table gives for the
-- weapon's level (Core.TraitLevelFor), through the game's own switch force_trait_level. The weapon's level
-- is settled inside the roll: the player's proficiency, plus 1 or 2 for an Improved pickup or 3 in a shop
-- (RE-064). So the switch gets the level for the proficiency before the roll, and a hook inside the roll
-- corrects it: FindTraits asks the player's ProficiencyComponent for its settings once the weapon's level
-- is settled, and again before each draw. The hook goes in once a set asks for it. Its callback must return
-- nothing, and nothing here may call GetSettings: UE4SS would take what it finds on the callback's Lua
-- stack for the function's result.
local Levels = {
    HOOK = "/Script/Returnal.ProficiencyComponent:GetSettings",
    wanted = false, hooked = false, -- a set has asked for the hook; it is in
    -- Rolls by the weapon's level; in how many the hook ran and changed the level; how many came out wrong.
    rolls = 0, ran = 0, changed = 0, wrong = 0,
}

-- The level for the proficiency of the player the weapon is set up for: in co-op that can be the guest
-- (RE-P031). -1, the game's own draw, when it can't be read. Player is the callback's parameter.
function Levels.Before(Player)
    local Proficiency = nil
    pcall(function()
        local Who = Player:get()
        local Component = Valid(Who) and Who.ProficiencyComponent or nil
        if Valid(Component) then Proficiency = tonumber(Component:GetLevel()) end
    end)
    return Core.TraitLevelFor(Proficiency) or -1
end

-- Inside the roll: the switch follows the weapon's own level.
function Levels.During()
    local Mine = Pending
    if not Mine or not Mine.level then return end
    Mine.ran = true
    local WeaponLevel = nil
    pcall(function() if Valid(Mine.weapon) then WeaponLevel = tonumber(Mine.weapon.WeaponProficiencyLevel) end end)
    local Level = Core.TraitLevelFor(WeaponLevel)
    if Level == nil or Level == Mine.level then return end
    Mine.level = Level
    local Ok, Detail = SetSwitch(SWITCHES.force_trait_level, Level)
    if Ok then
        Mine.changed = true
    else
        Rolls.failed = Rolls.failed + 1
        Out(nil, "could not set switch force_trait_level inside the roll: " .. tostring(Detail))
    end
end

function Levels.Register(Ar)
    if Levels.hooked or not Levels.wanted then return end
    local Ok, Err = pcall(RegisterHook, Levels.HOOK, function()
        local Okay, Problem = pcall(Levels.During)
        if not Okay then Out(nil, "inside a roll: " .. tostring(Problem)) end
    end)
    Levels.hooked = Ok
    Out(nil, "hook " .. Levels.HOOK .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    if not Ok then
        Out(Ar, "trait_level = 0: the hook inside the roll is not in yet, so an improved or shop weapon can come one level low;"
            .. " it is tried again at your next spawn (srk_status shows it)")
    end
end

function Levels.Line()
    return string.format("trait levels by the weapon's level (trait_level = 0): %d rolls, %d with other levels than the"
        .. " table's; the hook inside the roll is %s, ran in %d of them and changed the level in %d",
        Levels.rolls, Levels.wrong, Levels.hooked and "registered" or "not registered", Levels.ran, Levels.changed)
end

-- Layouts: the game's own forced seed for each biome load, with the flag fallback off -----------
-- A rules set with seeds fixes the layouts of biomes 1 to 6. At a generator's construction, the
-- latest moment a mod can catch before the layout is picked (RE-079), the story-state folder is
-- rebuilt from the profile's live flags (RE-081) and its seed set with HMQ.LevelGenCacheForcedSeed.
-- HMQ.LevelGenFlagFallback is turned off first, so a seed the folder lacks fails that load instead
-- of stripping story flags from the profile (RE-083). Both go back after every load. A rules set
-- without seeds never touches either.

local Layout = {
    norm = nil, warnings = {}, layouts = nil, touched = false, inFlight = nil, watch = 0, last = "none yet",
    lastFinal = nil, -- the last layout status a load ended with: the "before" of the next load
    counts = { forced = 0, default = 0, random = 0, different = 0, left = 0, problems = 0 },
}

-- The layout cache's last load status, as LayoutCheck's biome_cache reads it; nil if unreadable.
local function LayoutStatus()
    local Text = nil
    pcall(function()
        local Cache = StaticFindObject(LEVELGEN_CACHE)
        if Valid(Cache) then
            local Raw = Cache:GetLastLoadStatus()
            if type(Raw) ~= "string" and Raw ~= nil and Raw.ToString then Raw = Raw:ToString() end
            Text = Raw
        end
    end)
    return type(Text) == "string" and Text or nil
end

-- One console variable, through the console. false, and nothing set, without a player controller.
local function SetLayoutVar(Name, Value)
    local Ok = false
    pcall(function()
        local Controller = UEHelpers.GetPlayerController()
        local Kismet = StaticFindObject(KISMET_CDO)
        if Valid(Controller) and Valid(Kismet) then
            Kismet:ExecuteConsoleCommand(Controller, Name .. " " .. tostring(Value), Controller)
            Ok = true
        end
    end)
    if Ok then Layout.touched = true end
    return Ok
end

local function ReadLayoutVar(Name)
    local Value = nil
    pcall(function()
        local Kismet = StaticFindObject(KISMET_CDO)
        if Valid(Kismet) then Value = Kismet:GetConsoleVariableIntValue(Name) end
    end)
    return tonumber(Value)
end

-- No forced seed, and the fallback on again: only if the mod ever set either.
local function ResetLayoutVars(Why)
    if not Layout.touched then return end
    local Seed = SetLayoutVar(FORCED_SEED, 0)
    local Fallback = SetLayoutVar(FALLBACK, 1)
    if not (Seed and Fallback) then
        Layout.counts.problems = Layout.counts.problems + 1
        Out(nil, "layouts: could not reset the forced seed and the fallback (" .. Why .. "): no player controller")
    end
end

-- Ends the watch of the load under way, if any, and puts both variables back: every load the mod
-- leaves to the game gets the game's own settings.
local function CloseLayoutWatch(Why)
    Layout.watch = Layout.watch + 1
    Layout.inFlight = nil
    ResetLayoutVars(Why)
end

-- The profile's story flags as { [name] = true }, read live (RE-081); nil if they can't be read.
local function ReadFlags(WorldContext)
    local Flags, Ok = {}, false
    pcall(function()
        local Statics = StaticFindObject(STATICS_CDO)
        local Save = Statics:GetSaveGame(WorldContext)
        Save.GameState.GameplayFlags:ForEach(function(_, Element)
            Flags[Element:get():ToString()] = true
        end)
        Ok = true
    end)
    return Ok and Flags or nil
end

-- Why layouts must be left to the game here, or nil: a daily challenge, one that can't be ruled
-- out, or the Tower (RE-076).
local function LeaveLayoutsAlone(WorldContext, Biome)
    if ChallengeStarted then return "a daily challenge was started this session" end
    local Mode, Active = InChallenge(WorldContext), ChallengeActive()
    if Mode ~= false or Active ~= false then return "a daily challenge is on, or it could not be checked" end
    if Biome and TOWER_BIOMES[Biome] then return "the Tower" end
    return nil
end

-- Reads the rules set's seeds (after a rules load or switch). Loads the layout table once.
local function PrepareSeeds(Ar)
    local Raw = nil
    if not State.off and State.rules then
        local Norm = Core.Normalize(State.rules)
        Raw = Norm.seeds
        -- A set for the Tower only (tower.only = true) leaves the main game's layouts to the game (0.6.0).
        local Part = Core.TowerPart(Norm.tower)
        if Raw ~= nil and Part and Part.only then
            Raw = nil
            Out(Ar, "layouts: the game's own, since this set is for the Tower only (tower.only = true); its seeds are not used")
        end
    end
    Layout.off = nil
    if Raw == nil then
        Layout.norm, Layout.warnings = nil, {}
        CloseLayoutWatch("this rules set fixes no layout")
        return
    end
    -- seeds.enabled = false keeps a set's seeds in its file and leaves the layouts to the game.
    local On, Why = Seeds.Enabled(Raw)
    if not On then
        Layout.norm, Layout.warnings = nil, Why and { Why } or {}
        Layout.off = "this rules set's seeds are off: seeds.enabled = false"
        CloseLayoutWatch("the seeds are off")
        Out(Ar, "layouts: the game's own; " .. Layout.off .. (Why and (" (" .. Why .. ")") or ""))
        return
    end
    if not Layout.layouts then
        local Ok, Table = pcall(Load, "srk_layouts")
        if not Ok or type(Table) ~= "table" then
            Layout.norm, Layout.warnings = nil, { "the layout table could not be loaded: " .. tostring(Table) }
            Out(Ar, "layouts: the game's own, since the layout table could not be loaded: " .. tostring(Table))
            CloseLayoutWatch("no layout table")
            return
        end
        Layout.layouts = Table
    end
    local Norm, Warnings = Seeds.Normalize(Raw, Layout.layouts)
    Layout.norm, Layout.warnings = Norm, Warnings
    if Norm == nil then CloseLayoutWatch("the seeds could not be read") end
    Out(Ar, string.format("layouts %s: %d warnings%s",
        Norm and ("fixed by the set \"" .. tostring(SetName) .. "\"") or "the game's own", #Warnings,
        #Warnings > 0 and " (srk_status lists them)" or ""))
    for i = 1, math.min(#Warnings, 5) do Out(Ar, "  " .. Warnings[i]) end
    -- A story state given several seeds got one at random for this load (srk_seeds' Normalize).
    for _, B in ipairs(Norm and Seeds.BIOMES or {}) do
        local Drawn = Norm.drawn[B.generator] or {}
        local Folders = {}
        for Folder in pairs(Drawn) do Folders[#Folders + 1] = Folder end
        table.sort(Folders)
        for _, Folder in ipairs(Folders) do
            local Named = Seeds.StateName(B.generator, Folder)
            Out(Ar, string.format("layouts: %s, story state %s%s: %d, drawn at random from %d seeds for this load"
                .. " (srk_apply draws again)", B.name, Folder, Named and (" (" .. Named .. ")") or "",
                Norm.set[B.generator][Folder], Drawn[Folder]))
        end
    end
end

-- Waits until the load under way is over (Seeds.Outcome), logs it, then puts both variables back.
local function WatchLayoutLoad(Mine, Try)
    ExecuteWithDelay(WATCH_MS, function()
        ExecuteInGameThread(function()
            local F = Layout.inFlight
            if Layout.watch ~= Mine or not F then return end
            local Text = LayoutStatus()
            local Now = nil
            if not F.biome.tower then
                Now = { biome = CurrentBiome(), state = CurrentBiomeState() }
            else
                -- A Tower section ends with a status of its own: from phase 2 on the biome stays 14, and may be
                -- running all along (0.9.0). One given the seed of the load before ends with that load's status,
                -- so it is over once the watch has seen the load under way (a status in between, or the section's
                -- biome out of Running) and then that same status with the biome running; it isn't kept 60 s with
                -- the seed forced and the fallback off. Only then: phases 3 and up share a generator, so the
                -- section before's status, still there, must not end another seed's load (the review, 25 Dec 2026).
                local Final = Seeds.ParseStatus(Text)
                local BiomeState = CurrentBiome() == F.biome.ebiome and CurrentBiomeState() or nil
                if (type(Text) == "string" and not Final) or (BiomeState ~= nil and BiomeState ~= 2) then
                    F.loading = true
                elseif F.loading and Final and not Final.error and BiomeState == 2 and F.seed and Text == F.before
                    and Final.seed == F.seed then
                    Now = { biome = F.biome.ebiome, state = 2 }
                end
            end
            local Result = Seeds.Outcome(F, Text, F.before, Now)
            if Result then
                local P = Seeds.ParseStatus(Text)
                if P and not P.error then Layout.lastFinal = Text end
                Layout.counts[Result.count] = (Layout.counts[Result.count] or 0) + 1
                Layout.last = Result.line
                Out(nil, Result.line)
                -- From phase 2 on a Tower section may not reach Running again, so its seed pops up here too, and
                -- the overlay's layout line (and, with the biome running, its load line) is set here.
                if F.biome.tower and P and not P.error then
                    if Layout.NotifySeed then Layout.NotifySeed(P.seed) end
                    if Layout.Loaded then Layout.Loaded(F.biome.ebiome, P, CurrentBiomeState() == 2) end
                end
                CloseLayoutWatch("after the load")
            elseif Try >= WATCH_TRIES then
                -- A Tower section that got the seed of the section before keeps the same status.
                local Same = F.biome.tower and F.seed and Seeds.ParseStatus(Text)
                if Same and not Same.error and Same.generator == F.biome.generator and Same.seed == F.seed then
                    Layout.counts.forced = Layout.counts.forced + 1
                    Layout.last = string.format("layout %s: %s/%s (forced, the same layout as the section before)",
                        F.biome.name, Same.folder .. (Same.variant ~= "" and ("/" .. Same.variant) or ""), tostring(Same.seed))
                    Out(nil, Layout.last)
                    if Layout.NotifySeed then Layout.NotifySeed(Same.seed) end
                    if Layout.Loaded then Layout.Loaded(F.biome.ebiome, Same, CurrentBiomeState() == 2) end
                else
                    Layout.counts.problems = Layout.counts.problems + 1
                    Out(nil, "layouts: " .. F.biome.name .. ": after 60 s, no new layout status"
                        .. (F.biome.tower and "" or " and the biome is not running"))
                end
                CloseLayoutWatch("no end of the load seen")
            else
                WatchLayoutLoad(Mine, Try + 1)
            end
        end)
    end)
end

-- OnBiomeChanged, on every way into a biome, before its generator exists (RE-079): a biome that
-- is not one of the six, a daily challenge, or the Tower gets no forced seed.
local function OnBiomeChanged(Context, Id)
    local Biome = tonumber(Id)
    if Biome == nil or Biome == 0 then return end -- 0 (NoBiome) is sent when a biome is left
    if Layout.rooms then Layout.rooms.picks, Layout.rooms.pieces = {}, {} end -- each biome load draws its rooms' versions again
    -- A new biome load: a watch still open is a load that is over, and its forced seed must not reach this
    -- one. A Tower section given the seed of the section before keeps the same status, so its watch can stay
    -- open up to 60 s, also with a set that fixes no other layout (0.9.0, the review).
    if Layout.inFlight then CloseLayoutWatch("a new biome load") end
    if Layout.norm == nil then return end
    if Seeds.BiomeOfId(Biome) == nil or LeaveLayoutsAlone(Context, Biome) then CloseLayoutWatch("a biome left to the game") end
end

-- Forces Seed (nil: none, the game draws) for the load under way, with the flag fallback off, and
-- watches the load (WatchLayoutLoad). Biome is { name, generator, ebiome }, Folder the folder the flags
-- select, Source the seed's (Seeds.Pick). Used by the six biomes' generators and by the Tower's (0.9.0).
function Layout.Start(Biome, Folder, Seed, Source)
    -- The status now, if it is a finished layout; a status in between ("Loading Generator") says
    -- nothing, so then the last one a load ended with.
    local Now = LayoutStatus()
    local Parsed = Seeds.ParseStatus(Now)
    local Before = (Parsed and not Parsed.error) and Now or Layout.lastFinal
    if Seed then
        if not SetLayoutVar(FALLBACK, 0) then
            CloseLayoutWatch("no player controller")
            Layout.counts.problems = Layout.counts.problems + 1
            Out(nil, "layouts: random for " .. Biome.name .. ": no player controller")
            return
        end
        if ReadLayoutVar(FALLBACK) ~= 0 then
            SetLayoutVar(FORCED_SEED, 0)
            SetLayoutVar(FALLBACK, 1)
            Layout.counts.problems = Layout.counts.problems + 1
            Out(nil, "layouts: random for " .. Biome.name .. ": the fallback could not be turned off")
            Seed, Source = nil, "random"
        else
            SetLayoutVar(FORCED_SEED, Seed)
        end
    elseif not SetLayoutVar(FORCED_SEED, 0) then
        CloseLayoutWatch("no player controller")
        Layout.counts.problems = Layout.counts.problems + 1
        Out(nil, "layouts: random for " .. Biome.name .. ": no player controller")
        return
    end
    Layout.watch = Layout.watch + 1
    Layout.inFlight = { biome = Biome, folder = Folder, seed = Seed, source = Source, before = Before }
    -- What the overlay names this load's source as (line 4).
    Layout.decision = { generator = Biome.generator, name = Biome.name, seed = Seed,
        source = Seed and (Source == "set" and "forced" or "default") or "random" }
    WatchLayoutLoad(Layout.watch, 1)
end

-- A layout generator's construction: the story-state folder from the live flags, then its seed. The
-- Tower's generators go to Layout.OnTower (the Tower block below).
local function OnGenerator(Object)
    if not Valid(Object) then return end
    if FullName(Object):find("Default__", 1, true) then return end -- class default objects, at start-up and class loads
    local ClassName = "?"
    pcall(function() ClassName = Object:GetClass():GetFName():ToString() end)
    if Layout.OnTower and Layout.OnTower(Object, ClassName) then return end
    -- Another generator made while a Tower section loads (a dummy one, say) is no load of its own: the section's
    -- seed and watch stay. A new biome load closes them first (OnBiomeChanged) (the review, 25 Dec 2026).
    if Layout.inFlight and Layout.inFlight.biome.tower and not Seeds.BiomeOfClass(ClassName) then return end
    if Layout.norm == nil then
        -- No seeds for biomes 1 to 6: this load gets the game's own switches, whatever a Tower section set
        -- (0.9.0, the review). Only a set that ever forced a seed has anything to put back.
        CloseLayoutWatch("left to the game")
        return
    end
    local Biome = Seeds.BiomeOfClass(ClassName)
    local Why = Biome == nil and ("not a generator of biomes 1 to 6: " .. ClassName) or LeaveLayoutsAlone(Object, nil)
    if Why then
        CloseLayoutWatch("left to the game")
        Layout.decision = { generator = Biome and Biome.generator, source = "left to the game" }
        Layout.counts.left = Layout.counts.left + 1
        Out(nil, "layouts: left to the game: " .. Why)
        return
    end
    local Flags = ReadFlags(Object)
    local Entry = Layout.layouts.generators[Biome.generator]
    if not Flags or not Entry then
        CloseLayoutWatch("no story state")
        Layout.counts.problems = Layout.counts.problems + 1
        Out(nil, "layouts: random for " .. Biome.name .. ": " .. (Flags and "no layout table entry" or "the profile's story flags could not be read"))
        return
    end
    local Folder = Seeds.Folder(Entry.order, Flags)
    local Seed, Source = Seeds.Pick(Layout.norm, Layout.layouts, Biome.generator, Folder)
    Layout.Start(Biome, Folder, Seed, Source)
end

-- srk_status: what each biome would get now, and what the loads since start-up got.
local function LayoutLines(Ar, World)
    if Layout.norm == nil then
        Out(Ar, "layouts: the game's own (" .. (State.off and "the rules are off" or Layout.off or "this rules set has no seeds") .. ")")
    else
        Out(Ar, string.format("layouts: fixed by the set \"%s\" (others: %s)", tostring(SetName), Layout.norm.others))
        local Flags = ReadFlags(World)
        for _, B in ipairs(Seeds.BIOMES) do
            local Entry = Layout.layouts.generators[B.generator]
            if Flags and Entry then
                local Folder = Seeds.Folder(Entry.order, Flags)
                local Seed, Source = Seeds.Pick(Layout.norm, Layout.layouts, B.generator, Folder)
                local Named = Seeds.StateName(B.generator, Folder)
                local Drawn = Seeds.Drawn(Layout.norm, B.generator, Folder)
                Out(Ar, string.format("  %s: story state %s%s, %s (%s%s)", B.name, Folder, Named and (" (" .. Named .. ")") or "",
                    Seed and tostring(Seed) or "random", Source,
                    (Drawn and Source == "set") and (", drawn from " .. Drawn .. " for this load") or ""))
            else
                Out(Ar, "  " .. B.name .. ": " .. (Entry and "the story flags can't be read now" or "not in the layout table"))
            end
        end
    end
    local C = Layout.counts
    Out(Ar, string.format("layout loads since start-up: %d forced, %d default, %d random, %d not the forced seed, %d left to the game, %d problems; last: %s",
        C.forced, C.default, C.random, C.different, C.left, C.problems, Layout.last))
    for _, W in ipairs(Layout.warnings or {}) do Out(Ar, "seeds warning: " .. W) end
    if Layout.RoomLines then Layout.RoomLines(Ar) end
end

-- Overlay records: every load, roll, death and fresh cycle, and the run timer -----------------
-- Light hooks that only store a line or a number, whatever the rules set (DESIGN-0.3.0.md).

local Ov = {
    lastLoad = nil, loadTime = nil, lastRoll = nil, deathsSession = 0, cycles = 0, loads = 0,
    timer = nil, -- the run timer of the cycle under way
    pending = nil, -- the timer read from state/timer.lua at start-up, until a cycle's start says it is this cycle's
    enteredAt = {}, biome = nil, biomeName = nil, pc = nil, ioWarned = false, cycleWarned = false,
    kills = 0, killsFrom = nil, -- your kills since the cycle started or the Tower was entered, and since when (wall time)
    epoch = nil, session = nil,
}

do
    local Folder, Sep = ModFolder()
    Ov.epoch = Overlay.SessionEpoch(Folder and FileText(Folder .. Sep .. "Scripts" .. Sep .. "~srk_tz.dat.bak") or nil)
    Ov.session = Overlay.Session(os.time(), Ov.epoch)
end

-- The player controller, kept: UEHelpers.GetPlayerController looks through every object (FindAllOf),
-- so it is looked for again only when MayLook says so and the kept one is gone. A biome entry forgets
-- it, since a new world may bring a new one.
local function PlayerController(MayLook)
    if Valid(Ov.pc) then return Ov.pc end
    Ov.pc = nil
    if MayLook then
        pcall(function() Ov.pc = UEHelpers.GetPlayerController() end)
        if not Valid(Ov.pc) then Ov.pc = nil end
    end
    return Ov.pc
end

-- Wall time in seconds, to the millisecond (KismetMathLibrary), or in whole seconds (os.time).
local function WallNow()
    local Value = nil
    pcall(function()
        local M = StaticFindObject(MATH_CDO)
        if Valid(M) then
            local D = M:UtcNow()
            local Unix, Ms = tonumber(M:ToUnixTimestamp(D)), tonumber(M:GetMillisecond(D))
            if Unix and Ms then Value = Unix + Ms / 1000 end
        end
    end)
    return Value or os.time()
end

-- The game's cycle time (RE-104) in seconds, read with WorldContext as the world, else with the player
-- controller; nil if it can't be read.
local function CycleTime(WorldContext, MayLook)
    local T = nil
    pcall(function()
        if Valid(WorldContext) then T = tonumber(StaticFindObject(STATICS_CDO):GetGameplayTime(WorldContext)) end
    end)
    if T == nil then
        local PC = PlayerController(MayLook)
        if PC then pcall(function() T = tonumber(StaticFindObject(STATICS_CDO):GetGameplayTime(PC)) end) end
    end
    return T
end

local function TimerPath()
    local Folder, Sep = ModFolder()
    if not Folder then return nil end
    return Folder .. Sep .. "state" .. Sep .. "timer.lua"
end

-- state/timer.lua, written at a fresh cycle and at each split, whole (Actions.Write): a crash while it is
-- written leaves the timer saved before (the review, 25 Dec 2026).
local function SaveTimerFile()
    if not Ov.timer then return end
    local Ok, Err = Actions.Write("state/timer.lua", Overlay.SaveTimer(Ov.timer))
    if not Ok and not Ov.ioWarned then
        Ov.ioWarned = true
        Out(nil, "overlay: the run timer can't be saved to " .. tostring(TimerPath()) .. " (" .. tostring(Err)
            .. "), so after a relaunch it shows - until the next fresh cycle")
    end
end

local function LoadTimerFile()
    return Overlay.LoadTimer(FileText(TimerPath()))
end

-- The Tower of Sisyphus (0.6.0) ---------------------------------------------------------------------
-- A set's tower part (Core.TowerPart; README, "The Tower of Sisyphus"): while the game says it is offline,
-- the Tower's door hands out the set's start weapon instead of the Modified Sidearm, and so does every
-- restart inside the Tower, and every weapon in the Tower rolls with the set. The door strips the player
-- with RemoveGear, which hands out the player's DefaultGun (RE-165, RE-168): the start weapon goes there in
-- a callback before RemoveGear (a native function's hook comes before it), on the player and on the class
-- defaults a restart's new player copies, the way yakuzadeso's Custom Starting Weapons does it (Nexus 54),
-- and the game's own goes back when a biome outside the Tower is entered, before that biome's player
-- exists (RE-P025). The game is asked whether it is online at the door, at each biome change into the
-- Tower and at each roll there; online, or when it can't be asked, the Tower is left to the game as before
-- 0.6.0. The game submits the score when the run ends, with no connection check of its own, and keeps
-- nothing it couldn't send (RE-P029), so a connection that comes back before the end is not covered
-- (README, Limits). Only what the rest of the file calls is a local of the main chunk, which is near Lua's
-- limit of 200.
local Tower = {
    partFor = nil, part = nil, warnings = {}, -- the set's part, read once for each rules table
    entering = false, -- from the door until the next biome change: rolls are the Tower's
    swapped = {}, -- [address] = { what, object, original } for each DefaultGun holding the start weapon
    swappedRow = nil, -- the start weapon, once the player's class defaults hold it
    swappedClass = nil, defaultsOwn = nil, -- the start weapon's class (address); the class defaults' own gun
    playerDefaults = nil, -- the player's class defaults, once found
    online = nil, onlineWhy = nil, -- the game's last answer, and why there was none
    doors = 0, swaps = 0, restores = 0, problems = 0, last = "the door not used yet",
    gearHooked = false, gearTries = 0, doorHook = nil, doorTried = nil, doorTries = 0, -- RemoveGear's hook; the door's Interact, by address
    -- Fixed Tower layouts (0.9.0): the set's (Seeds.TowerNormalize), read once for each rules table, its warnings, why
    -- none are used, the Tower's layout table, the draws left of each list and folder, the last section's phase.
    layoutsFor = nil, layouts = nil, layoutWarnings = {}, layoutsOff = nil, layoutTable = nil, bags = {}, lastPhase = nil,
    lastSeed = nil, -- the seed the last section was given, so the next one doesn't get it again
    -- The Tower progress overlay (0.9.0): the climb, { sections = { { phase, from = wall time, kills = the climb's
    -- kills then } }, kills = your kills in it }, a new one at each phase 1; and the game's own counters, as last read.
    climb = nil, counters = nil,
}
local TowerPart, TowerAllows, TowerStateText, TowerNow, DefaultGunLine, RegisterTowerHooks, TowerOnBiomeChanged,
    TowerRulesChanged, TowerStatus
do
    -- The door strips the player with RemoveGear, which hands out the default weapons; the door's own
    -- Interact is its only caller in the Blueprints (RE-168). RemoveGear is native, so its hook's callback
    -- comes before it. The Interact's comes after it (a Blueprint function, RESEARCH.md), so on its own it
    -- covers only the Tower's restarts.
    local REMOVE_GEAR = "/Script/Returnal.TouristGameplayStatics:RemoveGear"
    local TOWER_DOOR_INTERACT = "/Game/Gameplay/LevelDesign/BP_MistElevatorNode_Tower.BP_MistElevatorNode_Tower_C:Interact"
    local PLAYER_DEFAULTS = "/Game/Gameplay/Player/BP_PlayerCharacter.Default__BP_PlayerCharacter_C"
    local PLAYER_CHARACTER_CDO = "/Script/Returnal.Default__PlayerCharacter"
    local SocialManager = nil

    -- The set's tower part, or nil: none, or the rules off.
    function TowerPart()
        if State.off or not State.rules then return nil end
        if Tower.partFor ~= State.rules then
            Tower.partFor = State.rules
            Tower.part, Tower.warnings = Core.TowerPart(Core.Normalize(State.rules).tower)
        end
        return Tower.part
    end

    -- The game's own answer to whether it is connected to its servers (TouristSocialManager's
    -- IsConnectedToServers, RE-076), through the game instance's GetSocialManager: true, false, or nil
    -- when it can't be asked.
    local function IsOnline()
        local Answer, Why = nil, nil
        if not Valid(SocialManager) then
            SocialManager = nil
            pcall(function()
                local Instance = StaticFindObject(GAMEPLAY_STATICS_CDO):GetGameInstance(PlayerController(true))
                SocialManager = Instance:GetSocialManager()
            end)
        end
        if not Valid(SocialManager) then
            SocialManager, Why = nil, "the game's social manager was not found"
        else
            local Ok, Result = pcall(function() return SocialManager:IsConnectedToServers() end)
            if Ok and type(Result) == "boolean" then Answer = Result else Why = "IsConnectedToServers: " .. tostring(Result) end
        end
        Tower.online, Tower.onlineWhy = Answer, Why
        return Answer
    end

    -- Whether the set's rules apply here (Core.TowerDecision). The game is asked whether it is online only
    -- where that matters: in the Tower, with the set's part on.
    function TowerAllows(InTower)
        -- As for the rolls and the six biomes' layouts: the session's daily challenge leaves the Tower to the game
        -- until a restart, its layouts and its door's start weapon too (the review, 25 Dec 2026).
        if InTower and ChallengeStarted then return false, "a daily challenge was started this session" end
        local Part = TowerPart()
        local Online = nil
        if InTower and Part and Part.enabled then Online = IsOnline() end
        local Allowed, Why = Core.TowerDecision(Part, InTower, Online)
        if not Allowed and Online == nil and Tower.onlineWhy and InTower and Part and Part.enabled then
            Why = Why .. " (" .. Tower.onlineWhy .. ")"
        end
        return Allowed, Why
    end

    -- A weapon's class, loaded when it isn't in memory yet (as MegaDebug's ClassOf does).
    local function WeaponClassOf(Row)
        local Path, Asset = Core.WeaponClass(Row)
        if not Path then return nil, "no class for " .. tostring(Row) end
        local Class = nil
        pcall(function() Class = StaticFindObject(Path) end)
        if Valid(Class) then return Class end
        for _, Name in ipairs({ Asset, Path }) do
            pcall(LoadAsset, Name)
            pcall(function() Class = StaticFindObject(Path) end)
            if Valid(Class) then return Class end
        end
        return nil, Path .. " could not be found or loaded"
    end

    -- A class's defaults: GetCDO, or the Default__ object next to the class.
    local function ClassDefaults(Class)
        local Cdo = nil
        pcall(function() Cdo = Class:GetCDO() end)
        if Valid(Cdo) then return Cdo end
        pcall(function()
            local Path = FullName(Class):match("^%S+ (.+)$")
            Cdo = StaticFindObject((Path:gsub("%.([^%.]+)$", ".Default__%1")))
        end)
        return Valid(Cdo) and Cdo or nil
    end

    -- The objects whose DefaultGun the door and a restart read: the player's class defaults (a new player
    -- copies them; from the player's class, or by their path when there is no player, as at a restart's
    -- biome change), PlayerCharacter's own defaults (Nexus 54 sets those too) and the player.
    local function GunHolders(Pawn)
        local List, Seen = {}, {}
        local function Add(What, Object)
            if not Valid(Object) then return end
            local Ok, Address = pcall(function() return Object:GetAddress() end)
            if not Ok or Seen[Address] then return end
            Seen[Address] = true
            List[#List + 1] = { what = What, object = Object, address = Address }
        end
        if Valid(Pawn) then
            local Defaults = nil
            pcall(function() Defaults = ClassDefaults(Pawn:GetClass()) end)
            if Valid(Defaults) then Tower.playerDefaults = Defaults end
        end
        if not Valid(Tower.playerDefaults) then
            local Defaults = nil
            pcall(function() Defaults = StaticFindObject(PLAYER_DEFAULTS) end)
            if Valid(Defaults) then Tower.playerDefaults = Defaults end
        end
        Add("the player's class defaults", Tower.playerDefaults)
        local Native = nil
        pcall(function() Native = StaticFindObject(PLAYER_CHARACTER_CDO) end)
        Add("PlayerCharacter's defaults", Native)
        Add("the player", Pawn)
        return List
    end

    -- Each holder's default gun, for srk_status and the log.
    function DefaultGunLine()
        local Pawn = nil
        pcall(function() Pawn = PlayerController(true).Pawn end)
        local Parts = {}
        for _, H in ipairs(GunHolders(Pawn)) do
            local Gun = nil
            pcall(function() Gun = H.object.DefaultGun end)
            Parts[#Parts + 1] = H.what .. " " .. (Valid(Gun) and tostring(NameOf(Gun)) or "none")
        end
        return #Parts > 0 and table.concat(Parts, ", ") or "nothing to read"
    end

    -- Puts the start weapon in every DefaultGun holder, keeping each one's own to put back. The player
    -- keeps the class defaults' own, since a player made from swapped defaults starts with the swap. A
    -- holder with no gun of its own is left as it is: putting "none" back is not sure to work. Returns
    -- whether the player's class defaults hold it now (a restart reads them) and whether the player does
    -- (the door reads it).
    local function SwapStartGun(Pawn, Row)
        local Class, Err = WeaponClassOf(Row)
        if not Class then
            Tower.problems = Tower.problems + 1
            Out(nil, "Tower: the start weapon " .. Core.WeaponName(Row) .. " was not found (" .. tostring(Err) .. "), so the game's own")
            return false, false
        end
        local Target = Class:GetAddress()
        local Put, Skipped, Failed = {}, {}, {}
        local DefaultsPut, PlayerPut = false, false
        for _, H in ipairs(GunHolders(Pawn)) do
            local Own = nil
            pcall(function() Own = H.object.DefaultGun end)
            local Kept = Tower.swapped[H.address]
            if Kept and not Valid(Kept.object) then Kept, Tower.swapped[H.address] = nil, nil end
            if not Kept then
                local Original = Own
                if H.what == "the player" and Valid(Tower.defaultsOwn) and Valid(Own) and Own:GetAddress() == Target then
                    Original = Tower.defaultsOwn
                end
                if Valid(Original) then
                    Kept = { what = H.what, object = H.object, original = Original }
                    Tower.swapped[H.address] = Kept
                end
            end
            if H.what == "the player's class defaults" and Kept then Tower.defaultsOwn = Kept.original end
            if not Kept then
                Skipped[#Skipped + 1] = H.what
            else
                local Ok, Problem = pcall(function() H.object.DefaultGun = Class end)
                local Now = nil
                pcall(function() Now = H.object.DefaultGun end)
                if Ok and Valid(Now) and Now:GetAddress() == Target then
                    Put[#Put + 1] = H.what
                    if H.what == "the player's class defaults" then DefaultsPut = true end
                    if H.what == "the player" then PlayerPut = true end
                else
                    Failed[#Failed + 1] = H.what .. " (" .. (Ok and ("it reads back as " .. tostring(NameOf(Now))) or tostring(Problem)) .. ")"
                end
            end
        end
        Tower.swappedClass = Target
        if DefaultsPut then Tower.swappedRow = Row end
        if #Put > 0 then Tower.swaps = Tower.swaps + 1 end
        if #Failed > 0 or not DefaultsPut then Tower.problems = Tower.problems + 1 end
        Out(nil, string.format("Tower: start weapon %s put in: %s%s%s%s", Core.WeaponName(Row),
            #Put > 0 and table.concat(Put, ", ") or "nothing",
            #Skipped > 0 and ("; left as they are, with no gun of their own: " .. table.concat(Skipped, ", ")) or "",
            #Failed > 0 and ("; could not: " .. table.concat(Failed, ", ")) or "",
            DefaultsPut and "" or "; the player's class defaults don't hold it, so the Tower's restarts get the game's own"))
        return DefaultsPut, PlayerPut
    end

    -- Puts each holder's own default gun back, and the player's too when it was made in the Tower from
    -- the swapped class defaults.
    local function RestoreStartGun(Why)
        if next(Tower.swapped) == nil and not Tower.swappedClass then return end
        local Back, Gone, Failed = 0, 0, {}
        for _, E in pairs(Tower.swapped) do
            if Valid(E.object) and Valid(E.original) then
                local Ok, Problem = pcall(function() E.object.DefaultGun = E.original end)
                if Ok then Back = Back + 1 else Failed[#Failed + 1] = E.what .. " (" .. tostring(Problem) .. ")" end
            else
                Gone = Gone + 1
            end
        end
        local Pawn = nil
        pcall(function() Pawn = PlayerController(true).Pawn end)
        if Valid(Pawn) and Tower.swappedClass and Valid(Tower.defaultsOwn) then
            local Gun = nil
            pcall(function() Gun = Pawn.DefaultGun end)
            if Valid(Gun) and Gun:GetAddress() == Tower.swappedClass then
                local Ok, Problem = pcall(function() Pawn.DefaultGun = Tower.defaultsOwn end)
                if Ok then Back = Back + 1 else Failed[#Failed + 1] = "the player (" .. tostring(Problem) .. ")" end
            end
        end
        Tower.swapped, Tower.swappedRow, Tower.swappedClass, Tower.defaultsOwn = {}, nil, nil, nil
        Tower.restores = Tower.restores + 1
        if #Failed > 0 then Tower.problems = Tower.problems + 1 end
        Out(nil, string.format("Tower: the game's own default gun put back %s (%d put back, %d no longer there%s)", Why, Back, Gone,
            #Failed > 0 and ("; could not: " .. table.concat(Failed, ", ")) or ""))
    end

    -- The overlay's state line in the Tower, from the game's last answer (the overlay asks nothing itself).
    function TowerStateText()
        local Part = TowerPart()
        if not Part or not Part.enabled then return "left to the game (Tower)" end
        if Tower.online == false then
            return "Tower rules on, offline" .. (Tower.swappedRow and (", start " .. Core.WeaponName(Tower.swappedRow)) or "")
        end
        return "left to the game (Tower, " .. (Tower.online == true and "online" or "online not checked") .. ")"
    end

    -- srk_status's word on the Tower, when the biome is one of its two.
    function TowerNow(Biome)
        if not (Biome and TOWER_BIOMES[Biome]) then return "" end
        local Ok, Why = TowerAllows(true)
        return " (the Tower: " .. (Ok and "rolls follow the set, offline" or ("rolls are left alone: " .. Why)) .. ")"
    end

    -- The Tower's door. Before RemoveGear (After false), the start weapon goes in before the door hands out
    -- its gun; after the door's Interact (After true), only when RemoveGear's hook didn't come first, the
    -- gun is handed out already, and only the restarts get the start weapon. Rolls are the Tower's until the
    -- next biome change. Both may come for one use of the door.
    local function AtTowerDoor(Via, After)
        if Tower.entering then return end
        Tower.entering = true
        Tower.doors = Tower.doors + 1
        local Pawn = nil
        pcall(function() Pawn = PlayerController(true).Pawn end)
        local Allowed, Why = TowerAllows(true)
        local Part = TowerPart()
        local Where = "the door (" .. Via .. (After and ", after it" or "") .. ")"
        if not Allowed then
            RestoreStartGun("at the Tower's door, since the Tower is left to the game")
            Tower.last = Where .. ": the Tower is left to the game: " .. Why
        elseif Part.start then
            local DefaultsPut, PlayerPut = SwapStartGun(Pawn, Part.start)
            local Name = Core.WeaponName(Part.start)
            if After then
                Tower.last = Where .. ": offline; the door has handed out its gun already, so this life keeps it; "
                    .. (DefaultsPut and ("restarts in the Tower get " .. Name) or "the restarts get the game's own too")
            else
                Tower.last = Where .. ": offline; " .. (PlayerPut and ("start weapon " .. Name) or "the start weapon could not be put in, so the game's own")
                    .. ((PlayerPut and not DefaultsPut) and " (the Tower's restarts get the game's own)" or "")
            end
            Tower.last = Tower.last .. "; rolls follow the set \"" .. tostring(SetName) .. "\""
        else
            Tower.last = Where .. ": offline; the game's own start weapon; rolls follow the set \"" .. tostring(SetName) .. "\""
        end
        Out(nil, "Tower: " .. Tower.last)
    end

    -- The door: RemoveGear (native and reflected) from the start, up to three tries; the door's own Interact
    -- as a backup, only while RemoveGear's hook is out, once its Blueprint is loaded (with the first biome's
    -- Tower room), and again if the Blueprint is loaded anew.
    function RegisterTowerHooks()
        local function Hook(Path, Via, After, Quiet)
            local Ok, Err = pcall(RegisterHook, Path, function()
                local Okay, Problem = pcall(AtTowerDoor, Via, After)
                if not Okay then
                    Tower.problems = Tower.problems + 1
                    Out(nil, "Tower, at the door (" .. Via .. "): " .. tostring(Problem))
                end
            end)
            if Ok or not Quiet then
                Out(nil, "hook " .. Path .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
            else
                Out(nil, "hook " .. Path .. ": not yet (its Blueprint is still loading); tried again later")
            end
            return Ok
        end
        if not Tower.gearHooked and Tower.gearTries < 3 then
            Tower.gearTries = Tower.gearTries + 1
            Tower.gearHooked = Hook(REMOVE_GEAR, "RemoveGear", false) == true
        end
        -- The door's own Interact only while RemoveGear's hook is out (0.8.1): it is a backup, and a
        -- Blueprint function can exist before it can be hooked (UFunction::Func 0x0 while its Blueprint is
        -- still loading, seen 25 Dec), so up to three quiet tries for each loaded copy.
        if Tower.gearHooked then return end
        local Fn = nil
        pcall(function() Fn = StaticFindObject(TOWER_DOOR_INTERACT) end)
        if Valid(Fn) then
            local Address = Fn:GetAddress()
            if Tower.doorTried ~= Address then Tower.doorTried, Tower.doorTries = Address, 0 end
            if Tower.doorHook ~= Address and Tower.doorTries < 3 then
                Tower.doorTries = Tower.doorTries + 1
                if Hook(TOWER_DOOR_INTERACT, "its Interact", true, Tower.doorTries < 3) then Tower.doorHook = Address end
            end
        end
    end

    -- Fixed Tower layouts (0.9.0; README, "Fixed Tower layouts"). Each Tower section is a biome load of its
    -- own, drawn at its elevator, and the Tower has no suspend file (RE-P042). At the section's generator
    -- its phase comes from the generator and the section before it (Seeds.TowerSection), its folder from
    -- the profile's two flags (RE-P043), and a seed of the set's list for that phase and folder is forced
    -- with the six biomes' switches (Layout.Start); a list hands out each of its seeds once before any
    -- comes again. Only offline with the set's Tower part on (TowerAllows), like the rest of the part.

    -- The set's Tower layouts, or nil: none, off, or not readable (Tower.layoutsOff says why). Loads the
    -- Tower's layout table the first time a set has any.
    local function TowerLayouts()
        local Part = TowerPart()
        if not Part or Part.layouts == nil then
            Tower.layoutsFor, Tower.layouts, Tower.layoutWarnings, Tower.layoutsOff = nil, nil, {}, nil
            return nil
        end
        if Tower.layoutsFor ~= State.rules then
            Tower.layoutsFor, Tower.bags, Tower.layoutsOff = State.rules, {}, nil
            Tower.layouts, Tower.layoutWarnings = nil, {}
            if not Tower.layoutTable then
                local Ok, Table = pcall(Load, "srk_tower_layouts")
                if Ok and type(Table) == "table" then Tower.layoutTable = Table
                else Tower.layoutsOff = "the Tower's layout table could not be loaded: " .. tostring(Table) end
            end
            if Tower.layoutTable then
                Tower.layouts, Tower.layoutWarnings = Seeds.TowerNormalize(Part.layouts, Tower.layoutTable)
                if not Tower.layouts then Tower.layoutsOff = "tower.layouts can't be read"
                elseif not Tower.layouts.on then Tower.layoutsOff = "tower.layouts.enabled = false" end
            end
        end
        return (Tower.layouts and Tower.layouts.on) and Tower.layouts or nil
    end

    -- How many seeds each list has for each folder, for the rules lines.
    local function LayoutsText(Norm)
        local Parts = {}
        for _, L in ipairs(Seeds.TOWER_LISTS) do
            local Pools, Folders, Text = Norm.lists[L.key] or {}, {}, {}
            for Folder in pairs(Pools) do Folders[#Folders + 1] = Folder end
            table.sort(Folders, function(A, B) return A > B end) -- 10, the orb shot, first
            for _, Folder in ipairs(Folders) do Text[#Text + 1] = #Pools[Folder] .. " for folder " .. Folder end
            Parts[#Parts + 1] = L.key .. " " .. (#Text > 0 and table.concat(Text, " and ") or "the game's own")
        end
        return table.concat(Parts, "; ")
    end

    -- The game instance's counter TTPhaseCount, by GetTimelessTowerPhase (RE-P026: the HUD's phase less one); at a
    -- section's generator it is already the new section's (RE-P044, read in code). nil when it can't be read.
    local function PhaseCount(Context)
        local Value = nil
        pcall(function() Value = tonumber(StaticFindObject(STATICS_CDO):GetTimelessTowerPhase(Context)) end)
        return (Value and Value >= 0) and Value or nil
    end

    -- A profile flag by the game's own GetPersistentGameplayFlag (RE-081): true or false, or nil when it can't
    -- be asked. A second reading of the folder's flags, since a seed outside the folder fails the load.
    local function PersistentFlag(Context, Name)
        local Value = nil
        pcall(function() Value = StaticFindObject(STATICS_CDO):GetPersistentGameplayFlag(Context, FName(Name)) end)
        if type(Value) == "boolean" then return Value end
        return nil
    end

    -- A layout generator's construction (OnGenerator): true for the Tower's, with the section's seed set
    -- (or the game's own draw, said in the log); false for every other generator.
    function Layout.OnTower(Object, ClassName)
        local T = Seeds.TowerOfClass(ClassName)
        if not T then return false end
        local Count = PhaseCount(Object) -- raised before this generator is made (RE-P044)
        local Phase, List = Seeds.TowerSection(Tower.lastPhase, T.generator, Count)
        Tower.lastPhase = Phase
        -- A phase 1 starts a new climb, with kills of its own, the overlay's too: in the Tower a cycle start doesn't
        -- zero them (OnGameplayStarted), so a start between sections can't (the review, 25 Dec 2026).
        if Phase == 1 or not Tower.climb then
            Tower.climb = { sections = {}, kills = 0 }
            Ov.kills, Ov.killsFrom = 0, WallNow()
        end
        local Sections = Tower.climb.sections
        Sections[#Sections + 1] = { phase = Phase, from = WallNow(), kills = Tower.climb.kills }
        local Section = { name = Phase and ("Tower phase " .. Phase) or "Tower phase 4 or later", generator = T.generator,
            ebiome = T.ebiome, tower = true }
        local Before = Tower.lastSeed
        Tower.lastSeed = nil
        local Norm = TowerLayouts()
        local Why = nil
        if not Norm then
            -- Said only when something could have fixed this load: the set's Tower layouts, or its seeds.
            Why = Tower.layoutsOff or (Layout.norm ~= nil and "this set fixes no Tower layout") or nil
            if not Why then return true end
        else
            local Allowed, NotWhy = TowerAllows(true)
            if not Allowed then Why = NotWhy end
        end
        if Why then
            CloseLayoutWatch("left to the game")
            Layout.decision = { generator = T.generator, name = Section.name, source = "left to the game" }
            Layout.counts.left = Layout.counts.left + 1
            Out(nil, "layouts: left to the game: " .. Section.name .. ": " .. Why)
            return true
        end
        local Flags = ReadFlags(Object)
        local Entry = Tower.layoutTable.generators[T.generator]
        if not Flags or not Entry then
            CloseLayoutWatch("no profile state")
            Layout.counts.problems = Layout.counts.problems + 1
            Out(nil, "layouts: random for " .. Section.name .. ": "
                .. (Flags and "not in the Tower's layout table" or "the profile's flags could not be read"))
            return true
        end
        local Folder = Seeds.Folder(Entry.order, Flags)
        for i, Name in ipairs(Entry.order) do
            local Game = PersistentFlag(Object, Name)
            if Game ~= nil and Game ~= (Folder:sub(i, i) == "1") then
                CloseLayoutWatch("the flags disagree")
                Layout.counts.problems = Layout.counts.problems + 1
                Out(nil, string.format("layouts: the game's own draw for %s: the profile's flag %s is %s in its list but %s"
                    .. " to the game, so folder %s is not sure", Section.name, Name, tostring(not Game), tostring(Game), Folder))
                return true
            end
        end
        local Seed, Source, Pool = nil, "random", nil
        if not Entry.folders[Folder] then
            Source = "unknown folder" -- the developer trailer's 01 and 11
        else
            Pool = Norm.lists[List] and Norm.lists[List][Folder] or nil
            local Bag = List .. "/" .. Folder
            Tower.bags[Bag] = Tower.bags[Bag] or {}
            Seed = Seeds.TowerDraw(Pool, Tower.bags[Bag], nil, Before) -- not the section before's layout again
            if Seed then Source = "set" end
        end
        Out(nil, string.format("layouts: %s, folder %s%s: %s", Section.name, Folder, Count and (", TTPhaseCount " .. Count
            .. ((Phase and Count + 1 ~= Phase) and (", which would be phase " .. (Count + 1) .. ": SpeedrunKit's own count is used") or ""))
            or "",
            Seed and string.format("seed %d of the set's %s list (%s)", Seed, List, #Pool == 1 and "its one seed for this folder"
                or (#Pool .. " seeds for this folder, " .. #Tower.bags[List .. "/" .. Folder] .. " still to come before any comes again"))
            or (Source == "unknown folder" and "the game's own draw (a folder the Tower's layout table hasn't)"
                or ("the game's own draw (the set's " .. List .. " list has no seed for this folder)"))))
        Tower.lastSeed = Seed
        Layout.Start(Section, Folder, Seed, Source)
        return true
    end

    -- The Tower progress overlay (0.9.0; README, "The Tower's climb"). The game's own counters, read only: the
    -- phase as the HUD counts it (GetTimelessTowerPhase, RE-P026); the rooms, the section's as the HUD shows
    -- them and the climb's, from the game state's ProgressManager (RE-P044), which needs no scored run; in a
    -- scored run the play mode's phase, room, time and score (RE-P028, RE-P029: a score is never written); and
    -- the difficulty manager's kills, rooms and step (RE-P028). Its ActiveTime is no clock (RE-P044). nil for
    -- what can't be read.
    local DIFFICULTY_CDO = "/Script/Returnal.Default__DifficultyManagerComponent"
    function Tower.GameCounters(PC)
        local C = {}
        if not Valid(PC) then return C end -- no call with an empty world context
        pcall(function()
            local Counter = tonumber(StaticFindObject(STATICS_CDO):GetTimelessTowerPhase(PC))
            if Counter and Counter >= 0 then C.counter = Counter end
        end)
        pcall(function()
            local Instance = StaticFindObject(GAMEPLAY_STATICS_CDO):GetGameInstance(PC)
            local Mode = Instance:GetTimelessTowerManager():GetPlayMode()
            if Valid(Mode) then
                C.displayPhase, C.room = tonumber(Mode.DisplayPhaseCounter), tonumber(Mode.DisplayRoomCounter)
                C.time, C.score = tonumber(Mode.TimeElapsed), tonumber(Mode.TotalScore)
            end
        end)
        pcall(function()
            local Progress = StaticFindObject(GAMEPLAY_STATICS_CDO):GetGameState(PC).ProgressManager
            if Valid(Progress) then
                C.biomeRooms = tonumber(Progress:GetBiomeExploredRooms())
                C.climbRooms = tonumber(Progress:GetTotalExploredRooms())
            end
        end)
        pcall(function()
            local D = StaticFindObject(DIFFICULTY_CDO):GetDifficultyManager(PC)
            if Valid(D) then
                C.kills, C.rooms, C.step = tonumber(D.EnemyKillCounter), tonumber(D.RoomActivationCounter), tonumber(D.Step)
            end
        end)
        return C
    end

    -- What srk_overlay's Tower lines show: the phase (the play mode's, as the HUD shows it; else the game's
    -- counter; else SpeedrunKit's own count), the room, the section's time so far, the finished sections'
    -- times and kills, and the game's counters. The counters are read again when Slow.
    function Tower.Progress(PC, Slow)
        if Slow or not Tower.counters then Tower.counters = Tower.GameCounters(PC) end
        local C = Tower.counters
        local P = { room = C.biomeRooms or C.room, time = C.time, score = C.score, gameKills = C.kills, rooms = C.climbRooms,
            step = C.step, splits = {} }
        local Sections = Tower.climb and Tower.climb.sections or {}
        local Current = Sections[#Sections]
        P.phase = (C.displayPhase and C.displayPhase + 1) or (C.counter and C.counter + 1) or (Current and Current.phase)
        if Current then P.section = WallNow() - Current.from end
        for i = 1, #Sections - 1 do
            local A, B = Sections[i], Sections[i + 1]
            P.splits[i] = { phase = A.phase, seconds = B.from - A.from, kills = B.kills - A.kills }
        end
        return P
    end

    -- Every biome change, before a restart's new player exists (RE-P025): a Tower biome keeps the start
    -- weapon for its restarts while the set allows it; any other biome gets the game's own back.
    function TowerOnBiomeChanged(Biome)
        Tower.entering = false
        RegisterTowerHooks()
        if not Biome or Biome == 0 then return end
        local Part = TowerPart()
        if TOWER_BIOMES[Biome] then
            local Allowed, Why = TowerAllows(true)
            if not Allowed then
                RestoreStartGun("in the Tower, since it is left to the game")
                Tower.last = "in the Tower: left to the game: " .. Why
            elseif Part.start then
                if Tower.swappedRow ~= Part.start then
                    local Pawn = nil
                    pcall(function() Pawn = PlayerController(true).Pawn end)
                    SwapStartGun(Pawn, Part.start)
                end
                Tower.last = "in the Tower, offline: " .. (Tower.swappedRow == Part.start
                    and ("start weapon " .. Core.WeaponName(Part.start) .. " for its restarts")
                    or "the start weapon could not be put in for its restarts, so the game's own")
            else
                Tower.last = "in the Tower, offline: the game's own start weapon"
            end
            Out(nil, "Tower: " .. Tower.last)
        else
            Tower.lastPhase, Tower.lastSeed, Tower.climb, Tower.counters = nil, nil, nil, nil -- the next Tower section is a new climb's
            local B = Seeds.BiomeOfId(Biome)
            RestoreStartGun("on entering " .. (B and B.name or ("biome " .. tostring(Biome))))
            -- The start weapon's class, loaded during the biome's load, so the door needn't load it.
            if Part and Part.enabled and Part.start then pcall(WeaponClassOf, Part.start) end
        end
    end

    -- After a rules load or switch: the game's own default gun goes back unless the new set hands out the
    -- same start weapon, and the part is said.
    function TowerRulesChanged(Ar)
        local Part = TowerPart()
        if not (Part and Part.enabled and Part.start and Part.start == Tower.swappedRow) then
            RestoreStartGun("since the rules changed")
        end
        if State.off or not State.rules then return end
        for _, W in ipairs(Tower.warnings or {}) do Out(Ar, "rules, tower: " .. W) end
        if Part then
            Out(Ar, string.format("rules, tower: %s; start weapon %s; the main game %s", Part.enabled and "on, offline only" or "off",
                Part.start and Core.WeaponName(Part.start) or "the game's own", Part.only and "left to the game" or "with the set too"))
        end
        if Part and Part.layouts ~= nil then
            local Norm = TowerLayouts()
            for i = 1, math.min(#Tower.layoutWarnings, 5) do Out(Ar, "rules, tower.layouts: " .. Tower.layoutWarnings[i]) end
            if #Tower.layoutWarnings > 5 then Out(Ar, "rules, tower.layouts: " .. (#Tower.layoutWarnings - 5) .. " more warnings (srk_status lists them)") end
            Out(Ar, "rules, tower: layouts " .. (Norm and ("fixed: " .. LayoutsText(Norm)) or ("the game's own: " .. tostring(Tower.layoutsOff))))
        end
    end

    -- srk_status's Tower lines. World: for the profile's flags.
    function TowerStatus(Ar, World)
        local Part = TowerPart()
        if not Part then
            Out(Ar, "Tower: " .. ((State.off or not State.rules) and "the rules are off" or "this set has no Tower part")
                .. ", so the Tower is left to the game")
        else
            Out(Ar, string.format("Tower: this set's Tower part is %s; start weapon %s; the main game %s",
                Part.enabled and "on, offline only" or "off (tower.enabled = false)",
                Part.start and Core.WeaponName(Part.start) or "the game's own",
                Part.only and "is left to the game (tower.only = true)" or "follows the set too"))
        end
        if not State.off and State.rules then
            for _, W in ipairs(Tower.warnings or {}) do Out(Ar, "  tower warning: " .. W) end
        end
        Out(Ar, string.format("Tower: online when last asked: %s%s; door uses %d, start weapon put in %d times, put back %d times, %d problems",
            Tower.online == nil and "no answer yet" or tostring(Tower.online), Tower.onlineWhy and (" (" .. Tower.onlineWhy .. ")") or "",
            Tower.doors, Tower.swaps, Tower.restores, Tower.problems))
        Out(Ar, "Tower: last: " .. Tower.last)
        Out(Ar, string.format("Tower: rolls with the set in the Tower %d, left alone in the Tower %d, main-game rolls left alone by a set for the Tower %d",
            Rolls.inTower, Rolls.tower, Rolls.towerOnly))
        Out(Ar, "Tower: door hooks: RemoveGear " .. (Tower.gearHooked and "in" or "not in")
            .. ", the door's Interact " .. (Tower.doorHook and "in" or (Tower.gearHooked and "not needed (RemoveGear's is in)"
                or "not yet (its Blueprint loads with the first biome's Tower room)")))
        Out(Ar, "Tower: the default gun now: " .. DefaultGunLine())
        -- The fixed Tower layouts: what each list has for the folder the profile's flags select now.
        if Part and Part.layouts ~= nil then
            local Norm = TowerLayouts()
            if not Norm then
                Out(Ar, "Tower layouts: the game's own: " .. tostring(Tower.layoutsOff))
            else
                local Flags = ReadFlags(World)
                for _, L in ipairs(Seeds.TOWER_LISTS) do
                    local Entry = Tower.layoutTable.generators[L.generator]
                    local Folder = (Flags and Entry) and Seeds.Folder(Entry.order, Flags) or nil
                    local Pool = Folder and Norm.lists[L.key] and Norm.lists[L.key][Folder] or nil
                    Out(Ar, string.format("Tower layouts: %s, folder %s: %s", L.key, Folder or "? (the profile's flags can't be read now)",
                        Pool and (#Pool == 1 and tostring(Pool[1]) or (#Pool .. " seeds, each once before any comes again"))
                        or "the game's own draw"))
                end
            end
            for _, W in ipairs(Tower.layoutWarnings or {}) do Out(Ar, "  tower.layouts warning: " .. W) end
            Out(Ar, "Tower layouts: the last section's phase: " .. (Tower.lastPhase and tostring(Tower.lastPhase)
                or "none since the Tower was entered, or 4 or later"))
        end
        -- The Tower progress overlay's values, as the overlay reads them.
        local P = Tower.Progress(PlayerController(true), true)
        local Splits = {}
        for _, X in ipairs(P.splits) do
            Splits[#Splits + 1] = string.format("p%s %.1f s %d kills", tostring(X.phase or "?"), X.seconds, X.kills)
        end
        local C = Tower.counters or {}
        Out(Ar, string.format("Tower climb: phase %s (play mode %s, counter %s, SpeedrunKit's %s), room %s, section %s s; sections done: %s",
            tostring(P.phase), tostring(C.displayPhase), tostring(C.counter), tostring(Tower.lastPhase), tostring(P.room),
            P.section and string.format("%.1f", P.section) or "nil", #Splits > 0 and table.concat(Splits, ", ") or "none"))
        Out(Ar, string.format("Tower, the game's own (read only): time %s, score %s; rooms explored: this section %s (the play mode's %s),"
            .. " the climb %s; difficulty manager: kills %s, rooms %s, step %s", tostring(P.time), tostring(P.score),
            tostring(C.biomeRooms), tostring(C.room), tostring(C.climbRooms), tostring(C.kills), tostring(C.rooms), tostring(C.step)))
    end
end

-- Every biome entry: its time, the biome the state line checks for the Tower, and a split for one of the six
-- (srk_overlay's Split: none when the timer is in that biome already, as after a resume).
local function OverlayOnBiomeChanged(Id, WorldContext)
    local Biome = tonumber(Id)
    if not Biome or Biome == 0 then return end
    local Was = Ov.biome
    Layout.decision = nil
    Ov.pc = nil
    Ov.biome = Biome
    Ov.enteredAt[Biome] = WallNow()
    local B = Seeds.BiomeOfId(Biome)
    Ov.biomeName = B and B.name or nil
    if B and Ov.timer and Overlay.Split(Ov.timer, B.name, WallNow(), CycleTime(WorldContext, false)) then SaveTimerFile() end
    -- Kills count from the Tower's entry over the whole climb: from phase 2 on each section is a biome change
    -- inside the Tower, which doesn't reset them (0.9.0). A restart there is a fresh cycle, which does.
    if TOWER_BIOMES[Biome] and not (Was and TOWER_BIOMES[Was]) then Ov.kills, Ov.killsFrom = 0, WallNow() end
    local OkTower, ErrTower = pcall(TowerOnBiomeChanged, Biome)
    if not OkTower then Out(nil, "Tower, on a biome change: " .. tostring(ErrTower)) end
end

-- The overlay's layout line for a finished load of Biome (P, its status parsed): the layout it loaded and its
-- source, from a status of this biome's own generator only, as Seeds.Outcome checks; and, WithTime, how long it
-- took (the load line), once per entry. True when the layout was read. At Running (OnBiomeStateChanged), and from
-- a Tower section's watch, since from phase 3 on a section may not reach Running again (the review, 25 Dec 2026).
function Layout.Loaded(Biome, P, WithTime)
    local B = Seeds.BiomeOfId(Biome)
    -- A Tower section: its phase's generator, from the status, since phases 2 and on share biome 14 (0.9.0).
    if not B and TOWER_BIOMES[Biome] and P and not P.error then B = Seeds.TowerOfGenerator(P.generator) end
    local Name = B and B.name or ("biome " .. tostring(Biome))
    local Read = (B and P and not P.error and P.generator == B.generator) and true or false
    if Read then
        local Source = "the game's own"
        local D = Layout.decision
        if D and D.generator == B.generator then
            Source = D.source
            local InTower = not Seeds.BiomeOfId(Biome)
            if D.name and InTower then Name = D.name end -- the Tower's phase, from its section
            -- A resumed cycle keeps its layout; the Tower has no suspend file (RE-P042).
            if D.seed and P.seed ~= D.seed then Source = InTower and "not the forced seed" or "resumed, not forced" end
        end
        -- The layout line: the seed and its source. The story state, folder and variant go on the
        -- extended view's load line.
        local Named = Seeds.StateName(B.generator, P.folder)
        Ov.lastLoad = Name .. " " .. tostring(P.seed) .. " (" .. Source .. ")"
        Ov.lastWhere = (Named and (Named .. " ") or "") .. P.folder .. (P.variant ~= "" and ("/" .. P.variant) or "")
    else
        Ov.lastLoad = Name .. " - (" .. (B and "its layout could not be read" or "the game's own") .. ")"
        Ov.lastWhere = nil
    end
    local Entered = WithTime and Biome and Ov.enteredAt[Biome]
    if Entered then
        Ov.loadTime = WallNow() - Entered
        Ov.enteredAt[Biome] = nil
        Ov.loads = Ov.loads + 1
    end
    return Read
end

-- A biome reaching Running (2): its layout line and load line (Layout.Loaded), and its seed's popup.
local function OnBiomeStateChanged(Id, NewState)
    if tonumber(NewState) ~= 2 then return end
    local P = Seeds.ParseStatus(LayoutStatus())
    local Read = Layout.Loaded(tonumber(Id), P, true)
    -- The seed in the game's own notification, whatever the overlay's mode (the user, 25 Dec 2026).
    if Read and State.rules and not State.off and Layout.NotifySeed then Layout.NotifySeed(P.seed) end
end

-- Practice starts (RE-P014) -------------------------------------------------------------------------
-- srk_proficiency N: a cycle that starts in Overgrown Ruins or Echoing Ruins begins at proficiency N,
-- with the normal cap of 30, as djoole's Nexus mod 91 does for Overgrown Ruins with a pak (the idea is
-- theirs; none of their files is used). The game's own start table is changed in memory:
-- DA_ProficiencySettings.Defaults has one entry per restart biome, and the game reads it when the
-- player's proficiency component begins play and at each death. Nothing is written to a file, and a
-- restart of the game undoes it. The Tower's entry is left alone, and the daily challenge reads none of
-- them (RE-P014). While it is on, the overlay's first line says "practice".
local PROFICIENCY_SETTINGS = "/Game/Gameplay/Data/DA_ProficiencySettings.DA_ProficiencySettings"
local PRACTICE_BIOMES = { [1] = "Overgrown Ruins", [2] = "Echoing Ruins" } -- RestartBiome, as EBiome (srk_seeds)
local Practice = { level = nil, original = nil } -- original: [EBiome] = { level =, cap = }, from before the first change

local function ProficiencySettings()
    local Ok, Asset = pcall(function() return StaticFindObject(PROFICIENCY_SETTINGS) end)
    if Ok and Valid(Asset) then return Asset end
    local PC = PlayerController(true)
    Ok, Asset = pcall(function() return PC.Pawn.ProficiencyComponent.Settings end)
    return (Ok and Valid(Asset)) and Asset or nil
end

-- Sets the two restart biomes' entries: Level and OverrideMaxLevel from Want(EBiome, original), and
-- reads them back. Returns the lines to show, or nil and why.
local function WriteStarts(Want)
    local Asset = ProficiencySettings()
    if not Asset then return nil, "the game's proficiency settings are not loaded yet: start a cycle first" end
    local Lines, Seen = {}, 0
    local Ok, Err = pcall(function()
        local Defaults = Asset.Defaults
        for i = 1, Defaults:GetArrayNum() do
            local Entry = Defaults[i]
            local Biome = tonumber(Entry.RestartBiome)
            if Biome and PRACTICE_BIOMES[Biome] then
                Seen = Seen + 1
                Practice.original = Practice.original or {}
                if not Practice.original[Biome] then
                    Practice.original[Biome] = { level = tonumber(Entry.Level), cap = tonumber(Entry.OverrideMaxLevel) }
                end
                local Level, Cap = Want(Biome, Practice.original[Biome])
                Entry.Level = Level
                Entry.OverrideMaxLevel = Cap
                local NowLevel, NowCap = tonumber(Entry.Level), tonumber(Entry.OverrideMaxLevel)
                Lines[#Lines + 1] = string.format("%s: starts at %s, cap %s%s", PRACTICE_BIOMES[Biome], tostring(NowLevel),
                    (NowCap and NowCap >= 0) and tostring(NowCap) or "30 (the normal one)",
                    (NowLevel == Level and NowCap == Cap) and "" or " (the write did not hold)")
            end
        end
    end)
    if not Ok then return nil, "the start table could not be changed: " .. tostring(Err) end
    if Seen == 0 then return nil, "the start table has no entry for Overgrown Ruins or Echoing Ruins" end
    return Lines
end

-- The practice level again after a cycle starts, in case the table was loaded anew.
local function KeepPractice()
    if not Practice.level then return end
    local Level = Practice.level
    local Lines, Why = WriteStarts(function() return Level, -1 end)
    if not Lines then Out(nil, "practice start: " .. tostring(Why)) end
end

-- A cycle starting (srk_overlay's CycleStarted): a fresh one starts the run timer over; any other start
-- (a resume, a continued cycle) keeps it only if it can be this cycle's, else line 12 shows -. The HUD
-- that sent the event is the world the cycle time is read in.
-- The game's developer keys (RE-163). UE4SS's CheatManagerEnablerMod gives the player controller a
-- cheat manager, which the retail game never makes, with its debug key switch on from its constructor:
-- Space, which also jumps, then toggles the stat fps and stat unit displays, M a debug mouse aim, and the
-- digits a debug enemy type. SpeedrunKit switches it off on the controller's cheat manager after each
-- pawn restart and at each cycle start; another mod's cheat commands keep working. A
-- display already on stays until "stat fps" and "stat unit" are typed in the console again. True when
-- the controller has a cheat manager.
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

-- A rules file that didn't load, once per error at the next cycle start, as the game's own HUD notice,
-- so it shows with the overlay off too; the overlay's state line and srk_status keep it.
local function NoticeRulesError()
    if not State.rulesError or State.rulesErrorShown == State.rulesError then return end
    State.rulesErrorShown = State.rulesError
    local Ok, Err = pcall(function()
        StaticFindObject(HUD_CDO):HUDShowOverlayNotification(PlayerController(true),
            FText("SpeedrunKit: " .. (Overlay.ShortError(State.rulesError) or "a rules file has an error") .. " (srk_status)"), 8)
    end)
    if not Ok then Out(nil, "the rules error notice could not be shown: " .. tostring(Err)) end
end

local function OnGameplayStarted(Hud)
    Ov.starts = (Ov.starts or 0) + 1 -- a lockdown hold ends with its cycle (srk_lockdowns' Decide)
    -- Kills restart with each cycle; in the Tower with each climb instead, at its phase 1 (Layout.OnTower).
    if not (Ov.biome and TOWER_BIOMES[Ov.biome]) then Ov.kills, Ov.killsFrom = 0, WallNow() end
    DebugKeysOff(PlayerController(true))
    if TowerPart() or Tower.swappedClass then
        Out(nil, "Tower: a cycle starts in " .. (Ov.biomeName or ("biome " .. tostring(Ov.biome))) .. "; default gun: " .. DefaultGunLine())
    end
    NoticeRulesError()
    KeepPractice()
    local T = CycleTime(Hud, true)
    local Stage = Seeds.Stage(Valid(Hud) and ReadFlags(Hud) or nil) -- the tutorial, or the restart that leaves it
    local Timer, Fresh = Overlay.CycleStarted(Ov.timer or Ov.pending, T, WallNow(), Ov.biomeName, Stage)
    Ov.timer, Ov.pending = Timer, nil
    if Fresh then
        Ov.cycles = Ov.cycles + 1
        SaveTimerFile()
    elseif T == nil and not Ov.cycleWarned then
        Ov.cycleWarned = true
        Out(nil, "overlay: the cycle time could not be read when a cycle started, so the run timer shows -")
    end
end

-- Loads rules.lua (or uses Override) and prepares the plan. Nothing is written to the game here.
local function Prepare(Reason, Ar, Override)
    if Pending then Restore("before reading the rules again") end
    if Override then
        State.rules, State.rulesError, State.off, State.fingerprint = Override, nil, true, nil
    else
        local Rules, Err, Print, Text = LoadRules()
        if not Rules then
            State.rulesError = Err
            Out(Ar, Err .. (State.rules and not State.off and "; the previous rules stay in effect"
                or "; no rules are in effect, so weapons roll as in the game")
                .. "; the overlay's state line shows the error until a set loads")
            return false
        end
        State.rules, State.rulesError, State.off, State.fingerprint = Rules, nil, false, Print
        -- The set's own rules, for the Settings page also while srk_off is in effect; and for "ui" the set
        -- it was copied from, so the overlay says "ui:glitched", or "ui:glitched*" once it was changed.
        State.loaded, State.loadedName, State.uiMeta, State.label = Rules, SetName, nil, SetName
        local OkLabel, ErrLabel = pcall(function()
            State.uiMeta = SetName == Menu.UI.SET and Menu.UI.ReadMeta(Text) or nil
            State.label = Menu.UI.Label(SetName, Rules, State.uiMeta)
        end)
        if not OkLabel then Out(Ar, "the set's label for the overlay: " .. tostring(ErrLabel)) end
    end
    PrepareSeeds(Ar)
    if Layout.PrepareRooms then Layout.PrepareRooms(Ar) end
    TowerRulesChanged(Ar)
    if Core.Switches(State.rules).level_by_weapon then
        Levels.wanted = true
        Levels.Register(Ar)
    end
    State.plan = nil
    local Table = FindTable(true)
    if not Table then
        Out(Ar, "rules " .. (State.off and "off" or "loaded") .. " (" .. Reason
            .. "); the trait table is not loaded yet, so they are checked at the first roll")
        return true
    end
    return EnsurePlan(Table, Ar)
end

-- Rolls -----------------------------------------------------------------------------------------

-- Weapon is the roll's weapon; Player the callback's parameter, read only for trait_level = 0.
local function BeforeRoll(Weapon, Player)
    Rolls.reason, Rolls.towerRoll = nil, false
    if Pending then Restore("before the next roll") end
    local Row = NameOf(Weapon:GetClass()) or "?"
    local Name = Core.WeaponName(Row)
    -- A weapon that already has its traits, such as one restored from a suspended cycle or a room's
    -- saved pickup, runs this call too, but the game doesn't roll it: FindTraits leaves at once on
    -- TraitsFound (RE-151). So the table is left alone, and the log doesn't call it a roll.
    local Found = nil
    pcall(function() Found = Weapon.TraitsFound end)
    if Found == true then
        Rolls.kept, Rolls.reason = Rolls.kept + 1, "kept"
        Rolls.last = Name .. ": set up with the traits it already had (no roll)"
        return
    end
    if State.off or not State.rules then
        return LeaveAlone("off", Name .. ": the game's own roll (rules off)")
    end
    local Mode, Active = InChallenge(Weapon), ChallengeActive()
    if ChallengeStarted or Mode == true or Active == true then
        return LeaveAlone("challenge", Name .. ": daily challenge, left alone")
    end
    if Mode == nil or Active == nil then
        return LeaveAlone("unchecked", Name .. ": challenge mode could not be checked, left alone")
    end
    local Biome = CurrentBiome()
    if Biome == nil then
        return LeaveAlone("unchecked", Name .. ": the biome could not be read, left alone")
    end
    -- The Tower (0.6.0): a set's rules apply there only with its tower part on and the game offline, and
    -- a set for the Tower only leaves the main game's rolls alone (Core.TowerDecision). A roll between
    -- the Tower's door and the Tower is the Tower's.
    local InTower = TOWER_BIOMES[Biome] == true or Tower.entering
    local Allowed, Why = TowerAllows(InTower)
    if not Allowed then
        if InTower then return LeaveAlone("tower", Name .. ": in the Tower, left alone: " .. Why) end
        return LeaveAlone("towerOnly", Name .. ": left to the game: " .. Why)
    end
    Rolls.towerRoll = InTower
    local Table = FindTable(false)
    if not EnsurePlan(Table, nil) then
        return LeaveAlone("failed", Name .. ": the trait table could not be read, left alone")
    end
    local RowPlan, Originals = State.plan[Row], State.originals[Row]
    if not RowPlan or not Originals then
        return LeaveAlone("unknown", Name .. ": not in the trait table, left alone")
    end
    -- What to put back: the game's own chances, read between rolls. Kept before anything changes.
    local Saved = {}
    for Pool, List in pairs(Originals) do
        Saved[Pool] = {}
        for i, E in ipairs(List) do Saved[Pool][i] = E.chance end
    end
    local Mine = { table = Table, row = Row, saved = Saved }
    -- With trait_level = 0 also the weapon and the trait level its switch holds, for the hook inside the roll.
    if State.switches.level_by_weapon then Mine.weapon, Mine.level = Weapon, Levels.Before(Player) end
    Pending = Mine
    RestoreSoon(Mine)
    WriteRow(Table, State.fields, Row, RowPlan)
    for _, Key in ipairs(SWITCH_ORDER) do
        local Value = State.switches[Key]
        if Key == "force_trait_level" and Mine.level then Value = Mine.level end
        local Ok, Detail = SetSwitch(SWITCHES[Key], Value)
        if not Ok then
            Rolls.failed = Rolls.failed + 1
            Out(nil, "could not set switch " .. Key .. " for " .. Name .. ": " .. tostring(Detail))
        end
    end
    Rolls.applied = Rolls.applied + 1
    Rolls.last = Name .. ": rolled with the rules"
end

local TraitFields = nil

-- The member names of the weapon's TraitsRuntime entries: RE-073's, or what the game reports.
local function DiscoverTraitFields(Weapon)
    local Fields, Found = {}, nil
    for K, Name in pairs(TRAIT_FIELDS) do Fields[K] = Name end
    local Prop, Class, Depth = nil, nil, 0
    pcall(function() Class = Weapon:GetClass() end)
    while Valid(Class) and not Prop and Depth < 12 do
        pcall(function()
            Class:ForEachProperty(function(P)
                if NameOf(P) == "TraitsRuntime" then
                    Prop = P
                    return true
                end
            end)
        end)
        if not Prop then
            local Super = nil
            pcall(function() Super = Class:GetSuperStruct() end)
            Class = Super
        end
        Depth = Depth + 1
    end
    if Prop then
        local Struct = nil
        pcall(function() Struct = Prop:GetInner():GetStruct() end)
        local Wanted = {}
        for K in pairs(TRAIT_FIELDS) do Wanted[#Wanted + 1] = K end
        Found = FindProps(Struct, Wanted)
        for K in pairs(TRAIT_FIELDS) do
            if Found[K] then Fields[K] = Found[K].name end
        end
    end
    return Fields, (Found ~= nil and next(Found) ~= nil)
end

local function DescribeWeaponWith(Weapon, F)
    local Class = NameOf(Weapon:GetClass()) or "?"
    local Owner = nil
    pcall(function() Owner = Weapon:GetOwner() end)
    local OwnerName = Valid(Owner) and (NameOf(Owner:GetClass()) or "?") or "nobody"
    local Level = "?"
    pcall(function() Level = tostring(Weapon.WeaponProficiencyLevel) end)
    local Parts = {}
    local Ok, Problem = pcall(function()
        local Array = Weapon.TraitsRuntime
        for i = 1, Array:GetArrayNum() do
            local T = Array[i]
            local Type = tonumber(T[F.TraitType])
            local Goal = tonumber(T[F.UnlockGoal]) or 0
            local Text = (tonumber(T[F.Slot]) == 2 and "alt-fire " or "") .. Core.NameOf(Class, Type)
                .. " " .. tostring(T[F.Level])
            if Goal > 0 then
                Text = Text .. string.format(" (locked, %s of %d kills)", tostring(T[F.UnlockProgress]), Goal)
            end
            Parts[#Parts + 1] = Text
        end
    end)
    if not Ok then Parts[#Parts + 1] = "traits unreadable: " .. tostring(Problem) end
    return string.format("%s, weapon level %s, owned by %s: %s", Core.WeaponName(Class), Level, OwnerName,
        #Parts > 0 and table.concat(Parts, "; ") or "no traits")
end

-- Uses the confirmed member names once found; until then RE-073's, looking again each time.
local function DescribeWeapon(Weapon)
    if TraitFields then return DescribeWeaponWith(Weapon, TraitFields) end
    local Fields, Confirmed = DiscoverTraitFields(Weapon)
    if Confirmed then TraitFields = Fields end
    return DescribeWeaponWith(Weapon, Fields)
end

-- After a roll with trait_level = 0: every trait's level against the table. A difference means the switch
-- didn't reach the roll in time; it is logged and counted as a problem.
function Levels.Check(Mine, Weapon)
    local F = TraitFields or TRAIT_FIELDS
    local WeaponLevel, Level, Count, Wrong = nil, nil, 0, 0
    local Ok, Problem = pcall(function()
        WeaponLevel = tonumber(Weapon.WeaponProficiencyLevel)
        Level = Core.TraitLevelFor(WeaponLevel)
        local Array = Weapon.TraitsRuntime
        Count = Array:GetArrayNum()
        for i = 1, Count do
            if tonumber(Array[i][F.Level]) ~= Level then Wrong = Wrong + 1 end
        end
    end)
    if Ok and Count == 0 then return end -- nothing rolled: a profile without alt-fires (RE-151)
    Levels.rolls = Levels.rolls + 1
    if Mine.ran then Levels.ran = Levels.ran + 1 end
    if Mine.changed then Levels.changed = Levels.changed + 1 end
    if Ok and Wrong == 0 then return end
    Levels.wrong = Levels.wrong + 1
    Rolls.failed = Rolls.failed + 1
    local Text = "could not be checked: " .. tostring(Problem)
    if Ok then
        Text = string.format("%d of %d differ from level %s, the table's for weapon level %s (trait_level = 0)", Wrong, Count,
            tostring(Level), tostring(WeaponLevel))
    end
    Out(nil, "trait levels: " .. Text .. (Mine.ran and "" or "; the hook inside the roll did not run"))
end

-- The rolls the rules applied are logged. Every pickup's roll is described for the overlay (line 8); a
-- weapon without traits (the melee blade runs this too) has nothing to show and leaves the line.
local function AfterRoll(Weapon)
    local Mine = Pending
    local Applied = Mine ~= nil
    if Applied then Restore("after the roll") end
    local Ok, Line = pcall(DescribeWeapon, Weapon)
    if Applied then
        if Rolls.towerRoll then Rolls.inTower = Rolls.inTower + 1 end
        Out(nil, "rolled with set \"" .. tostring(SetName) .. "\"" .. (Rolls.towerRoll and " in the Tower" or "")
            .. ": " .. (Ok and Line or ("(unreadable: " .. tostring(Line) .. ")")))
        -- A weapon with traits and no alt-fire: the game draws an alt-fire only from those the profile has
        -- unlocked (RE-077), so none of those the set allows for it was unlocked yet. A rules question for
        -- the set, said here, not changed.
        local Count = nil
        pcall(function() Count = Weapon.TraitsRuntime:GetArrayNum() end)
        if Ok and type(Count) == "number" and Count > 0 and not Line:find("alt-fire ", 1, true) then
            Rolls.noAltFire = Rolls.noAltFire + 1
            Rolls.noAltFireLast = (Line:gsub(", owned by [^:]+:", ":"))
            Out(nil, "no alt-fire: " .. Rolls.noAltFireLast .. ": none of the alt-fires the set allows for it is unlocked"
                .. " on this profile yet (an alt-fire joins when its biome is first entered)")
        end
        if Mine.level then Levels.Check(Mine, Weapon) end
    elseif Rolls.reason == "kept" then
        -- Not a roll, so the overlay's last roll stays as it was.
        Out(nil, "set up with the traits it already had (no roll): " .. (Ok and Line or ("(unreadable: " .. tostring(Line) .. ")")))
        return
    end
    local Traits = nil
    pcall(function() Traits = Weapon.TraitsRuntime:GetArrayNum() end)
    if Ok and type(Traits) == "number" then
        Ov.lastRoll = (Line:gsub(", owned by [^:]+:", ":")) .. " (" .. (Applied and "rules" or (Rolls.reason or "the game's own")) .. ")"
    end
end

local HookDone = false
local ChallengeHookDone = false

local function RegisterRollHook()
    if HookDone then return true end
    local Ok, Err = pcall(RegisterHook, ROLL_FUNCTION,
        function(Context, Player)
            local Okay, Problem = pcall(function() BeforeRoll(Context:get(), Player) end)
            if not Okay then
                Rolls.failed = Rolls.failed + 1
                Out(nil, "before a roll: " .. tostring(Problem))
                Restore("after an error before the roll")
            end
        end,
        function(Context)
            local Okay, Problem = pcall(function() AfterRoll(Context:get()) end)
            if not Okay then
                Out(nil, "after a roll: " .. tostring(Problem))
                Restore("after an error after the roll")
            end
        end)
    HookDone = Ok
    Out(nil, "hook " .. ROLL_FUNCTION .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    if Ok then
        local OkChallenge, ErrChallenge = pcall(RegisterHook, CHALLENGE_START, function(Context)
            if not ChallengeStarted then
                ChallengeStarted = true
                if Pending then Restore("because a daily challenge starts") end
                ResetSwitches("a daily challenge starts")
                CloseLayoutWatch("a daily challenge starts")
                Out(nil, "a daily challenge starts: every roll is left alone until the game is restarted")
            end
        end)
        ChallengeHookDone = OkChallenge
        Out(nil, "hook " .. CHALLENGE_START .. ": " .. tostring(OkChallenge) .. (OkChallenge and "" or (" " .. tostring(ErrChallenge))))
    end
    return Ok
end

local LayoutHookDone = false

-- OnBiomeChanged comes through ProcessEvent on every way into a biome (RE-079). Tried like the roll hook.
local function RegisterLayoutHooks()
    if LayoutHookDone then return true end
    local Ok, Err = pcall(RegisterHook, BIOME_CHANGED, function(Context, NewBiome)
        local Okay, Problem = pcall(function()
            local Id = nil
            pcall(function() Id = NewBiome:get() end)
            OnBiomeChanged(Context:get(), Id)
        end)
        if not Okay then Out(nil, "on a biome change: " .. tostring(Problem)) end
        local OkOverlay, ProblemOverlay = pcall(function()
            local Id, Object = nil, nil
            pcall(function() Id = NewBiome:get() end)
            pcall(function() Object = Context:get() end)
            OverlayOnBiomeChanged(Id, Object)
        end)
        if not OkOverlay then Out(nil, "overlay, on a biome change: " .. tostring(ProblemOverlay)) end
    end)
    LayoutHookDone = Ok
    Out(nil, "hook " .. BIOME_CHANGED .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
    return Ok
end

local OverlayHooks = {} -- [function path] = true once its hook is in
local OverlayHookDone = false

-- The overlay's records: a biome's state, a cycle's start, a death. Tried like the roll hook; each is
-- registered once, so a retry after one failed never adds a second copy of the others.
local function RegisterOverlayHooks()
    if OverlayHookDone then return true end
    local function Hook(Path, Handler)
        if OverlayHooks[Path] then return true end
        local Ok, Err = pcall(RegisterHook, Path, function(Context, A, B)
            local Okay, Problem = pcall(Handler, Context, A, B)
            if not Okay then Out(nil, "overlay, " .. Path .. ": " .. tostring(Problem)) end
        end)
        Out(nil, "hook " .. Path .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
        if Ok then OverlayHooks[Path] = true end
        return Ok
    end
    local A = Hook(BIOME_STATE_CHANGED, function(_, Biome, NewState)
        local Id, Value = nil, nil
        pcall(function() Id = Biome:get() end)
        pcall(function() Value = NewState:get() end)
        OnBiomeStateChanged(Id, Value)
    end)
    local B = Hook(GAMEPLAY_STARTED, function(Context)
        local Hud = nil
        pcall(function() Hud = Context:get() end)
        OnGameplayStarted(Hud)
    end)
    local C = Hook(DEATH_RECORDED, function() Ov.deathsSession = Ov.deathsSession + 1 end)
    local D = Hook(ENEMY_KILLED, function(Context)
        local Mine = true
        pcall(function()
            local PC = PlayerController(false)
            if Valid(PC) and Valid(PC.Pawn) then Mine = Context:get():GetOwner():GetAddress() == PC.Pawn:GetAddress() end
        end)
        if Mine then
            Ov.kills = Ov.kills + 1
            Ov.killsFrom = Ov.killsFrom or WallNow()
            if Tower.climb then Tower.climb.kills = Tower.climb.kills + 1 end -- the climb's own count, for its splits
        end
    end)
    OverlayHookDone = A and B and C and D
    return OverlayHookDone
end

-- The overlay: one game text widget on the viewport (RE-101), F6 cycling none, minimal, extended --
-- Nothing runs while the mode is none. Otherwise the values are read every refresh (the slow ones
-- every fourth), and the widget's text is set only when it changed (DESIGN-0.3.0.md).

local View = {
    mode = "none", widget = nil, text = nil, loop = 0, tick = 0, cache = {}, errorLogged = false,
    settings = Overlay.Settings(nil), warnings = {}, fpsFrames = nil, fpsAt = nil,
}
local NotifyDone = false -- set at start-up, when the generator notification is in

local function Attempt(F)
    local Ok, Value = pcall(F)
    if Ok then return Value end
    return nil
end

-- F on the game thread at the start of an engine tick when UE4SS offers that (as RestoreSoon does), so
-- the widget is never made or removed inside another call, such as a paint.
local function AtTick(F)
    if EGameThreadMethod and EGameThreadMethod.EngineTick and pcall(ExecuteInGameThread, F, EGameThreadMethod.EngineTick) then return end
    ExecuteInGameThread(F)
end

-- The settings' overlay table; the key is checked against UE4SS's Key table.
local function ReadOverlaySettings()
    local Settings, _, _, SectionText = Actions.Settings()
    local OkPage, Effective = pcall(Menu.UI.Effective, Settings, SectionText, (LoadTable(Menu.UI.PAGE)))
    if OkPage then Settings = Effective end -- the Settings page's overlay settings (state/page.lua) over those
    local S, W = Overlay.Settings(type(Settings) == "table" and Settings.overlay or nil)
    if Key[S.key] == nil then
        W[#W + 1] = string.format("overlay.key %q is not a key name; F6 is used", tostring(S.key))
        S.key = "F6"
    end
    View.settings, View.warnings = S, W
end

-- Forced lockdowns only (RESEARCH.md, R25 to R33) ------------------------------------------------
-- With random_lockdowns = false, the game's own switch (UProgressManager.ManualLockdownDisableRequests,
-- RE-143) is 1 while the player is in a random room or one srk_lockdowns opens (Overgrown Ruins' big
-- rooms before the teleporter, and the rooms of no class after them until a forced room), and 0 elsewhere. It is written from a hook on the
-- HUD's PlayerRoomChanged, which the game runs at every room entry before it checks for locks (RE-146),
-- so a random room's doors never close. Nothing is written while the mode is the game's own, except a
-- 0 after SpeedrunKit's own 1.
local LOCK_ROOM_CHANGED = "/Script/Returnal.TouristHUD:PlayerRoomChanged"
local LOCK_CHANGED = "/Script/Returnal.ProgressManager:MulticastLockdownChanged"
local Lock = {
    override = nil, -- srk_lockdowns forced|all; nil: the set's own
    written = nil, -- the last value SpeedrunKit wrote; nil before any
    gen = 0, -- one more at each room entry, so a late 0 never follows a newer room
    index = nil, room = nil, class = nil, -- the room last entered and its class
    held = nil, -- { biome, start, room } after an opened room (srk_lockdowns' Decide), until a forced room
    writes = 0, locks = 0, leaks = 0, behind = 0, problems = 0, last = "-", hooks = {},
    ownFor = nil, own = "all", ownWhy = nil, -- the set's own mode, read once for each rules table
}

-- The set's own mode, and a warning for a value that is not true or false.
local function OwnLockMode()
    if Lock.ownFor ~= State.rules then
        Lock.ownFor, Lock.own, Lock.ownWhy = State.rules, "all", nil
        if State.rules then Lock.own, Lock.ownWhy = Lockdowns.Mode(Core.Normalize(State.rules).random_lockdowns) end
    end
    return Lock.own, Lock.ownWhy
end

-- The mode in effect: the game's own with the rules off, in a daily challenge and in the Tower, as
-- for rolls; else srk_lockdowns', else the set's.
local function LockMode()
    if State.off or not State.rules then return "all" end
    if ChallengeStarted or (Ov.biome and TOWER_BIOMES[Ov.biome]) then return "all" end
    if Lock.override then return Lock.override end
    local Part = TowerPart()
    if Part and Part.only then return "all" end -- a set for the Tower only leaves the main game's lockdowns to the game
    return (OwnLockMode())
end

-- The biome's internal name, as the room table keys it: from the biome last entered, which a hook
-- keeps, so a room entry costs no search; asked for only when none is known yet.
local function LockBiome()
    local B = Seeds.BiomeOfId(Ov.biome or CurrentBiome())
    return B and B.internal or nil
end

local function LockRoomName(Context, Index)
    if type(Index) ~= "number" or Index < 0 then return nil end
    return Attempt(function() return StaticFindObject(HELPERS_CDO):GetRoomNameByIndex(Context, Index):ToString() end)
end

-- The game's switch, on the progress manager the game's own code uses (RE-146: a subobject of the
-- game state, so it is asked for each time).
local function WriteLockSwitch(Context, Value)
    local Manager = Attempt(function() return StaticFindObject(HELPERS_CDO):GetProgressManager(Context) end)
    if not Valid(Manager) then
        Lock.problems, Lock.last = Lock.problems + 1, "the progress manager could not be found"
        return false
    end
    local Ok = pcall(function() Manager.ManualLockdownDisableRequests = Value end)
    if Ok then
        Lock.written, Lock.writes = Value, Lock.writes + 1
    else
        Lock.problems, Lock.last = Lock.problems + 1, "the switch could not be written"
    end
    return Ok
end

-- The player's room, entered now or checked again: the switch for it. With the game's own lockdowns
-- nothing is asked, so a room entry costs nothing; a 1 of SpeedrunKit's own goes back to 0.
local function LockOnRoom(Context, Index)
    Lock.gen = Lock.gen + 1
    local Mine = Lock.gen
    local Mode = LockMode()
    Lock.index = Index
    if Mode ~= "forced" then
        Lock.room, Lock.class, Lock.held = nil, nil, nil
        if Lock.written == 1 then WriteLockSwitch(Context, 0) end
        return
    end
    Lock.room = LockRoomName(Context, Index)
    local Biome = LockBiome()
    Lock.class = Lockdowns.Class(Biome, Lock.room)
    -- A hold ends with the biome or the cycle it began in.
    if Lock.held and (Lock.held.biome ~= Biome or Lock.held.start ~= Ov.starts) then Lock.held = nil end
    local Value, Now, Hold = Lockdowns.Decide(Mode, Lock.class, Lockdowns.Open(Biome, Lock.room), Lock.held ~= nil)
    if not Hold then
        Lock.held = nil
    elseif not Lock.held or Lockdowns.Open(Biome, Lock.room) then
        Lock.held = { biome = Biome, start = Ov.starts, room = Lock.room }
    end
    if Now then
        WriteLockSwitch(Context, Value)
    elseif Lock.written == 1 then
        ExecuteWithDelay(Lockdowns.LATER_MS, function()
            AtTick(function()
                if Lock.gen == Mine then WriteLockSwitch(PlayerController(false) or Context, 0) end
            end)
        end)
    end
end

-- The room the player is in now: after srk_lockdowns, and after the rules are read again.
local function ReapplyLockdowns()
    local PC = PlayerController(true)
    if not Valid(PC) then return end
    local Index = Attempt(function() return tonumber(StaticFindObject(STATICS_CDO):GetLocalPlayerRoomIndex(PC)) end)
    if Index then LockOnRoom(PC, Index) end
end

local function LockHooksDone() return Lock.hooks[LOCK_ROOM_CHANGED] == true and Lock.hooks[LOCK_CHANGED] == true end

-- Room versions (0.10.0; README, "Room versions") ------------------------------------------------------------
-- A set's rooms (Seeds.RoomsNormalize): for each room it names, the versions it may load. The game draws a room's
-- version as the room first loads, in its selector's PrepareForLevelLoads, from the weights on that room's own copy
-- of the selector (RE-P063). Just before, the other versions get weight 0; just after, they get their weights back,
-- so the copy is left as shipped and a suspend saves what a natural pick saves. Once per biome load: a resumed
-- cycle keeps its stored pick, and in co-op the host's pick counts. Left to the game with the rules off, for a
-- Tower-only set, and after a daily challenge, whose draw is seeded the same for every player. The hook is
-- registered the first time a set names a room.
Layout.rooms = { norm = nil, warnings = {}, off = nil, hooked = false, saved = nil, picks = {}, pieces = {} }

-- The set's rooms, after each rules load (Prepare).
function Layout.PrepareRooms(Ar)
    local R = Layout.rooms
    R.norm, R.warnings, R.off = nil, {}, nil
    if State.off or not State.rules then return end
    local Norm = Core.Normalize(State.rules)
    if Norm.rooms == nil then return end
    local Part = Core.TowerPart(Norm.tower)
    if Part and Part.only then
        R.off = "this set is for the Tower only (tower.only = true)"
        Out(Ar, "rooms: the game's own, since " .. R.off)
        return
    end
    local Rooms, Warnings = Seeds.RoomsNormalize(Norm.rooms)
    R.warnings = Warnings
    for _, W in ipairs(Warnings) do Out(Ar, "rules, rooms: " .. W) end
    if not Rooms then return end
    if not Rooms.on then
        R.off = "rooms.enabled = false"
        Out(Ar, "rooms: the game's own, since " .. R.off)
        return
    end
    R.norm = Rooms
    for _, Room in ipairs(Seeds.ROOMS) do
        local Versions = Rooms.rooms[Room.room]
        if Versions then Out(Ar, string.format("rooms: %s (%s) loads %s", Room.name, Room.room, table.concat(Versions, " or "))) end
    end
    Layout.RegisterRoomHook()
end

-- A selector's dressings, read in place: { name = LevelName, weight = OccurrenceWeight, dressing = the element }.
function Layout.RoomDressings(Selector)
    local List = {}
    pcall(function()
        Selector.SublevelDressings:ForEach(function(_, E)
            local D = E:get()
            local Name = Attempt(function() return D.LevelName:ToString() end)
            List[#List + 1] = { name = type(Name) == "string" and Name or tostring(Name),
                weight = tonumber(Attempt(function() return D.OccurrenceWeight end)), dressing = D }
        end)
    end)
    return List
end

-- A version's letter from its level name, or the name as it is.
function Layout.RoomVersion(Room, Name)
    if type(Name) == "string" and Name:sub(1, #Room.prefix) == Room.prefix then return Name:sub(#Room.prefix + 1) end
    return tostring(Name)
end

-- Just before a room's pick: the other versions' weights to 0, kept to be put back.
function Layout.BeforeRoomPick(Selector)
    local R = Layout.rooms
    R.saved = nil
    if not Valid(Selector) then return end
    local Room = Seeds.RoomOfSelector(Attempt(function() return Selector:GetClass():GetFName():ToString() end))
    if not Room then return end
    local List = Layout.RoomDressings(Selector)
    local Seen = {}
    for i, D in ipairs(List) do Seen[i] = Layout.RoomVersion(Room, D.name) .. " " .. tostring(D.weight) end
    local S = { address = Attempt(function() return Selector:GetAddress() end), room = Room, seen = table.concat(Seen, ", ") }
    R.saved = S
    local Versions = R.norm and R.norm.rooms[Room.room] or nil
    if not Versions then return end
    S.versions = Versions
    S.why = (State.off or not State.rules) and "the rules are off" or LeaveLayoutsAlone(PlayerController(true) or Selector, nil)
    if S.why then return end
    local Zero, Why = Seeds.RoomZeros(Room, List, Versions)
    if not Zero then
        S.why = Why
        return
    end
    S.old, S.written = {}, true
    for _, i in ipairs(Zero) do
        local D = List[i]
        S.old[#S.old + 1] = { entry = D, weight = D.weight }
        local Ok = pcall(function() D.dressing.OccurrenceWeight = 0 end)
        if not Ok or tonumber(Attempt(function() return D.dressing.OccurrenceWeight end)) ~= 0 then S.written = false end
    end
end

-- Just after: the weights back, and the version the game picked, logged once per room and biome load.
function Layout.AfterRoomPick(Selector)
    local R = Layout.rooms
    local S = R.saved
    R.saved = nil
    if not S or not Valid(Selector) or Attempt(function() return Selector:GetAddress() end) ~= S.address then return end
    for _, O in ipairs(S.old or {}) do pcall(function() O.entry.dressing.OccurrenceWeight = O.weight end) end
    local Picked = Attempt(function() return Selector.SelectedSingleVariationSublevelDressing.LevelName:ToString() end)
    local How = (not S.versions) and "the game's own: the set names no version"
        or (S.why and ("the game's own: " .. S.why))
        or (S.written and ("the set's " .. table.concat(S.versions, " or ")))
        or "the game's own: the weights could not be written"
    local Line = string.format("%s: %s (%s)", S.room.name, Layout.RoomVersion(S.room, Picked), How)
    if R.picks[S.room.room] ~= Line then
        Out(nil, "rooms: " .. Line .. "; versions and weights: " .. S.seen)
        if type(Picked) == "string" and Picked ~= "" then Layout.RoomPieces(S.room, Picked, 1) end
    end
    R.picks[S.room.room] = Line
end

-- The loaded version's own pieces, once its level is in the world, so the log says what the room holds and not
-- only its letter (the user, 26 Dec 2026): each hook point (every one has a HookShotTargetComponent, RE-P062) by
-- its kind, and each mist elevator, with its height, lowest first. Only the version's own level counts, not the
-- room's base, whose pieces are the same in every version. Looked for every second for up to 60 s after the
-- pick, since the version's level streams in after it.
function Layout.RoomPieces(Room, Level, Try)
    ExecuteWithDelay(1000, function()
        ExecuteInGameThread(function()
            local Pieces = {}
            -- The height of the piece's actor: the hook components themselves read 0 there (in game, 26 Dec 2026).
            local function Add(Kind, Object)
                local Z = tonumber(Attempt(function() return Object:GetOwner():K2_GetActorLocation().Z end)
                    or Attempt(function() return Object:K2_GetActorLocation().Z end))
                Pieces[#Pieces + 1] = { kind = Kind, z = Z }
            end
            for _, C in ipairs(Attempt(function() return FindAllOf("HookShotTargetComponent") end) or {}) do
                if Valid(C) and FullName(C):find(Level, 1, true) then
                    Add(Seeds.PieceName(Attempt(function() return C:GetOwner():GetClass():GetFName():ToString() end)), C)
                end
            end
            for _, E in ipairs(Attempt(function() return FindAllOf("BP_MistElevatorRoute_C") end) or {}) do
                if Valid(E) and FullName(E):find(Level, 1, true) then Add(Seeds.PieceName("BP_MistElevatorRoute_C"), E) end
            end
            if #Pieces == 0 and Try < 60 then return Layout.RoomPieces(Room, Level, Try + 1) end
            table.sort(Pieces, function(A, B) return (A.z or 0) < (B.z or 0) end)
            local Text = {}
            for i, P in ipairs(Pieces) do
                local Z = P.z
                Text[i] = P.kind .. ((type(Z) == "number" and Z == Z and math.abs(Z) < 1e9) and string.format(" at z %d", math.floor(Z + 0.5)) or "")
            end
            local Line = string.format("%s %s holds: %s", Room.name, Layout.RoomVersion(Room, Level),
                #Text > 0 and table.concat(Text, ", ") or "no hook point or mist elevator found in 60 s")
            Layout.rooms.pieces[Room.room] = Line -- for srk_status, which the game's console shows
            Out(nil, "rooms: " .. Line)
        end)
    end)
end

function Layout.RegisterRoomHook()
    local R = Layout.rooms
    if R.hooked then return end
    local Path = "/Script/Returnal.LevelGenRoomSublevelSelector:PrepareForLevelLoads"
    local Ok, Err = pcall(RegisterHook, Path, function(Context)
        local Okay, Problem = pcall(function() Layout.BeforeRoomPick(Context:get()) end)
        if not Okay then Out(nil, "rooms, before a pick: " .. tostring(Problem)) end
    end, function(Context)
        local Okay, Problem = pcall(function() Layout.AfterRoomPick(Context:get()) end)
        if not Okay then Out(nil, "rooms, after a pick: " .. tostring(Problem)) end
    end)
    R.hooked = Ok
    Out(nil, "hook " .. Path .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
end

-- srk_status's rooms lines.
function Layout.RoomLines(Ar)
    local R = Layout.rooms
    if R.off then Out(Ar, "rooms: the game's own: " .. R.off) end
    for _, W in ipairs(R.warnings or {}) do Out(Ar, "  rooms warning: " .. W) end
    for _, Room in ipairs(Seeds.ROOMS) do
        local Versions = R.norm and R.norm.rooms[Room.room] or nil
        if Versions then
            Out(Ar, string.format("rooms: %s (%s): loads %s; this biome: %s", Room.name, Room.room,
                table.concat(Versions, " or "), R.picks[Room.room] or "not loaded yet"))
            if R.pieces[Room.room] then Out(Ar, "rooms: " .. R.pieces[Room.room]) end
        end
    end
end

-- The room entries, and every lockdown that starts (only counted: nothing is written from inside the
-- game's lockdown update, RE-146). Tried like the roll hook; each is registered once.
local function RegisterLockdownHooks()
    if LockHooksDone() then return true end
    local function Hook(Path, Handler)
        if Lock.hooks[Path] then return true end
        local Ok, Err = pcall(RegisterHook, Path, function(Context, A, B, C)
            local Okay, Problem = pcall(Handler, Context, A, B, C)
            if not Okay then
                Lock.problems = Lock.problems + 1
                Out(nil, "lockdowns, " .. Path .. ": " .. tostring(Problem))
            end
        end)
        Out(nil, "hook " .. Path .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
        if Ok then Lock.hooks[Path] = true end
        return Ok
    end
    Hook(LOCK_ROOM_CHANGED, function(Context, PlayerState, NewRoom)
        pcall(RegisterTowerHooks) -- the Tower's door Blueprint loads with its room (RE-168)
        local Hud = Context:get()
        local Index = Attempt(function() return tonumber(NewRoom:get()) end)
        -- Every player's entry comes here; SpeedrunKit follows the local player's (co-op: README, Limits).
        local Local = true
        pcall(function()
            local PC = PlayerController(false)
            if Valid(PC) then Local = PlayerState:get():GetAddress() == PC.PlayerState:GetAddress() end
        end)
        if Local and Index then LockOnRoom(PlayerController(false) or Hud, Index) end
        if Local and Index and Layout.NotifyRoom then pcall(Layout.NotifyRoom, PlayerController(false) or Hud, Index) end
    end)
    Hook(LOCK_CHANGED, function(Context, RoomIndex, NewLock)
        if Attempt(function() return NewLock:get() end) ~= true then return end
        Lock.locks = Lock.locks + 1
        local Index = Attempt(function() return tonumber(RoomIndex:get()) end)
        local Room = LockRoomName(PlayerController(false) or Context:get(), Index)
        local Biome = LockBiome()
        local Class = Lockdowns.Class(Biome, Room)
        Lock.last = string.format("room %s %s locked (%s)", tostring(Index), tostring(Room),
            Lockdowns.Label(Biome, Room, Class) or "not in the table")
        if LockMode() == "forced" and Lock.written == 1 then
            if Room == Lock.room then
                Lock.leaks = Lock.leaks + 1
                Out(nil, "lockdowns: a room locked with you in it while the switch was on: " .. Lock.last)
            else
                Lock.behind = Lock.behind + 1 -- the room just left, for an instant (RE-146)
            end
        end
    end)
    return LockHooksDone()
end

local function LockdownLines(Ar)
    local Own, Why = OwnLockMode()
    local Mode = LockMode()
    Out(Ar, string.format("lockdowns: %s%s; the switch %s; room %s %s (%s); hooks %s",
        Mode == "forced" and "forced only (random rooms and Overgrown Ruins' big rooms before the teleporter keep their doors open)" or "the game's own",
        Lock.override and (" (srk_lockdowns; the set says " .. (Own == "forced" and "forced only" or "the game's own") .. ")") or "",
        Lock.written == nil and "not written" or ("written " .. tostring(Lock.written)),
        tostring(Lock.index or "-"), tostring(Lock.room),
        (Lockdowns.Label(LockBiome(), Lock.room, Lock.class) or "not in the table")
            .. (Lock.held and Lock.class == nil and (", held open after " .. tostring(Lock.held.room)) or ""),
        LockHooksDone() and "registered" or "not all registered"))
    Out(Ar, string.format("  locks seen %d, in your room with the switch on %d, behind you %d; writes %d, problems %d; last: %s",
        Lock.locks, Lock.leaks, Lock.behind, Lock.writes, Lock.problems, Lock.last))
    if Why then Out(Ar, "  " .. Why) end
end

-- Nemesis' platform (srk_nemesis; RESEARCH.md, R46) -------------------------------------------------
-- The holders that split Nemesis' platform destroy themselves when the arena is hidden and shown again
-- within 3 seconds, because they listen to their floor piece's end of play. They begin to listen at every
-- show of the arena, so at every show SpeedrunKit stops them, with the game's own UnbindAllEvents: the
-- hook is on the room actor's handler for a shown level, which the engine calls after the level's actors
-- have begun play. Nothing else of the arena or the fight changes. Not with the rules off, in a daily
-- challenge or in the Tower. The log has a line each time the arena is shown or hidden, so its times say
-- whether the arena was back within the 3 seconds.
local LEVEL_SHOWN = "/Script/Returnal.LevelGenRoomStreamingActor:OnLevelShown"
local LEVEL_HIDDEN = "/Script/Returnal.LevelGenRoomStreamingActor:OnLevelHidden"
local UNBIND_CDO = "/Script/HMQGame.Default__HMQGameBlueprintLibrary"
local Platform = { hooks = {}, runs = 0, problems = 0, last = "not run yet", logged = nil }

-- The holders and the floor pieces that exist now, without those being destroyed.
local function PlatformParts()
    local function Live(Class, Tag)
        local List = {}
        for _, Actor in ipairs(Attempt(function() return FindAllOf(Class) end) or {}) do
            if Valid(Actor) and Attempt(function() return Actor:IsActorBeingDestroyed() end) ~= true
                and (not Tag or Attempt(function() return Actor:ActorHasTag(FName(Tag)) end) == true) then
                List[#List + 1] = Actor
            end
        end
        return List
    end
    return Live(Nemesis.HOLDER), Live(Nemesis.PIECE, Nemesis.TAG)
end

-- The arena has more than one level, each with its own event: a line that says the same as the last is left out.
local function PlatformLog(Line)
    if Line ~= Platform.logged then Out(nil, "Nemesis' platform: " .. Line) end
    Platform.logged = Line
end

local function PlatformProblem(Problem)
    Platform.problems, Platform.last = Platform.problems + 1, Problem
    PlatformLog(Problem)
end

-- Whether a room actor is the arena, and SpeedrunKit acts there. The name comes from the actor's own map,
-- which it has before its levels load.
local function IsArena(Room)
    if State.off or not State.rules or ChallengeStarted then return false end
    local Index = Attempt(function() return tonumber(Room.RoomIndex) end)
    local Name = Attempt(function() return Room.InGameMap:GetRoomName(Index):ToString() end) or LockRoomName(Room, Index)
    return Nemesis.IsArena(Name) and not TOWER_BIOMES[CurrentBiome() or -1]
        and InChallenge(Room) == false and ChallengeActive() == false
end

-- A level of a room is shown; the search for the platform runs in the arena only.
local function OnRoomLevelShown(Room)
    if not IsArena(Room) then return end
    local Holders, Pieces = PlatformParts()
    if #Holders == 0 and #Pieces == 0 then return end -- a sublevel, shown before the arena's own level
    local Library = StaticFindObject(UNBIND_CDO)
    local Problem = Nemesis.Release(Holders, Pieces, function(Holder, Piece)
        if not Valid(Library) then error("HMQGameBlueprintLibrary was not found", 0) end
        Library:UnbindAllEvents(Holder, Piece)
    end)
    if Problem then
        PlatformProblem(Problem)
    else
        Platform.runs = Platform.runs + 1
        Platform.last = string.format("%d holders, %d floor pieces", #Holders, #Pieces)
        PlatformLog("arena shown: " .. Platform.last)
    end
end

-- Tried like the roll hook; each is registered once.
local function RegisterPlatformHooks()
    local function Hook(Path, Handler)
        if Platform.hooks[Path] then return end
        local Ok, Err = pcall(RegisterHook, Path, function(Context)
            local Okay, Problem = pcall(function() Handler(Context:get()) end)
            if not Okay then PlatformProblem(tostring(Problem)) end
        end)
        Out(nil, "hook " .. Path .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
        if Ok then Platform.hooks[Path] = true end
    end
    Hook(LEVEL_SHOWN, OnRoomLevelShown)
    Hook(LEVEL_HIDDEN, function(Room)
        if IsArena(Room) then PlatformLog("arena hidden") end
    end)
end

local function PlatformLine()
    local Holders, Pieces = PlatformParts()
    return string.format("%d times, %d problems; last: %s; now: %s", Platform.runs, Platform.problems, Platform.last,
        Nemesis.Now(#Holders, #Pieces))
end

-- The state line, from what SpeedrunKit already knows, so it costs no search: the rules (off, or none loaded),
-- the daily challenge, and the biome last entered for the Tower.
local function OverlayState(PC)
    -- A rules file that doesn't load, on the state line in both modes: without it a broken edit looked like a set
    -- that rolls as in the plain game (two runners, 24 Dec 2026).
    if State.rulesError then
        return "rules error: " .. (Overlay.ShortError(State.rulesError) or "?")
            .. ((State.rules and not State.off) and ("; still using " .. tostring(SetName)) or "; rules off")
    end
    if State.off or not State.rules then return "rules off" end
    if ChallengeStarted or (PC and InChallenge(PC) == true) then return "left to the game (daily challenge)" end
    if Ov.biome and TOWER_BIOMES[Ov.biome] then return TowerStateText() end
    local Part = TowerPart()
    if Part and Part.only then return "rules for the Tower only" .. (Part.enabled and "" or " (off)") end
    return "rules on" .. (LockMode() == "forced" and ", forced lockdowns" or "")
end

-- Line 7: the gun in the player's hand (RE-073), as srk_weapons describes it.
local function HeldWeapon(Pawn)
    local Gun = Attempt(function() return Pawn:GetSelectedGun() end)
    if not Valid(Gun) then Gun = Attempt(function() return Pawn.CurrentGun end) end
    if not Valid(Gun) then return nil end
    local Line = Attempt(function() return DescribeWeapon(Gun) end)
    return Line and (Line:gsub(", owned by [^:]+:", ":")) or nil
end

-- Line 14: frames between two refreshes over the time between them; else 1 / the frame time.
local function FrameRate(PC)
    local Now = os.clock()
    local Frames = Attempt(function() return tonumber(StaticFindObject(KISMET_CDO):GetFrameCount()) end)
    local Fps = nil
    if Frames then
        if View.fpsFrames and View.fpsAt and Now > View.fpsAt then Fps = (Frames - View.fpsFrames) / (Now - View.fpsAt) end
        View.fpsFrames, View.fpsAt = Frames, Now
    elseif PC then
        local Delta = Attempt(function() return tonumber(StaticFindObject(GAMEPLAY_STATICS_CDO):GetWorldDeltaSeconds(PC)) end)
        if Delta and Delta > 0 then Fps = 1 / Delta end
    end
    return Fps
end

-- The values of the lines the mode shows (srk_overlay's Compose), each read in pcall; "-" when not
-- known. Minimal reads only what SpeedrunKit keeps. Extended reads the player too, and the slow values
-- (the story flags, the gun in hand) on every fourth refresh.
local function Snapshot(Mode, Slow)
    local S = View.cache
    local PC = PlayerController(Slow)
    S.version, S.set, S.fingerprint, S.practice = Core.VERSION, (State.loadedName == SetName and State.label) or SetName,
        State.fingerprint, Practice.level
    S.session, S.check = Ov.session or "-", Overlay.Check(Ov.session, State.fingerprint, Ov.epoch)
    S.stampAlphabet = View.settings.stamp_alphabet
    if Mode == "stamp" then return S end
    S.kills, S.killMinutes = Ov.kills, Ov.killsFrom and (WallNow() - Ov.killsFrom) / 60 or nil
    S.inTower = Ov.biome ~= nil and TOWER_BIOMES[Ov.biome] == true
    S.tower = S.inTower and Attempt(function() return Tower.Progress(PC, Slow) end) or nil
    if Slow or S.state == nil then S.state = Attempt(function() return OverlayState(PC) end) end
    S.layout, S.where = Ov.lastLoad, Ov.lastWhere
    if Ov.timer then
        S.rta, S.split = WallNow() - Ov.timer.start, Ov.timer.splits[#Ov.timer.splits]
    else
        S.rta, S.split = nil, nil
    end
    if Mode ~= "extended" then return S end
    local Pawn = PC and Attempt(function() return PC.Pawn end) or nil
    if not Valid(Pawn) then Pawn = nil end
    local Statics = StaticFindObject(STATICS_CDO)
    local HasStatics = PC ~= nil and Valid(Statics)
    local TowerWarnings = 0
    if not State.off and State.rules then
        TowerPart()
        TowerWarnings = #(Tower.warnings or {})
    end
    S.warnings = #(State.warnings or {}) + #(Layout.warnings or {}) + #View.warnings + TowerWarnings
    S.loadTime, S.lastRoll = Ov.loadTime, Ov.lastRoll
    if Slow then
        local Upcoming = {}
        local Flags = (Layout.norm and PC) and ReadFlags(PC) or nil
        for i, B in ipairs(Seeds.BIOMES) do
            local Seed = nil
            local Entry = Layout.layouts and Layout.layouts.generators[B.generator]
            if Layout.norm and Flags and Entry then Seed = Seeds.Pick(Layout.norm, Layout.layouts, B.generator, Seeds.Folder(Entry.order, Flags)) end
            Upcoming[i] = { name = B.name, seed = Seed }
        end
        S.upcoming = Upcoming
        S.weapon = Pawn and HeldWeapon(Pawn) or nil
        local Hooks = {}
        if HookDone then Hooks[#Hooks + 1] = "roll" end
        if ChallengeHookDone then Hooks[#Hooks + 1] = "challenge" end
        if LayoutHookDone then Hooks[#Hooks + 1] = "biome" end
        if NotifyDone then Hooks[#Hooks + 1] = "generator" end
        if OverlayHookDone then Hooks[#Hooks + 1] = "overlay" end
        if Tower.gearHooked then Hooks[#Hooks + 1] = "tower" end
        S.hooks, S.hooksOf = Hooks, 6
        S.problems = (Layout.counts.problems or 0) + (Rolls.failed or 0) + (Tower.problems or 0)
    end
    S.level = Pawn and Attempt(function() return tonumber(Pawn.ProficiencyComponent:GetLevel()) end) or nil
    S.maxLevel = Pawn and Attempt(function() return tonumber(Pawn.ProficiencyComponent:GetMaxLevel()) end) or nil
    S.hp = Pawn and Attempt(function() return tonumber(Pawn.HealthComponent:GetHealth()) end) or nil
    S.maxHp = Pawn and Attempt(function() return tonumber(Pawn.HealthComponent:GetMaxHealth()) end) or nil
    S.obolites = Pawn and Attempt(function() return tonumber(Pawn.Inventory:GetMoney()) end) or nil
    S.roomIndex = HasStatics and Attempt(function() return tonumber(Statics:GetLocalPlayerRoomIndex(PC)) end) or nil
    S.roomName = nil
    if S.roomIndex and S.roomIndex >= 0 then
        S.roomName = Attempt(function() return StaticFindObject(HELPERS_CDO):GetRoomNameByIndex(PC, S.roomIndex):ToString() end)
    end
    local RoomBiome = LockBiome()
    S.roomClass = LockMode() == "forced" and (Lockdowns.Label(RoomBiome, S.roomName, Lockdowns.Class(RoomBiome, S.roomName))
        or ((Lock.held and S.roomName == Lock.room) and "held open" or nil)) or nil
    S.cycleTime = HasStatics and Attempt(function() return tonumber(Statics:GetGameplayTime(PC)) end) or nil
    S.fps = FrameRate(PC)
    S.deathsSession, S.cycles, S.loads, S.rollsApplied = Ov.deathsSession, Ov.cycles, Ov.loads, Rolls.applied
    S.deathsProfile = HasStatics and Attempt(function() return tonumber(Statics:GetPlayerDeathCount(PC, 0)) end) or nil
    return S
end

-- The widget, made again when a biome load, a restart or a resume has taken it off the viewport. Never
-- two: one still alive is removed first; one already gone is only forgotten, since a call on it could
-- reach freed memory. nil when the class or the player is not there yet.
-- A text widget like the overlay's, in the viewport: the game's heading widget, its text left-justified, the game's
-- font at FontSize with a black outline, taking no input. nil when the class or the player is not there yet; also
-- whether the left-justification and the outline took.
function View.Make(PC, FontSize)
    local Class = StaticFindObject(WIDGET_CLASS)
    local Lib = StaticFindObject(WIDGET_LIB)
    if not (Valid(Class) and PC and Valid(Lib)) then return nil end
    local W = Attempt(function() return Lib:Create(PC, Class, PC) end)
    if not Valid(W) then return nil end
    -- The game's heading widget centres its one text block, TextWidget (RE-101). Left-justified before
    -- the widget is first built, and again by the call below, so every line starts at the same edge.
    local Text = Attempt(function() return W.TextWidget end)
    if Valid(Text) then pcall(function() Text.Justification = 0 end) end
    W:AddToViewport(1000)
    pcall(function() W:SetVisibility(3) end) -- HitTestInvisible: no input
    local Font = StaticFindObject(FONT_PATH)
    if Valid(Font) then pcall(function() W:SetFontFamily(Font) end) end
    pcall(function() W:SetFontSize(FontSize) end)
    pcall(function() W:SetShadowOffset({ X = 2, Y = 2 }) end)
    pcall(function() W:SetShadowColorAndOpacity({ R = 0, G = 0, B = 0, A = 1 }) end)
    local Justified, Outlined = false, false
    if Valid(Text) then
        Justified = pcall(function() Text:SetJustification(0) end)
            or Attempt(function() return Text.Justification end) == 0
        -- A black outline keeps the text readable over a bright scene: the same font and size, outlined.
        local FontObject = Valid(Font) and Font or Attempt(function() return Text.Font.FontObject end)
        if Valid(FontObject) then
            Outlined = pcall(function()
                Text:SetFont({ FontObject = FontObject, Size = FontSize,
                    OutlineSettings = { OutlineSize = 1, OutlineColor = { R = 0, G = 0, B = 0, A = 1 } } })
            end) and Attempt(function() return Text.Font.OutlineSettings.OutlineSize end) == 1
            -- A font the call could not set in full goes back to the widget's own.
            if not (Attempt(function() return Text.Font.Size end) == FontSize
                and Valid(Attempt(function() return Text.Font.FontObject end))) then
                Outlined = false
                if Valid(Font) then pcall(function() W:SetFontFamily(Font) end) end
                pcall(function() W:SetFontSize(FontSize) end)
            end
        end
    end
    return W, Justified, Outlined
end

-- Both widgets off the screen and forgotten.
function View.Drop()
    for _, Name in ipairs({ "widget", "widget2" }) do
        if Valid(View[Name]) then pcall(function() View[Name]:RemoveFromParent() end) end
        View[Name] = nil
    end
    View.text, View.text2 = nil, nil
end

function View.Family(Mode)
    if Mode ~= "stamp" then return "overlay" end
    return View.settings.stamp_alphabet == "split" and "split" or "stamp"
end

-- The viewport's size in pixels, or nil when it can't be read.
function View.Viewport(PC)
    local Width, Height = nil, nil
    pcall(function()
        local Size = StaticFindObject(LAYOUT_LIB):GetViewportSize(PC)
        Width, Height = tonumber(Size.X), tonumber(Size.Y)
    end)
    -- With no world or viewport the engine gives 1 x 1: no size, as if it couldn't be read (the review, 25 Dec 2026).
    if Width and Height and Width >= 100 and Height >= 100 then return Width, Height end
    return nil
end

local function EnsureWidget(MayLook)
    local Family = View.Family(View.Shown and View.Shown() or View.mode)
    local function Alive(W) return Valid(W) and Attempt(function() return W:IsInViewport() end) == true end
    if Alive(View.widget) and (Family ~= "split" or Alive(View.widget2)) then
        -- Placed for the viewport's size then: a new size (the window mode, the resolution, a resized window)
        -- places them again, checked on the slow ticks (the review, 25 Dec 2026).
        -- Only with a controller kept: after a biome change there is none until one is looked for.
        local Kept = MayLook and PlayerController(false) or nil
        if not Kept then return View.widget end
        local Width, Height = View.Viewport(Kept)
        local Was = View.placedSize
        if not Width or (Was and math.abs(Width - Was[1]) < 1 and math.abs(Height - Was[2]) < 1) then return View.widget end
    end
    View.Drop()
    local PC = PlayerController(MayLook)
    if not PC then return nil end
    local Width, Height = View.Viewport(PC)
    View.placedSize = Width and { Width, Height } or nil
    Width, Height = Width or 1920, Height or 1080
    View.placed = Family
    if Family == "split" then
        local Small = View.settings.stamp_size
        local Big = math.floor(Small * Overlay.SPLIT.ratio + 0.5)
        local W = View.Make(PC, Big)
        if not W then return nil end
        local W2 = View.Make(PC, Small)
        if not W2 then
            pcall(function() W:RemoveFromParent() end)
            return nil
        end
        local Scale = tonumber(Attempt(function() return StaticFindObject(LAYOUT_LIB):GetViewportScale(PC) end)) or (Height / 1080)
        local Px = 4 / 3 * Scale -- pixels per point: Slate's 96 dots per inch, at the viewport's scale
        local Left, Right = Overlay.SplitParts(Ov.session or "-", "000000")
        local LeftW = utf8.len(Left) * Overlay.SPLIT.advance * Big * Px
        local Gap = Overlay.SPLIT.gap * Overlay.SPLIT.advance * Small * Px
        local RightW = utf8.len(Right) * Overlay.SPLIT.advance * Small * Px
        local X = Width - Height * Overlay.UNDER_MAP.right - (LeftW + Gap + RightW) / 2
        local Y = Height - Height * Overlay.SPLIT.middle
        pcall(function() W:SetAlignmentInViewport({ X = 0, Y = 0.5 }) end)
        pcall(function() W:SetPositionInViewport({ X = X, Y = Y }, true) end)
        pcall(function() W2:SetAlignmentInViewport({ X = 0, Y = 0.5 }) end)
        pcall(function() W2:SetPositionInViewport({ X = X + LeftW + Gap, Y = Y }, true) end)
        for _, Each in ipairs({ W, W2 }) do pcall(function() Each:SetRenderOpacity(View.settings.stamp_opacity) end) end
        View.widget, View.widget2 = W, W2
        return W
    end
    local Stamp = Family == "stamp"
    local Corner = Stamp and View.settings.stamp_corner or View.settings.corner
    local FontSize = Stamp and View.settings.stamp_size or View.settings.size
    local W, Justified, Outlined = View.Make(PC, FontSize)
    if not W then return nil end
    View.justified, View.outlined = Justified, Outlined
    local Right, Bottom = Corner:find("right", 1, true) ~= nil, Corner:find("bottom", 1, true) ~= nil
    local Upper = Corner:find("upper", 1, true) ~= nil -- upper-right, upper-left: that edge, a fifth of the way down
    local Middle = not Upper and Corner:find("-", 1, true) == nil -- right, left: the middle of that edge
    if Corner == "under-map" then
        -- Centred under the game's map, its bottom edge just above the screen's (Overlay.UNDER_MAP, shares of the
        -- height, which the game's HUD scales with).
        pcall(function() W:SetAlignmentInViewport({ X = 0.5, Y = 1 }) end)
        pcall(function() W:SetPositionInViewport({ X = Width - Height * Overlay.UNDER_MAP.right,
            Y = Height - Height * Overlay.UNDER_MAP.bottom }, true) end)
    else
        pcall(function() W:SetAlignmentInViewport({ X = Right and 1 or 0, Y = Middle and 0.5 or (Bottom and 1 or 0) }) end)
        pcall(function() W:SetPositionInViewport({ X = Right and (Width - 16) or 16,
            Y = Middle and (Height / 2) or (Upper and (Height * Overlay.UPPER)) or (Bottom and (Height - 16)) or 16 }, true) end)
    end
    if Stamp then pcall(function() W:SetRenderOpacity(View.settings.stamp_opacity) end) end
    View.widget = W
    return W
end

-- The loop, at engine ticks, only while the mode is not none. A new mode ends the old loop.
-- A game menu up, pausing the game or not (RE-P061, read in code): the screen manager's own pause, which counts the
-- pause menu in online co-op too, where the engine's isn't set, or the Settings menu, which the title screen opens
-- too. The manager lives as long as the game: found once and kept.
function View.MenuUp(PC)
    if not Valid(View.screens) then
        View.screens = Attempt(function()
            return StaticFindObject("/Script/HMQScreen.Default__HMQScreenBlueprintLibrary"):GetScreenManager(PC)
        end)
        if not Valid(View.screens) then
            View.screens = nil
            return false
        end
        View.settingsName = View.settingsName or FName("SystemSettings")
    end
    local M = View.screens
    return Attempt(function() return M:IsGamePaused() end) == true
        or Attempt(function() return M:HasScreenByName(View.settingsName) end) == true
end

-- The mode the overlay shows.
function View.Shown()
    if View.mode ~= "none" then return View.mode end
    return (State.rules and not State.off) and "stamp" or "none"
end

local function Refresh(Mine)
    ExecuteWithDelay(View.settings.refresh_ms, function()
        AtTick(function()
            if View.loop ~= Mine then return end
            local Ok, Problem = pcall(function()
                local Mode = View.Shown()
                if Mode == "none" then
                    if View.widget ~= nil or View.widget2 ~= nil then View.Drop() end
                    return
                end
                View.tick = View.tick + 1
                local Slow = View.tick % 4 == 1
                -- Between modes, the widgets are made again in their own place and size.
                if (View.widget ~= nil or View.widget2 ~= nil) and View.placed ~= View.Family(Mode) then View.Drop() end
                local W = EnsureWidget(Slow)
                -- Above the game and its HUD (ZOrder 1000), but hidden while the game is paused or a game menu is
                -- up (View.MenuUp), so a menu is never covered (the user, 25 Dec 2026: "higher than the normal game,
                -- but lower than the pause menu"). A widget made while paused is hidden at the next tick.
                local PC = PlayerController(false)
                local Paused = PC ~= nil and (Attempt(function() return StaticFindObject(GAMEPLAY_STATICS_CDO):IsGamePaused(PC) end) == true
                    or View.MenuUp(PC))
                if Paused or View.hidden then
                    for _, Name in ipairs({ "widget", "widget2" }) do
                        if Valid(View[Name]) then pcall(function() View[Name]:SetVisibility(Paused and 2 or 3) end) end
                    end
                    View.hidden = Paused
                end
                if W and View.placed == "split" then
                    local S = Snapshot(Mode, Slow)
                    local Left, Right = Overlay.SplitParts(S.session, S.check or "-")
                    if Left ~= View.text then
                        W:SetText(FText(Left))
                        View.text = Left
                    end
                    if Right ~= View.text2 and Valid(View.widget2) then
                        View.widget2:SetText(FText(Right))
                        View.text2 = Right
                    end
                elseif W then
                    local Text = Overlay.Compose(Mode, Snapshot(Mode, Slow))
                    if Text ~= View.text then
                        W:SetText(FText(Text))
                        View.text = Text
                    end
                end
            end)
            if not Ok and not View.errorLogged then
                View.errorLogged = true
                Out(nil, "overlay: " .. tostring(Problem) .. " (logged once)")
            end
            Refresh(Mine)
        end)
    end)
end

-- A short message in the game's own notification for Seconds (4 by default): a layout's seed at each load and
-- at each room (0.9.0), and the overlay's mode changes. The same text within 3 s shows once: one load's start
-- and its Tower section's end, or a door crossed twice.
function Layout.Notify(Text, Seconds)
    if Text == Layout.noted and Layout.notedAt and WallNow() - Layout.notedAt < 3 then return end
    Layout.noted, Layout.notedAt = Text, WallNow()
    pcall(function()
        StaticFindObject(HUD_CDO):HUDShowOverlayNotification(PlayerController(true), FText(Text), Seconds or 4)
    end)
end

-- A layout's seed in that notification, after the settings' overlay.seed_prefix (the user, 25 Dec 2026:
-- "{prefix}{seed}", such as "speedrun.com 1951375291"; nothing before it by default).
function Layout.NotifySeed(Seed)
    Layout.Notify((View.settings.seed_prefix or "") .. tostring(Seed))
end

-- Each room the player enters, while a rules set is on: the layout's seed and the room's short name,
-- "{prefix}{seed}:{room}" (the user, 25 Dec 2026: "seed:simplified room name in every room"), so the seed shows
-- however a section began.
function Layout.NotifyRoom(Context, Index)
    if not (State.rules and not State.off) then return end
    local P = Seeds.ParseStatus(LayoutStatus())
    if not P or P.error then return end
    local Room = Overlay.ShortRoom(LockRoomName(Context, Index))
    Layout.Notify((View.settings.seed_prefix or "") .. tostring(P.seed) .. (Room and (":" .. Room) or ""), 3)
end

-- The mode, with a short game notice unless Quiet. The loop runs in every mode (View.Shown).
local function SetMode(Mode, Quiet)
    View.mode = Mode
    View.loop = View.loop + 1
    View.tick = 0
    Refresh(View.loop)
    if Quiet then return end
    Layout.noted = nil -- a mode change always shows
    Layout.Notify("SpeedrunKit overlay: " .. Mode, 3) -- as long as a room's popup (the user, 25 Dec 2026)
end

local function OverlayStatus(Ar)
    Out(Ar, string.format("overlay: %s (%s cycles it), widget %s, record hooks %s; corner %s, size %d, refresh %d ms;"
        .. " left-justified %s, outlined %s",
        View.mode, View.settings.key, Valid(View.widget) and "made" or "not made",
        OverlayHookDone and "registered" or "not all registered", View.settings.corner, View.settings.size, View.settings.refresh_ms,
        View.justified == nil and "-" or tostring(View.justified), View.outlined == nil and "-" or tostring(View.outlined)))
    if Ov.timer then
        Out(Ar, string.format("run timer: %s since its start, %d splits%s%s", Overlay.FormatTime(WallNow() - Ov.timer.start),
            #Ov.timer.splits, Ov.timer.tutorial and " (started in the tutorial: the restart that leaves it keeps it)" or "",
            Ov.ioWarned and " (not saved: no file access)" or ""))
    elseif Ov.pending then
        Out(Ar, "run timer: read from state/timer.lua; shown once a cycle's start says it is this cycle's")
    else
        Out(Ar, "run timer: none (it starts at a fresh cycle)")
    end
    for _, W in ipairs(View.warnings) do Out(Ar, "overlay warning: " .. W) end
end

-- Read-outs -------------------------------------------------------------------------------------

local function PoolText(Row, Pool, Entries, Chances)
    if Pool == "AltFire" then
        local On, AllOnes = {}, true
        for i, E in ipairs(Entries) do
            local C = Chances[i] or 0
            if C ~= 1 then AllOnes = false end
            if C > 0 then On[#On + 1] = Core.NameOf(Row, E.type) .. " " .. string.format("%g", C) end
        end
        if AllOnes then return "the game's pool" end
        return #On > 0 and table.concat(On, ", ") or "none"
    end
    return Core.Describe(Row, Pool, Entries, Chances)
end

-- Consumables (0.6.1) -----------------------------------------------------------------------------
-- A set's disabled_consumables (Core.ConsumableRules). So far the Disgorgers, which appear only in the
-- Tower (RE-P033), from three sources: an altar's own list of four, picked when the player first reaches
-- it; key chests; and Tower elites. A left-out Disgorger is replaced by an allowed one. An altar's list is
-- rewritten as its room is shown, before the player can reach it: the only lever before it picks, and its
-- spawned item can't be swapped, since its lock holds it. A Disgorger from a key chest or an elite is
-- swapped as it appears: the player's own loot spawner queues the allowed one at its place with the game's
-- "spawn this as loot", and the old one goes once the new one has appeared (RE-P033's details). What a
-- chest drew is logged too. Wherever the set applies, as for rolls: in the Tower only with its Tower part
-- on and the game offline. Co-op is not covered. Only what the rest of the file calls is a local of the
-- main chunk (Lua's limit is 200).
local RegisterConsumableHooks, ConsumablesStatus
do
    local K = { -- the altars' class and rooms (RE-P033), the chests' spawn, the pickups' begin play
        altar = "BP_SuperWeapon_Altar_C", rooms = { "TT_Thinkfast_00", "TT_Thinkfast_01", "TT_Thinkfast_03", "TT_Reward_10" },
        lootbox = "/Script/Returnal.LootBox:LootBoxSpawn",
        pickup = "/Game/Gameplay/Collectibles/Consumables/BP_ColCon_Base.BP_ColCon_Base_C:ReceiveBeginPlay" }
    local C = { partFor = nil, rules = nil, warnings = {}, hooks = {}, pickupHook = nil, pickupTried = nil,
        altars = 0, slots = 0, chests = 0, seen = 0, swaps = 0, problems = 0, last = "no altar seen yet", before = nil,
        pending = {}, -- [old pickup's address] = { old, from, to, x, y, z }: a replacement queued, not yet seen
        done = {} } -- [pickup's address] = the pickup: handled once, so a room shown again doesn't swap it again

    -- The set's consumable rules, read once for each rules table; their warnings go to the log once.
    local function Rules()
        if State.off or not State.rules then return nil end
        if C.partFor ~= State.rules then
            C.partFor = State.rules
            C.rules, C.warnings = Core.ConsumableRules(Core.Normalize(State.rules).disabled_consumables)
            local Part = TowerPart()
            if next(C.rules.swap) ~= nil and not (Part and Part.enabled) then
                C.warnings[#C.warnings + 1] = "disabled_consumables: the Disgorgers appear only in the Tower, and this set has no Tower part"
                    .. " that is on (tower = { enabled = true }), so they stay as the game makes them"
            end
        end
        return C.rules
    end

    -- Whether the set applies here, as for rolls (Core.TowerDecision).
    local function Applies()
        if State.off or not State.rules or ChallengeStarted then return false, "the rules are off, or a daily challenge" end
        return TowerAllows(TOWER_BIOMES[CurrentBiome() or -1] == true)
    end

    -- A consumable's class, loaded when it isn't in memory yet.
    local function ClassOf(Row)
        local Path, Asset = Core.ConsumableClass(Row)
        if not Path then return nil end
        local Class = nil
        pcall(function() Class = StaticFindObject(Path) end)
        if Valid(Class) then return Class end
        for _, Name in ipairs({ Asset, Path }) do
            pcall(LoadAsset, Name)
            pcall(function() Class = StaticFindObject(Path) end)
            if Valid(Class) then return Class end
        end
        return nil
    end

    -- An altar's own list, its "Reward Item" array (RE-P033).
    local function AltarArray(Altar)
        for _, Name in ipairs({ "Reward Item", "RewardItem" }) do
            local Arr = nil
            pcall(function() Arr = Altar[Name] end)
            local Ok, Count = pcall(function() return Arr:GetArrayNum() end)
            if Ok and type(Count) == "number" then return Arr end
        end
        return nil
    end

    -- An array of classes, as class names in order (read the way the rest of the file reads arrays).
    local function ReadList(Arr)
        local Rows, N = {}, 0
        pcall(function()
            Arr:ForEach(function(_, E)
                N = N + 1
                Rows[N] = tostring(NameOf(E:get()))
            end)
        end)
        return Rows
    end

    -- One element written, the array's own way first and the element's own setter else; read back.
    local function WriteAt(Arr, Index, Class)
        local Want = NameOf(Class)
        if pcall(function() Arr[Index] = Class end) and ReadList(Arr)[Index] == Want then return true end
        pcall(function()
            local N = 0
            Arr:ForEach(function(_, E)
                N = N + 1
                if N == Index then E:set(Class) end
            end)
        end)
        return ReadList(Arr)[Index] == Want
    end

    -- Rewrites one altar's list, element by element.
    local function RewriteAltar(Altar, Swap)
        local Arr = AltarArray(Altar)
        local Rows = Arr and ReadList(Arr) or {}
        local Unread = #Rows == 0
        for _, R in ipairs(Rows) do
            if R == "nil" then Unread = true end
        end
        if Unread then
            C.problems = C.problems + 1
            C.last = "an altar's Reward Item list could not be read" .. (Arr and "" or " (not found)")
            Out(nil, "Disgorgers: " .. C.last)
            return
        end
        local New, Changed = Core.AltarList(Rows, Swap)
        if Changed == 0 then return end
        local Done, Failed = 0, {}
        for i, Row in ipairs(Rows) do
            local Base = (Row:gsub("_C$", ""))
            if New[i] ~= Base then
                local Class = ClassOf(New[i])
                if Class and WriteAt(Arr, i, Class) then
                    Done = Done + 1
                else
                    Failed[#Failed + 1] = Core.ConsumableName(Base) .. (Class and "" or " (the allowed class was not found)")
                end
            end
        end
        C.altars, C.slots = C.altars + 1, C.slots + Done
        if #Failed > 0 then C.problems = C.problems + 1 end
        local Now = {}
        for i, R in ipairs(ReadList(Arr)) do Now[i] = Core.ConsumableName(R) end
        C.last = string.format("an altar's list is now %s (%d replaced%s)", table.concat(Now, ", "), Done,
            #Failed > 0 and ("; could not replace " .. table.concat(Failed, ", ")) or "")
        Out(nil, "Disgorgers: " .. C.last)
    end

    -- Whether an actor is within Range of a place (3 m when not given).
    local function Near(P, X, Y, Z, Range)
        local Ok, D = pcall(function()
            local L = P:K2_GetActorLocation()
            return (L.X - X) ^ 2 + (L.Y - Y) ^ 2 + (L.Z - Z) ^ 2
        end)
        return Ok and type(D) == "number" and D < (Range or 300) ^ 2
    end

    -- A tick after a left-out Disgorger's begin play: unless an altar holds it, the player's own loot spawner
    -- queues the allowed one at its place, with the game's "spawn this as loot" (Server_SpawnManualLoot,
    -- shared, no offset, flying out as the old one does). The old one stays if the new one doesn't appear
    -- within 10 seconds.
    local function Swap(Pickup, From, To)
        if not Valid(Pickup) then return end
        local Address = Pickup:GetAddress()
        if C.pending[Address] then return end
        C.done[Address] = Pickup
        -- An altar's item stays: its lock holds it (by SpawnedItem, and by place in case that isn't set yet).
        local Altars = nil
        pcall(function() Altars = FindAllOf(K.altar) end)
        for _, Altar in ipairs(Altars or {}) do
            local Item, AX, AY, AZ = nil, nil, nil, nil
            pcall(function() Item = Altar.SpawnedItem end)
            pcall(function()
                local L = Altar:K2_GetActorLocation()
                AX, AY, AZ = L.X, L.Y, L.Z
            end)
            local Held = Valid(Item) and Item:GetAddress() == Address
            local Close = type(AX) == "number" and Near(Pickup, AX, AY, AZ, 500)
            if Held or Close then
                C.last = "an altar's " .. Core.ConsumableName(From) .. " stays: the altar holds it"
                Out(nil, "Disgorgers: " .. C.last)
                return
            end
        end
        -- The replacement flies out like the old one, from where the old one started.
        local FlyOut = true
        pcall(function()
            local B = Pickup.bShouldFlyOut
            if type(B) == "boolean" then FlyOut = B end
        end)
        local Class, Spawner, X, Y, Z = ClassOf(To), nil, nil, nil, nil
        pcall(function() Spawner = PlayerController(true).Pawn.LootSpawner end)
        pcall(function()
            local L = Pickup:K2_GetActorLocation()
            X, Y, Z = L.X, L.Y, L.Z
        end)
        local Problem = (not Class and "the allowed class was not found") or (not Valid(Spawner) and "the player has no loot spawner")
            or (type(X) ~= "number" and "the pickup's place could not be read") or nil
        if not Problem then
            local Ok, Err = pcall(function()
                Spawner:Server_SpawnManualLoot(
                    { LootCount = 1, SpawnPolicy = 0, bFlyOut = FlyOut, bRandomSpawnOffset = false,
                        Transform = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = X, Y = Y, Z = Z },
                            Scale3D = { X = 1, Y = 1, Z = 1 } } },
                    { ActorClassName = FName(To .. "_C"), ActorClass = Class, Count = 1, bPoolable = false })
            end)
            if not Ok then Problem = tostring(Err) end
        end
        if Problem then
            C.problems = C.problems + 1
            C.last = "a " .. Core.ConsumableName(From) .. " stays: it could not be replaced (" .. Problem .. ")"
            Out(nil, "Disgorgers: " .. C.last)
            return
        end
        C.pending[Address] = { old = Pickup, from = From, to = To, x = X, y = Y, z = Z }
        local function Check()
            if not C.pending[Address] then return end
            C.pending[Address] = nil
            C.problems = C.problems + 1
            C.last = "a " .. Core.ConsumableName(From) .. " stays: its replacement did not appear"
            Out(nil, "Disgorgers: " .. C.last)
        end
        if type(ExecuteInGameThreadWithDelay) == "function" then
            ExecuteInGameThreadWithDelay(10000, Check)
        else
            ExecuteWithDelay(10000, function() AtTick(Check) end)
        end
    end

    -- An allowed Disgorger appeared: if it is a pending replacement, near the old one, the old one goes now.
    local function Arrived(Pickup, Row)
        for Address, P in pairs(C.pending) do
            if P.to == Row and Near(Pickup, P.x, P.y, P.z) then
                C.pending[Address] = nil
                local Old = P.old
                AtTick(function() pcall(function() if Valid(Old) then Old:K2_DestroyActor() end end) end)
                C.swaps = C.swaps + 1
                C.last = "a " .. Core.ConsumableName(P.from) .. " became a " .. Core.ConsumableName(Row)
                Out(nil, "Disgorgers: " .. C.last)
                return
            end
        end
    end

    -- The pickups' begin play (BP_ColCon_Base, which the Disgorgers run, RE-P033): a Blueprint event, hooked
    -- once its Blueprint is loaded, and again if it is loaded anew. Its callback comes after the event, which
    -- runs again for every pickup of a room shown again.
    local function AtPickup(Pickup)
        local Name = NameOf(Pickup:GetClass())
        if type(Name) ~= "string" or not Name:find("^BP_ColCon_SuperWeapon_") then return end
        C.seen = C.seen + 1
        local Base = (Name:gsub("_C$", ""))
        local R = Rules()
        local To = R and R.swap[Base] or nil
        if not To then
            if next(C.pending) ~= nil then Arrived(Pickup, Base) end
            return
        end
        local Seen = C.done[Pickup:GetAddress()]
        if Seen and Valid(Seen) then return end
        local Ok, Why = Applies()
        if not Ok then
            Out(nil, "Disgorgers: a " .. Core.ConsumableName(Base) .. " is left to the game: " .. tostring(Why))
            return
        end
        AtTick(function()
            local Okay, Problem = pcall(Swap, Pickup, Base, To)
            if not Okay then
                C.problems = C.problems + 1
                Out(nil, "Disgorgers, a swap: " .. tostring(Problem))
            end
        end)
    end
    local function RegisterPickupHook()
        local Fn = nil
        pcall(function() Fn = StaticFindObject(K.pickup) end)
        if not Valid(Fn) then return end
        local Address = Fn:GetAddress()
        if C.pickupHook == Address or C.pickupTried == Address then return end
        C.pickupTried = Address
        local Ok, Err = pcall(RegisterHook, K.pickup, function(Context)
            local Okay, Problem = pcall(function() AtPickup(Context:get()) end)
            if not Okay then
                C.problems = C.problems + 1
                Out(nil, "consumables, a pickup: " .. tostring(Problem))
            end
        end)
        Out(nil, "hook " .. K.pickup .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
        if Ok then C.pickupHook = Address end
    end

    -- A room is shown: in an altar's room, every altar gets the set's list before the player can reach it.
    local function OnRoomShown(Room)
        RegisterPickupHook()
        local R = Rules()
        if not R or next(R.swap) == nil then return end
        local Index = Attempt(function() return tonumber(Room.RoomIndex) end)
        local Name = Attempt(function() return Room.InGameMap:GetRoomName(Index):ToString() end) or LockRoomName(Room, Index)
        local AltarRoom = type(Name) ~= "string" -- unreadable: look anyway
        for _, Prefix in ipairs(K.rooms) do
            if type(Name) == "string" and Name:sub(1, #Prefix) == Prefix then AltarRoom = true end
        end
        if not AltarRoom then return end
        local Ok, Why = Applies()
        if not Ok then
            C.last = "an altar's room, left to the game: " .. tostring(Why)
            return
        end
        local Altars = nil
        pcall(function() Altars = FindAllOf(K.altar) end)
        for _, Altar in ipairs(Altars or {}) do
            if Valid(Altar) then
                local Okay, Problem = pcall(RewriteAltar, Altar, R.swap)
                if not Okay then
                    C.problems = C.problems + 1
                    Out(nil, "Disgorgers, at an altar: " .. tostring(Problem))
                end
            end
        end
    end

    -- After a chest's LootBoxSpawn (native: its hook's second callback comes after it): what it drew,
    -- logged when that is a Disgorger, with the Disgorger pickups present at that moment (RE-P033's open
    -- point: whether the chest's pickups exist yet).
    local function AfterChest(Chest)
        local Drawn = {}
        pcall(function()
            Chest.SpawnerComponent.SpawnClasses:ForEach(function(_, E) Drawn[#Drawn + 1] = tostring(NameOf(E:get())) end)
        end)
        local Has = false
        for _, N in ipairs(Drawn) do
            if N:find("^BP_ColCon_SuperWeapon_") then Has = true end
        end
        if not Has then return end
        C.chests = C.chests + 1
        local Group = Attempt(function() return Chest.LootGroup:ToString() end)
            or Attempt(function() return Chest.LootGroup.RowName:ToString() end)
        local Present = nil
        pcall(function() Present = #(FindAllOf("BP_ColCon_SuperWeaponBase_C") or {}) end)
        Out(nil, string.format("Disgorgers: a chest (%s) drew %s; Disgorger pickups before it: %s, right after it: %s",
            tostring(Group), table.concat(Drawn, ", "), tostring(C.before), tostring(Present)))
    end

    function RegisterConsumableHooks()
        if not C.hooks[LEVEL_SHOWN] then
            local Ok, Err = pcall(RegisterHook, LEVEL_SHOWN, function(Context)
                local Okay, Problem = pcall(function() OnRoomShown(Context:get()) end)
                if not Okay then
                    C.problems = C.problems + 1
                    Out(nil, "consumables, a room shown: " .. tostring(Problem))
                end
            end)
            Out(nil, "hook " .. LEVEL_SHOWN .. " (consumables): " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
            if Ok then C.hooks[LEVEL_SHOWN] = true end
        end
        if not C.hooks[K.lootbox] then
            local Ok, Err = pcall(RegisterHook, K.lootbox, function()
                C.before = nil
                if TOWER_BIOMES[CurrentBiome() or -1] then
                    pcall(function() C.before = #(FindAllOf("BP_ColCon_SuperWeaponBase_C") or {}) end)
                end
            end, function(Context)
                local Okay, Problem = pcall(function() AfterChest(Context:get()) end)
                if not Okay then
                    C.problems = C.problems + 1
                    Out(nil, "consumables, after a chest: " .. tostring(Problem))
                end
            end)
            Out(nil, "hook " .. K.lootbox .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
            if Ok then C.hooks[K.lootbox] = true end
        end
        RegisterPickupHook()
    end

    -- srk_status's consumables lines; with WarningsOnly, only the set's warnings (at a rules load).
    function ConsumablesStatus(Ar, WarningsOnly)
        local R = Rules()
        if WarningsOnly then
            for _, W in ipairs(R and C.warnings or {}) do Out(Ar, "rules, consumables: " .. W) end
            return
        end
        if not R then
            Out(Ar, "consumables: the rules are off")
            return
        end
        local Swaps = {}
        for _, Row in ipairs(Core.DISGORGERS) do
            if R.swap[Row] then Swaps[#Swaps + 1] = Core.ConsumableName(Row) .. " -> " .. Core.ConsumableName(R.swap[Row]) end
        end
        Out(Ar, "consumables: " .. (#Swaps > 0 and ("Disgorgers replaced: " .. table.concat(Swaps, ", ")) or "none left out"))
        for _, W in ipairs(C.warnings or {}) do Out(Ar, "  consumables warning: " .. W) end
        Out(Ar, string.format("consumables: altars rewritten %d (%d slots), Disgorgers swapped %d, chests that drew a Disgorger %d, Disgorger pickups seen %d, %d problems; last: %s",
            C.altars, C.slots, C.swaps, C.chests, C.seen, C.problems, C.last))
        Out(Ar, "consumables: hooks: rooms shown " .. (C.hooks[LEVEL_SHOWN] and "in" or "not in") .. ", chests "
            .. (C.hooks[K.lootbox] and "in" or "not in") .. ", pickups "
            .. (C.pickupHook and "in" or "not yet (their Blueprint loads with the first consumable)"))
    end
end

local function Status(Ar)
    Out(Ar, "SpeedrunKit " .. Core.VERSION .. ", rules: "
        .. (State.off and "off (srk_off: the game's own rolls; srk_apply or srk_use turns them back on)"
            or ("\"" .. tostring(SetName) .. "\" (" .. tostring(RulesPath) .. ")"))
        .. ((State.loadedName == SetName and State.label ~= SetName and State.label)
            and (", shown as " .. State.label .. (State.uiMeta and State.uiMeta.copy and ("; its copy's rules print "
                .. State.uiMeta.copy) or "")) or "")
        .. (State.rulesError and (" (" .. State.rulesError .. ")") or ""))
    -- Which files the settings come from, as they are read now.
    local function Keys(Table)
        local List = {}
        for K in pairs(Table) do List[#List + 1] = tostring(K) end
        table.sort(List)
        return table.concat(List, ", ")
    end
    local From = "settings: from settings.lua"
    local _, _, _, _, _, Section = Actions.Settings()
    if Section and next(Section) ~= nil then From = From .. ", mods-settings.lua (" .. Keys(Section) .. ")" end
    local _, FromPage, Page = Actions.Saved()
    if FromPage then
        local Chosen = {}
        if type(Page.rules) == "string" then Chosen.rules = true end
        if type(Page.overlay) == "table" and next(Page.overlay) ~= nil then Chosen.overlay = true end
        if next(Chosen) ~= nil then From = From .. ", the Settings page (" .. Keys(Chosen) .. ")" end
    end
    Out(Ar, From)
    Menu.StatusLines(function(Line) Out(Ar, Line) end)
    Out(Ar, "practice start: " .. (Practice.level and ("proficiency " .. Practice.level .. " (srk_proficiency off ends it)") or "off"))
    Out(Ar, "roll hook: " .. (HookDone and "registered" or "not registered yet (it registers when you spawn)")
        .. "; challenge-start hook: " .. (ChallengeHookDone and "registered" or "not registered"))
    local World = nil
    pcall(function() World = UEHelpers.GetWorld() end)
    local Biome = CurrentBiome()
    Out(Ar, string.format("now: challenge mode %s, challenge active %s%s, biome %s%s", tostring(InChallenge(World)),
        tostring(ChallengeActive()),
        ChallengeStarted and " (one was started this session: rolls are left alone until a restart)" or "",
        tostring(Biome), TowerNow(Biome)))
    local Switches = State.switches or Core.Switches(State.rules)
    for _, Key in ipairs(SWITCH_ORDER) do
        local Got, Detail = ReadSwitch(SWITCHES[Key])
        local Value = State.off and "the game's own" or tostring(Switches[Key])
        if Key == "force_trait_level" and Switches.level_by_weapon and not State.off then
            Value = "the level for the weapon's level (trait_level = 0: 1 below weapon level 10, 2 below 20, then 3)"
        end
        Out(Ar, string.format("  switch %s: rolls get %s; between rolls the game reports %s %s", Key,
            Value, tostring(Got), tostring(Detail)))
    end
    LayoutLines(Ar, World)
    OverlayStatus(Ar)
    LockdownLines(Ar)
    Out(Ar, string.format("rolls since start-up: %d with the rules, %d with rules off, %d in the daily challenge, %d in the Tower, %d unchecked, %d weapons not in the table, %d problems; %d weapons set up with the traits they already had (no roll); last: %s",
        Rolls.applied, Rolls.off, Rolls.challenge, Rolls.tower, Rolls.unchecked, Rolls.unknown, Rolls.failed, Rolls.kept, Rolls.last))
    if Switches.level_by_weapon or Levels.rolls > 0 then Out(Ar, Levels.Line()) end
    if Rolls.noAltFire > 0 then
        Out(Ar, string.format("weapons that came with no alt-fire: %d; last: %s. None of the alt-fires the set allows for them"
            .. " was unlocked on this profile yet.", Rolls.noAltFire, tostring(Rolls.noAltFireLast)))
    end
    Out(Ar, "alt-fire unlocks run again after a respawn: " .. AltFixLine())
    local KillMinutes = Ov.killsFrom and (WallNow() - Ov.killsFrom) / 60 or nil
    Out(Ar, string.format("kills since the cycle started or the Tower was entered: %d%s (counted whether the overlay is on or off)",
        Ov.kills, (KillMinutes and KillMinutes > 0.05) and string.format(", %.1f a minute over %.1f minutes", Ov.kills / KillMinutes, KillMinutes) or ""))
    TowerStatus(Ar, World)
    Out(Ar, "Nemesis' platform holders kept: " .. PlatformLine())
    ConsumablesStatus(Ar)
    local Table = FindTable(false)
    if not Table then
        Out(Ar, "trait table: not loaded")
        return
    end
    EnsurePlan(Table, Ar)
    if not State.plan then return end
    Out(Ar, string.format("trait table: %s; field names from %s", FullName(Table), State.fields.source))
    for _, W in ipairs(Core.WEAPONS) do
        local Entries, RowPlan = State.originals[W.row], State.plan[W.row]
        if Entries and RowPlan then
            local Parts = {}
            for _, Pool in ipairs(Core.POOLS) do
                if Entries[Pool] and RowPlan[Pool] then
                    Parts[#Parts + 1] = Core.POOL_KEYS[Pool] .. ": " .. PoolText(W.row, Pool, Entries[Pool], RowPlan[Pool])
                end
            end
            Out(Ar, string.format("%s (%s), %d possible traits | %s", Core.WeaponName(W.row), W.short,
                (Core.Possible(RowPlan)), table.concat(Parts, " | ")))
        else
            Out(Ar, Core.WeaponName(W.row) .. ": not in the table")
        end
    end
    local Live = ReadPools(Table, State.fields)
    local Differ = Differences(Live, State.originals)
    Out(Ar, Differ == 0 and "between rolls the table holds the game's own chances, as it should"
        or (Differ .. " entries of the table differ from the game's own chances between rolls: report this"))
    for _, W in ipairs(State.warnings or {}) do Out(Ar, "warning: " .. W) end
end

local function Weapons(Ar)
    local List = nil
    pcall(function() List = FindAllOf(WEAPON_CLASS) end)
    if not List or #List == 0 then
        Out(Ar, "no weapon with traits exists right now")
        return
    end
    for _, Weapon in ipairs(List) do
        if Valid(Weapon) then
            local Ok, Line = pcall(DescribeWeapon, Weapon)
            Out(Ar, Ok and Line or ("a weapon could not be read: " .. tostring(Line)))
        end
    end
end

-- The checks of srk_tests, with the rules sets as they are in the rules folder, srk_seeds and the
-- layout table.
local function SelfTest(Ar)
    local Run = Load("srk_tests")
    local Sets = {}
    for _, Name in ipairs({ "default", "glitched", "glitchless", "template", "tower" }) do
        local Set, Err = LoadTable("rules/" .. Name .. ".lua")
        if Set then Sets[Name] = Set else Out(Ar, "self-test: the rules set " .. Name .. " is not checked: " .. tostring(Err)) end
    end
    local OkSeeds, Seeds = pcall(Load, "srk_seeds")
    if not OkSeeds then
        Out(Ar, "self-test: srk_seeds could not be loaded: " .. tostring(Seeds))
        Seeds = nil
    end
    local OkLayouts, Layouts = pcall(Load, "srk_layouts")
    if not OkLayouts then
        Out(Ar, "self-test: the layout table could not be loaded: " .. tostring(Layouts))
        Layouts = nil
    end
    local OkTower, TowerLayoutTable = pcall(Load, "srk_tower_layouts")
    if not OkTower then
        Out(Ar, "self-test: the Tower's layout table could not be loaded: " .. tostring(TowerLayoutTable))
        TowerLayoutTable = nil
    end
    local OkSwitch, Switch = pcall(Load, "mods_switch")
    if not OkSwitch then Out(Ar, "self-test: mods_switch could not be loaded: " .. tostring(Switch)) end
    local OkCore, ModsCore = pcall(Load, "mods_core")
    if not OkCore then Out(Ar, "self-test: mods_core could not be loaded: " .. tostring(ModsCore)) end
    local Folder, Sep = ModFolder()
    local EpochText = Folder and FileText(Folder .. Sep .. "Scripts" .. Sep .. "~srk_tz.dat.bak") or nil
    local Passed, Failed = Run(Core, function(Message) Out(Ar, Message) end, Sets, Seeds, Layouts, Overlay, Lockdowns, Nemesis,
        TowerLayoutTable, EpochText, OkSwitch and Switch or nil, OkCore and ModsCore or nil)
    -- A mods_core that can't be loaded is one failed check, as srk_ui_tests that can't run is below.
    if not OkCore then Failed = Failed + 1 end
    -- srk_ui's: the rules set "ui" and the Settings page's rows (0.8.0).
    local OkUi, UiPassed, UiFailed = pcall(function()
        return Load("srk_ui_tests")(Core, function(Message) Out(Ar, Message) end, Sets, Seeds, Overlay, Menu.UI)
    end)
    if OkUi then
        Passed, Failed = Passed + UiPassed, Failed + UiFailed
    else
        Out(Ar, "self-test: srk_ui_tests could not run: " .. tostring(UiPassed))
        Failed = Failed + 1
    end
    Out(Ar, string.format("self-test: %d passed, %d failed", Passed, Failed))
end

-- Commands and start-up -------------------------------------------------------------------------

-- Console commands run on the game thread, so the handlers call the game directly and can write
-- to the console's output device.
local function Command(Name, Action)
    RegisterConsoleCommandHandler(Name, function(FullCommand, Parameters, Ar)
        local Ok, Err = pcall(Action, Ar)
        if not Ok then Out(Ar, Name .. " failed: " .. tostring(Err)) end
        return true
    end)
end

-- srk_apply's and srk_off's: the set's rules again, or the game's own rolls until then.
function Actions.Off(Off, Ar)
    if Off then
        Prepare("srk_off", Ar, {})
        ReapplyLockdowns()
    else
        Prepare("srk_apply", Ar, nil)
        ReapplyLockdowns()
        pcall(ConsumablesStatus, Ar, true)
    end
end

-- srk_use NAME's: rules/NAME.lua until the game is restarted; false when it doesn't load, and the set in
-- use stays. Nothing is written here.
function Actions.Use(Name, Ar, Why)
    local Previous = SetName
    SetName = Name
    local Kept = (not Prepare(Why or ("srk_use " .. Name), Ar, nil)) and State.rulesError ~= nil
    if Kept then
        SetName = Previous
        Out(Ar, "kept the rules set \"" .. tostring(Previous) .. "\"")
    end
    ReapplyLockdowns()
    pcall(ConsumablesStatus, Ar, true)
    return not Kept
end

-- srk_lockdowns' forced, all, or off (the set's own), until the game is restarted. Nothing is written.
function Actions.Lockdowns(Word)
    Lock.override = Word ~= "off" and Word or nil
    ReapplyLockdowns()
end

-- srk_proficiency's: cycles start at proficiency Level (0 to 30), or nil for the game's own start values
-- again. Returns the lines to show, or nil and why.
function Actions.Practice(Level)
    local Lines, Why
    if Level == nil then
        Lines, Why = WriteStarts(function(_, Original) return Original.level, Original.cap end)
    else
        Lines, Why = WriteStarts(function() return Level, -1 end)
    end
    if not Lines then return nil, Why end
    Practice.level = Level
    return Lines
end

-- The overlay's mode now, like its key.
function Actions.Mode(Mode) SetMode(Mode) end


-- The settings in effect for the next start: Actions.Settings' with the Settings page's choices over them
-- (srk_ui's Effective), and whether they are; state/page.lua's table; the section's text.
function Actions.Saved()
    local Settings, _, _, Text = Actions.Settings()
    local Page = LoadTable(Menu.UI.PAGE)
    local Effective, FromPage = Menu.UI.Effective(Settings, Text, Page)
    return Effective, FromPage, Page, Text
end

-- The page's choices kept in state/page.lua, with Changes: { rules = name } or { overlay = { name = value } }.
-- settings.lua and mods-settings.lua are not written. When the SpeedrunKit section of mods-settings.lua was
-- changed since the page's last change, the page's older choices go and the files' values stand, but for these
-- Changes.
function Actions.Save(Changes)
    local _, FromPage, Page, Text = Actions.Saved()
    local New = (FromPage and type(Page) == "table") and Page or {}
    if Changes.rules then New.rules = Changes.rules end
    if Changes.overlay then
        New.overlay = type(New.overlay) == "table" and New.overlay or {}
        for K, V in pairs(Changes.overlay) do New.overlay[K] = V end
    end
    New.section = Overlay.RulesFingerprint(Text)
    New.settings = nil -- a page saved before 0.11.0 had settings.lua's fingerprint here
    local Ok, Err = Actions.Write(Menu.UI.PAGE, Menu.UI.PageText(New))
    if not Ok then Out(nil, "Settings page: " .. Menu.UI.PAGE .. " not written: " .. tostring(Err)) end
    Menu.fromPage = Ok or Menu.fromPage
    return Ok, Err
end

-- An overlay setting from the page: kept in state/page.lua, and in effect now, the widget made again for a
-- new place or size; a new key from the next start, since its binding is made at start-up.
function Actions.OverlaySetting(Name, Value)
    local Ok, Err = Actions.Save({ overlay = { [Name] = Value } })
    if Name ~= "key" then
        local Raw = {}
        for K, V in pairs(View.settings) do Raw[K] = V end
        Raw[Name] = Value
        local S = Overlay.Settings(Raw)
        S.key = View.settings.key
        View.settings = S
        View.Drop()
    end
    return Ok, Err
end

-- The header a first change on the page gives ui: the set in use, or ui's own header when it is in use.
function Actions.CopyMeta()
    if SetName == Menu.UI.SET then return State.uiMeta end
    return { from = SetName, fromPrint = State.fingerprint, copy = Menu.UI.RulesPrint(State.loaded or {}) }
end

-- state/ui.lua written with the page's rules and Meta's header, then ui in use and kept for the next start
-- (state/page.lua). A changed or hand-made ui that a copy from another set replaces is kept as
-- state/ui-backup.lua first.
function Actions.WriteUi(Rules, Meta, Replacing)
    local UI = Menu.UI
    if Replacing then
        local Folder, Sep = ModFolder()
        local Old = Folder and FileText(Folder .. Sep .. UI.SetPath(UI.SET):gsub("/", Sep)) or nil
        if Old then
            local OldRules = LoadTable(UI.SetPath(UI.SET))
            local OldMeta = UI.ReadMeta(Old)
            if OldRules and (not OldMeta or UI.Changed(OldRules, OldMeta)) then
                local Kept, Why = Actions.Write(UI.SetPath(UI.BACKUP), Old)
                Out(nil, "Settings page: the changed ui " .. (Kept and ("is kept as " .. UI.SetPath(UI.BACKUP))
                    or ("could not be kept: " .. tostring(Why))))
                if not Kept then return false, Why end
            end
        end
    end
    local Ok, Err = Actions.Write(UI.SetPath(UI.SET), UI.FileText(Rules, Meta))
    if not Ok then return false, Err end
    if not Actions.Use(UI.SET, nil, "the Settings page") then return false, State.rulesError end
    Actions.Save({ rules = UI.SET })
    return true
end

-- A set's rules and its file's text, or nil and why.
function Actions.LoadSet(Name)
    local Rules, Err, Path = LoadTable(Menu.UI.SetPath(Name))
    if not Rules then return nil, Err end
    return Rules, FileText(Path)
end

-- A set copied into ui, and ui in use (the page's template row).
function Actions.Template(Name)
    local Rules, Text = Actions.LoadSet(Name)
    if not Rules then return false, Text end
    local C, Meta = Menu.UI.CopyOf(Rules, Name, Text)
    return Actions.WriteUi(C, Meta, true)
end

-- A set from the page's set row: in use, and kept for the next start (state/page.lua).
function Actions.UseAndSave(Name)
    if Name == Menu.UI.SET then
        local Folder, Sep = ModFolder()
        if not (Folder and FileText(Folder .. Sep .. Menu.UI.SetPath(Name):gsub("/", Sep))) then
            -- no ui yet: a copy of the set in use
            local C = Menu.UI.Canonical(State.loaded or {})
            return Actions.WriteUi(C, Actions.CopyMeta(), true)
        end
    end
    if not Actions.Use(Name, nil, "the Settings page") then return false, State.rulesError end
    Actions.Save({ rules = Name })
    return true
end

-- What the page shows: srk_ui's Ctx (srk_ui.lua, "The page's rows").
function Actions.Context()
    local Rules = (State.loadedName == SetName and State.loaded) or {}
    local Saved = Actions.Saved()
    local SavedOverlay = Overlay.Settings(type(Saved.overlay) == "table" and Saved.overlay or nil)
    return {
        rules = (Menu.UI.Canonical(Rules)), set = SetName, meta = SetName == Menu.UI.SET and State.uiMeta or nil,
        changed = SetName == Menu.UI.SET and Menu.UI.Changed(Rules, State.uiMeta),
        off = State.off, lock = Lock.override, practice = Practice.level, mode = View.mode,
        overlay = SavedOverlay, label = (State.loadedName == SetName and State.label) or SetName,
        fingerprint = State.fingerprint, version = Core.VERSION, error = State.rulesError,
    }
end

Actions.Out = Out
Actions.AtTick = AtTick
Actions.Valid = Valid
Actions.Player = function() return PlayerController(true) end

Command("srk_status", function(Ar) Status(Ar) end)
Command("srk_apply", function(Ar) Actions.Off(false, Ar) end)
Command("srk_off", function(Ar) Actions.Off(true, Ar) end)

-- srk_use NAME: the rules set rules/NAME.lua, until the game is restarted. Nothing is written.
RegisterConsoleCommandHandler("srk_use", function(FullCommand, Parameters, Ar)
    local Ok, Err = pcall(function()
        local Name = type(Parameters) == "table" and Parameters[1] or nil
        if Name == nil and type(FullCommand) == "string" then Name = FullCommand:match("^%S+%s+(%S+)") end
        if Name == nil then
            Out(Ar, "the rules set is \"" .. tostring(SetName) .. "\"; srk_use NAME uses rules/NAME.lua (shipped: default, glitched, glitchless, tower; ui: the Settings page's)")
            return
        end
        Name = tostring(Name)
        if not ValidSetName(Name) then
            Out(Ar, "a rules set name is a file name in the rules folder, like glitched; not " .. Name)
            return
        end
        Actions.Use(Name, Ar)
    end)
    if not Ok then Out(Ar, "srk_use failed: " .. tostring(Err)) end
    return true
end)
-- srk_lockdowns forced|all|off: forced lockdowns only, or every lockdown as in the game, whatever the
-- set says, until srk_lockdowns off or a restart; to test it. Nothing is written to a file.
RegisterConsoleCommandHandler("srk_lockdowns", function(FullCommand, Parameters, Ar)
    local Ok, Err = pcall(function()
        local Name = type(Parameters) == "table" and Parameters[1] or nil
        if Name == nil and type(FullCommand) == "string" then Name = FullCommand:match("^%S+%s+(%S+)") end
        local Word = Lockdowns.Word(Name ~= nil and tostring(Name) or nil)
        if Word == nil then
            Out(Ar, "srk_lockdowns forced: only the lockdowns that come every time; all: every lockdown, as in the game;"
                .. " off: the set's own")
        else
            Actions.Lockdowns(Word)
        end
        LockdownLines(Ar)
    end)
    if not Ok then Out(Ar, "srk_lockdowns failed: " .. tostring(Err)) end
    return true
end)
-- srk_proficiency 0..30|off: the practice start above, until srk_proficiency off or a restart.
RegisterConsoleCommandHandler("srk_proficiency", function(FullCommand, Parameters, Ar)
    local Ok, Err = pcall(function()
        local Word = type(Parameters) == "table" and Parameters[1] or nil
        if Word == nil and type(FullCommand) == "string" then Word = FullCommand:match("^%S+%s+(%S+)") end
        Word = Word ~= nil and tostring(Word):lower() or nil
        local Level = Word and tonumber(Word) or nil
        if Word == "off" then
            if not Practice.level then
                Out(Ar, "practice start: off already; cycles start at the game's own proficiency")
                return
            end
            local Lines, Why = Actions.Practice(nil)
            if not Lines then
                Out(Ar, "practice start: " .. tostring(Why))
                return
            end
            Out(Ar, "practice start off: the game's own start values again, from your next cycle or death")
            for _, Line in ipairs(Lines) do Out(Ar, "  " .. Line) end
            return
        end
        if Level == nil or Level ~= math.floor(Level) or Level < 0 or Level > 30 then
            Out(Ar, "srk_proficiency 0 to 30: cycles started in Overgrown Ruins or Echoing Ruins begin at that proficiency;"
                .. " srk_proficiency off: the game's own. Now: "
                .. (Practice.level and ("proficiency " .. Practice.level) or "off"))
            return
        end
        local Lines, Why = Actions.Practice(Level)
        if not Lines then
            Out(Ar, "practice start: " .. tostring(Why))
            return
        end
        Out(Ar, string.format("practice start: proficiency %d from your next cycle or death, until srk_proficiency off"
            .. " or a restart; the overlay says \"practice\"", Level))
        for _, Line in ipairs(Lines) do Out(Ar, "  " .. Line) end
    end)
    if not Ok then Out(Ar, "srk_proficiency failed: " .. tostring(Err)) end
    return true
end)
Command("srk_weapons", function(Ar) Weapons(Ar) end)
Command("srk_selftest", function(Ar) SelfTest(Ar) end)

-- srk_overlay [none|minimal|extended]: like the overlay key, or a mode by name.
RegisterConsoleCommandHandler("srk_overlay", function(FullCommand, Parameters, Ar)
    local Ok, Err = pcall(function()
        local Name = type(Parameters) == "table" and Parameters[1] or nil
        if Name == nil and type(FullCommand) == "string" then Name = FullCommand:match("^%S+%s+(%S+)") end
        local Mode = Name and tostring(Name) or Overlay.NextMode(View.mode)
        local Known = false
        for _, M in ipairs(Overlay.MODES) do
            if M == Mode then Known = true end
        end
        if not Known then
            Out(Ar, "srk_overlay none|minimal|extended; without a name it cycles, like " .. View.settings.key)
            return
        end
        SetMode(Mode)
        Out(Ar, "overlay: " .. Mode)
    end)
    if not Ok then Out(Ar, "srk_overlay failed: " .. tostring(Err)) end
    return true
end)



-- The game's classes may not exist yet when UE4SS starts mods, and a failed RegisterHook stops the
-- script, so the roll hook is tried now and again on every pawn restart until it is in, in pcall
-- (as TheiaFight and CutRooms do).
-- The alt-fire unlock the game skips (RE-P025). Entering a biome unlocks its alt-fires for good: the game
-- state's BPC_PlayerWeaponProgressManager hears the biome change and has each one written into the profile
-- (RE-077). The write needs the player's character, and an in-session restart (the Act 1 ending's way into
-- Echoing Ruins, and every death's) destroys the character first and enters the biome after, so the write
-- is skipped without a word. Tendrilpod, the one alt-fire locked until Echoing Ruins, then never rolls
-- until a resume, a relaunch or a door. So after each respawn, with the character there, SpeedrunKit runs
-- the game's own handler again for the current biome: it writes what entering the biome writes, and
-- nothing when that is there already, before any room or pickup of the biome exists. Not with the rules
-- off, in a daily challenge or in the Tower.
local function RunAltFireUnlock(PC)
    if State.off or not State.rules or ChallengeStarted then return end
    local Part = TowerPart()
    if Part and Part.only then return end -- a set for the Tower only leaves the main game to the game
    local Pawn = nil
    pcall(function() Pawn = PC.Pawn end)
    if not Valid(Pawn) then return end
    local Biome = CurrentBiome()
    if not Biome or Biome == 0 or TOWER_BIOMES[Biome] then return end
    if InChallenge(PC) ~= false or ChallengeActive() ~= false then return end
    local Component = nil
    pcall(function() Component = UEHelpers.GetGameStateBase().BPC_PlayerWeaponProgressManager end)
    if not Valid(Component) then
        AltFix.problems, AltFix.last = AltFix.problems + 1, "the game state's alt-fire component was not found"
        return
    end
    local B = Seeds.BiomeOfId(Biome)
    local Ok, Err = pcall(function() Component:OnBiomeChanged(Biome) end)
    if Ok then
        AltFix.runs = AltFix.runs + 1
        AltFix.last = "the game's own unlock run again for " .. (B and B.name or ("biome " .. Biome))
    else
        AltFix.problems = AltFix.problems + 1
        AltFix.last = "the game's own unlock could not be run: " .. tostring(Err)
        Out(nil, "alt-fire unlocks: " .. AltFix.last)
    end
end

local OkRestart, ErrRestart = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    -- The enabler makes its cheat manager in a ClientRestart hook of its own, which may run after this one.
    local PC = nil
    pcall(function() PC = Context:get() end)
    pcall(RunAltFireUnlock, PC)
    if not DebugKeysOff(PC) then
        local function Retry() DebugKeysOff(PC) end
        if type(ExecuteInGameThreadWithDelay) == "function" then
            ExecuteInGameThreadWithDelay(2000, Retry)
        else
            ExecuteWithDelay(2000, function() AtTick(Retry) end)
        end
    end
    if not HookDone then RegisterRollHook() end
    Levels.Register()
    if not LayoutHookDone then RegisterLayoutHooks() end
    if not OverlayHookDone then RegisterOverlayHooks() end
    if not LockHooksDone() then RegisterLockdownHooks() end
    pcall(RegisterTowerHooks)
    RegisterPlatformHooks()
    pcall(RegisterConsumableHooks)
end)
if not OkRestart then Out(nil, "hook ClientRestart failed: " .. tostring(ErrRestart)) end

-- Every layout generator's construction (the docs: "Inheritance is taken into account").
local OkNotify, ErrNotify = pcall(NotifyOnNewObject, GENERATOR_CLASS, function(Object)
    local Okay, Problem = pcall(OnGenerator, Object)
    if not Okay then
        Layout.counts.problems = Layout.counts.problems + 1
        Out(nil, "layouts: at a generator's construction: " .. tostring(Problem))
        CloseLayoutWatch("after an error")
    end
end)
Out(nil, "NotifyOnNewObject " .. GENERATOR_CLASS .. ": " .. tostring(OkNotify) .. (OkNotify and "" or (" " .. tostring(ErrNotify))))
NotifyDone = OkNotify

-- The overlay's key (the settings' overlay.key; F6 by default) cycles none, minimal, extended. The overlay's steps
-- here are in pcall, so none of them can stop the rules and layouts below from starting.
local OkSettings, ErrSettings = pcall(ReadOverlaySettings)
if not OkSettings then Out(nil, "overlay settings: " .. tostring(ErrSettings) .. "; the defaults are used") end
local OkKey, ErrKey = pcall(function()
    RegisterKeyBind(Key[View.settings.key], function()
        AtTick(function() SetMode(Overlay.NextMode(View.mode)) end)
    end)
end)
Out(nil, "overlay key " .. View.settings.key .. ": " .. tostring(OkKey) .. (OkKey and "" or (" " .. tostring(ErrKey))))

-- The run timer as it was saved. After a relaunch it keeps counting (the user, 23 Dec), once the
-- cycle's start says it is this cycle's.
local OkTimer, SavedTimer = pcall(LoadTimerFile)
Ov.pending = OkTimer and SavedTimer or nil

SetName = StartSet()
Out(nil, "SpeedrunKit " .. Core.VERSION .. " loaded, rules set \"" .. SetName .. "\"")
ExecuteInGameThread(function()
    RegisterRollHook()
    RegisterLayoutHooks()
    RegisterOverlayHooks()
    RegisterLockdownHooks()
    pcall(RegisterTowerHooks)
    RegisterPlatformHooks()
    pcall(RegisterConsumableHooks)
    local Ok, Err = pcall(Prepare, "start-up", nil, nil)
    pcall(ConsumablesStatus, nil, true)
    if not Ok then Out(nil, "preparing the rules failed: " .. tostring(Err)) end
    pcall(ReapplyLockdowns)
    SetMode(View.settings.start, View.settings.start == "none")
    -- The page in the game's Settings menu (srk_menu.lua): a watch for the menu's tabs, nothing more until
    -- one is made.
    local OkMenu, ErrMenu = pcall(Menu.Start, Actions)
    if not OkMenu then Out(nil, "Settings page: " .. tostring(ErrMenu)) end
end)
