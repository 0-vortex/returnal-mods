-- SpeedrunKit: weapon traits and alt-fires from your own rules file, on PC. UE4SS Lua mod, 0.1.0.
--
-- Every weapon rolls its alt-fire and traits once, when its pickup appears (RE-064). Each draw picks
-- from a short pool in the game's table GunTraitSpawnDataTable, weighted by each entry's Chance; a
-- Chance of 0 never rolls, and the table is read again at every roll (RE-064, RE-069, RE-074). This
-- mod rewrites those chances in memory from rules.lua (next to this Scripts folder), and sets the
-- game's own trait switches (RE-068) through HMQTweakableBlueprintLibrary (RE-061, RE-073). It writes
-- no files, saves or flags; the edit lasts until the game closes.
--
--   srk_status     what is in effect: rules file, switches, every weapon's pools as the game has them now
--   srk_apply      read rules.lua again and apply it
--   srk_off        the game's own chances and switches until srk_apply or a restart (rules.lua is kept)
--   srk_weapons    every weapon that exists right now (in your hand and on pickups) with its traits
--   srk_selftest   the tests of the rules logic
--
-- Status: built 23 Dec 2026, not tested in game. The names and calls below are read in the game's
-- code (RE-073) and UE4SS's docs, not seen working. The daily challenge builds its weapon from the
-- same table (RE-074): do not play it with these rules in effect.
-- Research: returnal-mods/SpeedrunKit/RESEARCH.md; returnal-save-editor research/reverse-engineering.

local TAG = "[SpeedrunKit]"
local TABLE_NAME = "GunTraitSpawnDataTable"
local TABLE_PATH = "/Game/Gameplay/PlayerWeapons/TraitData/GunTraitSpawnDataTable.GunTraitSpawnDataTable"
local WEAPON_CLASS = "BP_PlayerWeaponWithTraits_C"
local TWEAK_CDO = "/Script/Returnal.Default__HMQTweakableBlueprintLibrary"
local SHARED = "SpeedrunKit.Originals"
local RETRIES = 20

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

-- The names of the row's pools and of an entry's Type and Chance: RE-073's names, or the names the
-- game reports if they differ (a game update).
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

-- Entries of a live read that differ from the plan.
local function Differences(Live, Plan)
    local Differ = 0
    for Row, RowPlan in pairs(Plan) do
        for Pool, Chances in pairs(RowPlan) do
            local Entries = Live[Row] and Live[Row][Pool] or {}
            for i, Want in ipairs(Chances) do
                local Got = Entries[i] and Entries[i].chance
                if not Got or math.abs(Got - Want) > 1e-4 then Differ = Differ + 1 end
            end
        end
    end
    return Differ
end

-- Writes Plan[row][pool][i] into the table.
local function WritePlan(Table, Fields, Plan)
    local Written, Errors = 0, {}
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
                            end
                        end)
                        if not Okay then Errors[#Errors + 1] = tostring(RowName) .. " " .. Pool .. ": " .. tostring(Problem) end
                    end
                end
            end
        end)
    end)
    if not Ok then Errors[#Errors + 1] = tostring(Err) end
    return Written, Errors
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

-- Applying the rules ----------------------------------------------------------------------------

local State = {
    rules = nil, rulesError = nil, off = false, plan = nil, warnings = {}, switches = nil,
    tableAddress = nil, originals = nil, fields = nil,
}

-- Returns "applied", "rules-error", "no-table", "no-rows" or "read-error". Override, when given, is
-- used instead of rules.lua (srk_off passes an empty table: the game's own chances and switches).
-- Quiet keeps the "not loaded yet" messages out of the log while retrying.
local function Apply(Reason, Ar, ReloadRules, Override, Quiet)
    if Override then
        State.rules, State.rulesError, State.off = Override, nil, true
    elseif ReloadRules or State.rules == nil then
        local Rules, Err = LoadRules()
        if not Rules then
            State.rulesError = Err
            Out(Ar, Err .. "; nothing changed")
            return "rules-error"
        end
        State.rules, State.rulesError, State.off = Rules, nil, false
    end

    local Table = FindTable(true)
    if not Table then
        if not Quiet then Out(Ar, "the trait table is not loaded yet; the rules apply as soon as it loads") end
        return "no-table"
    end
    local Address = Table:GetAddress()
    local Fields = (State.tableAddress == Address and State.fields) or DiscoverFields(Table)
    local Originals = (State.tableAddress == Address and State.originals) or LoadOriginals(Address)
    local Warnings = {}
    if not Originals then
        local Pools, Problems = ReadPools(Table, Fields)
        if next(Pools) == nil then
            if not Quiet then Out(Ar, "the trait table has no rows yet" .. (Problems[1] and (": " .. Problems[1]) or "")) end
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
    local Written, Errors = WritePlan(Table, Fields, Plan)
    for _, E in ipairs(Errors) do Warnings[#Warnings + 1] = "writing the table: " .. E end
    -- Read the table again, from scratch, to see what the game now holds.
    local Live = ReadPools(Table, Fields)
    local Differ = Differences(Live, Plan)

    local Switches, SwitchWarnings = Core.Switches(State.rules)
    for _, W in ipairs(SwitchWarnings) do Warnings[#Warnings + 1] = W end
    local SwitchesOff = 0
    for _, Key in ipairs(SWITCH_ORDER) do
        local Spec, Want = SWITCHES[Key], Switches[Key]
        local Ok, Detail = SetSwitch(Spec, Want)
        local Got, ReadDetail = ReadSwitch(Spec)
        if not Ok or Got ~= Want then
            SwitchesOff = SwitchesOff + 1
            Warnings[#Warnings + 1] = string.format("switch %s: wanted %s, the game reports %s (set: %s; read: %s)",
                Key, tostring(Want), tostring(Got), tostring(Detail), tostring(ReadDetail))
        end
    end

    State.plan, State.warnings, State.switches = Plan, Warnings, Switches
    Out(Ar, string.format("rules %s (%s): %d chances written, %d differ when read back, %d of 3 switches not confirmed, %d warnings%s",
        State.off and "off" or "applied", Reason, Written, Differ, SwitchesOff, #Warnings,
        #Warnings > 0 and " (srk_status lists them)" or ""))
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
    for _, Key in ipairs(SWITCH_ORDER) do
        local Got, Detail = ReadSwitch(SWITCHES[Key])
        Out(Ar, string.format("  switch %s: rules say %s, the game reports %s %s", Key, tostring(Switches[Key]),
            tostring(Got), tostring(Detail)))
    end
    local Table = FindTable(false)
    if not Table then
        Out(Ar, "trait table: not loaded")
        return
    end
    local Fields = State.fields or DiscoverFields(Table)
    Out(Ar, string.format("trait table: %s; field names from %s", FullName(Table), Fields.source))
    local Live, Problems = ReadPools(Table, Fields)
    for _, W in ipairs(Core.WEAPONS) do
        local R = Live[W.row]
        if R then
            local Parts, RowChances = {}, {}
            for _, Pool in ipairs(Core.POOLS) do
                local Entries = R[Pool]
                if Entries then
                    local Chances = {}
                    for i, E in ipairs(Entries) do Chances[i] = E.chance or 0 end
                    RowChances[Pool] = Chances
                    Parts[#Parts + 1] = Core.POOL_KEYS[Pool] .. ": " .. PoolText(W.row, Pool, Entries, Chances)
                end
            end
            local Total = Core.Possible(RowChances)
            Out(Ar, string.format("%s (%s), %d possible traits | %s", Core.WeaponName(W.row), W.short, Total,
                table.concat(Parts, " | ")))
        else
            Out(Ar, Core.WeaponName(W.row) .. ": not in the table")
        end
    end
    if not State.plan then
        Out(Ar, "the rules have not been applied yet: type srk_apply")
    else
        local Differ = Differences(Live, State.plan)
        Out(Ar, Differ == 0 and "the live table matches the rules" or (Differ .. " entries differ from the rules: type srk_apply"))
    end
    for _, W in ipairs(State.warnings or {}) do Out(Ar, "warning: " .. W) end
    for _, P in ipairs(Problems) do Out(Ar, "problem: " .. P) end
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

local function SelfTest(Ar)
    local Run = Load("srk_tests")
    local Passed, Failed = Run(Core, function(Message) Out(Ar, Message) end, nil)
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

Command("srk_status", function(Ar) Status(Ar) end)
Command("srk_apply", function(Ar) Apply("srk_apply", Ar, true) end)
Command("srk_off", function(Ar) Apply("srk_off", Ar, false, {}) end)
Command("srk_weapons", function(Ar) Weapons(Ar) end)
Command("srk_selftest", function(Ar) SelfTest(Ar) end)

-- Whether the live table already holds the plan (then there is nothing to do).
local function LiveMatchesPlan(Table)
    if not State.plan or not State.fields then return false end
    local Live = ReadPools(Table, State.fields)
    return Differences(Live, State.plan) == 0
end

-- When the table appears (or appears again), apply once its rows are in. It is applied again even
-- at the same address, unless the live table already holds the plan.
local function ScheduleApply(Reason, Tries)
    ExecuteWithDelay(500, function()
        ExecuteInGameThread(function()
            local Table = FindTable(false)
            if Table and State.tableAddress == Table:GetAddress() and LiveMatchesPlan(Table) then return end
            local Ok, Result = pcall(Apply, Reason, nil, false, nil, true)
            if not Ok then
                Out(nil, "applying failed: " .. tostring(Result))
            elseif Result == "no-table" or Result == "no-rows" then
                if Tries > 1 then
                    ScheduleApply(Reason, Tries - 1)
                else
                    Out(nil, "gave up waiting for the trait table; type srk_apply once you are in game")
                end
            end
        end)
    end)
end

NotifyOnNewObject("/Script/Engine.DataTable", function(Object)
    if NameOf(Object) == TABLE_NAME then ScheduleApply("the trait table loaded", RETRIES) end
end)

Out(nil, "SpeedrunKit " .. Core.VERSION .. " loaded")
ExecuteInGameThread(function()
    local Ok, Result = pcall(Apply, "start-up", nil, true, nil, true)
    if not Ok then
        Out(nil, "applying failed: " .. tostring(Result))
    elseif Result == "no-table" or Result == "no-rows" then
        Out(nil, "the trait table is not loaded yet; the rules apply as soon as it loads")
        ScheduleApply("start-up", RETRIES)
    end
end)
