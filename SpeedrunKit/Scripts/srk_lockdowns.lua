-- srk_lockdowns: forced lockdowns only, without any UE4SS call (RESEARCH.md, R25 to R33).
-- Which rooms lock every time and which only when their enemy draw brings a lockdown, by biome; the
-- rules setting random_lockdowns; and the value of the game's lockdown switch for each room.
-- The rooms come from the reverse-engineering session's room table (lockdown-rooms.tsv, 23 Dec 2026;
-- RE-134 to RE-147): its "by template" rooms are random, its "every first visit" and "every arena
-- start" rooms are forced.

local Lockdowns = {}

-- The rooms whose lockdown comes only from the room's enemy draw, by biome (Seeds.BIOMES' internal
-- names): 13 + 13 + 14 + 15. A room's name can be in more than one biome, with another class in each.
Lockdowns.RANDOM = {
    AlienForest = {
        "AF_Mainpath_01", "AF_Mainpath_02", "AF_Mainpath_03", "AF_Mainpath_04", "AF_Mainpath_05",
        "AF_Mainpath_06", "AF_Mainpath_07", "AF_Mainpath_11", "AF_Mainpath_13", "AF_Mainpath_15",
        "AF_Mainpath_16", "AF_Mainpath_17", "AF_Mainpath_18"
    },
    CrimsonDesert = {
        "CD_Asc_Large_02", "CD_Asc_Reward_02", "CD_Asc_Vast_01", "CD_Asc_Vast_02", "CD_Cave_Secondary_02",
        "CD_Cave_Small_01", "CD_Cave_Vast_01", "CD_GateLoop_High_01", "CD_GateLoop_High_03",
        "CD_GateLoop_Low_01", "CD_GateLoop_Low_02", "CD_In_Secondary_01", "CD_Sec_Asc_02"
    },
    IceComplex = {
        "CD_Asc_Connector_03", "CD_Asc_Large_01", "CD_Asc_Vast_01", "CD_Cave_Small_01", "CD_Cave_Small_02",
        "CD_Cave_Vast_01", "CD_GateLoop_Low_01", "CD_Sec_Asc_02", "IC_Asc_Large_02", "IC_Asc_Vast_02",
        "IC_Cave_Reward_02", "IC_Cave_Vast_01", "IC_EliteRoom_00", "IC_Mainpath_03"
    },
    Swamp = {
        "AF_MainpathLarge_00", "AF_MainpathLarge_01", "AF_Mainpath_01", "AF_Mainpath_03", "AF_Mainpath_06",
        "AF_Mainpath_11", "AF_Mainpath_13", "AF_Mainpath_16", "AF_Well_00", "SW_Large_00", "SW_Large_01",
        "SW_Large_02", "SW_Mainpath_08", "SW_Mainpath_14", "SW_Vista_00"
    },
}

-- The rooms that lock every time: the fixed rooms, Crimson Wastes' room whose four templates all lock,
-- Derelict Citadel's three tower rooms, and AF_Prologue_02, where the tutorial shotgun's materializer
-- locks the room (RE-143).
Lockdowns.FORCED = {
    AlienForest = {
        "AF_Flat_00", "AF_MainpathLarge_00", "AF_MainpathLarge_01", "AF_Prologue_02", "AF_Well_00"
    },
    Citadel = {
        "CI_CentralTower_Floor_01", "CI_Climb_End_01", "CI_Layered_End_00"
    },
    CrimsonDesert = {
        "CD_Asc_Large_01"
    },
}

-- The arenas, forced in whichever biome they are in: the wave tracker locks at every arena start.
Lockdowns.ARENAS = { "AF_Arena_00", "CD_Cave_Arena_01", "CI_Arena_04", "IC_Cave_Arena_01", "UR_Arena_00" }

-- The biomes where forced mode keeps no lockdown at all: every room of the table there gets the switch
-- at 1, its fixed rooms, the tutorial shotgun's room and its arena too. Overgrown Ruins, since its fixed
-- rooms' locks were not the same each time: in the runners' clips one movement went through the doors
-- while they were closing, and the same movement another time met the closed room's invisible wall
-- before the doors had moved (the user and the runners, 24 Dec 2026).
Lockdowns.OPEN_BIOMES = { AlienForest = true }

-- How long the switch waits before it goes back to 0 outside a forced room, so a random room just left
-- doesn't lock for an instant (RE-146).
Lockdowns.LATER_MS = 100

local function Has(List, Value)
    if type(List) ~= "table" then return false end
    for _, X in ipairs(List) do
        if X == Value then return true end
    end
    return false
end

-- "random", "forced", or nil (a room that never locks, or one not in the table), for a biome's
-- internal name and a room's name as GetRoomNameByIndex gives it.
function Lockdowns.Class(Biome, Room)
    if type(Room) ~= "string" then return nil end
    if Has(Lockdowns.ARENAS, Room) then return "forced" end
    if type(Biome) ~= "string" then return nil end
    if Has(Lockdowns.FORCED[Biome], Room) then return "forced" end
    if Has(Lockdowns.RANDOM[Biome], Room) then return "random" end
    return nil
end

-- The number of random rooms in a biome.
function Lockdowns.Count(Biome)
    local List = Lockdowns.RANDOM[Biome]
    return type(List) == "table" and #List or 0
end

-- The rules setting random_lockdowns: "all" (the game's own; left out or true) or "forced" (false),
-- and a warning for a value that is neither.
function Lockdowns.Mode(Value)
    if Value == nil or Value == true then return "all", nil end
    if Value == false then return "forced", nil end
    return "all", string.format("random_lockdowns must be true or false, not %s; the game's own lockdowns are kept", tostring(Value))
end

-- srk_lockdowns' word: "forced", "all" or "off" (back to the set's own); nil for anything else.
function Lockdowns.Word(Text)
    if type(Text) ~= "string" then return nil end
    local W = Text:lower()
    if W == "forced" or W == "all" or W == "off" then return W end
    return nil
end

-- Whether forced mode keeps a room of this class open in this biome: a random room anywhere, and every
-- room of the table in OPEN_BIOMES.
function Lockdowns.Opened(Biome, Class)
    if Class == "random" then return true end
    return Class ~= nil and type(Biome) == "string" and Lockdowns.OPEN_BIOMES[Biome] == true
end

-- The class as the overlay and srk_status show it in forced mode: "forced, open" for a forced room
-- that OPEN_BIOMES keeps open.
function Lockdowns.Label(Biome, Class)
    if Class == "forced" and Lockdowns.Opened(Biome, Class) then return "forced, open" end
    return Class
end

-- The game's lockdown switch on entering a room of this class in this biome, and whether it is
-- written at once: 1 at once in a room kept open (Opened); 0 at once in a forced room, so its lock is
-- never late; 0 a moment later elsewhere (RE-146). nil when the mode is not "forced": the switch is
-- left to the game.
function Lockdowns.Decide(Mode, Class, Biome)
    if Mode ~= "forced" then return nil, nil end
    if Lockdowns.Opened(Biome, Class) then return 1, true end
    if Class == "forced" then return 0, true end
    return 0, false
end

return Lockdowns
