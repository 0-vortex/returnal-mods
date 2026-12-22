-- SpeedrunKit: weapon traits and alt-fires from your own rules file, on PC. UE4SS Lua mod, 0.1.0.
--
-- Every weapon rolls its alt-fire and traits once, when its pickup appears (RE-064). Each draw picks
-- from a short pool in the game's table GunTraitSpawnDataTable, weighted by each entry's Chance; a
-- Chance of 0 never rolls (RE-064, RE-069). This mod rewrites those chances in memory from rules.lua
-- (next to this Scripts folder), and sets the game's own trait switches (RE-068) through
-- HMQTweakableBlueprintLibrary (RE-061). It writes no files, saves or flags; the edit lasts until
-- the game closes.
--
--   srk_status     what is in effect: rules file, switches, every weapon's pools as the game has them now
--   srk_apply      read rules.lua again and apply it
--   srk_off        the game's own chances and switches until srk_apply or a restart (rules.lua is kept)
--   srk_weapons    every weapon that exists right now (in your hand and on pickups) with its traits
--   srk_selftest   the tests of the rules logic
--
-- Status: built 23 Dec 2026, not tested in game. The table's field names, the tweakable calls and
-- whether every roll reads the edited table are read in code or taken from UE4SS's docs, not seen.
-- Research: returnal-mods/SpeedrunKit/RESEARCH.md; returnal-save-editor research/reverse-engineering.

local TAG = "[SpeedrunKit]"
local TABLE_NAME = "GunTraitSpawnDataTable"
local TABLE_PATH = "/Game/Gameplay/PlayerWeapons/TraitData/GunTraitSpawnDataTable.GunTraitSpawnDataTable"
local WEAPON_CLASS = "BP_PlayerWeaponWithTraits_C"
local TWEAK_CLASS = "HMQTweakableBlueprintLibrary"
local SHARED = "SpeedrunKit.Originals"

local SWITCH_ORDER = { "disable_locked_traits", "force_trait_level", "one_kill_level_up" }
local SWITCHES = {
    disable_locked_traits = { name = "tourist__weapons__traits__disable_locked_traits", kind = "Bool" },
    force_trait_level = { name = "tourist__weapons__traits__force_trait_level", kind = "Int" },
    one_kill_level_up = { name = "tourist__weapons__traits__one_kill_level_up", kind = "Bool" },
}

-- Ar is the console's output device for one command: write to it only inside the command handler.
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

local RulesPath = nil

local function LoadRules()
    local Folder, Sep = ModFolder()
    if not Folder then return nil, "could not find the SpeedrunKit folder" end
    RulesPath = Folder .. Sep .. "rules.lua"
    local Chunk, Err = loadfile(RulesPath)
    if not Chunk then return nil, "could not read " .. RulesPath .. ": " .. tostring(Err) end
    local Ok, Rules = pcall(Chunk)
    if not Ok then return nil, "error in " .. RulesPath .. ": " .. tostring(Rules) end
    if type(Rules) ~= "table" then return nil, RulesPath .. " must return a table" end
    return Rules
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

-- The names of the row's pools and of an entry's Type and Chance, as the game spells them.
local function DiscoverFields(Table)
    local Fields = { pools = {}, type = "Type", chance = "Chance", discovered = false }
    local RowStruct = nil
    pcall(function() RowStruct = Table:GetRowStruct() end)
    local Pools = FindProps(RowStruct, Core.POOLS)
    for _, Pool in ipairs(Core.POOLS) do
        Fields.pools[Pool] = Pools[Pool] and Pools[Pool].name or Pool
    end
    local Sample = Pools.Tier1 or Pools.AltFire
    local EntryStruct = nil
    if Sample then pcall(function() EntryStruct = Sample.prop:GetInner():GetStruct() end) end
    local Entry = FindProps(EntryStruct, { "Type", "Chance" })
    if Entry.Type then Fields.type = Entry.Type.name end
    if Entry.Chance then Fields.chance = Entry.Chance.name end
    Fields.discovered = Pools.Tier1 ~= nil and Entry.Chance ~= nil
    return Fields
end

-- The live table as plain data: Pools[row][pool] = { { type =, chance = }, ... }.
local function ReadPools(Table, Fields)
    local Pools, Problems = {}, {}
    local Ok, Err = pcall(function()
        Table:ForEachRow(function(RowName, Row)
            local R = {}
            for _, Pool in ipairs(Core.POOLS) do
                local Okay, Problem = pcall(function()
                    local Array = Row[Fields.pools[Pool]]
                    local List = {}
                    for i = 1, Array:GetArrayNum() do
                        local E = Array[i]
                        List[i] = { type = tonumber(E[Fields.type]), chance = tonumber(E[Fields.chance]) }
                    end
                    R[Pool] = List
                end)
                if not Okay then Problems[#Problems + 1] = tostring(RowName) .. " " .. Pool .. ": " .. tostring(Problem) end
            end
            Pools[tostring(RowName)] = R
        end)
    end)
    if not Ok then Problems[#Problems + 1] = "reading the table: " .. tostring(Err) end
    return Pools, Problems
end

-- Writes Plan[row][pool][i] into the table and reads each value back.
local function WritePlan(Table, Fields, Plan)
    local Written, Mismatches, Errors = 0, 0, {}
    local Ok, Err = pcall(function()
        Table:ForEachRow(function(RowName, Row)
            local RowPlan = Plan[tostring(RowName)]
            if RowPlan then
                for _, Pool in ipairs(Core.POOLS) do
                    local Chances = RowPlan[Pool]
                    if Chances then
                        local Okay, Problem = pcall(function()
                            local Array = Row[Fields.pools[Pool]]
                            for i = 1, math.min(Array:GetArrayNum(), #Chances) do
                                local E = Array[i]
                                E[Fields.chance] = Chances[i]
                                Written = Written + 1
                                local Back = tonumber(E[Fields.chance])
                                if not Back or math.abs(Back - Chances[i]) > 1e-4 then Mismatches = Mismatches + 1 end
                            end
                        end)
                        if not Okay then Errors[#Errors + 1] = tostring(RowName) .. " " .. Pool .. ": " .. tostring(Problem) end
                    end
                end
            end
        end)
    end)
    if not Ok then Errors[#Errors + 1] = tostring(Err) end
    return Written, Mismatches, Errors
end

-- The game's own chances, kept across a restart of the mods (ModRef shared variables survive one),
-- so that a restart does not mistake the edited chances for the game's.
local function SaveOriginals(Address, Pools)
    if not ModRef then return end
    local Lines = { tostring(Address) }
    for Row, R in pairs(Pools) do
        for Pool, List in pairs(R) do
            for i, E in ipairs(List) do
                Lines[#Lines + 1] = table.concat({ Row, Pool, tostring(i), tostring(E.type), string.format("%.9g", E.chance or 0) }, "\t")
            end
        end
    end
    pcall(function() ModRef:SetSharedVariable(SHARED, table.concat(Lines, "\n")) end)
end

local function LoadOriginals(Address)
    if not ModRef then return nil end
    local Ok, Text = pcall(function() return ModRef:GetSharedVariable(SHARED) end)
    if not Ok or type(Text) ~= "string" then return nil end
    local First, Rest = Text:match("^([^\n]*)\n?(.*)$")
    if First ~= tostring(Address) then return nil end
    local Pools = {}
    for Line in Rest:gmatch("[^\n]+") do
        local Row, Pool, I, T, C = Line:match("^([^\t]+)\t([^\t]+)\t(%d+)\t([^\t]+)\t([^\t]+)$")
        if Row then
            Pools[Row] = Pools[Row] or {}
            Pools[Row][Pool] = Pools[Row][Pool] or {}
            Pools[Row][Pool][tonumber(I)] = { type = tonumber(T), chance = tonumber(C) }
        end
    end
    return next(Pools) and Pools or nil
end

-- The game's switches ---------------------------------------------------------------------------

local Tweak = nil

local function TweakLib()
    if Tweak and Valid(Tweak.cdo) then return Tweak end
    local Class = nil
    for _, Module in ipairs({ "HMQCore", "HMQGame", "HMQ", "Returnal" }) do
        pcall(function() Class = StaticFindObject("/Script/" .. Module .. "." .. TWEAK_CLASS) end)
        if Valid(Class) then break end
    end
    if not Valid(Class) then
        pcall(function() Class = FindObject("Class", TWEAK_CLASS, 0, 0) end)
    end
    if not Valid(Class) then return nil, "the class " .. TWEAK_CLASS .. " was not found" end
    local Cdo = nil
    pcall(function() Cdo = Class:GetCDO() end)
    if not Valid(Cdo) then return nil, "the default object of " .. TWEAK_CLASS .. " was not found" end
    -- Is the tweakable's name an FName or an FString? The first parameter of the setter says.
    local Kind = "FName"
    pcall(function()
        Class:ForEachFunction(function(Function)
            if NameOf(Function) == "SetTweakableValueBool" then
                Function:ForEachProperty(function(Param)
                    if Param:IsA(PropertyTypes.StrProperty) then Kind = "FString" end
                    return true
                end)
                return true
            end
        end)
    end)
    Tweak = { cdo = Cdo, kind = Kind, class = FullName(Class) }
    return Tweak
end

local function SwitchName(T, Spec)
    return (T.kind == "FString") and Spec.name or FName(Spec.name)
end

local function SetSwitch(Spec, Value)
    local T, Err = TweakLib()
    if not T then return false, Err end
    local Ok, Problem = pcall(function()
        if Spec.kind == "Bool" then
            T.cdo:SetTweakableValueBool(SwitchName(T, Spec), Value, {})
        else
            T.cdo:SetTweakableValueInt(SwitchName(T, Spec), Value, {})
        end
    end)
    return Ok, Problem
end

local function ReadSwitch(Spec)
    local T = TweakLib()
    if not T then return "unknown" end
    local Ok, Value = pcall(function()
        if Spec.kind == "Bool" then return T.cdo:GetTweakableValueBool(SwitchName(T, Spec), {}) end
        return T.cdo:GetTweakableValueInt(SwitchName(T, Spec), {})
    end)
    if not Ok then return "unreadable (" .. tostring(Value) .. ")" end
    return tostring(Value)
end

-- Applying the rules ----------------------------------------------------------------------------

local State = {
    rules = nil, rulesError = nil, plan = nil, warnings = {}, switches = nil,
    tableAddress = nil, originals = nil, fields = nil, applied = false,
}

-- Returns "applied", "rules-error", "no-table", "no-rows" or "read-error". Override, when given, is
-- used instead of rules.lua (srk_off passes an empty table: the game's own chances and switches).
local function Apply(Reason, Ar, ReloadRules, Override)
    if Override then
        State.rules, State.rulesError, State.off = Override, nil, true
    elseif ReloadRules or State.rules == nil then
        State.off = false
        local Rules, Err = LoadRules()
        if not Rules then
            State.rulesError = Err
            Out(Ar, Err .. "; nothing changed")
            return "rules-error"
        end
        State.rules, State.rulesError = Rules, nil
    end

    local Table = FindTable(true)
    if not Table then
        Out(Ar, "the trait table is not loaded yet; the rules apply as soon as it loads")
        return "no-table"
    end
    local Address = Table:GetAddress()
    local Fields = (State.tableAddress == Address and State.fields) or DiscoverFields(Table)
    local Originals = (State.tableAddress == Address and State.originals) or LoadOriginals(Address)
    local Warnings = {}
    if not Originals then
        local Pools, Problems = ReadPools(Table, Fields)
        for _, P in ipairs(Problems) do Warnings[#Warnings + 1] = P end
        if next(Pools) == nil then
            Out(Ar, "the trait table has no rows yet" .. (Problems[1] and (": " .. Problems[1]) or ""))
            return "no-rows"
        end
        -- Unreadable entries mean the field names are wrong: change nothing rather than guess.
        local Unreadable = 0
        for _, R in pairs(Pools) do
            for _, List in pairs(R) do
                for _, E in ipairs(List) do
                    if E.type == nil or E.chance == nil then Unreadable = Unreadable + 1 end
                end
            end
        end
        if Unreadable > 0 or #Problems > 0 then
            Out(Ar, string.format("could not read the trait table (%d entries unreadable with the names %s, %s); nothing changed%s",
                Unreadable, Fields.type, Fields.chance, Problems[1] and (": " .. Problems[1]) or ""))
            return "read-error"
        end
        Originals = Pools
        SaveOriginals(Address, Originals)
    end
    State.tableAddress, State.fields, State.originals = Address, Fields, Originals

    for _, W in ipairs(Core.CompareShipped(Originals)) do Warnings[#Warnings + 1] = W end
    local Plan, PlanWarnings = Core.Resolve(State.rules, Originals)
    for _, W in ipairs(PlanWarnings) do Warnings[#Warnings + 1] = W end
    local Written, Mismatches, Errors = WritePlan(Table, Fields, Plan)
    for _, E in ipairs(Errors) do Warnings[#Warnings + 1] = "writing the table: " .. E end

    local Switches, SwitchWarnings = Core.Switches(State.rules)
    for _, W in ipairs(SwitchWarnings) do Warnings[#Warnings + 1] = W end
    local SwitchErrors = 0
    for _, Key in ipairs(SWITCH_ORDER) do
        local Ok, Problem = SetSwitch(SWITCHES[Key], Switches[Key])
        if not Ok then
            SwitchErrors = SwitchErrors + 1
            Warnings[#Warnings + 1] = "switch " .. Key .. " not set: " .. tostring(Problem)
        end
    end

    State.plan, State.warnings, State.switches = Plan, Warnings, Switches
    State.applied = Mismatches == 0 and #Errors == 0
    Out(Ar, string.format("rules applied (%s): %d chances written, %d did not read back, %d switches not set, %d warnings%s",
        Reason, Written, Mismatches, SwitchErrors, #Warnings, #Warnings > 0 and " (srk_status lists them)" or ""))
    for i = 1, math.min(#Warnings, 5) do Out(Ar, "  " .. Warnings[i]) end
    return "applied"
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

local function Status(Ar)
    Out(Ar, "SpeedrunKit " .. Core.VERSION .. ", rules: "
        .. (State.off and "off (srk_off: the game's own chances; srk_apply turns rules.lua back on)" or tostring(RulesPath))
        .. (State.rulesError and (" (" .. State.rulesError .. ")") or ""))
    local Switches = State.switches or Core.Switches(State.rules)
    local T, TweakErr = TweakLib()
    Out(Ar, "switches through " .. (T and (T.class .. " (names as " .. T.kind .. ")") or tostring(TweakErr)))
    for _, Key in ipairs(SWITCH_ORDER) do
        Out(Ar, string.format("  %s: rules say %s, game says %s", Key, tostring(Switches[Key]), ReadSwitch(SWITCHES[Key])))
    end
    local Table = FindTable(false)
    if not Table then
        Out(Ar, "trait table: not loaded")
        return
    end
    local Fields = State.fields or DiscoverFields(Table)
    Out(Ar, string.format("trait table: %s; field names %s (%s, %s)", FullName(Table),
        Fields.discovered and "found" or "not found, plain names tried", Fields.type, Fields.chance))
    local Live, Problems = ReadPools(Table, Fields)
    local Differ = 0
    for _, W in ipairs(Core.WEAPONS) do
        local R = Live[W.row]
        if R then
            local Parts = {}
            for _, Pool in ipairs(Core.POOLS) do
                local Entries = R[Pool]
                if Entries then
                    local Chances = {}
                    local Want = State.plan and State.plan[W.row] and State.plan[W.row][Pool]
                    for i, E in ipairs(Entries) do
                        Chances[i] = E.chance
                        if Want and Want[i] and E.chance and math.abs(E.chance - Want[i]) > 1e-4 then Differ = Differ + 1 end
                    end
                    Parts[#Parts + 1] = Core.POOL_KEYS[Pool] .. ": " .. PoolText(W.row, Pool, Entries, Chances)
                end
            end
            Out(Ar, W.short .. " | " .. table.concat(Parts, " | "))
        else
            Out(Ar, W.short .. ": not in the table")
        end
    end
    if not State.plan then
        Out(Ar, "the rules have not been applied yet: type srk_apply")
    elseif Differ == 0 then
        Out(Ar, "the live table matches the rules")
    else
        Out(Ar, Differ .. " entries differ from the rules: type srk_apply")
    end
    for _, W in ipairs(State.warnings or {}) do Out(Ar, "warning: " .. W) end
    for _, P in ipairs(Problems) do Out(Ar, "problem: " .. P) end
end

local TraitFields = nil

-- The member names of the weapon's TraitsRuntime entries (GunTrait_RunTimeData).
local function DiscoverTraitFields(Weapon)
    local Wanted = { type = "TraitType", slot = "Slot", level = "Level", goal = "UnlockGoal", progress = "UnlockProgress" }
    local Fields = {}
    for K, Name in pairs(Wanted) do Fields[K] = Name end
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
        local List = {}
        for _, Name in pairs(Wanted) do List[#List + 1] = Name end
        local Found = FindProps(Struct, List)
        for K, Name in pairs(Wanted) do
            if Found[Name] then Fields[K] = Found[Name].name end
        end
    end
    return Fields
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
            TraitFields = TraitFields or DiscoverTraitFields(Weapon)
            local F = TraitFields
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
                    local Type = tonumber(T[F.type])
                    local Goal = tonumber(T[F.goal]) or 0
                    local Text = (tonumber(T[F.slot]) == 2 and "alt-fire " or "") .. Core.NameOf(Class, Type)
                        .. " " .. tostring(T[F.level])
                    if Goal > 0 then
                        Text = Text .. string.format(" (locked, %s of %d kills)", tostring(T[F.progress]), Goal)
                    end
                    Parts[#Parts + 1] = Text
                end
            end)
            if not Ok then Parts[#Parts + 1] = "traits unreadable: " .. tostring(Problem) end
            local Known = Core.FindWeapon(Class)
            Out(Ar, string.format("%s, weapon level %s, owned by %s: %s", Known and Known.short or Class, Level,
                OwnerName, #Parts > 0 and table.concat(Parts, "; ") or "no traits"))
        end
    end
end

local function SelfTest(Ar)
    local Run = Load("srk_tests")
    local Passed, Failed = Run(Core, function(Message) Out(Ar, Message) end, nil)
    Out(Ar, string.format("self-test: %d passed, %d failed", Passed, Failed))
end

-- Commands and start-up -------------------------------------------------------------------------

local function Command(Name, Action)
    RegisterConsoleCommandHandler(Name, function(FullCommand, Parameters, Ar)
        local Ok, Err = pcall(Action, Ar)
        if not Ok then Out(Ar, Name .. " failed: " .. tostring(Err)) end
        return true
    end)
end

Command("srk_status", function(Ar) Status(Ar) end)
Command("srk_apply", function(Ar) Apply("srk_apply", Ar, true) end)
Command("srk_off", function(Ar) Apply("srk_off", Ar, false, {}) end)
Command("srk_weapons", function(Ar) Weapons(Ar) end)
Command("srk_selftest", function(Ar) SelfTest(Ar) end)

-- When the table appears (or appears again), apply once its rows are in.
local function ScheduleApply(Reason, Tries, Address)
    ExecuteWithDelay(500, function()
        ExecuteInGameThread(function()
            if Address and State.tableAddress == Address and State.applied then return end
            local Ok, Result = pcall(Apply, Reason, nil, false)
            if not Ok then
                Out(nil, "applying failed: " .. tostring(Result))
            elseif (Result == "no-table" or Result == "no-rows") and Tries > 1 then
                ScheduleApply(Reason, Tries - 1, Address)
            end
        end)
    end)
end

NotifyOnNewObject("/Script/Engine.DataTable", function(Object)
    local Name = NameOf(Object)
    if Name == TABLE_NAME then
        local Address = nil
        pcall(function() Address = Object:GetAddress() end)
        ScheduleApply("the trait table loaded", 20, Address)
    end
end)

Out(nil, "SpeedrunKit " .. Core.VERSION .. " loaded")
ExecuteInGameThread(function()
    local Ok, Result = pcall(Apply, "start-up", nil, true)
    if not Ok then
        Out(nil, "applying failed: " .. tostring(Result))
    elseif Result == "no-table" or Result == "no-rows" then
        ScheduleApply("start-up", 20, nil)
    end
end)
