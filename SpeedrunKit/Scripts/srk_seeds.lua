-- srk_seeds: SpeedrunKit's fixed layouts, without any UE4SS call (DESIGN-0.2.0.md).
-- A rules set's seeds name one layout seed per biome. The layout table (srk_layouts.lua) says which
-- story-state folder holds each seed, and which seed every folder gets by default.

local Seeds = {}

Seeds.MAX_SEED = 4294967295 -- seeds are unsigned 32-bit; 0 means "no forced seed" to the game

-- Biomes 1 to 6, in run order: the in-game name, the generator (as the layout table and the load
-- status name it), the generator's class, the EBiome number and the internal name.
Seeds.BIOMES = {
    { name = "Overgrown Ruins",  generator = "AlienForest",      class = "BP_AngenLevelGen_AlienForest_C",      ebiome = 1, internal = "AlienForest" },
    { name = "Crimson Wastes",   generator = "CrimsonDesert_TE", class = "BP_AngenLevelGen_CrimsonDesert_TE_C", ebiome = 4, internal = "CrimsonDesert" },
    { name = "Derelict Citadel", generator = "Citadel",          class = "BP_AngenLevelGen_Citadel_C",          ebiome = 3, internal = "Citadel" },
    { name = "Echoing Ruins",    generator = "Swamp",            class = "BP_AngenLevelGen_Swamp_C",            ebiome = 2, internal = "Swamp" },
    { name = "Fractured Wastes", generator = "IceComplex",       class = "BP_AngenLevelGen_IceComplex_C",       ebiome = 7, internal = "IceComplex" },
    { name = "Abyssal Scar",     generator = "UnderwaterRuins",  class = "BP_AngenLevelGen_UnderwaterRuins_C",  ebiome = 5, internal = "UnderwaterRuins" },
}

-- Names are matched like srk_core's: case, spaces, "_", "-", "." and "'" don't count.
local function Key(Name)
    return (string.lower(tostring(Name)):gsub("[%s_%-%.']", ""))
end

local function SortedKeys(T)
    local Keys = {}
    for K in pairs(T) do Keys[#Keys + 1] = K end
    table.sort(Keys, function(A, B) return tostring(A) < tostring(B) end)
    return Keys
end

-- A seed list as written: its entries from 1 to its highest whole key, and the places of the holes among them.
-- A hole is a nil in the list, such as an undefined name, where ipairs would stop and drop the seeds after it
-- (the review, 25 Dec 2026). A value that is no table is a list of one.
local function Entries(V)
    if type(V) ~= "table" then return { V }, 1, {} end
    local N = 0
    for K in pairs(V) do
        if math.type(K) == "integer" and K > N then N = K end
    end
    local Holes = {}
    for i = 1, N do
        if V[i] == nil then Holes[#Holes + 1] = i end
    end
    return V, N, Holes
end

local function BiomeNames()
    local Names = {}
    for i, B in ipairs(Seeds.BIOMES) do Names[i] = B.name end
    return table.concat(Names, ", ")
end

-- The folders of one generator in the layout table, or nil.
local function Folders(Layouts, Generator)
    local G = type(Layouts) == "table" and type(Layouts.generators) == "table" and Layouts.generators[Generator] or nil
    return type(G) == "table" and G.folders or nil
end

-- A biome by its in-game name, internal name or generator; nil if none.
-- A biome given by number or name (MegaDebug's md_biome reads the same words): one of the six biomes by its number in a run (1 to 6), or by a name Seeds.FindBiome reads,
-- its biome config's BC_ name included; nil for anything else.
function Seeds.BiomeArg(Text)
    if type(Text) ~= "string" then return nil end
    local T = Text:gsub("^%s+", ""):gsub("%s+$", "")
    if T:match("^%d+$") then return Seeds.BIOMES[tonumber(T)] end
    return Seeds.FindBiome((T:gsub("^[Bb][Cc]_", "")))
end

-- seeds.enabled: false turns a set's fixed layouts off while its seeds stay in the file (the runners, 23 Dec 2026);
-- left out, they are on. Returns whether they are on, and a warning for a value that is not true or false.
function Seeds.Enabled(Raw)
    if type(Raw) ~= "table" then return false, nil end
    local Value = nil
    for K, V in pairs(Raw) do
        if type(K) == "string" and Key(K) == "enabled" then Value = V end
    end
    if Value == nil then return true, nil end
    if type(Value) == "boolean" then return Value, nil end
    return false, string.format("seeds.enabled must be true or false, not %s; the fixed layouts are off", tostring(Value))
end

function Seeds.FindBiome(Name)
    if type(Name) ~= "string" then return nil end
    local K = Key(Name)
    for _, B in ipairs(Seeds.BIOMES) do
        if K == Key(B.name) or K == Key(B.internal) or K == Key(B.generator) then return B end
    end
    return nil
end

-- A biome by its generator's class name, exactly; nil for every other class.
function Seeds.BiomeOfClass(ClassName)
    for _, B in ipairs(Seeds.BIOMES) do
        if B.class == ClassName then return B end
    end
    return nil
end

-- A biome by its EBiome number; nil for every other biome.
function Seeds.BiomeOfId(Id)
    local N = tonumber(Id)
    for _, B in ipairs(Seeds.BIOMES) do
        if B.ebiome == N then return B end
    end
    return nil
end

-- The story-state folder: one digit per flag of Order, 1 when Flags has it (RE-081). Names are
-- compared without regard to case, as the game compares them.
function Seeds.Folder(Order, Flags)
    local Lower = {}
    for Name in pairs(Flags) do Lower[string.lower(tostring(Name))] = true end
    local Digits = {}
    for i, Name in ipairs(Order) do Digits[i] = Lower[string.lower(Name)] and "1" or "0" end
    return table.concat(Digits)
end

-- Whether Hex, seeds as 8 hex digits each in ascending order, holds Seed.
function Seeds.Contains(Hex, Seed)
    if type(Hex) ~= "string" or math.type(Seed) ~= "integer" then return false end
    local Low, High = 1, #Hex // 8
    while Low <= High do
        local Mid = (Low + High) // 2
        local Value = tonumber(string.sub(Hex, Mid * 8 - 7, Mid * 8), 16)
        if Value == Seed then return true end
        if Value < Seed then Low = Mid + 1 else High = Mid - 1 end
    end
    return false
end

-- The folders of Generator that hold Seed, sorted.
function Seeds.FoldersOf(Layouts, Generator, Seed)
    local Out = {}
    local F = Folders(Layouts, Generator)
    if not F then return Out end
    for _, Folder in ipairs(SortedKeys(F)) do
        if Seeds.Contains(F[Folder].seeds, Seed) then Out[#Out + 1] = Folder end
    end
    return Out
end

-- A rules set's seeds, checked against the layout table:
-- { set = { [generator] = { [folder] = seed } }, others = "default" | "random",
--   drawn = { [generator] = { [folder] = number of seeds the seed was drawn from } } }, and the warnings.
-- A biome takes one seed or a list. Each seed belongs to the story states whose folder holds it; when a
-- list gives one story state several seeds, one of them is drawn at random, with Random(n) (1 to n;
-- math.random unless given), so each rules load draws again (the runners, 24 Dec 2026).
-- No seeds gives nil: the rules set fixes no layout.
function Seeds.Normalize(Raw, Layouts, Random)
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    if Raw == nil then return nil, Warnings end
    if type(Raw) ~= "table" then
        Warn("seeds must be a table, not %s; no layout is fixed", type(Raw))
        return nil, Warnings
    end
    local Norm = { set = {}, others = "default", drawn = {} }
    local Candidates = {} -- [generator] = { [folder] = { seed, ... } in the list's order }
    for _, K in ipairs(SortedKeys(Raw)) do
        local V = Raw[K]
        if type(K) == "string" and Key(K) == "enabled" then
            -- the switch: Seeds.Enabled reads it
        elseif type(K) == "string" and Key(K) == "others" then
            if type(V) == "string" and (Key(V) == "default" or Key(V) == "random") then
                Norm.others = Key(V)
            else
                Warn("seeds.others must be \"default\" or \"random\", not %s; \"default\" is used", tostring(V))
            end
        else
            local B = Seeds.FindBiome(K)
            if not B then
                Warn("seeds: %q is not a biome (biomes: %s); ignored", tostring(K), BiomeNames())
            elseif select(2, Entries(V)) == 0 then
                Warn("seeds[%q] must be a seed or a list of seeds; ignored", B.name)
            else
                local List, Count, Holes = Entries(V)
                local Set = Candidates[B.generator] or {}
                Candidates[B.generator] = Set
                for _, At in ipairs(Holes) do
                    Warn("seeds[%q]: entry %d is empty (an undefined name?); ignored", B.name, At)
                end
                for i = 1, Count do
                    local Seed = List[i]
                    if Seed == nil then
                        -- a hole, warned above
                    elseif math.type(Seed) ~= "integer" then
                        Warn("seeds[%q]: %s is not a whole number; ignored", B.name, tostring(Seed))
                    elseif Seed < 1 or Seed > Seeds.MAX_SEED then
                        Warn("seeds[%q]: %d is not between 1 and %d; ignored", B.name, Seed, Seeds.MAX_SEED)
                    else
                        local In = Seeds.FoldersOf(Layouts, B.generator, Seed)
                        if #In == 0 then
                            local Elsewhere = nil
                            for _, Other in ipairs(Seeds.BIOMES) do
                                if Other ~= B and #Seeds.FoldersOf(Layouts, Other.generator, Seed) > 0 then Elsewhere = Other.name end
                            end
                            Warn("seeds[%q]: %d is not a layout of %s%s; ignored", B.name, Seed, B.name,
                                Elsewhere and (" (it is one of " .. Elsewhere .. ")") or "")
                        end
                        for _, Folder in ipairs(In) do
                            local Pool = Set[Folder] or {}
                            Set[Folder] = Pool
                            local Again = false
                            for _, Had in ipairs(Pool) do Again = Again or Had == Seed end
                            if Again then
                                Warn("seeds[%q]: %d is given twice; it counts once", B.name, Seed)
                            else
                                Pool[#Pool + 1] = Seed
                            end
                        end
                    end
                end
            end
        end
    end
    Random = Random or math.random
    for _, Generator in ipairs(SortedKeys(Candidates)) do
        for _, Folder in ipairs(SortedKeys(Candidates[Generator])) do
            local Pool = Candidates[Generator][Folder]
            local Index = 1
            if #Pool > 1 then
                local Ok, Drawn = pcall(Random, #Pool)
                if Ok and math.type(Drawn) == "integer" and Drawn >= 1 and Drawn <= #Pool then Index = Drawn end
                Norm.drawn[Generator] = Norm.drawn[Generator] or {}
                Norm.drawn[Generator][Folder] = #Pool
            end
            Norm.set[Generator] = Norm.set[Generator] or {}
            Norm.set[Generator][Folder] = Pool[Index]
        end
    end
    return Norm, Warnings
end

-- How many seeds the seed of Generator's Folder was drawn from, or nil when the set gave it one.
function Seeds.Drawn(Norm, Generator, Folder)
    local D = type(Norm) == "table" and Norm.drawn and Norm.drawn[Generator] or nil
    return D and D[Folder] or nil
end

-- The seed for a load of Generator in Folder, and where it comes from:
-- "set", "default", "random", "unknown folder" (not in the table), or "off" (no seeds).
-- Story states with a name of their own (the user, 23 Dec 2026). A new save's first play of Overgrown
-- Ruins is the tutorial; runners leave it by restarting the cycle at the first brute, and the cycle
-- after it (FirstPlay and ChaserIntro set) is the run's first real map.
Seeds.STATE_NAMES = {
    AlienForest = { ["000000000000"] = "the tutorial", ["100100000000"] = "after the tutorial" },
}

function Seeds.StateName(Generator, Folder)
    local Names = Seeds.STATE_NAMES[Generator]
    return Names and Names[Folder] or nil
end

-- Overgrown Ruins' story flags in the layout table's order (the self-test checks they match), so the
-- run timer can tell the tutorial without loading the table.
Seeds.FOREST_ORDER = { "FirstPlay", "BladeIntro", "ActComplete02", "ChaserIntro", "FirstTimeSecondPlay", "AltFireIntroduced",
    "SeenMaterializer", "MistIntroduced", "ParasiteIntro", "MistGatePassed", "CitadelGateVO", "HouseKeyFound" }

-- "the tutorial" or "after the tutorial" from the profile's story flags ({ [name] = true }), else nil.
function Seeds.Stage(Flags)
    if type(Flags) ~= "table" then return nil end
    return Seeds.StateName("AlienForest", Seeds.Folder(Seeds.FOREST_ORDER, Flags))
end

function Seeds.Pick(Norm, Layouts, Generator, Folder)
    if Norm == nil then return nil, "off" end
    local F = Folders(Layouts, Generator)
    local Entry = F and F[Folder] or nil
    if not Entry then return nil, "unknown folder" end
    local Set = Norm.set[Generator]
    if Set and Set[Folder] then return Set[Folder], "set" end
    if Norm.others == "default" then return Entry.default, "default" end
    return nil, "random"
end

-- The Tower (0.9.0) --------------------------------------------------------------------------------
-- Each Tower section is a biome load of its own, drawn at its elevator (RE-P042). Phase 1 has a
-- generator of its own in TimelessTower (13); phases 2 and 3 have theirs in TimelessTower_Open (14), and
-- phase 3's serves every phase from 3 on. The table srk_tower_layouts.lua has srk_layouts.lua's shape:
-- each generator's folder flags (RE-P043) and each folder's seeds. Names: the log's and the overlay's.
Seeds.TOWER = {
    { name = "Tower phase 1",  generator = "TimelessTower_Phase1", class = "BP_AngenLevelGen_TimelessTower_Phase1_C", ebiome = 13 },
    { name = "Tower phase 2",  generator = "TimelessTower_Phase2", class = "BP_AngenLevelGen_TimelessTower_Phase2_C", ebiome = 14 },
    { name = "Tower phase 3+", generator = "TimelessTower_Phase3", class = "BP_AngenLevelGen_TimelessTower_Phase3_C", ebiome = 14 },
}

-- tower.layouts' lists in climb order, and the generator whose layouts each one takes: later is for
-- every phase from 4 on.
Seeds.TOWER_LISTS = {
    { key = "phase1", generator = "TimelessTower_Phase1" },
    { key = "phase2", generator = "TimelessTower_Phase2" },
    { key = "phase3", generator = "TimelessTower_Phase3" },
    { key = "later",  generator = "TimelessTower_Phase3" },
}

-- A Tower generator by its class name, exactly, or by its generator name; nil for every other.
function Seeds.TowerOfClass(ClassName)
    for _, T in ipairs(Seeds.TOWER) do
        if T.class == ClassName then return T end
    end
    return nil
end

function Seeds.TowerOfGenerator(Generator)
    for _, T in ipairs(Seeds.TOWER) do
        if T.generator == Generator then return T end
    end
    return nil
end

-- A Tower section's phase and list, from its generator, the phase of the section before it (Last; nil
-- when there was none since the Tower was entered or SpeedrunKit started) and the game's TTPhaseCount
-- (Counter, 0 for phase 1; nil if unread). Phase 1's and phase 2's generators say their phase. Phase 3's
-- generator serves every phase from 3 on: after phase 2 it is phase 3, after phase N (3 or more) phase
-- N + 1. With no phase before it, the game's counter tells, raised before the generator is made (RE-P044),
-- when it fits phase 3's generator (2 or more); else it is a phase from 4 on, returned as nil. Returns the
-- phase (or nil) and the key of the list in tower.layouts.
function Seeds.TowerSection(Last, Generator, Counter)
    if Generator == "TimelessTower_Phase1" then return 1, "phase1" end
    if Generator == "TimelessTower_Phase2" then return 2, "phase2" end
    local Phase = nil
    if math.type(Last) == "integer" and Last >= 2 then
        Phase = Last + 1
    elseif math.type(Counter) == "integer" and Counter >= 2 then
        Phase = Counter + 1
    end
    return Phase, Phase == 3 and "phase3" or "later"
end

-- A set's tower.layouts, checked against the Tower's layout table:
-- { on = true or false, lists = { [list key] = { [folder] = { seed, ... } in the set's order } } }, and the
-- warnings. Each list takes one seed or a list of seeds; a seed goes to the folders of its phase's
-- generator that hold it, so one list can name seeds for both folders and the profile's flags pick
-- among them at each section. enabled = false keeps the seeds in the file and leaves the Tower's layouts
-- to the game, as seeds.enabled does. No layouts gives nil.
function Seeds.TowerNormalize(Raw, Layouts)
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    if Raw == nil then return nil, Warnings end
    if type(Raw) ~= "table" then
        Warn("tower.layouts must be a table, not %s; the Tower's layouts are left to the game", type(Raw))
        return nil, Warnings
    end
    local Norm = { on = true, lists = {} }
    local Keys = { "enabled" }
    for i, L in ipairs(Seeds.TOWER_LISTS) do Keys[i + 1] = L.key end
    local Seen = {}
    for _, K in ipairs(SortedKeys(Raw)) do
        local V = Raw[K]
        local List = nil
        for _, L in ipairs(Seeds.TOWER_LISTS) do
            if type(K) == "string" and Key(K) == L.key then List = L end
        end
        if type(K) == "string" and Key(K) == "enabled" then
            if type(V) == "boolean" then
                Norm.on = V
            else
                Norm.on = false
                Warn("tower.layouts.enabled must be true or false, not %s; the Tower's layouts are left to the game", tostring(V))
            end
        elseif not List then
            Warn("tower.layouts: unknown key %q (keys: %s); ignored", tostring(K), table.concat(Keys, ", "))
        elseif Seen[List.key] then
            Warn("tower.layouts: %s is given twice; one of them is used", List.key)
        elseif select(2, Entries(V)) == 0 then
            Seen[List.key] = true
            Warn("tower.layouts.%s must be a seed or a list of seeds; ignored", List.key)
        else
            Seen[List.key] = true
            local Pools = Norm.lists[List.key] or {}
            Norm.lists[List.key] = Pools
            local Entered, Count, Holes = Entries(V)
            for _, At in ipairs(Holes) do
                Warn("tower.layouts.%s: entry %d is empty (an undefined name?); ignored", List.key, At)
            end
            for i = 1, Count do
                local Seed = Entered[i]
                if Seed == nil then
                    -- a hole, warned above
                elseif math.type(Seed) ~= "integer" then
                    Warn("tower.layouts.%s: %s is not a whole number; ignored", List.key, tostring(Seed))
                elseif Seed < 1 or Seed > Seeds.MAX_SEED then
                    Warn("tower.layouts.%s: %d is not between 1 and %d; ignored", List.key, Seed, Seeds.MAX_SEED)
                else
                    local In = Seeds.FoldersOf(Layouts, List.generator, Seed)
                    if #In == 0 then
                        local Elsewhere = nil
                        for _, T in ipairs(Seeds.TOWER) do
                            if T.generator ~= List.generator and #Seeds.FoldersOf(Layouts, T.generator, Seed) > 0 then Elsewhere = T.name end
                        end
                        Warn("tower.layouts.%s: %d is not a layout of %s%s; ignored", List.key, Seed,
                            Seeds.TowerOfGenerator(List.generator).name, Elsewhere and (" (it is one of " .. Elsewhere .. ")") or "")
                    end
                    for _, Folder in ipairs(In) do
                        local Pool = Pools[Folder] or {}
                        Pools[Folder] = Pool
                        local Again = false
                        for _, Had in ipairs(Pool) do Again = Again or Had == Seed end
                        if Again then
                            Warn("tower.layouts.%s: %d is given twice; it counts once", List.key, Seed)
                        else
                            Pool[#Pool + 1] = Seed
                        end
                    end
                end
            end
        end
    end
    return Norm, Warnings
end

-- A seed of Pool (a list of seeds), drawn with Random(n) (1 to n; math.random unless given). With Bag, a
-- table kept from one draw to the next, each seed of Pool comes once before any comes again, so a long
-- list gives that many different layouts in a row. Avoid, the seed of the section before, is passed over
-- while there is another to draw; when it is the last of its round, the next round starts at once with
-- it still in. nil for an empty or missing Pool.
function Seeds.TowerDraw(Pool, Bag, Random, Avoid)
    if type(Pool) ~= "table" or #Pool == 0 then return nil end
    local Left = Pool
    if type(Bag) == "table" then
        if #Bag == 0 then
            for i, Seed in ipairs(Pool) do Bag[i] = Seed end
        end
        Left = Bag
    end
    local function Choices()
        local Out = {}
        for i, Seed in ipairs(Left) do
            if Seed ~= Avoid then Out[#Out + 1] = i end
        end
        return Out
    end
    local Places = Choices()
    if #Places == 0 and Left == Bag and #Pool > 1 then
        local In = {}
        for _, Seed in ipairs(Bag) do In[Seed] = true end
        for _, Seed in ipairs(Pool) do
            if not In[Seed] then Bag[#Bag + 1] = Seed end
        end
        Places = Choices()
    end
    if #Places == 0 then
        for i = 1, #Left do Places[i] = i end
    end
    local Pick = 1
    if #Places > 1 then
        local Ok, Drawn = pcall(Random or math.random, #Places)
        if Ok and math.type(Drawn) == "integer" and Drawn >= 1 and Drawn <= #Places then Pick = Drawn end
    end
    local Index = Places[Pick]
    local Seed = Left[Index]
    if Left == Bag then table.remove(Bag, Index) end
    return Seed
end

-- Room versions (0.10.0) ---------------------------------------------------------------------------------
-- A room whose version the game draws with rand() as the room first loads (RE-082), so no seed or layout fixes
-- it. A set can name the versions it may load: just before the room's pick the other versions get weight 0 on
-- the room's own copy of its selector, and just after they get their weights back (RE-P063). Here alone are the
-- names the log, srk_status and the Settings page use: the room, and its types, each a group of versions with
-- the same route in the speedrunners' words, so their names can change here alone.
Seeds.ROOMS = {
    { room = "SW_Boss_Tower_05", name = "Echoing Ruins' boss tower", selector = "SW_Boss_Tower_05_Selector_C",
        prefix = "SW_Boss_Tower_05_Path_", versions = { "A", "B", "C", "D", "E", "F", "G", "H", "I" },
        -- By the tower's bottom; its top doesn't matter for speed (the speedrunners, 25 Dec 2026). B, D and I are
        -- never drawn. C, E, F and H seen in game (RE-P062).
        types = {
            { name = "fastest", versions = { "E", "H" } },       -- two ledge hooks: the runners' optimal route
            { name = "parasite skip", versions = { "C", "F" } }, -- the floating hook over the parasite harvester
            { name = "teleporter", versions = { "A", "G" } },    -- the mist elevator
        } },
}

-- A room's type by its name, the way the rules spell keys; nil for another.
function Seeds.RoomType(Room, Given)
    if type(Given) ~= "string" then return nil end
    local K = Key(Given)
    for _, T in ipairs(Room.types or {}) do
        if Key(T.name) == K then return T end
    end
    return nil
end

-- What a list of versions is called: its type's name when it is exactly a type's versions, else the letters.
function Seeds.RoomLabel(Room, Versions)
    local Text = table.concat(Versions or {}, " or ")
    for _, T in ipairs(Room.types or {}) do
        if table.concat(T.versions, " or ") == Text then return T.name .. " (" .. Text .. ")" end
    end
    return Text
end

-- A room by its level name or its name here, the way the rules spell keys; nil for another.
function Seeds.FindRoom(Given)
    if type(Given) ~= "string" then return nil end
    local K = Key(Given)
    for _, R in ipairs(Seeds.ROOMS) do
        if Key(R.room) == K or Key(R.name) == K then return R end
    end
    return nil
end

-- A room by its selector's class name, exactly; nil for every other selector.
function Seeds.RoomOfSelector(ClassName)
    for _, R in ipairs(Seeds.ROOMS) do
        if R.selector == ClassName then return R end
    end
    return nil
end

-- A set's rooms: { on = true or false, rooms = { [room] = { versions, in the room's order } } }, and the warnings.
-- A room takes a type's name or a version letter, or a list of them; false is the game's own.
-- enabled = false keeps them in the file and leaves every room to the game. No rooms gives nil.
function Seeds.RoomsNormalize(Raw)
    local Warnings = {}
    local function Warn(Format, ...) Warnings[#Warnings + 1] = string.format(Format, ...) end
    if Raw == nil then return nil, Warnings end
    if type(Raw) ~= "table" then
        Warn("rooms must be a table, not %s; every room is left to the game", type(Raw))
        return nil, Warnings
    end
    local Norm = { on = true, rooms = {} }
    local Names = {}
    for i, R in ipairs(Seeds.ROOMS) do Names[i] = R.room .. " (" .. R.name .. ")" end
    for _, K in ipairs(SortedKeys(Raw)) do
        local V = Raw[K]
        local R = Seeds.FindRoom(K)
        if type(K) == "string" and Key(K) == "enabled" then
            if type(V) == "boolean" then
                Norm.on = V
            else
                Norm.on = false
                Warn("rooms.enabled must be true or false, not %s; every room is left to the game", tostring(V))
            end
        elseif not R then
            Warn("rooms: %q is not a room SpeedrunKit knows (rooms: %s); ignored", tostring(K), table.concat(Names, ", "))
        elseif Norm.rooms[R.room] then
            Warn("rooms: %s is given twice; one of them is used", R.room)
        elseif V == true then
            local Types = {}
            for i, T in ipairs(R.types or {}) do Types[i] = T.name end
            Warn("rooms.%s = true: name one of its types (%s) or versions; the game's own", R.room, table.concat(Types, ", "))
        elseif V ~= false then
            local Want = {}
            local Types = {}
            for i, T in ipairs(R.types or {}) do Types[i] = T.name end
            local List, Count, Holes = Entries(V)
            for _, At in ipairs(Holes) do
                Warn("rooms.%s: entry %d is empty (an undefined name?); ignored", R.room, At)
            end
            for i = 1, Count do
                local L = List[i]
                local T = Seeds.RoomType(R, L)
                local Letter = type(L) == "string" and L:upper() or nil
                local Known = false
                for _, X in ipairs(R.versions) do Known = Known or X == Letter end
                if L == nil then
                    -- a hole, warned above
                elseif T then
                    for _, X in ipairs(T.versions) do Want[X] = true end
                elseif not Known then
                    Warn("rooms.%s: %s is neither one of its types (%s) nor one of its versions (%s); ignored", R.room,
                        tostring(L), table.concat(Types, ", "), table.concat(R.versions, ", "))
                else
                    Want[Letter] = true
                end
            end
            local Versions = {}
            for _, X in ipairs(R.versions) do
                if Want[X] then Versions[#Versions + 1] = X end
            end
            if #Versions == 0 then
                Warn("rooms.%s names none of its versions; the game's own", R.room)
            else
                Norm.rooms[R.room] = Versions
            end
        end
    end
    return Norm, Warnings
end

-- Which of a room's dressings get weight 0 so that its pick can only be one of Versions. Dressings is a list of
-- { name = its LevelName, weight = its OccurrenceWeight }; a dressing gets int(weight x 100) tickets (RE-P063).
-- Returns the places to zero, or nil and why when none of Versions has a ticket there: the room is never left
-- with no version at all.
function Seeds.RoomZeros(Room, Dressings, Versions)
    local Want = {}
    for _, X in ipairs(Versions or {}) do Want[Room.prefix .. X] = true end
    local Kept, Zero = 0, {}
    for i, D in ipairs(Dressings or {}) do
        local Tickets = math.floor((tonumber(D.weight) or 0) * 100 + 1e-6)
        if Want[D.name] then
            if Tickets >= 1 then Kept = Kept + 1 end
        elseif Tickets >= 1 then
            Zero[#Zero + 1] = i
        end
    end
    if Kept == 0 then return nil, "none of " .. table.concat(Versions or {}, ", ") .. " can be drawn there" end
    return Zero
end

-- The layout cache's last load status (what LayoutCheck's biome_cache prints), such as
-- "CrimsonDesert_TE_C/000/xx0/2513707001" or "Citadel_C/0/1139245447":
-- { generator, folder, variant, seed }, { error = Text } for a failed load, or nil.
function Seeds.ParseStatus(Text)
    if type(Text) ~= "string" or Text == "" then return nil end
    if Text:find("^Error") then return { error = Text } end
    local Body = Text:match("([^%s:]+)$") or Text
    local Parts = {}
    for Part in Body:gmatch("[^/]+") do Parts[#Parts + 1] = Part end
    if #Parts < 3 or #Parts > 4 then return nil end
    local Generator = Parts[1]:gsub("^Default__BP_AngenLevelGen_", ""):match("^(.-)_C$")
    local Seed = math.tointeger(tonumber(Parts[#Parts]))
    if not Generator or not Seed then return nil end
    return { generator = Generator, folder = Parts[2], variant = #Parts == 4 and Parts[3] or "", seed = Seed }
end

-- The outcome of a layout load the mod decided. F is { biome, folder, seed, source } from the
-- generator's construction, Before the layout cache's status then, Status the status now, and Now
-- the biome manager now: { biome = EBiome, state = EBiomeState }.
-- nil while the load is under way; else { line = the log line, count = "forced" | "default" |
-- "random" | "different" | "problems" }. A load is over when the status became a new layout or an
-- error, or when its biome is Running (2, RE-079): a load of the same layout as the last one leaves
-- the status as it was, and a status in between, such as "Loading Generator" (seen in game on
-- 23 Dec), is neither.
function Seeds.Outcome(F, Status, Before, Now)
    local P = Seeds.ParseStatus(Status)
    local Changed = P ~= nil and Status ~= Before
    local Running = type(Now) == "table" and Now.biome == F.biome.ebiome and Now.state == 2
    if not Changed and not Running then return nil end
    if P and P.error then
        return { count = "problems", line = string.format(
            "layout %s: THE LOAD FAILED (%s). The loading screen will not finish: quit the game. %s",
            F.biome.name, P.error, F.seed and "Your profile is unchanged, since the fallback was off." or "This load was the game's own.") }
    end
    if not P then
        return { count = "problems", line = string.format("layout %s: the load status could not be read: %s", F.biome.name, tostring(Status)) }
    end
    if P.generator ~= F.biome.generator then return nil end -- not this load's status
    local Where = P.folder .. (P.variant ~= "" and ("/" .. P.variant) or "") .. "/" .. tostring(P.seed)
    local How, Count
    if F.seed and P.seed ~= F.seed then
        How = "different from the forced seed " .. tostring(F.seed) .. ": a resumed cycle keeps its own layout, or the seed was not applied"
        Count = "different"
    elseif F.seed then
        Count = F.source == "set" and "forced" or "default"
        How = Count
    else
        How = F.source == "unknown folder" and "random: this story state is not in the layout table" or "random"
        Count = "random"
    end
    if not Changed then How = How .. ", the same layout as the last load" end
    local Note = P.folder ~= F.folder and (" WARNING: SpeedrunKit expected the story state " .. F.folder) or ""
    return { count = Count, line = string.format("layout %s: %s (%s)%s", F.biome.name, Where, How, Note) }
end

return Seeds
