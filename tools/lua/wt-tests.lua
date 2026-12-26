-- WalkTo in a simulated game (compose.yaml: docker compose run --rm wt-tests). The real
-- WalkTo/Scripts/main.lua runs on tools/lua/fake/ue4ss.lua's stand-in for UE4SS, with a player controller,
-- a player character and the game's cinematic AI controller made here as RE-274 reads them: a move before
-- SetPlayerController crashes the game, outside cinematic mode she gets no speed, the engine holds the
-- stick by a flag of its own, and her legs go by a gait that the game takes from the stick. It checks the calls a walk makes, that every way out of a walk undoes what the
-- walk changed, that a refused walk changes nothing, that nothing is asked of an object that is gone, and
-- the commands' words. How the game itself answers the calls is seen only in game. Exits 1 if any check fails.

package.path = "/repo/tools/lua/fake/?.lua;/repo/WalkTo/Scripts/?.lua;" .. package.path
local Fake = require("ue4ss")

local Passed, Failed = 0, 0
local function Check(Name, Ok, Detail)
    if Ok then
        Passed = Passed + 1
    else
        Failed = Failed + 1
        Fake.print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
    end
end

local CLASS = "/Game/Cinematics/BP_CinematicPlayerAIController.BP_CinematicPlayerAIController_C"
local ASSET = "/Game/Cinematics/BP_CinematicPlayerAIController.BP_CinematicPlayerAIController"
local LEVEL = " /Game/Map.Map:PersistentLevel."
local TWEAKABLES = "/Script/Returnal.Default__HMQTweakableBlueprintLibrary"
local CINEMATICS = "/Script/Returnal.Default__CinematicsBlueprintLibrary"

-- The game's objects ----------------------------------------------------------------------------------

local G -- the game of the test at hand, made by Fresh

-- A call or a write, and how long the log was when it was made.
local function Record(Text) G.calls[#G.calls + 1], G.logged[#G.logged + 1] = Text, #Fake.log end

-- Raises an error where the test has broken this function or property: always (true) or the next N times. It is
-- built as UE4SS builds its own (LuaMadeSimple.cpp 4.0.0, handle_error): the place, the text, which can begin with
-- an empty line, and a stack traceback. It doesn't say which call it was: WalkTo's own words have to.
local function MayRaise(Name)
    local Times = G.broken[Name]
    if not Times then return end
    if Times ~= true then G.broken[Name] = Times > 1 and Times - 1 or nil end
    error("main.lua:1: \nbroken in this test\nstack traceback:\n\t[C]: in ?", 0)
end

local function Crash(Why)
    G.crashed = G.crashed or Why
    error("crash: " .. Why, 0)
end

-- An object of the game: functions, called without self, and properties, whose writes are recorded. Every
-- read of an object gives a new Lua value for it, as in UE4SS, so == doesn't tell that two are the same one.
-- The functions are written with the game's own parameters: with another number of arguments UE4SS raises an
-- error and makes no call (LuaUObject.cpp 4.0.0).
-- Only IsValid may be asked of an object that is gone (alive is false, or it was destroyed before now):
-- anything else reads freed memory. What the game destroys is not gone at once: until the garbage is collected,
-- a minute at most, it counts as valid, its properties can be read, and a call on it runs nothing and answers zero
-- (pendingKill). After foreign is set, another object lives at its address, and only its name and address may be
-- asked. G.stuck: writing this property runs and changes nothing. before: what happened to it up to now.
local Things = 0
local function Again(Value)
    return type(Value) == "userdata" and Value.state and Value.state.wrap() or Value
end
local function Thing(Name, Functions, Properties)
    Things = Things + 1
    local State = { alive = true, name = Name, address = 0x1000 + Things, fields = Properties or {} }
    local function Alive() return State.alive and not (State.destroyed and State.destroyed < Fake.now) end
    local Meta = {}
    Meta.__index = function(_, Key)
        if Key == "state" then return State end
        if Key == "IsValid" then return Alive end
        if not Alive() then Crash(Key .. " asked of an object that is gone, " .. State.name) end
        if Key == "GetFullName" then return function() return State.name end end
        if Key == "GetAddress" then return function() return State.address end end
        if State.foreign then Crash(Key .. " asked of another object, " .. State.name) end
        if State.before then State.before() end
        if Functions[Key] then
            return function(_, ...)
                local Takes, Given = debug.getinfo(Functions[Key], "u").nparams, select("#", ...)
                if Given ~= Takes then error("UFunction expected " .. Takes .. " parameters, received " .. Given, 0) end
                if State.pendingKill then
                    return Key == "K2_GetActorLocation" and { X = 0, Y = 0, Z = 0 } or Key == "GetLifeSpan" and 0 or false
                end
                MayRaise(Key)
                return Again(Functions[Key](...))
            end
        end
        MayRaise("get " .. Key)
        if Key == "bActorIsBeingDestroyed" then return State.pendingKill == true or State.destroyed ~= nil end
        return Again(State.fields[Key])
    end
    Meta.__newindex = function(_, Key, Value)
        if not Alive() or State.foreign then Crash(Key .. " written on an object that is gone, " .. State.name) end
        if State.before then State.before() end
        MayRaise("set " .. Key)
        Record(Key .. " = " .. (type(Value) == "number" and string.format("%g", Value) or tostring(Value)))
        if G.stuck ~= Key then State.fields[Key] = Value end
    end
    State.wrap = function() return setmetatable({ __fake = true }, Meta) end
    return State.wrap()
end

local function Flat(A, B) return math.sqrt((A.X - B.X) ^ 2 + (A.Y - B.Y) ^ 2) end

-- The character's movement up to now: a walk covers 900 units a second times the pace, straight at its goal,
-- and only in cinematic mode. G.wall: a wall that many units before the goal, which ends the move as the
-- engine's blocked test does, or with G.pushes she pushes against it for ever. G.oneFloor: she stays at her
-- height, the goal's floor being another one.
local function Advance()
    local Seconds = Fake.now - G.at
    G.at = Fake.now
    local AI = G.ais[#G.ais] and G.ais[#G.ais].state
    local Pawn = Fake.PC.state.fields.Pawn
    if not (AI and AI.moving and Pawn and Pawn.state.cinematic) then return end
    local Left = Flat(G.pos, AI.goal)
    local Step = 900 * AI.follower.state.fields.PathMoveInputScale * Seconds
    local StopAt = G.wall or AI.radius
    if Left - Step <= StopAt then
        Step = math.max(Left - StopAt, 0)
        if not (G.wall and G.pushes) then AI.moving = false end
    end
    local K = Step / Left
    for _, Axis in ipairs(G.oneFloor and { "X", "Y" } or { "X", "Y", "Z" }) do
        G.pos[Axis] = G.pos[Axis] + (AI.goal[Axis] - G.pos[Axis]) * K
    end
end

-- Her gait and her legs, one frame after another up to now, as RE-183 and her animation Blueprint have them. How far
-- the stick is pushed (G.push) is the gait it wishes for. When that wish changes, the gait follows after a delay; when
-- it doesn't, a gait set from outside is gone in the next frame. Then her animation gets what is left: while the stick
-- is ignored she may not move, and her legs stop; else a walk begins with walking legs, gait 3 has them run, and
-- gait 1, not 0, has them walk again. seen: what her legs did in the frames of a walk.
local function Frames(Pawn)
    local State, Fields = Pawn.state, Pawn.state.fields
    while State.frames + G.frame <= Fake.now + 1e-9 do
        State.frames = State.frames + G.frame
        local Player = Fields.Controller and Fields.Controller.state
        local Held = Player ~= nil and Player.holds > 0
        local Push = Held and 0 or G.push
        if Player then
            local Wish = Push >= 0.7 and 3 or Push >= 0.4 and 2 or Push > 0 and 1 or 0
            if Fields.TargetGroundMovementType ~= Wish then
                Fields.TargetGroundMovementType, State.timer = Wish, -1
                State.delay = Wish == 0 and 0.04 or Fields.GroundMovementType > Wish and 0.08 or 0
            end
        end
        if Fields.GroundMovementType ~= Fields.TargetGroundMovementType then
            State.timer = State.timer < 0 and 0 or State.timer + G.frame
            if State.timer >= State.delay then Fields.GroundMovementType = Fields.TargetGroundMovementType end
        end
        local Gait = Fields.GroundMovementType
        Fields.MovementInputWorldSpace = { X = 0.6 * Push, Y = -0.8 * Push, Z = 0 }
        Fields.CurrentPlayerStatus = { bMovementAllowed = not Held, GroundMovementType = Gait, MovementInputAndVelocityDirDiff = 3 }
        local AI = G.ais[#G.ais]
        if AI and AI.state.moving and State.cinematic then
            State.legs = Held and "stopping" or Gait == 3 and "running" or (Gait == 1 or Gait == 2) and "walking"
                or State.legs ~= "stopping" and State.legs or "walking"
            State.seen[State.legs] = true
        else
            State.legs = nil
        end
    end
end

-- What her legs did, while a walk moved her, since this was last asked.
local function LegsSeen()
    local Pawn = Fake.PC.state.fields.Pawn
    Frames(Pawn)
    local List = {}
    for Legs in pairs(Pawn.state.seen) do List[#List + 1] = Legs end
    Pawn.state.seen = {}
    table.sort(List)
    return table.concat(List, " and ")
end

local function NewPawn()
    local Movement = Thing("TouristCharacterMovementComponent" .. LEVEL .. "Pawn.CharMoveComp", {
        IsMovingOnGround = function() return G.ground end,
    }, { bOrientRotationToMovement = G.orient })
    local Pawn
    Pawn = Thing("BP_PlayerCharacter_C" .. LEVEL .. "BP_PlayerCharacter_C_" .. Things, {
        K2_GetActorLocation = function()
            Advance()
            return { X = G.pos.X, Y = G.pos.Y, Z = G.pos.Z }
        end,
        IsInCinematicMode = function() return Pawn.state.cinematic end,
        MulticastSetGroundMovementType = function(Gait)
            Record("MulticastSetGroundMovementType(" .. Gait .. ")")
            Pawn.state.fields.GroundMovementType = Gait
        end,
    }, { CharacterMovement = Movement, GroundMovementType = 0, TargetGroundMovementType = 0,
        MovementInputWorldSpace = { X = 0, Y = 0, Z = 0 },
        CurrentPlayerStatus = { bMovementAllowed = true, GroundMovementType = 0, MovementInputAndVelocityDirDiff = 3 } })
    Pawn.state.cinematic, Pawn.state.frames, Pawn.state.timer, Pawn.state.delay, Pawn.state.seen = false, Fake.now, 1, 0.04, {}
    Pawn.state.before = function() Frames(Pawn) end
    G.pawns[#G.pawns + 1] = Pawn
    return Pawn
end

-- The controller has this character now, or none, and it is its own.
local function Possess(Player, Pawn)
    Player.state.fields.Pawn, Player.state.character = Pawn, Pawn
    if Pawn then Pawn.state.fields.Controller = Player end
end

-- SetCinematicMode as the game's override and the engine's own do it: the mode of the character the controller
-- keeps as its own, whatever it possesses at the time, then the stick, held and let go once by the engine's
-- flag. G.deaf: the call reaches the stick, but no character.
local function NewPlayer(Pawn)
    local Player
    Player = Thing("BP_PlayerController_C" .. LEVEL .. "BP_PlayerController_C_" .. Things, {
        SetCinematicMode = function(On, HidePlayer, Hud, Stick, Turning)
            Record(string.format("SetCinematicMode(%s, %s, %s, %s, %s)", tostring(On), tostring(HidePlayer),
                tostring(Hud), tostring(Stick), tostring(Turning)))
            Advance()
            local State = Player.state
            if State.character and not G.deaf then State.character.state.cinematic = On end
            if Stick and State.cinemaHoldsStick ~= On then
                State.cinemaHoldsStick = On
                State.holds = State.holds + (On and 1 or -1)
            end
        end,
        IsMoveInputIgnored = function() return Player.state.holds > 0 end,
    }, { Player = Thing("LocalPlayer /Engine/Transient.LocalPlayer_0", {}) })
    Player.state.cinemaHoldsStick, Player.state.holds = false, 0
    Possess(Player, Pawn or NewPawn())
    return Player
end

-- The Blueprint's walking controller. G.offMesh: no way to the goal. G.forgetful: SetPlayerController runs
-- and keeps nothing. G.immortal: SetLifeSpan runs and sets nothing. G.ends: where she stands at the end of the
-- path, if that is not the goal, and G.partial: the game says that this path stops short. The game gives a path's
-- end on the floor, 100 below the middle of her body. Without a path, once the move is over or while it looks for
-- the way anew (G.redoing), the end is (0, 0, 0) and the kind 1 or 0.
local function NewAI()
    local AI
    local Follower = Thing("CinematicPlayerPathFollowingComponent" .. LEVEL .. "AI.PathFollowingComponent", {
        GetPathActionType = function()
            if not AI.state.moving or G.redoing then return AI.state.moving and 0 or 1 end
            return AI.state.pathfinding and (G.partial and 3 or 4) or 2
        end,
        GetPathDestination = function()
            if not AI.state.moving or G.redoing then return { X = 0, Y = 0, Z = 0 } end
            return { X = AI.state.goal.X, Y = AI.state.goal.Y, Z = AI.state.goal.Z - 100 }
        end,
    }, { PathMoveInputScale = 0.3, PathMoveInputMinSize = 0, PathMoveInputScaleTransitionDuration = 0.5 })
    AI = Thing("BP_CinematicPlayerAIController_C" .. LEVEL .. "BP_CinematicPlayerAIController_C_" .. Things, {
        SetPlayerController = function(Player)
            Record("SetPlayerController")
            if not G.forgetful then AI.state.player = Player end
        end,
        GetPlayerController = function() return AI.state.player end,
        CinematicMoveToLocation = function(Goal, Radius, Pathfinding)
            Record(string.format("CinematicMoveToLocation((%s, %s, %s), %s, %s)", Goal.X, Goal.Y, Goal.Z, Radius,
                tostring(Pathfinding)))
            if not AI.state.player then Crash("a move before SetPlayerController") end
            local State = AI.state
            State.goal, State.radius, State.pathfinding = G.ends or { X = Goal.X, Y = Goal.Y, Z = Goal.Z }, Radius, Pathfinding
            Goal.X, Goal.Y, Goal.Z = 0, 0, 0 -- UE4SS may write a reference parameter back into the table it was given
            if G.offMesh then return 0 end
            if Flat(G.pos, State.goal) <= Radius then return 1 end
            Frames(Fake.PC.state.fields.Pawn)
            G.at, State.moving = Fake.now, true
            return 2
        end,
        IsCinematicMoving = function()
            Advance()
            return AI.state.moving == true
        end,
        K2_DestroyActor = function() Record("K2_DestroyActor") end, -- AController's own is empty: it destroys nothing
        SetLifeSpan = function(Seconds)
            Record("SetLifeSpan(" .. Seconds .. ")")
            if Seconds > 0 and not G.immortal then AI.state.life, AI.state.destroyed, AI.state.moving = Seconds, Fake.now, false end
        end,
        GetLifeSpan = function() return AI.state.life or 0 end,
    }, { PathFollowingComponent = Follower })
    AI.state.follower = Follower
    G.ais[#G.ais + 1] = AI
    return AI
end

-- One of the game's objects is gone, and its component with it.
local function Gone(Object)
    Object.state.alive = false
    local Part = Object.state.fields.CharacterMovement or Object.state.fields.PathFollowingComponent
    if Part then Part.state.alive = false end
end

-- Her character is gone, and Next, or nothing, is there instead.
local function Replace(Next)
    Gone(Fake.PC.state.fields.Pawn)
    Possess(Fake.PC, Next)
end

-- UE4SS's own calls that the stand-in takes more loosely: the delay is a whole number of milliseconds, and
-- LoadAsset finds an asset by its object path, never by its package's. G.beforeLoad: the last line in the log
-- before the first load.
function ExecuteInGameThreadWithDelay(Ms, F)
    if math.type(Ms) ~= "integer" then error("ExecuteInGameThreadWithDelay takes an integer", 0) end
    MayRaise("ExecuteInGameThreadWithDelay")
    ExecuteWithDelay(Ms, F)
end
function LoadAsset(Path)
    G.loads[#G.loads + 1], G.beforeLoad = Path, G.beforeLoad or Fake.log[#Fake.log]
    if G.loadable and (Path == ASSET or Path == CLASS) then Fake.paths[CLASS] = G.class end
end

-- What isn't there is an object whose IsValid is false, never nil (LuaMod.cpp 4.0.0, auto_construct_object).
local Nothing = setmetatable({ __fake = true }, { __index = function(_, Key)
    if Key == "IsValid" then return function() return false end end
    error(Key .. " asked of nothing", 0)
end })
local FindStatic, FindFirst = StaticFindObject, FindFirstOf
function StaticFindObject(Path) return FindStatic(Path) or Nothing end
function FindFirstOf(Name) return FindFirst(Name) or Nothing end

-- G.fullDisk: no line can be written to the log, and UE4SS raises that as an error. Its print doesn't end a line by
-- itself (LuaLibrary.cpp 4.0.0): Unended is the first that came without an end.
local Print, Unended = print, nil
function print(...)
    if G and G.fullDisk then error("broken in this test", 0) end
    if not (...):find("\n$") then Unended = Unended or (...) end
    Print(...)
end

-- The game stands still, as when it loads: no time passes in it, and its timers run late.
local function Stall(Seconds)
    Fake.now, G.at = Fake.now + Seconds, G.at + Seconds
    for _, Pawn in ipairs(G.pawns) do Pawn.state.frames = Pawn.state.frames + Seconds end
end

-- What Mods/mods.txt says, the file beside the mod's own folder that switches our mods off; nil: there is none.
local ModsTxt = nil
local Open = io.open
function io.open(Path, ...)
    if not Path:find("[/\\]mods%.txt$") then return Open(Path, ...) end
    return ModsTxt and { read = function() return ModsTxt end, close = function() end }
end

-- A new game, 3000 units east of (0, 0, 0) in the first biome, and the mod loaded anew into it.
local function Fresh()
    Fake.commands, Fake.queue, Fake.log, Fake.live = {}, {}, {}, {}
    G = { pos = { X = 3000, Y = 0, Z = 0 }, at = Fake.now, ground = true, orient = false, biome = 1, challenge = false,
        coop = false, bot = false, scene = false, loadable = true, calls = {}, logged = {}, loads = {}, ais = {}, pawns = {},
        broken = {}, frame = 1 / 60, push = 0 }
    G.class = Thing("BlueprintGeneratedClass " .. CLASS, {})
    Fake.paths[CLASS] = nil
    Fake.PC = NewPlayer()
    Fake.live[1] = Thing("SocialChallengeManager /Engine/Transient.SocialChallengeManager_0", {
        IsChallengeModeActive = function() return G.challenge end,
    }, { __classname = "SocialChallengeManager" })
    local Biomes = Thing("BiomeManager /Engine/Transient.BiomeManager_0", { GetCurrentBiome = function() return G.biome end })
    Fake.paths["/Script/Returnal.Default__TouristHelperLibrary"] =
        Thing("TouristHelperLibrary /Script/Returnal.Default__TouristHelperLibrary", { GetBiomeManager = function(World) return Biomes end })
    Fake.paths["/Script/Returnal.Default__TouristMultiplayerStatics"] =
        Thing("TouristMultiplayerStatics /Script/Returnal.Default__TouristMultiplayerStatics", { IsMultiplayer = function(World) return G.coop end })
    Fake.paths[TWEAKABLES] = Thing("HMQTweakableBlueprintLibrary " .. TWEAKABLES, {
        GetTweakableValueBool = function(Name, Default, State)
            if Name:ToString() == "tourist__player__ai__enabled" then return G.bot end
            return Default
        end,
    })
    Fake.paths[CINEMATICS] = Thing("CinematicsBlueprintLibrary " .. CINEMATICS, {
        IsCinematicRunning = function(Player) return G.scene and Player:GetAddress() == Fake.PC:GetAddress() end,
    })
    Fake.paths["/Script/Engine.Default__GameplayStatics"] = Thing("GameplayStatics /Script/Engine.Default__GameplayStatics", {
        BeginDeferredActorSpawnFromClass = function(World, Class, At, Handling, Owner)
            assert(World:GetAddress() == Fake.PC:GetAddress() and At.Scale3D.X == 1 and Handling == 1, "arguments")
            Record("spawn " .. Class.state.name:match("([^%.]+)$"))
            if not G.barren then return NewAI() end
        end,
        FinishSpawningActor = function(Actor, At)
            assert(Actor:GetAddress() == G.ais[#G.ais]:GetAddress() and At.Scale3D.X == 1, "arguments")
            Record("FinishSpawningActor")
            return Actor
        end,
    })
    return pcall(dofile, "/repo/WalkTo/Scripts/main.lua")
end

-- What a command answers on the console, as one text. UE4SS looks a text of one word up as it was typed, the
-- spaces after it included (LuaMod.cpp 4.0.0). The console's device lives only while the command runs: a line
-- written to it later can crash the game (LuaFOutputDevice.cpp 4.0.0).
local function Say(Text)
    if Text:find("^%S+%s+$") and not Fake.commands[Text] then return "NO SUCH COMMAND" end
    local Lines = Fake.Command(Text) or { "NO SUCH COMMAND" }
    setmetatable(Lines, { __newindex = function() Crash("a line written to a console whose command is over") end })
    return table.concat(Lines, "\n")
end
local function Logged(Text)
    for _, Line in ipairs(Fake.log) do
        if Line:find(Text, 1, true) then return true end
    end
    return false
end
local function Log() return "\n    " .. table.concat(Fake.log, "\n    ") end
local function Has(Text, Part) return Text:find(Part, 1, true) ~= nil end
local function Moves()
    local List = {}
    for _, Call in ipairs(G.calls) do
        if Call:find("^CinematicMoveToLocation") then List[#List + 1] = Call end
    end
    return List
end

-- What is not as it was before a walk, or nil.
local function LeftBehind()
    local Found = {}
    local Player = Fake.PC.state
    local Pawn = Player.fields.Pawn and Player.fields.Pawn.state
    if G.crashed then Found[#Found + 1] = "THE GAME CRASHED: " .. G.crashed end
    if Logged("later: ") or Logged("TASK ERROR") then Found[#Found + 1] = "an error in a timer" .. Log() end
    if Logged("\n") then Found[#Found + 1] = "a message of several lines" .. Log() end
    for _, Character in ipairs(G.pawns) do
        if Character.state.alive and not Character.state.pendingKill and Character.state.cinematic then Found[#Found + 1] = "still in cinematic mode" end
    end
    if Player.holds ~= 0 then Found[#Found + 1] = "the stick is still ignored" end
    if Pawn and Pawn.fields.CharacterMovement.state.fields.bOrientRotationToMovement ~= G.orient then
        Found[#Found + 1] = "bOrientRotationToMovement is not as it was"
    end
    for _, AI in ipairs(G.ais) do
        local State = AI.state
        if State.alive and not State.foreign and not State.destroyed and not State.pendingKill then
            Found[#Found + 1] = "a walking controller is left"
        end
    end
    return Found[1] and table.concat(Found, ", ") or nil
end

-- A walk ----------------------------------------------------------------------------------------------

do
    local Ok, Err = Fresh()
    Check("main.lua loads", Ok, Err)
    Check("loading the mod changes nothing in the game", Ok and #G.calls == 0 and #G.loads == 0 and #Fake.queue == 0)
    Check("the line in the log at loading names the version, which is how the README has you check it", Logged("[WalkTo] 0.1.2 loaded"), Log())
    -- After any other answer than true the game says that it doesn't know the command (LuaMod.cpp 4.0.0).
    for _, Name in ipairs({ "walkto", "walkto_mark", "walkto_back", "walkto_speed", "walkto_stop", "walkto_info" }) do
        Check(Name .. " is a command, and answers true", Fake.commands[Name] and Fake.commands[Name](Name .. " ?", {}) == true)
    end

    local Lines = Fake.Command("walkto 0 0 0") or {}
    local Order = table.concat(G.calls, " > ")
    Check("a walk makes the game's calls, with the game's arguments, in their order", Order
        == "SetCinematicMode(true, false, false, false, false) > bOrientRotationToMovement = true > "
        .. "spawn BP_CinematicPlayerAIController_C > FinishSpawningActor > SetPlayerController > "
        .. "PathMoveInputScale = 0.22 > CinematicMoveToLocation((0, 0, 0), 50, true)", Order)
    Check("she is in cinematic mode and the stick is left on while she walks",
        Fake.PC.state.fields.Pawn.state.cinematic and Fake.PC.state.holds == 0)
    local Said = #Lines
    Fake.Run(5)
    Check("after 5 s at her own walking pace she has covered 990 of the 3000 units", math.abs(G.pos.X - 2010) < 20, G.pos.X)
    Fake.Run(11)
    Check("she gets to the goal", Flat(G.pos, { X = 0, Y = 0 }) < 51, G.pos.X)
    Check("the log says she arrived", Logged("arrived"), Log())
    Check("after arriving, nothing is left behind", #G.ais == 1 and LeftBehind() == nil, LeftBehind())
    Order = table.concat(G.calls, " > ", 8)
    Check("its undo comes in this order: cinematic mode, the turning, the walking controller", Has(Order,
        "SetCinematicMode(false, false, false, true, false) > bOrientRotationToMovement = false > SetLifeSpan("), Order)
    Check("the log says that the walking controller is destroyed", Logged("the walking controller: destroyed"), Log())
    Check("after arriving, no timer runs on", #G.ais == 1 and #Fake.queue == 0)
    Check("the console's device is not used after its command returned", Said > 0 and #Lines == Said)
end

-- Switched off in mods.txt. UE4SS starts a mod that has an enabled.txt all the same, so the mod has to look itself.
do
    local function Commands()
        local Count = 0
        for _ in pairs(Fake.commands) do Count = Count + 1 end
        return Count
    end
    ModsTxt = "SpeedrunKit : 1\r\nWalkTo : 0\r\n"
    local Ok, Err = Fresh()
    Check("WalkTo : 0 in mods.txt: no command is there, and nothing is asked of the game", Ok and Commands() == 0 and #Fake.queue == 0
        and #G.calls == 0 and #G.loads == 0, Err or Log())
    Check("WalkTo : 0 in mods.txt: the log says so, and nothing else", #Fake.log == 1
        and Logged("[WalkTo] off in mods.txt: nothing registered"), Log())
    for _, Text in ipairs({ "WalkTo : 1\n", "SpeedrunKit : 0\n", "" }) do
        ModsTxt = Text
        Ok, Err = Fresh()
        Check("with " .. (Text:gsub("\n", "")) .. " in mods.txt the mod runs", Ok and Logged("loaded") and Commands() > 0, Err or Log())
    end
    ModsTxt = nil

    -- Without its copy of the shared file the mod can't be switched off, and runs.
    local Path = package.path
    package.loaded.mods_switch, package.path = nil, "/repo/tools/lua/fake/?.lua"
    Ok, Err = Fresh()
    package.path = Path
    Check("without mods_switch.lua the mod runs, and the log says what is missing", Ok and Logged("mods_switch.lua could not be loaded")
        and Logged("[WalkTo] 0.1.2 loaded") and Commands() > 0, Err or Log())
end

-- The class: in memory, loaded on demand, or not to be had.
do
    Fresh()
    Fake.paths[CLASS] = G.class
    Say("walkto 0 0 0")
    Check("a class in memory is not loaded again", #Moves() == 1 and #G.loads == 0, table.concat(G.loads, ", "))
    Fresh()
    Say("walkto 0 0 0")
    Check("a class not in memory is loaded, by its object path", #Moves() == 1 and G.loads[1] == ASSET, table.concat(G.loads, ", "))
    Fresh()
    G.loadable = false
    local Text = Say("walkto 0 0 0")
    Check("a class that doesn't load stops the walk before anything is changed",
        Has(Text, "BP_CinematicPlayerAIController") and #G.loads > 0 and #G.calls == 0, Text)
    Text = Say("walkto_info")
    Check("walkto_info then says why there was no walk", Has(Text, "last walk: not started: BP_CinematicPlayerAIController_C"), Text)
end

-- Every way out of a walk undoes what it changed, within half a second of its cause where nothing else is
-- said, and another walk can start. So it is with the stick left on, and with it ignored.
for _, Stick in ipairs({ "", " nostick" }) do for _, Case in ipairs({
    { "walkto_stop", function() Say("walkto_stop") end, "stopped by walkto_stop" },
    { "a wall that ends the move", function() G.wall = 1500 end, "ended short, 1500 units from the goal", 8 },
    { "a wall she pushes against for ever", function() G.wall, G.pushes, G.oneFloor, G.pos.Z = 1500, true, true, -700 end,
        "the time limit, 1500 units (and 700 down) from the goal", 60 },
    { "the walking controller gone", function() Gone(G.ais[1]) end, "the walking controller is gone" },
    { "another object where the walking controller was", function()
        G.ais[1].state.name, G.ais[1].state.foreign = "StaticMeshActor" .. LEVEL .. "Rock_7", true
    end, "the walking controller is gone" },
    { "a new character on the same controller", function() Replace(NewPawn()) end,
        "the character is gone, or another one took its place" },
    { "another pawn possessed while her character is still there", function() Fake.PC.state.fields.Pawn = NewPawn() end,
        "the character is gone, or another one took its place" },
    { "no character any more", function() Replace(nil) end, "the character is gone, or another one took its place" },
    { "a fall that goes on", function() G.ground, G.oneFloor, G.pos.Z = false, true, -700 end, " (and 700 down) from the goal", 1.3 },
    { "the ground test failing", function() G.broken.IsMovingOnGround = true end,
        "s (IsMovingOnGround nil), ", 1.3 },
    { "a level change", function()
        Gone(Fake.PC.state.fields.Pawn)
        Gone(Fake.PC)
        Gone(G.ais[1])
        Fake.PC = NewPlayer()
    end, "the player controller is gone" },
    { "a level change, the old objects not collected yet", function()
        for _, Old in ipairs({ Fake.PC.state.fields.Pawn, Fake.PC, G.ais[1] }) do Old.state.pendingKill = true end
        Fake.PC.state.fields.Pawn = nil -- a character that is destroyed is let go in the same call
        Fake.PC = NewPlayer()
    end, "the character is gone, or another one took its place" },
    { "a new character, the old one not collected yet", function()
        Fake.PC.state.fields.Pawn.state.pendingKill = true
        Possess(Fake.PC, NewPawn())
    end, "the character is gone, or another one took its place" },
    { "the walking controller destroyed by the game, not collected yet", function()
        G.ais[1].state.pendingKill, G.ais[1].state.moving = true, false
    end, "ended short" },
    { "a new controller for the same character", function()
        local Pawn = Fake.PC.state.fields.Pawn
        Gone(Fake.PC)
        Fake.PC = NewPlayer(Pawn)
    end, "the player controller is gone" },
    { "a new controller for the same character, and her mode can't be read at first", function()
        local Pawn = Fake.PC.state.fields.Pawn
        Gone(Fake.PC)
        Fake.PC, G.broken.IsInCinematicMode = NewPlayer(Pawn), 2
    end, "the player controller is gone" },
    { "a new controller for the same character, the old one not collected yet", function()
        local Old = Fake.PC
        Fake.PC = NewPlayer(Old.state.fields.Pawn)
        Old.state.pendingKill, Old.state.fields.Pawn = true, nil
        Old.state.fields.__classname, Fake.live[2] = "BP_PlayerController_C", Old -- and a search still finds that one
    end, "the character is gone, or another one took its place" },
    { "cinematic mode switched off, but not the stick let go", function() Fake.PC:SetCinematicMode(false, false, false, false, false) end,
        "cinematic mode was switched off (by the game or another mod)" },
    { "IsCinematicMoving failing", function() G.broken.IsCinematicMoving = true end,
        "ended: IsCinematicMoving failed: main.lua:1: broken in this test; " },
    { "her position unreadable", function() G.broken.K2_GetActorLocation = true end, "Selene's position could not be read" },
    { "the timer failing", function() G.broken.ExecuteInGameThreadWithDelay = true end, "ExecuteInGameThreadWithDelay failed" },
}) do
    Fresh()
    Say("walkto 0 0 0" .. Stick)
    Fake.Run(1)
    local Walking = #Moves() == 1 and G.ais[1].state.moving and Fake.PC.state.holds == (Stick == "" and 0 or 1)
    if Walking then Case[2]() end
    Fake.Run(Case[4] or 0.5)
    local Name = Case[1] .. Stick
    Check(Name .. ": nothing is left behind", Walking and LeftBehind() == nil, LeftBehind())
    Check(Name .. ": the log says how it ended", Logged(Case[3]) and not Logged("arrived"), Log())
    Check(Name .. ": every undo works, and no timer runs on", Walking and not Logged("NOT UNDONE") and #Fake.queue == 0, Log())
    G.broken, G.wall, G.ground, G.pos, Fake.live[2] = {}, nil, true, { X = 3000, Y = 0, Z = 0 }, nil
    Possess(Fake.PC, Fake.PC.state.character or NewPawn())
    Say("walkto 0 0 0" .. Stick)
    Fake.Run(20)
    Check(Name .. ": the next walk arrives", #Moves() == 2 and Logged("arrived") and LeftBehind() == nil, LeftBehind() or Log())
end end
do
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    Say("walkto_stop")
    Say("walkto 0 0 0")
    Fake.Run(20)
    Check("a walk begun right after walkto_stop is left alone by the stopped one's timer",
        #Moves() == 2 and Logged("arrived") and LeftBehind() == nil, LeftBehind() or Log())
    Fresh()
    G.oneFloor = true
    Say("walkto 0 0 500")
    Fake.Run(20)
    Check("under the goal, a floor below it, is not taken as arrived", Logged("ended short, 50 units (and 500 down) from the goal")
        and not Logged("arrived"), Log())
    Check("before that, up is where the goal is", Logged("from (3000, 0, 0) to (0, 0, 500), 3000 units (and 500 up); radius 50")
        and Logged("units (and 500 up) to go"), Log())
end

-- "arrived" is said at the end of a path that leads to the goal, and nowhere else. The goal of such a path can lie
-- beside its end: the game's ground for walking stops short of walls.
for _, Case in ipairs({
    { "a mark at a wall", "0 0 0", function() G.ends = { X = 105, Y = 0, Z = 0 } end, "arrived, 155 units from the goal" },
    { "a mark at a wall, the way looked for anew as she gets there", "900 0 0", function() G.ends = { X = 1005, Y = 0, Z = 0 } end,
        "arrived, 155 units from the goal", function() G.redoing = true end },
    { "a path that at first stops short", "0 0 0", function() G.ends, G.partial = { X = 1000, Y = 0, Z = 0 }, true end,
        "arrived, 50 units from the goal", function() G.partial, G.ais[1].state.goal = false, { X = 0, Y = 0, Z = 0 } end },
    { "a mark at a wall, with a path's end that can't be read", "0 0 0", function()
        G.ends, G.broken.GetPathDestination = { X = 95, Y = 0, Z = 0 }, true
    end, "arrived, 145 units from the goal" },
    { "something in the way just before the goal", "0 0 0", function() G.wall = 120 end, "ended short, 120 units from the goal" },
    { "the foot of a ledge the goal is on", "0 0 190", function() G.ends, G.partial = { X = 60, Y = 0, Z = 0 }, true end,
        "ended short where the path ends, 110 units (and 190 down) from the goal" },
    { "the same, the way looked for anew as she gets there", "0 0 190", function() G.ends, G.partial = { X = 60, Y = 0, Z = 0 }, true end,
        "ended short where the path ends, 110 units (and 190 down) from the goal", function() G.redoing = true end },
}) do
    Fresh()
    Case[3]()
    Say("walkto " .. Case[2])
    Fake.Run(5)
    if Case[5] then Case[5]() end
    Fake.Run(15)
    Check(Case[1] .. ": the log says how far she got", #Moves() == 1 and Logged("] " .. Case[4]), Log())
end
-- Once the move is over, a pushed stick takes her further until the next look. With the stick idle, she can only be
-- that far off because something stopped her.
for _, Case in ipairs({ { "idle", 0, "ended short, 110 units from the goal" }, { "pushed", 1, "arrived, 110 units from the goal" },
    { "not to be read", 0, "ended short, 110 units from the goal" } }) do
    Fresh()
    G.broken["get MovementInputWorldSpace"] = Case[1] == "not to be read" or nil
    Say("walkto 0 0 0")
    Fake.Run(9.9)
    G.push = Case[2]
    Fake.Run(0.1)
    G.ais[1].state.moving, G.pos = false, { X = 110, Y = 0, Z = 0 }
    Fake.Run(0.2)
    Check("60 units outside the radius with the stick " .. Case[1], #Moves() == 1 and Logged("] " .. Case[3]), Log())
end
do
    Fresh()
    local Text = Say("walkto 0 0 0")
    Check("a path that ends at the goal is said to: its end is on the floor, the goal is the middle of her body",
        Has(Text, "it ends at (0, 0, 0), 0 units from the goal"), Text)
    Say("walkto_stop")
    G.ends, G.partial = { X = 60, Y = 0, Z = 0 }, true
    Text = Say("walkto 0 0 190")
    Check("one that stops at the foot of a ledge is said to",
        Has(Text, "a path that ends short of the goal; it ends at (60, 0, 0), 60 units (and 190 down) from the goal"), Text)
end

-- In cinematic mode the game doesn't catch her when she falls (RE-274: the kill plane asks for the mode), so a
-- fall ends the walk; a drop she lands from doesn't.
do
    Fresh()
    Say("walkto 0 0 0")
    for _ = 1, 4 do
        Fake.Run(0.5)
        G.ground = false
        Fake.Run(0.7)
        G.ground = true
    end
    Check("drops of 0.7 s, one after another, don't end the walk", #Moves() == 1 and G.ais[1].state.moving
        and #Fake.queue == 1, Log())
    Fake.Run(20)
    Check("and she arrives after them", Logged("arrived") and LeftBehind() == nil, LeftBehind() or Log())

    -- Where a pit has a kill volume that acts only as she enters it, the walk has to be over by then: 0.39 s after
    -- she left the ground at the soonest. A long frame as she steps off can take 0.1 s of that before the next look.
    for _, Biome in ipairs({ 4, 7 }) do
        Fresh()
        G.biome = Biome
        Say("walkto 0 0 0")
        Fake.Run(1)
        G.ground = false
        Fake.Run(0.15)
        G.ground = true
        Fake.Run(0.451)
        Check("biome " .. Biome .. ": a step down doesn't end the walk", #Moves() == 1 and G.ais[1].state.moving, Log())
        G.ground = false -- just after a look, so that the fall goes on as long as it can before it is seen
        Fake.Run(0.29)
        Check("biome " .. Biome .. ": a fall ends it before she can be in a pit's kill volume",
            Logged("ended: not on the ground for 0.") and LeftBehind() == nil, LeftBehind() or Log())
    end
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    G.ground = false
    Fake.Run(1.2)
    Check("elsewhere it takes a second", Logged("ended: not on the ground for 1.") and LeftBehind() == nil, LeftBehind() or Log())

    -- A stall is no time she had: neither to land nor to walk.
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    G.ground = false
    Stall(3)
    Fake.Run(0.1)
    G.ground = true
    Stall(60)
    Fake.Run(20)
    Check("the game standing still, in a drop and on the way, doesn't end the walk", #Moves() == 1 and Logged("arrived")
        and LeftBehind() == nil, LeftBehind() or Log())

    -- Under Wine os.clock follows the computer's clock, which can be set back. UE4SS's timers don't.
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    G.ground = false
    local Clock = os.clock
    os.clock = function() return Clock() - 60 end
    Fake.Run(1.2)
    os.clock = Clock
    Check("a clock set back doesn't let a fall go on", Logged("ended: not on the ground for 1.") and LeftBehind() == nil, LeftBehind() or Log())
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    os.clock = function() return Clock() - 60 end
    Fake.Run(20)
    os.clock = Clock
    Check("nor does it spoil the times and speeds in the log", Logged("] 5 s: at (19") and Logged("198 units a second on average, 20"), Log())
end

-- A crash leaves only the log, so between two calls there is always a line: it shows which call was the last.
do
    for _, Case in ipairs({ { "a walk", 0.22, 20, 10 }, { "a run", 0.9, 0, 9 } }) do
        Fresh()
        Say("walkto_speed " .. Case[2])
        Say("walkto 0 0 0")
        Fake.Run(Case[3])
        local Shared = {}
        for i = 2, #G.calls do
            if G.logged[i] == G.logged[i - 1] and not G.calls[i - 1]:find("^TargetGroundMovementType") then
                Shared[#Shared + 1] = G.calls[i - 1] .. " and " .. G.calls[i]
            end
        end
        Check("every call of " .. Case[1] .. " has its line in the log before the next call", #G.calls == Case[4] and #Shared == 0,
            #G.calls .. " calls; no line between " .. table.concat(Shared, ", "))
    end
    Check("so has the loading of the class: from where to where", Has(G.beforeLoad, "from (3000, 0, 0) to (0, 0, 0)"), G.beforeLoad)
end

-- bOrientRotationToMovement goes back to what it was, whatever that was.
do
    Fresh()
    G.orient = true
    Fake.PC = NewPlayer()
    Say("walkto 0 0 0")
    Say("walkto_stop")
    Check("a character that already turned with her movement still does", #Moves() == 1 and LeftBehind() == nil, LeftBehind())
end

-- A step that fails: the walk stops there, what was changed is undone, and the console names the call.
for _, Stick in ipairs({ "", " nostick" }) do for _, Case in ipairs({
    { "SetCinematicMode raising an error", "SetCinematicMode", function() G.broken.SetCinematicMode = 1 end, 0 },
    { "SetCinematicMode never working", "SetCinematicMode", function() G.broken.SetCinematicMode = true end, 0 },
    { "SetCinematicMode reaching no character", "SetCinematicMode ran", function() G.deaf = true end, 0 },
    { "the spawn raising an error", "BeginDeferredActorSpawnFromClass", function() G.broken.BeginDeferredActorSpawnFromClass = true end, 0 },
    { "the spawn giving nothing", "BeginDeferredActorSpawnFromClass", function() G.barren = true end, 0 },
    { "the spawn not finishing", "FinishSpawningActor", function() G.broken.FinishSpawningActor = true end, 0 },
    { "SetPlayerController raising an error", "SetPlayerController", function() G.broken.SetPlayerController = true end, 0 },
    { "SetPlayerController keeping nothing", "GetPlayerController", function() G.forgetful = true end, 0 },
    { "GetPlayerController raising an error", "GetPlayerController", function() G.broken.GetPlayerController = true end, 0 },
    { "CinematicMoveToLocation raising an error", "CinematicMoveToLocation", function() G.broken.CinematicMoveToLocation = true end, 0 },
    { "a goal off the navigation mesh", "CinematicMoveToLocation: 0, failed: the goal, or with pathfinding Selene herself, is off the navigation mesh", function() G.offMesh = true end, 1 },
    { "the first timer failing", "ExecuteInGameThreadWithDelay", function() G.broken.ExecuteInGameThreadWithDelay = true end, 1 },
}) do
    local Name = Case[1] .. Stick
    Fresh()
    Case[3]()
    local Text = Say("walkto 0 0 0" .. Stick)
    Check(Name .. ": the console names the call", Has(Text, Case[2]), Text)
    Check(Name .. ": the walk goes no further", #G.loads > 0 and #Moves() == Case[4], table.concat(G.calls, " > "))
    Check(Name .. ": nothing is left behind", #G.loads > 0 and LeftBehind() == nil, LeftBehind())
    Check(Name .. ": no timer runs", #G.loads > 0 and #Fake.queue == 0)
    G.broken, G.deaf, G.barren, G.forgetful, G.offMesh = {}, nil, nil, nil, nil
    Say("walkto 0 0 0")
    Fake.Run(20)
    Check(Name .. ": the next walk is not in its way", Logged("arrived") and LeftBehind() == nil, LeftBehind() or Log())
end end
do
    Fresh()
    G.pos = { X = 30, Y = 0, Z = 90 }
    local Text = Say("walkto 0 0 0")
    Check("already at the goal: nothing is left behind", #Moves() == 1 and LeftBehind() == nil, Text)
    Check("already at the goal: said, as how the walk ended", Has(Say("walkto_info"), "last walk: already at the goal, 30 units (and 90 up) from it"), Text)
    Fresh()
    G.broken["get bOrientRotationToMovement"] = true
    Say("walkto 0 0 0")
    Fake.Run(20)
    G.broken = {}
    Check("without bOrientRotationToMovement she still walks, and it is left alone",
        Logged("arrived") and LeftBehind() == nil and not Has(table.concat(G.calls), "bOrient"), Log())
end

-- An undo that fails is tried again by itself, then by walkto_stop, and no walk starts before it worked.
do
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    G.broken.SetCinematicMode, G.broken.SetLifeSpan = 4, 1
    Say("walkto_stop")
    Check("an undo that fails is not taken as done", #Moves() == 1 and LeftBehind() ~= nil)
    local Text = Say("walkto 0 0 0")
    Check("no walk starts over an undo that failed", Has(Text, "refused") and #Moves() == 1, Text)
    Text = Say("walkto_info")
    Check("walkto_info still shows how the last walk ended, and why none can start", Has(Text, "last walk: stopped by walkto_stop")
        and Has(Text, "refused now: the last walk is not fully undone"), Text)
    Fake.Run(10)
    Check("an undo that failed twice works at a later try", #Moves() == 1 and LeftBehind() == nil, LeftBehind())
    Check("no timer runs on once it worked", #Moves() == 1 and #Fake.queue == 0)

    Fresh()
    Say("walkto 0 0 0")
    G.broken.SetLifeSpan = 1
    Say("walkto_stop")
    Text = Say("walkto 0 0 0")
    Check("no walk starts while only the walking controller is left", Has(Text, "refused") and #Moves() == 1, Text)
    Fake.Run(2)
    Check("the walking controller is destroyed at the next try", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    Fresh()
    Say("walkto 0 0 0")
    G.immortal = true
    Text = Say("walkto_stop")
    Check("a life span that did not take is not taken as destroyed", Has(Text, "the walking controller NOT UNDONE: SetLifeSpan ran"), Text)
    G.immortal = nil
    Fake.Run(2)
    Check("and it is set again", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    Fresh()
    Say("walkto 0 0 0")
    G.deaf = true
    Text = Say("walkto_stop")
    Check("SetCinematicMode(false) reaching no character is not taken as done", Has(Text, "IsInCinematicMode is still true"), Text)
    G.deaf = nil
    Fake.Run(2)
    Check("and it is called again", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    Fresh()
    Say("walkto 0 0 0 nostick")
    Fake.Run(1)
    Replace(NewPawn())
    G.broken.SetCinematicMode = 1
    Fake.Run(3)
    Check("a new character and a SetCinematicMode that failed once: the stick is still let go", #Moves() == 1
        and LeftBehind() == nil, LeftBehind())
    Check("and the log shows the new character's mode, the old one being gone",
        Logged("cinematic mode: off (IsInCinematicMode false, IsMoveInputIgnored false"), Log())

    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    Fake.PC.state.fields.Pawn = NewPawn()
    G.deaf = true
    Fake.Run(0.5)
    Check("with another pawn possessed, it is her own character that is asked whether it left cinematic mode",
        Logged("cinematic mode NOT UNDONE"), Log())
    G.deaf = nil
    Fake.Run(2)
    Check("and her own character is let go at the next try", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    -- Her controller goes and she stays, and another one has her only after a while.
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    local Pawn = Fake.PC.state.fields.Pawn
    Gone(Fake.PC)
    Fake.Run(2.5)
    Check("without a controller she can't leave cinematic mode, and that is not taken as done",
        Logged("cinematic mode NOT UNDONE: her player controller is gone, and there is no new one yet"), Log())
    Fake.PC = NewPlayer(Pawn)
    Fake.Run(1)
    Check("a controller that comes 2.5 s later lets her go at the next try", #Moves() == 1 and LeftBehind() == nil, LeftBehind())
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    Pawn = Fake.PC.state.fields.Pawn
    Gone(Fake.PC)
    Fake.Run(20)
    Fake.PC = NewPlayer(Pawn)
    Say("walkto_stop")
    Check("one that comes after the last try does at walkto_stop", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    Fresh()
    Say("walkto 0 0 0")
    G.broken.SetCinematicMode = true
    Say("walkto_stop")
    Fake.Run(60)
    Check("an undo that keeps failing is not tried for ever", #Moves() == 1 and #Fake.queue == 0 and LeftBehind() ~= nil)
    local _, Tries = Log():gsub("cinematic mode NOT UNDONE", "")
    Check("but five times more, and then the log says what to type", Tries == 6 and Has(Fake.log[#Fake.log], "walkto_stop"), Log())
    G.broken = {}
    Say("walkto_stop")
    Check("walkto_stop then tries it again", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    G.broken.SetLifeSpan = 1
    Say("walkto_stop")
    Say("walkto_stop")
    Say("walkto 0 0 0")
    Fake.Run(20)
    Check("a try left over from the last walk leaves the next one alone", #Moves() == 2 and Logged("arrived")
        and LeftBehind() == nil, LeftBehind() or Log())

    Fresh()
    Say("walkto 0 0 0")
    G.stuck = "bOrientRotationToMovement"
    Say("walkto_stop")
    G.stuck = nil
    Fake.Run(2)
    Check("a turning that did not go back is put back at the next try", #Moves() == 1 and LeftBehind() == nil, LeftBehind())

    Fresh()
    Say("walkto 0 0 0")
    G.fullDisk = true
    Fake.Run(20)
    Check("a log that can't be written keeps nothing from being undone", #Moves() == 1 and not G.ais[1].state.moving
        and LeftBehind() == nil, LeftBehind())
    Fresh()
    Say("walkto 0 0 0")
    pcall(Fake.commands.walkto_stop, "walkto_stop", {}, setmetatable({ __fake = true }, { __index = function(_, Key)
        if Key == "type" then return function() return "FOutputDevice" end end
        return function() error("broken in this test", 0) end
    end }))
    Check("nor does a console that can't be written to", #Moves() == 1 and LeftBehind() == nil, LeftBehind())
end

-- Where a walk is refused: it says so, and nothing in the game is changed or loaded.
for _, Case in ipairs({
    { "the daily challenge", "refused: this is the daily challenge", function() G.challenge = true end },
    { "a daily challenge that can't be ruled out", "could not read whether this is the daily challenge", function() G.broken.IsChallengeModeActive = true end },
    { "the Tower's first biome", "Tower", function() G.biome = 13 end },
    { "the Tower's open biome", "Tower", function() G.biome = 14 end },
    { "a biome that can't be read", "the biome could not be read", function() G.broken.GetCurrentBiome = true end },
    { "no biome yet, as on the title screen", "start a cycle", function() G.biome = 0 end },
    { "the game's own bot", "tourist__player__ai__enabled", function() G.bot = true end },
    { "co-op", "refused: this is co-op", function() G.coop = true end },
    { "co-op that can't be ruled out", "could not read whether this is co-op", function() G.broken.IsMultiplayer = true end },
    { "no character", "no player character", function() Fake.PC.state.fields.Pawn = nil end },
    { "a character without the game's cinematic mode", "does not answer IsInCinematicMode", function() G.broken.IsInCinematicMode = true end },
    { "a cinematic of the game's", "cinematic", function() Fake.PC.state.fields.Pawn.state.cinematic = true end },
    { "in the air", "ground", function() G.ground = false end },
    { "a ground test that fails", "IsMovingOnGround did not answer", function() G.broken.IsMovingOnGround = true end },
    { "a position that can't be read", "position", function() G.broken.K2_GetActorLocation = true end },
}) do
    Fresh()
    Case[3]()
    local Text = Say("walkto 0 0 0")
    Check(Case[1] .. " is refused, with the reason", Has(Text, "refused") and Has(Text, Case[2]), Text)
    Check(Case[1] .. ": nothing is changed", Has(Text, "refused") and #G.calls == 0 and #G.loads == 0 and #Fake.queue == 0,
        table.concat(G.calls, " > "))
    local Broken = next(G.broken)
    if Broken and Broken ~= "K2_GetActorLocation" then
        Check(Case[1] .. ": walkto and walkto_info show the error", Has(Text, "broken in this test")
            and Has(Say("walkto_info"), "broken in this test"), Text)
    end
end
for _, Case in ipairs({
    { "a bot switch that isn't there", function() Fake.paths[TWEAKABLES] = nil end, "attempt to index a nil value" },
    { "a bot switch that can't be read", function() G.broken.GetTweakableValueBool = true end, "broken in this test" },
}) do
    Fresh()
    Case[2]()
    local Text = Say("walkto 0 0 0")
    Check(Case[1] .. " is shown, with the error", Text:find("the game's bot [^\n]*" .. Case[3]) ~= nil, Text)
    Fake.Run(20)
    Check(Case[1] .. " doesn't keep her from walking", Logged("arrived") and LeftBehind() == nil, LeftBehind() or Log())
end
do
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    local Before = #G.calls
    local Text = Say("walkto 100 100 0")
    Check("a second walk is refused while one runs", Has(Text, "refused: a walk is already running") and #G.calls == Before, Text)
    Fake.Run(20)
    Check("the first walk goes on to its own goal", Logged("arrived") and Flat(G.pos, { X = 0, Y = 0 }) < 51, G.pos.X)
end

-- The commands' words ---------------------------------------------------------------------------------

for _, Case in ipairs({
    { "walkto 100 -200 300.5", "CinematicMoveToLocation((100, -200, 300.5), 50, true)", false },
    { "walkto 100 -200 300.5 20", "CinematicMoveToLocation((100, -200, 300.5), 20, true)", false },
    { "walkto 100 -200 300.5 direct", "CinematicMoveToLocation((100, -200, 300.5), 50, false)", false },
    { "walkto 100 -200 300.5 20 PATH", "CinematicMoveToLocation((100, -200, 300.5), 20, true)", false },
    { "walkto 100 -200 300.5 20 direct NoStick", "CinematicMoveToLocation((100, -200, 300.5), 20, false)", true },
    { "walkto 100 -200 300.5 nostick stick", "CinematicMoveToLocation((100, -200, 300.5), 50, true)", false },
    { "walkto (100, -200, 300)", "CinematicMoveToLocation((100, -200, 300), 50, true)", false },
    { "walkto 100, -200, 300 20", "CinematicMoveToLocation((100, -200, 300), 20, true)", false },
}) do
    Fresh()
    local Text, Path = Say(Case[1]), Case[2]:find("true)", 1, true)
    Check(Case[1] .. " asks for that move", Moves()[1] == Case[2], Moves()[1])
    Check(Case[1] .. " says what was asked for, and which way she goes", Has(Text, Path and "with pathfinding" or ", straight")
        and Has(Text, Case[3] and "stick ignored" or "stick left on") and Has(Text, Path and "4, a path to the goal" or "2, a straight line"), Text)
    Check(Case[1] .. (Case[3] and " holds the stick" or " leaves the stick alone"),
        #Moves() == 1 and (Fake.PC.state.holds == 1) == Case[3], G.calls[1])
    Say("walkto_stop")
    Check(Case[1] .. ", then walkto_stop: nothing is left behind", #Moves() == 1 and LeftBehind() == nil, LeftBehind())
end
for _, Text in ipairs({ "walkto", "walkto 1 2", "walkto a b c", "walkto 1 2 x", "walkto 1 2 3 4 5", "walkto 1 2 3 0",
    "walkto 1 2 3 -20", "walkto 1 2 3 5000", "walkto 1 2 3 fast", "walkto 1e999 2 3", "walkto 1 2 nan", "walkto 1 2 1e9",
    "walkto 1234,5 200 300", "walkto (100,-200,300)" }) do
    Fresh()
    local Answer = Say(Text)
    Check(Text .. " shows how walkto is used and does nothing", Has(Answer, "walkto X Y Z") and #G.calls == 0 and #G.loads == 0, Answer)
end

do
    Fresh()
    local Text = Say("walkto_back")
    Check("walkto_back without a mark says so", Has(Text, "walkto_mark") and #G.calls == 0 and #G.loads == 0, Text)
    G.pos = { X = 120.25, Y = -40.5, Z = 90 }
    Say("walkto_mark")
    Check("walkto_mark changes nothing in the game", Fake.commands.walkto_mark ~= nil and #G.calls == 0 and #Fake.queue == 0)
    for i, Extra in ipairs({ "", " direct", " 20 nostick" }) do
        G.pos = { X = 3000, Y = 0, Z = 0 }
        Say("walkto_back" .. Extra)
        Fake.Run(20)
        local Want = "CinematicMoveToLocation((120.25, -40.5, 90), " .. ({ "50, true)", "50, false)", "20, true)" })[i]
        Check("walkto_back" .. Extra .. " goes to the mark, time " .. i, Moves()[i] == Want, Moves()[i])
    end
    Text = Say("walkto_back sideways")
    Check("walkto_back with a word it doesn't know shows how it is used", Has(Text, "walkto_back [") and #Moves() == 3, Text)
    G.broken.K2_GetActorLocation = true
    Text = Say("walkto_mark")
    G.broken = {}
    G.pos = { X = 3000, Y = 0, Z = 0 }
    Say("walkto_back")
    Check("a mark that can't be set says so and keeps the old one", Has(Text, "position")
        and Moves()[4] == "CinematicMoveToLocation((120.25, -40.5, 90), 50, true)", Text)
end

do
    local Text
    for Spaces = 1, 3 do
        Fresh()
        Say("walkto 0 0 0")
        Fake.Run(1)
        Text = Say("walkto_stop" .. (" "):rep(Spaces))
        Check("walkto_stop with spaces after it stops the walk too: " .. Spaces, #Moves() == 1 and Logged("stopped by walkto_stop")
            and LeftBehind() == nil, Text)
    end
    Check("walkto_stop says how far she was from the goal, and where", Logged("stopped by walkto_stop, 28")
        and Logged(" units from the goal; she was at (28"), Log())
    G.pos.Z = 700
    Say("walkto 0 0 0")
    Text = Say("walkto_stop")
    Check("and that she was above it", Has(Text, "(and 700 up) from the goal"), Text)
end

-- What the README's test steps go by: where the mark is and how far, whether a walk can start, how far she went and
-- how fast. The way is 1500 units in X and 2000 in Y, so 2500, and she stops 50 before its end.
do
    Fresh()
    G.pos = { X = 500, Y = 1000, Z = 90 }
    local Text = Say("walkto_mark")
    Check("walkto_mark shows the mark", Has(Text, "(500, 1000, 90)"), Text)
    G.pos = { X = 2000, Y = 3000, Z = 90 }
    Text = Say("walkto_info")
    Check("walkto_info shows how far the mark is, and that a walk can start", Has(Text, "(500, 1000, 90), 2500 units")
        and Has(Text, "a walk can start here"), Text)
    Text = Say("walkto_speed 1")
    Check("walkto_speed 1 shows the pace it set", Has(Text, "1.00"), Text)
    Text = Say("walkto_back direct")
    Check("the start shows how far it is, and what the game answered", Has(Text, "2500 units") and Has(Text, "false -> true")
        and Has(Text, "PathMoveInputScale 1.00") and Has(Text, "2, under way"), Text)
    Fake.Run(5)
    Text = Say("walkto_info")
    Check("the end shows how far she went, and how fast: 900 units a second, and less on average, as she stopped before the last look",
        Has(Text, "2450 units covered") and Text:find("8%d%d units a second") and Has(Text, "900 at most"), Text)
end

-- The pace.
local function PaceNow() return G.ais[#G.ais] and G.ais[#G.ais].state.follower.state.fields.PathMoveInputScale end
do
    local Text
    Fresh()
    Say("walkto 0 0 0")
    Check("without walkto_speed she walks at her own walking pace, not at the Blueprint's 0.3", #Moves() == 1 and PaceNow() == 0.22, PaceNow())
    Check("walkto_speed alone shows it, and what it is in units a second", Has(Say("walkto_speed"), "0.22 of her run, 198 units a second"),
        Say("walkto_speed"))
    Fake.Run(1)
    Text = Say("walkto_speed 1")
    Check("walkto_speed during a walk works at once, and says so", PaceNow() == 1 and Has(Text, "the walk under way: PathMoveInputScale 1.00"), Text)
    Fake.Run(4)
    Check("at pace 1 she covers the rest in under 4 s", Logged("arrived"), G.pos.X)
    G.pos = { X = 3000, Y = 0, Z = 0 }
    Say("walkto 0 0 0")
    Check("walkto_speed lasts for the next walk, and comes before the move, as a run's gait does, the wish for it first", PaceNow() == 1
        and Has(table.concat(G.calls, " > "), "PathMoveInputScale = 1 > TargetGroundMovementType = 3 > MulticastSetGroundMovementType(3) > "
        .. "CinematicMoveToLocation"), table.concat(G.calls, " > "))
    Say("walkto_stop")
    Say("walkto_speed 0.65")
    Check("walkto_speed alone shows the pace", Has(Say("walkto_speed"), "0.65"))
    Say("walkto_speed 1")
    for _, Bad in ipairs({ "0", "-1", "1.5", "fast", "nan" }) do
        Text = Say("walkto_speed " .. Bad)
        G.pos = { X = 3000, Y = 0, Z = 0 }
        Say("walkto 0 0 0")
        Check("walkto_speed " .. Bad .. " is not taken", Has(Text, "walkto_speed [") and PaceNow() == 1, Text)
        Say("walkto_stop")
    end

    Fresh()
    Say("walkto 0 0 0")
    Say("walkto_speed 0.05")
    Fake.Run(80)
    Check("a walk slowed down on its way is given the time it needs", Logged("arrived"), Log())
    Fresh()
    Say("walkto_speed 0.05")
    Say("walkto 0 0 0")
    Fake.Run(80)
    Check("so is a walk begun at a slow pace", Logged("arrived"), Log())
    Fresh()
    G.wall, G.pushes = 60, true
    Text = Say("walkto 2900 0 2000")
    Check("a goal far above counts with its height for the time limit", Has(Text, "walking, 40 s at most"), Text)
    Say("walkto_speed 0.15")
    Fake.Run(50)
    Check("and so it does when the pace changes on the way", #Moves() == 1 and G.ais[1].state.moving and #Fake.queue == 1, Log())
    Fresh()
    G.broken["set PathMoveInputScale"] = true
    Say("walkto_speed 1")
    Text = Say("walkto 0 0 0")
    Fake.Run(12)
    Check("a pace that can't be set is said to, and she walks at the Blueprint's", Has(Text, "the pace could not be set: ") and Logged("arrived"), Log())
    Check("and with walking legs then, whatever was asked for", LegsSeen() == "walking" and not Has(table.concat(G.calls), "GroundMovementType"),
        table.concat(G.calls, " > "))
end

-- Her legs. The stand-in takes her gait frame by frame, as the game does (Frames), so this looks at what her legs do
-- in every frame of a walk, not at the calls that bring it about.
local function Gaits()
    local Count = 0
    for _, Call in ipairs(G.calls) do
        if Call:find("^MulticastSetGroundMovementType") then Count = Count + 1 end
    end
    return Count
end
-- The stick is pushed this far from now on.
local function PushTo(Far)
    Frames(Fake.PC.state.fields.Pawn)
    G.push = Far
end
do
    Fresh()
    local Start = Say("walkto 0 0 0")
    Fake.Run(20)
    local Legs = LegsSeen()
    Check("a walk has walking legs in every frame", Logged("arrived") and Legs == "walking", Legs)
    Check("its start shows her gait, which is idle", Has(Start, "\n[WalkTo] GroundMovementType 0\n"), Start)
    Check("the log shows each second what her animation went by", Logged("198 units a second; stick 0.00, bMovementAllowed true, "
        .. "GroundMovementType 0, MovementInputAndVelocityDirDiff 3"), Log())
    Fresh()
    Say("walkto 0 0 0 nostick")
    Fake.Run(20)
    Check("with the stick ignored she counts as not allowed to move, and the log shows it", Logged("arrived") and LegsSeen() == "stopping"
        and Logged("bMovementAllowed false"), Log())

    for _, PerSecond in ipairs({ 15, 20, 30, 60, 144 }) do
        Fresh()
        G.frame = 1 / PerSecond
        Say("walkto_speed 1")
        local Text = Say("walkto 0 0 0")
        Fake.Run(5)
        Legs = LegsSeen()
        local At = " at " .. PerSecond .. " frames a second"
        Check("the start of a run shows that its gait took," .. At, Has(Text, "\n[WalkTo] GroundMovementType 3\n"), Text)
        Check("a run has running legs in every frame," .. At, Logged("arrived") and Legs == "running", Legs)
        Check("after it her gait is idle again," .. At, Fake.PC.state.fields.Pawn.state.fields.GroundMovementType == 0 and LeftBehind() == nil,
            LeftBehind())
    end
    Check("the log shows that a run's gait reached her animation", Logged("GroundMovementType 3, "), Log())
    local Before = Gaits()
    Fake.Run(2)
    Check("nothing sets her gait once the walk has ended", Before > 0 and Gaits() == Before)

    -- Her animation takes her for running from 375 units a second up: 0.42 of her run is 378, 0.41 is 369.
    for _, Case in ipairs({ { "0.41", "walking" }, { "0.42", "running" } }) do
        Fresh()
        Say("walkto_speed " .. Case[1])
        Say("walkto 0 0 0")
        Fake.Run(10)
        Legs = LegsSeen()
        Check("at a pace of " .. Case[1] .. " she has " .. Case[2] .. " legs", Logged("arrived") and Legs == Case[2], Legs)
    end

    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    Say("walkto_speed 1")
    Fake.Run(0.1)
    LegsSeen()
    Fake.Run(1)
    Legs = LegsSeen()
    Check("told to run on the way, she has running legs within 0.1 s", Legs == "running", Legs)
    Say("walkto_speed 0.22")
    Fake.Run(0.15)
    LegsSeen()
    Before = Gaits()
    Fake.Run(1)
    Legs = LegsSeen()
    Check("told to walk again, she has walking legs within 0.15 s, and her gait is let be", Legs == "walking" and Gaits() == Before, Legs)

    -- The player's own stick, during a walk: its gait is theirs, and leaves running legs behind.
    Fresh()
    Say("walkto 0 0 0")
    Fake.Run(1)
    PushTo(1)
    Fake.Run(1.2)
    Check("while the player pushes the stick, her gait is the stick's", LegsSeen() == "running and walking" and Gaits() == 0, Gaits())
    Check("and the log shows that it is pushed", Logged("stick 1.00, bMovementAllowed true, GroundMovementType 3, "), Log())
    PushTo(0)
    Fake.Run(0.2)
    LegsSeen()
    Fake.Run(1)
    Legs = LegsSeen()
    Check("once it is let go she has walking legs again", Legs == "walking" and Gaits() == 1, Legs)

    -- With any gait but idle the game has her do 200 units a second at least.
    Fresh()
    Say("walkto_speed 0.05")
    Say("walkto 0 0 0")
    Fake.Run(5)
    Check("the gait of a slow walk is left alone", G.ais[1].state.moving and LegsSeen() == "walking" and Gaits() == 0, Gaits())

    -- A gait that can't be set: she walks on without it, and it isn't tried twenty times a second.
    for _, What in ipairs({ "MulticastSetGroundMovementType", "set TargetGroundMovementType", "get CurrentPlayerStatus" }) do
        Fresh()
        G.broken[What] = true
        Say("walkto_speed 1")
        local Text = Say("walkto 0 0 0")
        Fake.Run(5)
        local _, Times = Log():gsub("her gait could not be set", "")
        Check(What .. " failing: she still gets there", Logged("arrived") and LeftBehind() == nil, LeftBehind() or Log())
        Check(What .. " failing: it is said once, on the console too", Times == 1 and Has(Text, "her gait could not be set: "), Log())
    end

    -- A stick that can't be read is not one at rest.
    Fresh()
    G.broken["get MovementInputWorldSpace"] = true
    Say("walkto 0 0 0")
    Fake.Run(20)
    Check("without MovementInputWorldSpace she still gets there, and the log says that the stick could not be read", Logged("arrived")
        and Logged("; stick ?, bMovementAllowed true"), Log())
end

-- A scene of the game's that starts on the way: WalkTo only shows it.
do
    Fresh()
    local Text = Say("walkto 0 0 0")
    Check("the start shows that no scene of the game's runs", Has(Text, "IsInCinematicMode true, IsMoveInputIgnored false, IsCinematicRunning false"), Text)
    Fake.Run(1)
    G.scene, G.ais[1].state.moving = true, false
    Fake.Run(0.5)
    Check("the end shows that one does", Logged("cinematic mode: off (IsInCinematicMode false, IsMoveInputIgnored false, IsCinematicRunning true)")
        and LeftBehind() == nil, LeftBehind() or Log())
end

-- walkto_stop with nothing to stop, and walkto_info, change nothing.
do
    Fresh()
    local Text = Say("walkto_stop")
    Check("walkto_stop without a walk says so and changes nothing", Has(Text, "no walk is running") and #G.calls == 0 and #Fake.queue == 0, Text)
    Fake.PC.state.holds = 1
    Text = Say("walkto_stop")
    Check("walkto_stop without a walk shows that something else holds the stick, and leaves it",
        Has(Text, "IsMoveInputIgnored true") and #G.calls == 0 and Fake.PC.state.holds == 1, Text)
    Fake.PC.state.holds = 0
    Text = Say("walkto_info")
    Check("walkto_info shows where she is", Has(Text, "(3000, 0, 0)"), Text)
    Check("walkto_info changes nothing, and loads nothing", Has(Text, "(3000, 0, 0)") and #G.calls == 0 and #G.loads == 0, Text)
    Check("walkto_info shows what every check read", Has(Text, "checks: daily challenge false, biome 1, co-op false, "
        .. "the game's bot false, IsInCinematicMode false, IsMovingOnGround true\n"), Text)
    G.biome, G.challenge = 13, true
    Text = Say("walkto_info")
    Check("walkto_info says why a walk would be refused, and still shows every check", Has(Text, "refused now: this is the daily challenge")
        and Has(Text, "daily challenge true, biome 13, ") and Has(Text, "IsMovingOnGround true"), Text)
    G.challenge = false
    Text = Say("walkto_info")
    Check("walkto_info says why a walk would be refused, and not that one can start", Has(Text, "Tower") and not Has(Text, "can start"), Text)
    G.biome = 1
    Say("walkto 0 0 0")
    Fake.Run(1)
    local Before = #G.calls
    Check("walkto_info says that she walks", Has(Say("walkto_info"), "walking") and #G.calls == Before)
    Fake.Run(20)
    Text = Say("walkto_info")
    Check("walkto_info shows how the last walk ended", Has(Text, "arrived"), Text)
    G.ground = false
    Say("walkto 0 0 0")
    Text = Say("walkto_info")
    Check("after a refused walk it shows the refusal, not the walk before it", Has(Text, "last walk: refused: Selene is not standing on the ground")
        and not Has(Text, "arrived"), Text)

    Fresh()
    Fake.PC = nil
    Text = Say("walkto_info")
    Check("walkto_info answers without a player, as in the main menu", Has(Text, "0.1.2") and Has(Text, "character"), Text)
    Text = Say("walkto_mark")
    Check("walkto_mark without a player says so", Has(Text, "position"), Text)
    Text = Say("walkto 0 0 0")
    Check("walkto without a player is refused", Has(Text, "refused") and #G.calls == 0, Text)
end

Check("every line printed in all of this has its end", not Unended, Unended)

Fake.print(string.format("wt-tests: %d passed, %d failed", Passed, Failed))
os.exit(Failed == 0 and 0 or 1)
