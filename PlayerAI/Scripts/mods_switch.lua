-- Switches our mods off in Mods/mods.txt and sets them in Mods/mods-settings.lua.
-- Copy this file unchanged into a mod's Scripts folder; change it only here (common/mods_switch.lua).
-- tools/check_mods_switch.py compares the copies.
--
-- The check line (GATE), the first statement of a mod's main.lua:
--   do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end
--
-- How UE4SS 4.0.0 reads mods.txt (start_mods), which State matches:
--   * A UTF-8 byte-order mark is allowed.
--   * A line containing ; anywhere is skipped, and so is a line of 4 characters or fewer (counted before spaces
--     are removed, after a trailing \r is dropped).
--   * Spaces are removed. The name is the text before the first ":", and the value the text after the last ":".
--   * On means the value begins with 1. A mod is started if any of its lines is on.
-- A mod with enabled.txt is started whatever mods.txt says, so the mod reads mods.txt itself (Off).
-- No UE4SS call here, and nothing is written.

local Switch = {}

-- The mod folder, the mod's name, the Mods folder and the path separator, from a script's path
-- (".../Mods/<Mod>/Scripts/<file>", with or without "@" before it). All nil for anything else.
function Switch.FolderOf(Source)
    if type(Source) ~= "string" then return nil, nil, nil, nil end
    local ModFolder = Source:gsub("^@", ""):match("^(.*)[/\\][Ss]cripts[/\\][^/\\]+$")
    if not ModFolder then return nil, nil, nil, nil end
    local ModsFolder, ModName = ModFolder:match("^(.*)[/\\]([^/\\]+)$")
    if not ModsFolder then return nil, nil, nil, nil end
    local Sep = Source:find("\\", 1, true) and "\\" or "/"
    return ModFolder, ModName, ModsFolder, Sep
end

-- true when a line of mods.txt switches Name on, false when lines name it and none is on, nil when none names it.
function Switch.State(Text, Name)
    if type(Text) ~= "string" then return nil end
    local State = nil
    for Raw in (Text:gsub("^\239\187\191", "") .. "\n"):gmatch("([^\n]*)\n") do
        local Line = Raw:gsub("\r$", "")
        if not Line:find(";", 1, true) and #Line > 4 then
            Line = Line:gsub(" ", "")
            if Line:match("^([^:]*):") == Name then
                if Line:match(":([^:]*)$"):sub(1, 1) == "1" then return true end
                State = false
            end
        end
    end
    return State
end

local function Read(Path)
    local File = io.open(Path, "rb")
    if not File then return nil end
    local Text = File:read("a")
    File:close()
    return Text
end

-- The calling mod's name, Mods folder and separator: from the caller's path, or else from package.path.
local function Find(Source)
    local _, Name, ModsFolder, Sep = Switch.FolderOf(Source)
    if Name then return Name, ModsFolder, Sep end
    for Entry in package.path:gmatch("[^;]+") do
        if Entry:find("[Ss]cripts[/\\]%?%.lua$") then
            _, Name, ModsFolder, Sep = Switch.FolderOf(Entry)
            return Name, ModsFolder, Sep
        end
    end
    return nil
end

-- true, after printing one line, when mods.txt switches the calling mod off.
function Switch.Off()
    local Info = debug.getinfo(2, "S")
    local Name, ModsFolder, Sep = Find(Info and Info.source)
    if not Name then return false end
    if Switch.State(Read(ModsFolder .. Sep .. "mods.txt"), Name) ~= false then return false end
    print("[" .. Name .. "] off in mods.txt: nothing registered\n")
    return true
end

-- The table a mods-settings.lua holds (the one it returns, or else its globals), or nil and the error.
-- It runs with an empty environment, so it can't reach the game, the file system or any library (string methods on
-- literals and loops still run). A leading UTF-8 byte-order mark is dropped, since load would not skip it.
function Switch.Parse(Text)
    Text = Text:gsub("^\239\187\191", "")
    local Env = {}
    local Chunk, LoadError = load(Text, "=mods-settings.lua", "t", Env)
    if not Chunk then return nil, LoadError end
    local Ok, Result = pcall(Chunk)
    if not Ok then return nil, Result end
    if type(Result) == "table" then return Result end
    return Env
end

local function Copy(Value)
    if type(Value) ~= "table" then return Value end
    local Out = {}
    for Key, Item in pairs(Value) do Out[Key] = Copy(Item) end
    return Out
end

-- Whether a table's keys are exactly 1..n, with n over 0.
local function IsList(Table)
    local Count = 0
    for _ in pairs(Table) do Count = Count + 1 end
    for Index = 1, Count do
        if Table[Index] == nil then return false end
    end
    return Count > 0
end

-- A new value: Section over Shipped. Tables with named keys merge key by key; anything else replaces.
function Switch.Merge(Shipped, Section)
    if Section == nil then return Copy(Shipped) end
    if type(Section) ~= "table" or type(Shipped) ~= "table" or IsList(Section) then return Copy(Section) end
    local Out = Copy(Shipped)
    for Key, Value in pairs(Section) do Out[Key] = Switch.Merge(Out[Key], Value) end
    return Out
end

-- A mod's Section of mods-settings.lua over its Shipped settings, and a list of warnings. A section that can't be
-- used gives a copy of Shipped and one warning.
function Switch.Apply(Shipped, Section, Name)
    if Section == nil then return Copy(Shipped), {} end
    local Where = "mods-settings.lua: " .. Name
    if type(Section) ~= "table" then return Copy(Shipped), { Where .. " must be a table" } end
    if IsList(Section) and type(Shipped) == "table" and next(Shipped) ~= nil and not IsList(Shipped) then
        return Copy(Shipped), { Where .. " is a list, but its settings have names, so it is ignored" }
    end
    local Ok, Result = pcall(Switch.Merge, Shipped, Section)
    if not Ok then return Copy(Shipped), { Where .. ": " .. tostring(Result) } end
    return Result, {}
end

-- The calling mod's settings in effect (its section of mods-settings.lua over Shipped), a list of warnings,
-- and the section (nil when none is in effect). A load error that already starts with "mods-settings.lua" is the
-- warning as it is; any other gets "mods-settings.lua: " before it.
function Switch.Settings(Shipped)
    local Info = debug.getinfo(2, "S")
    local Name, ModsFolder, Sep = Find(Info and Info.source)
    local Text = Name and Read(ModsFolder .. Sep .. "mods-settings.lua")
    if not Text then return Switch.Merge(Shipped, nil), {}, nil end
    local All, Err = Switch.Parse(Text)
    if not All then
        local Warning = tostring(Err)
        if not Warning:find("^mods%-settings%.lua") then Warning = "mods-settings.lua: " .. Warning end
        return Switch.Merge(Shipped, nil), { Warning }, nil
    end
    local Section = All[Name]
    local Settings, Warnings = Switch.Apply(Shipped, Section, Name)
    if #Warnings > 0 then Section = nil end
    return Settings, Warnings, Section
end

return Switch
