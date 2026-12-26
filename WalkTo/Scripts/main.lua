-- WalkTo 0.1.2 (26 Dec 2026): walks Selene to a chosen point with the game's own functions.
--   0.1.2: a line "WalkTo : 0" in Mods/mods.txt switches the mod off (mods_switch.lua). Not run in game yet, nor
--          was 0.1.1: docker compose run --rm wt-tests runs it on a stand-in for UE4SS.
--   0.1.1: her legs match her speed: the stick stays on unless nostick is given, the pace is that of her own walk,
--          and a fast walk has the gait of a run.
--   0.1.0: walkto, walkto_mark, walkto_back, walkto_speed, walkto_stop, walkto_info. Run in game once.
--
-- The game has a tool for this: a cinematic AI controller that moves her without taking her from the player
-- controller (returnal-save-editor, research/reverse-engineering/README.md, RE-274). The game itself only
-- uses it at the co-op lobby device. It works in cinematic mode alone: outside it her speed limit is 0 while
-- the stick is idle. A walk makes these calls, prints what each one gave, and undoes them however it ends:
--   PlayerController:SetCinematicMode(true, false, false, false, false)  cinematic mode on, the stick left on
--   CharacterMovement.bOrientRotationToMovement = true                   she faces where she goes
--   a BP_CinematicPlayerAIController spawned, and SetPlayerController    a move without it crashes the game
--   its PathFollowingComponent.PathMoveInputScale = the pace             a share of her run
--   Controller:CinematicMoveToLocation(goal, radius, pathfinding), then IsCinematicMoving some 20 times a second
--   SetCinematicMode(false, false, false, true, false), bOrientRotationToMovement as it was, SetLifeSpan(0.01)
-- In cinematic mode the game does not catch a fall, so a walk ends once she has been off the ground for a second,
-- in two biomes for a quarter of one.
-- Her legs go by the stick too. While it is ignored she counts as not allowed to move, so her legs stop and start all
-- the way: that is what nostick does. And it is idle while a walk moves her, so a run has its gait set, at its start
-- and at every look: TargetGroundMovementType = 3, MulticastSetGroundMovementType(3). The game takes that back itself.
--
-- A walk is a cheat: in cinematic mode she takes no damage and enemies don't see her. All she can do then is
-- walk and look, and no menu opens; the console does. Refused in the daily challenge, in the Tower and in
-- co-op. Keep Steam offline and use a separate save folder (-saveddirsuffix=<name>). No hooks, no keys, and
-- no file, save or flag writes.
--
--   walkto X Y Z [RADIUS] [path|direct] [stick|nostick]   walk to a position
--   walkto_mark                                           keep where you stand as the mark
--   walkto_back [RADIUS] [path|direct] [stick|nostick]    walk to the mark
--   walkto_speed [PACE]   the pace, a share of her run above 0 and up to 1; alone it shows it
--   walkto_stop           end the walk, and undo what a walk left behind
--   walkto_info           position, mark, state and the last result; changes nothing

do local Ok, Switch = pcall(require, "mods_switch") if not Ok then print("mods_switch.lua could not be loaded, so mods.txt can't switch this mod off: " .. tostring(Switch) .. "\n") elseif Switch.Off() then return end end

local TAG = "[WalkTo]"
local VERSION = "0.1.2"
-- The Blueprint class. The native one, /Script/Returnal.CinematicPlayerAIController, has a pace of 0.
local AI_ASSET = "/Game/Cinematics/BP_CinematicPlayerAIController.BP_CinematicPlayerAIController"
local AI_CLASS = AI_ASSET .. "_C"
local GAMEPLAY_STATICS = "/Script/Engine.Default__GameplayStatics"
local HELPERS = "/Script/Returnal.Default__TouristHelperLibrary"
local MULTIPLAYER = "/Script/Returnal.Default__TouristMultiplayerStatics"
local CINEMATICS = "/Script/Returnal.Default__CinematicsBlueprintLibrary"
local TWEAKABLES = "/Script/Returnal.Default__HMQTweakableBlueprintLibrary"
local BOT = "tourist__player__ai__enabled" -- the switch of the game's own bot, which PlayerAI turns (RE-273)
local TOWER_BIOMES = { [13] = true, [14] = true } -- TimelessTower and TimelessTower_Open (RE-076)

local RADIUS = 50       -- how near the path's end counts as there, in units; the game's own walk uses 20
local OWN_PACE = 0.3    -- the Blueprint's PathMoveInputScale, which a walk keeps where its own can't be set
local RUN_SPEED = 900   -- her speed limit in cinematic mode, units a second
local WALK_PACE = 0.22  -- her own walk is 200 units a second, and her walking legs fit 160 to 220
local RUN_FROM = 375    -- units a second from which her animation takes her for running (its AnimWalkSpeed)
local WALKING, RUNNING = 1, 3 -- EGroundMovementType, her gait; 0 is idle
local FARTHEST = 1000000 -- the engine's world ends a little past this
local HALF_HEIGHT = 100 -- a position is the middle of her body, this far above the floor (RE-182)
local FALL_S = 1        -- off the ground this long ends a walk: 16 m down, by the player's gravity (RE-179)
-- In the Crimson Wastes (4) and the Fractured Wastes (7) a pit's own kill volume acts once, as she enters it, and
-- not in cinematic mode. By the shipped rooms she can be in one after 0.39 s, so there a walk ends before that.
local PIT_FALL_S = { [4] = 0.25, [7] = 0.25 }
local POLL_MS = 33      -- the game's own walk asks as often (RE-274); with the wait for the next frame, some 20 looks a second
local MOST_S = 0.2      -- the most that passes for the walk between two looks, however long the game stood still
local RETRY_MS, RETRIES = 1000, 5

local Mark = nil -- where walkto_mark was typed
local Pace = WALK_PACE -- what walkto_speed set
local Walk = nil -- the walk under way
local Last = nil -- how the last walk ended
-- What a walk has changed and not undone yet, in the order it is undone: { what =, undo = }. undo returns
-- what it did, and raises an error while the change is still there.
local Undo = {}

-- Small helpers ------------------------------------------------------------------------------

-- Ar, the console's output device, lives only as long as its command's handler: later lines pass nil and
-- go to UE4SS.log alone. A line that can't be written, as on a full disk, must not keep an undo from running.
local function Out(Ar, Message)
    local Line = TAG .. " " .. Message
    pcall(print, Line .. "\n")
    pcall(function()
        if type(Ar) == "userdata" and Ar:type() == "FOutputDevice" then Ar:Log(Line) end
    end)
end

-- An error as one line. UE4SS puts a stack traceback behind each one it raises, which goes; the text before it stays
-- whole, because its first line can be empty or say nothing yet. From here on pcall gives its errors like that.
local function OneLine(Err) return (tostring(Err):gsub("\nstack traceback:.*", ""):gsub("%s+", " ")) end
local function pcall(F, ...) return xpcall(F, OneLine, ...) end

-- What F returns, or nil when it raises an error.
local function Attempt(F)
    local Ok, Result = pcall(F)
    if Ok then return Result end
    return nil
end

-- One of the calls a walk can't do without: what it returns, or an error that names it.
local function Call(Name, F)
    local Ok, Result = pcall(F)
    if not Ok then error(Name .. " failed: " .. tostring(Result), 0) end
    return Result
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function Find(Path)
    local Object = Attempt(function() return StaticFindObject(Path) end)
    return Valid(Object) and Object or nil
end

-- An object of the game's to come back to later. Once it is gone its address can go to another object, so
-- its name is kept too (TowerCoop 0.6.4). Kept gives the object while it is still the same one, else nil.
local function Keep(Object)
    return { object = Object, name = Object:GetFullName(), address = Object:GetAddress() }
end
local function Kept(K)
    return Attempt(function() return K.object:IsValid() and K.object:GetFullName() == K.name and K.object or nil end)
end

-- F on the game thread after Ms milliseconds (a whole number); ExecuteWithDelay is only the fallback, as in
-- MegaDebug.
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

local function Controller()
    for _, Name in ipairs({ "BP_PlayerController_C", "TouristPlayerController", "PlayerController" }) do
        local Player = Attempt(function() return FindFirstOf(Name) end)
        if Valid(Player) then return Player end
    end
    return nil
end

local function PawnOf(Player)
    local Pawn = Attempt(function() return Player.Pawn end)
    return Valid(Pawn) and Pawn or nil
end

local function InCinematicMode(Pawn) return Attempt(function() return Pawn:IsInCinematicMode() end) end
local function StickIgnored(Player) return Attempt(function() return Player:IsMoveInputIgnored() end) end
local function OnGround(Pawn) return Attempt(function() return Pawn.CharacterMovement:IsMovingOnGround() end) end

-- What can keep the stick from her, as the game answers it. IsCinematicRunning: a scene of the game's own.
local function Holds(Player, Pawn)
    return string.format("IsInCinematicMode %s, IsMoveInputIgnored %s, IsCinematicRunning %s", tostring(InCinematicMode(Pawn)),
        tostring(StickIgnored(Player)), tostring(Attempt(function() return Find(CINEMATICS):IsCinematicRunning(Player) end)))
end

-- A vector of the game's as a table of our own, or nil.
local function Spot(Vector)
    local X, Y, Z = Vector.X, Vector.Y, Vector.Z
    if type(X) ~= "number" or type(Y) ~= "number" or type(Z) ~= "number" then return nil end
    return { X = X, Y = Y, Z = Z }
end

local function Location(Actor) return Attempt(function() return Spot(Actor:K2_GetActorLocation()) end) end

local function Fmt(P) return string.format("(%.0f, %.0f, %.0f)", P.X, P.Y, P.Z) end

local function Num(Value) return type(Value) == "number" and string.format("%.2f", Value) or "?" end

local function Flat(A, B) return math.sqrt((A.X - B.X) ^ 2 + (A.Y - B.Y) ^ 2) end
local function Far(A, B) return math.sqrt(Flat(A, B) ^ 2 + (A.Z - B.Z) ^ 2) end

-- How far the player pushes the stick, 0 to 1, as the game had it in the last frame; nil when it can't be read.
local function Push(Pawn) return Attempt(function() return Flat(Pawn.MovementInputWorldSpace, { X = 0, Y = 0 }) end) end

-- How far B is from A: over the ground, and in height where that matters.
local function Gap(A, B)
    local Up = B.Z - A.Z
    return string.format("%.0f units", Flat(A, B))
        .. (math.abs(Up) >= 50 and string.format(" (and %.0f %s)", math.abs(Up), Up > 0 and "up" or "down") or "")
end

-- The walking controller's class, and how it was found: the game only uses it at the co-op lobby device, so
-- it is seldom in memory. LoadAsset takes the asset's object path, not its package's.
local function WalkingClass()
    local Class = Find(AI_CLASS)
    if Class then return Class, "BP_CinematicPlayerAIController_C was in memory" end
    local Said = {}
    for _, Path in ipairs({ AI_ASSET, AI_CLASS }) do
        local Ok, Object, Found, Loaded = pcall(LoadAsset, Path)
        Class = Find(AI_CLASS)
        if Class then return Class, "BP_CinematicPlayerAIController_C was not in memory; LoadAsset loaded it by " .. Path end
        Said[#Said + 1] = Path .. ": " .. (Ok and string.format("found %s, loaded %s", tostring(Found), tostring(Loaded)) or tostring(Object))
    end
    return nil, "BP_CinematicPlayerAIController_C is not in memory, and LoadAsset did not bring it (" .. table.concat(Said, "; ") .. ")"
end

-- Where a walk is refused --------------------------------------------------------------------

-- Why no walk can start now, or nil and the biome. It only reads, and prints what each check gave, or the error in its
-- place. What can't be read is refused too, but for the bot's switch: the daily challenge and the Tower feed online
-- leaderboards, and what cinematic mode does to a co-op partner's game isn't read.
local function Refusal(Ar, Player, Pawn)
    if Walk then return "a walk is already running (walkto_stop ends it)" end
    if #Undo > 0 then return "the last walk is not fully undone (walkto_stop tries again)" end
    if not Pawn then return "there is no player character yet: start a cycle first" end
    local Gave = {}
    local function Ask(Name, F)
        local Ok, Result = pcall(F)
        Gave[#Gave + 1] = Name .. " " .. tostring(Result)
        if Ok then return Result end
        return nil
    end
    local Challenge = Ask("daily challenge", function() return FindFirstOf("SocialChallengeManager"):IsChallengeModeActive() end)
    local Biome = Ask("biome", function() return tonumber(Find(HELPERS):GetBiomeManager(Player):GetCurrentBiome()) end)
        or Ask("biome", function() return tonumber(FindFirstOf("BiomeManager"):GetCurrentBiome()) end)
    local Coop = Ask("co-op", function() return Find(MULTIPLAYER):IsMultiplayer(Player) end)
    local Bot = Ask("the game's bot", function() return Find(TWEAKABLES):GetTweakableValueBool(FName(BOT), false, {}) end)
    local Cinematic = Ask("IsInCinematicMode", function() return Pawn:IsInCinematicMode() end)
    local Grounded = Ask("IsMovingOnGround", function() return Pawn.CharacterMovement:IsMovingOnGround() end)
    Out(Ar, "checks: " .. table.concat(Gave, ", "))
    if Challenge ~= false then
        return Challenge and "this is the daily challenge" or "could not read whether this is the daily challenge"
    end
    if Biome == nil then return "the biome could not be read (are you in a cycle?)" end
    if Biome == 0 then return "there is no biome yet: start a cycle first" end
    if TOWER_BIOMES[Biome] then return "this is the Tower of Sisyphus" end
    if Coop ~= false then return Coop and "this is co-op" or "could not read whether this is co-op" end
    -- With the bot on, the game hands the path to the bot's input instead, and drops that while the stick is ignored:
    -- with nostick she would stand still. With the stick on nobody has tried it, so it is refused too.
    if Bot then return "the game's own bot is on: " .. BOT .. " (with the mod PlayerAI, playerai off turns it off)" end
    if Cinematic ~= false then
        return Cinematic and "the game already has Selene in cinematic mode"
            or "this character does not answer IsInCinematicMode, so it can't be walked"
    end
    if Grounded ~= true then
        return Grounded == false and "Selene is not standing on the ground" or "IsMovingOnGround did not answer"
    end
    if not Location(Pawn) then return "Selene's position could not be read" end
    return nil, Biome
end

-- Undoing a walk -----------------------------------------------------------------------------

-- The mode goes with its player controller in a level change. A controller that stays with a new character
-- still holds the stick, so the call is made for it too. While the walk's own character is there it is the one
-- asked, whatever the controller possesses by then: the game's call reaches it. If that leaves her in the mode, it is
-- made on the controller that has her now: the walk's may be gone, or destroyed and not collected yet, when it
-- still counts as valid and a call on it runs nothing. The engine lets the stick go only if it was this mode that
-- held it.
local function LeaveCinematicMode(W)
    local Player, Own = Kept(W.player), Kept(W.pawn)
    local Ok, Err = false, "her player controller is gone, and there is no new one yet"
    local function Leave() Ok, Err = pcall(function() Player:SetCinematicMode(false, false, false, true, false) end) end
    if Player then Leave() end
    local Now = InCinematicMode(Own) ~= false and Attempt(function() return Own.Controller end)
    if Valid(Now) then
        Player = Now
        Leave()
    end
    local Pawn = Own or PawnOf(Player)
    local On, Ignored = InCinematicMode(Pawn), StickIgnored(Player)
    if On then error(Ok and "SetCinematicMode(false) ran, but IsInCinematicMode is still true" or tostring(Err), 0) end
    if not Player then return "gone with its player controller" end
    if not Ok and (On == nil or Ignored ~= false) then error(tostring(Err), 0) end
    return "off (" .. Holds(Player, Pawn) .. ")"
end

local function TurnAsBefore(W)
    local Pawn = Kept(W.pawn)
    if not Pawn then return "gone with the character" end
    local Movement = Pawn.CharacterMovement
    Movement.bOrientRotationToMovement = W.turning
    if Movement.bOrientRotationToMovement ~= W.turning then error("the value did not take", 0) end
    return "back to " .. tostring(W.turning)
end

-- K2_DestroyActor does nothing on a controller: AController's own is empty. One that stays with its move under way goes
-- on pushing her, outside cinematic mode into the same input as the stick. By its life span the game destroys it in the
-- next frames, and GetLifeSpan shows that it will. One the game destroyed itself, as when the biome changes, can still
-- count as valid, and calls on it run nothing.
local function DestroyWalker(W)
    local AI = Kept(W.ai)
    if not AI or AI.bActorIsBeingDestroyed == true then return "already gone" end
    AI:SetLifeSpan(0.01)
    if AI:GetLifeSpan() <= 0 then error("SetLifeSpan ran, but GetLifeSpan is still 0", 0) end
    return "destroyed"
end

-- Undoes what is left to undo. What fails stays in the list: it is tried again a second later, a few times,
-- and by walkto_stop.
local function Restore(Ar, Tries)
    local Left = {}
    for _, Step in ipairs(Undo) do
        local Ok, Said = pcall(Step.undo)
        Out(Ar, Step.what .. (Ok and ": " or " NOT UNDONE: ") .. tostring(Said))
        if not Ok then Left[#Left + 1] = Step end
    end
    Undo = Left
    if #Left == 0 then return end
    local Again = Tries > 0 and pcall(Later, RETRY_MS, function()
        if Undo == Left then Restore(nil, Tries - 1) end
    end)
    Out(Ar, Again and "trying again in a second" or "not everything is undone: type walkto_stop to try again")
end

local function End(Ar, Why)
    local W = Walk
    Walk = nil
    if W.time then
        local Seconds = math.max(W.time, 0.001)
        local Average = W.covered / Seconds
        Why = string.format("%s; she was at %s, %.1f s, %.0f units covered, %.0f units a second on average, %.0f at most", Why,
            Fmt(W.at), Seconds, W.covered, Average, math.max(W.top, Average))
    end
    Last = Why
    Out(Ar, Why)
    Restore(Ar, RETRIES)
end

-- A walk -------------------------------------------------------------------------------------

-- The most time a walk may take: three times a straight walk at this pace, and 10 s.
local function TimeFor(Units, Share) return 10 + 3 * Units / (RUN_SPEED * math.max(Share, 0.01)) end

-- Gives the walking controller the pace, and says what it has then. W.pace is the one she walks at.
local function SetPace(W, AI)
    local Ok, Share, Ease = pcall(function()
        local Follower = AI.PathFollowingComponent
        Follower.PathMoveInputScale = Pace
        return Follower.PathMoveInputScale, Follower.PathMoveInputScaleTransitionDuration
    end)
    if not (Ok and type(Share) == "number") then return "the pace could not be set: " .. tostring(Share) end
    W.pace = Share
    return string.format("PathMoveInputScale %s, eased into over %s s", Num(Share), Num(Ease))
end

-- Her animation picks her legs by her gait, which the game takes from the stick: idle, while a walk moves her. So a run
-- has its gait set here, before it starts and at every look. The gait the stick asks for (TargetGroundMovementType) is
-- set first: as the game finds that one changed back to idle, it keeps the gait 0.04 s longer, and else it drops the
-- gait before her animation reads it. It always ends by itself, so there is nothing to undo.
-- Running legs, those of the player's own stick too, go on until gait 1: that is set once, when a walk is to have walking
-- ones. Not at every look, as with any gait but idle she does 200 units a second at least.
local function Legs(Ar, W, Pawn)
    if W.lame then return end
    local Ok, Err = pcall(function()
        local Gait, Run = Pawn.CurrentPlayerStatus.GroundMovementType, W.pace * RUN_SPEED >= RUN_FROM
        W.ran = W.ran or Gait == RUNNING
        if not Run and (not W.ran or Gait == RUNNING) then return end
        Gait = Run and RUNNING or WALKING
        Pawn.TargetGroundMovementType = Gait
        Pawn:MulticastSetGroundMovementType(Gait)
        W.ran = Run
    end)
    if Ok then return end
    W.lame = true
    Out(Ar, "her gait could not be set: " .. tostring(Err))
end

-- What her animation went by in the last frame. Where she may not move her legs stop, and gait 3 has them run. The
-- angle is the one between her way and the stick when it was last pushed: from 85 up it can have a run play turns.
local function Animated(Pawn)
    return Attempt(function()
        local Status = Pawn.CurrentPlayerStatus
        return string.format("stick %s, bMovementAllowed %s, GroundMovementType %s, MovementInputAndVelocityDirDiff %.0f",
            Num(Push(Pawn)), tostring(Status.bMovementAllowed), tostring(Status.GroundMovementType), Status.MovementInputAndVelocityDirDiff)
    end) or "CurrentPlayerStatus could not be read"
end

-- What the game says of the path, its kind and where it ends, kept in W for the walk's end: that is where she
-- stops. It gives the end on the floor. Without a path, as while it looks for the way anew, the kind is 0 or 1
-- and the end (0, 0, 0): then what was known stays.
local function ReadPath(W, AI)
    local Kind = Attempt(function() return tonumber(AI.PathFollowingComponent:GetPathActionType()) end)
    local To = Attempt(function() return Spot(AI.PathFollowingComponent:GetPathDestination()) end)
    if Kind and Kind > 1 then W.kind = Kind end
    if To and (To.X ~= 0 or To.Y ~= 0 or To.Z ~= 0) then W.to = { X = To.X, Y = To.Y, Z = To.Z + HALF_HEIGHT } end
    return Kind
end

-- One look at the walk under way: how it ended, or nil while she walks.
local function Look(W)
    local Player = Kept(W.player)
    if not Player then return "ended: the player controller is gone (a level change?)" end
    local Pawn = Kept(W.pawn)
    local Now = PawnOf(Player)
    if not (Pawn and Now and Now:GetAddress() == W.pawn.address) then
        return "ended: the character is gone, or another one took its place"
    end
    local AI = Kept(W.ai)
    if not AI then return "ended: the walking controller is gone" end
    local Here = Location(Pawn)
    if not Here then return "ended: Selene's position could not be read" end
    W.covered, W.at = W.covered + Flat(W.at, Here), Here
    if InCinematicMode(Pawn) == false then return "ended: cinematic mode was switched off (by the game or another mod)" end
    -- The walk's own time. The game standing still, as when it loads, is no time she had, neither to land nor to walk,
    -- and under Wine os.clock follows the computer's clock, which can be set back.
    local Clock = os.clock()
    W.time, W.looked = W.time + math.max(0, math.min(Clock - W.looked, MOST_S)), Clock
    -- In cinematic mode the game's kill plane lets her fall on (RE-274). Once the walk has ended, it puts her back
    -- where the walk began: in that mode it keeps no newer spot.
    local Grounded = OnGround(Pawn)
    if Grounded then
        W.grounded = W.time
    elseif W.time - W.grounded >= W.fall then
        return string.format("ended: not on the ground for %.1f s (IsMovingOnGround %s), %s from the goal", W.time - W.grounded,
            tostring(Grounded), Gap(W.goal, Here))
    end
    if not Call("IsCinematicMoving", function() return AI:IsCinematicMoving() end) then
        -- It says the same whether she got there or was blocked, so the distance to the path's end decides, which
        -- can lie beside the goal. Until the next look she slides on: a little while she brakes, further with the stick
        -- pushed.
        local To, Slack = W.to or W.goal, W.to and (Push(Pawn) or 0) == 0 and 25 or 100
        local There = Flat(Here, To) <= W.radius + Slack and math.abs(Here.Z - To.Z) <= HALF_HEIGHT + Slack
        return (not There and "ended short, " or W.kind == 3 and "ended short where the path ends, " or "arrived, ")
            .. Gap(W.goal, Here) .. " from the goal"
    end
    ReadPath(W, AI)
    if W.time >= W.limit then return "ended: the time limit, " .. Gap(W.goal, Here) .. " from the goal" end
    local Seconds = W.time - W.told
    if Seconds >= 1 then
        local Speed = (W.covered - W.toldCovered) / Seconds
        W.told, W.toldCovered, W.top = W.time, W.covered, math.max(W.top, Speed)
        Out(nil, string.format("%.0f s: at %s, %s to go, %.0f units a second; %s", W.time, Fmt(Here), Gap(Here, W.goal), Speed,
            Animated(Pawn)))
    end
    Legs(nil, W, Pawn)
    return nil
end

local function Tick(W)
    if Walk ~= W then return end
    local Ok, Ended = pcall(function()
        local How = Look(W)
        if not How then Call("ExecuteInGameThreadWithDelay", function() Later(POLL_MS, function() Tick(W) end) end) end
        return How
    end)
    if not Ok then Ended = "ended: " .. tostring(Ended) end
    if Ended then End(nil, Ended) end
end

local RESULTS = { [0] = "failed: the goal, or with pathfinding Selene herself, is off the navigation mesh, which the game keeps only near her",
    [1] = "already at the goal", [2] = "under way" } -- EPathFollowingRequestResult
local PATHS = { [0] = "an error", [1] = "no move", [2] = "a straight line", [3] = "a path that ends short of the goal",
    [4] = "a path to the goal" } -- EPathFollowingAction

-- The calls that set her off. Raises an error that names the call that failed; returns how the walk ended if
-- it ended at once. The undo of a change is in the list before the change is made, the controller's as soon as
-- there is one.
local function Begin(Ar, W, Class)
    local Player, Pawn = W.player.object, W.pawn.object

    Undo[#Undo + 1] = { what = "cinematic mode", undo = function() return LeaveCinematicMode(W) end }
    Out(Ar, "before: " .. Holds(Player, Pawn))
    Call("SetCinematicMode", function() Player:SetCinematicMode(true, false, false, W.nostick, false) end)
    Out(Ar, "SetCinematicMode(true): " .. Holds(Player, Pawn))
    if not InCinematicMode(Pawn) then error("SetCinematicMode ran, but Selene is not in cinematic mode", 0) end

    W.turning = Attempt(function() return Pawn.CharacterMovement.bOrientRotationToMovement end)
    if type(W.turning) == "boolean" then
        Undo[#Undo + 1] = { what = "bOrientRotationToMovement", undo = function() return TurnAsBefore(W) end }
        local Ok, Err = pcall(function() Pawn.CharacterMovement.bOrientRotationToMovement = true end)
        Out(Ar, string.format("bOrientRotationToMovement: %s -> %s", tostring(W.turning), Ok
            and tostring(Attempt(function() return Pawn.CharacterMovement.bOrientRotationToMovement end)) or tostring(Err)))
    else
        Out(Ar, "bOrientRotationToMovement could not be read, so it is left alone")
    end

    local function Origin()
        return { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    end
    local Statics = Find(GAMEPLAY_STATICS)
    local AI = Call("BeginDeferredActorSpawnFromClass", function()
        return Statics:BeginDeferredActorSpawnFromClass(Player, Class, Origin(), 1, nil)
    end)
    if not Valid(AI) then error("BeginDeferredActorSpawnFromClass gave no controller", 0) end
    W.ai = Keep(AI)
    Undo[#Undo + 1] = { what = "the walking controller", undo = function() return DestroyWalker(W) end }
    Out(Ar, "BeginDeferredActorSpawnFromClass: " .. W.ai.name)
    Call("FinishSpawningActor", function() Statics:FinishSpawningActor(AI, Origin()) end)
    Out(Ar, "FinishSpawningActor: done")

    -- The path follower reads the player controller without a test: a move without it crashes the game.
    Call("SetPlayerController", function() AI:SetPlayerController(Player) end)
    local Given = Call("GetPlayerController", function() return AI:GetPlayerController() end)
    if not Valid(Given) or Given:GetAddress() ~= W.player.address then
        error("SetPlayerController ran, but GetPlayerController does not give ours back, so no move is asked for", 0)
    end
    Out(Ar, "SetPlayerController: GetPlayerController gives ours back")

    Out(Ar, SetPace(W, AI))
    Legs(Ar, W, Pawn)
    Out(Ar, "GroundMovementType " .. tostring(Attempt(function() return Pawn.GroundMovementType end)))

    -- The goal goes as a table made for this call: UE4SS may write a reference parameter back into it.
    local Result = tonumber(Call("CinematicMoveToLocation", function()
        return AI:CinematicMoveToLocation({ X = W.goal.X, Y = W.goal.Y, Z = W.goal.Z }, W.radius, not W.direct)
    end))
    Out(Ar, string.format("CinematicMoveToLocation: %s, %s", tostring(Result), RESULTS[Result] or "not a result it is known to give"))
    if Result == 1 then return "already at the goal, " .. Gap(W.goal, W.at) .. " from it" end
    if Result ~= 2 then error("CinematicMoveToLocation gave " .. tostring(Result), 0) end
    local Kind = ReadPath(W, AI)
    Out(Ar, string.format("GetPathActionType: %s, %s; it ends %s", tostring(Kind), PATHS[Kind] or "not known",
        W.to and ("at " .. Fmt(W.to) .. ", " .. Gap(W.goal, W.to) .. " from the goal") or "at a place that could not be read"))

    W.limit = TimeFor(Far(W.at, W.goal), W.pace)
    W.looked, W.time, W.told, W.grounded = os.clock(), 0, 0, 0
    Call("ExecuteInGameThreadWithDelay", function() Later(POLL_MS, function() Tick(W) end) end)
    Out(Ar, string.format("walking, %.0f s at most; the rest is in UE4SS.log, and walkto_info shows how it ended", W.limit))
    return nil
end

local function Start(Ar, Goal, Radius, Direct, NoStick)
    local Player = Controller()
    local Pawn = PawnOf(Player)
    local Why, Biome = Refusal(Ar, Player, Pawn)
    if Why then
        if not Walk and #Undo == 0 then Last = "refused: " .. Why end -- else a walk's own end is still to be shown
        Out(Ar, "refused: " .. Why)
        return
    end
    local Here = Location(Pawn)
    Out(Ar, string.format("from %s to %s, %s; radius %s, %s, the stick %s", Fmt(Here), Fmt(Goal), Gap(Here, Goal), tostring(Radius),
        Direct and "straight" or "with pathfinding", NoStick and "ignored" or "left on"))
    local Class, How = WalkingClass()
    Out(Ar, How)
    if not Class then
        Last = "not started: " .. How
        return
    end
    Walk = { player = Keep(Player), pawn = Keep(Pawn), goal = Goal, radius = Radius, direct = Direct, nostick = NoStick, at = Here,
        pace = OWN_PACE, fall = PIT_FALL_S[Biome] or FALL_S, covered = 0, toldCovered = 0, top = 0 }
    local Ok, Ended = pcall(Begin, Ar, Walk, Class)
    if not Ok then Ended = "not started: " .. tostring(Ended) end
    if Ended then End(Ar, Ended) end
end

-- Commands -----------------------------------------------------------------------------------

local OPTIONS = "[RADIUS] [path|direct] [stick|nostick]"
local OPTIONS_HELP = string.format("RADIUS: 1 to 1000 units, %d if left out; path: round what is in the way (the default); direct: "
    .. "straight at the goal; stick: yours stays on (the default); nostick: it is ignored, and her legs stop and start", RADIUS)

-- What follows walkto (Count 3: a position first) or walkto_back (Count 0): the position's numbers, the
-- radius, and whether direct and nostick were given. Nil for anything else. Brackets are passed over, and commas
-- with a space after them, so a position this mod printed can be pasted. "1234,5" is not two numbers.
local function Parse(Rest, Count)
    local Numbers, Direct, NoStick = {}, false, false
    for Word in Rest:gsub("[()]", " "):gsub(",%s", " "):lower():gmatch("%S+") do
        if tonumber(Word) then
            Numbers[#Numbers + 1] = tonumber(Word)
        elseif Word == "path" or Word == "direct" then
            Direct = Word == "direct"
        elseif Word == "stick" or Word == "nostick" then
            NoStick = Word == "nostick"
        else
            return nil
        end
    end
    local Radius = Numbers[Count + 1] or RADIUS
    if #Numbers < Count or #Numbers > Count + 1 or Radius < 1 or Radius > 1000 then return nil end
    for i = 1, Count do
        if math.abs(Numbers[i]) > FARTHEST then return nil end
    end
    return Numbers, Radius, Direct, NoStick
end

-- UE4SS looks a line of one word up as it was typed: with spaces after it, it is another name.
local function Command(Name, F)
    local function Handle(FullCommand, Parameters, Ar)
        F(Ar, tostring(FullCommand):match("^%S+%s+(.-)%s*$") or "")
        return true
    end
    for Spaces = 0, 3 do RegisterConsoleCommandHandler(Name .. (" "):rep(Spaces), Handle) end
end

Command("walkto", function(Ar, Rest)
    local At, Radius, Direct, NoStick = Parse(Rest, 3)
    if not At then
        Out(Ar, "walkto X Y Z " .. OPTIONS)
        Out(Ar, OPTIONS_HELP)
        return
    end
    Start(Ar, { X = At[1], Y = At[2], Z = At[3] }, Radius, Direct, NoStick)
end)

Command("walkto_back", function(Ar, Rest)
    local Numbers, Radius, Direct, NoStick = Parse(Rest, 0)
    if not Numbers then
        Out(Ar, "walkto_back " .. OPTIONS)
        Out(Ar, OPTIONS_HELP)
    elseif not Mark then
        Out(Ar, "there is no mark yet: walkto_mark sets one where you stand")
    else
        Start(Ar, Mark, Radius, Direct, NoStick)
    end
end)

Command("walkto_mark", function(Ar)
    local Here = Location(PawnOf(Controller()))
    if not Here then
        Out(Ar, "your position could not be read, so the mark is left as it was")
        return
    end
    Mark = Here
    Out(Ar, "mark set at " .. Fmt(Mark))
end)

local function PaceText() return string.format("%s of her run, %.0f units a second", Num(Pace), Pace * RUN_SPEED) end

Command("walkto_speed", function(Ar, Rest)
    local Value = tonumber(Rest)
    if Rest == "" then
        Out(Ar, "pace: " .. PaceText())
        return
    end
    if not Value or Value <= 0 or Value > 1 then
        Out(Ar, string.format("walkto_speed [PACE]: a share of her run, above 0 and up to 1 (%d units a second); her legs fit from "
            .. "0.18 to 0.24 and from 0.85 up", RUN_SPEED))
        return
    end
    Pace = Value
    Out(Ar, "pace: " .. PaceText())
    if not Walk then return end
    Out(Ar, "the walk under way: " .. SetPace(Walk, Kept(Walk.ai)))
    Walk.limit = math.max(Walk.limit, Walk.time + TimeFor(Far(Walk.at, Walk.goal), Walk.pace))
end)

Command("walkto_stop", function(Ar)
    if Walk then
        End(Ar, "stopped by walkto_stop, " .. Gap(Walk.goal, Walk.at) .. " from the goal")
    elseif #Undo > 0 then
        Restore(Ar, RETRIES)
    else
        local Player = Controller()
        Out(Ar, "no walk is running, and there is nothing to undo; " .. Holds(Player, PawnOf(Player)))
    end
end)

Command("walkto_info", function(Ar)
    local Player = Controller()
    local Pawn = PawnOf(Player)
    local Here = Location(Pawn)
    Out(Ar, VERSION .. ": " .. (Walk and "walking to " .. Fmt(Walk.goal) or "no walk is running"))
    Out(Ar, "you: " .. (Here and Fmt(Here) or "position not readable") .. ", " .. (Pawn and Attempt(function() return Pawn:GetFullName() end)
        or "no character"))
    Out(Ar, "mark: " .. (Mark and Fmt(Mark) .. (Here and ", " .. Gap(Here, Mark) .. " away" or "") or "none (walkto_mark sets it)"))
    Out(Ar, Holds(Player, Pawn) .. ", bOrientRotationToMovement "
        .. tostring(Attempt(function() return Pawn.CharacterMovement.bOrientRotationToMovement end)))
    Out(Ar, "BP_CinematicPlayerAIController_C: " .. (Find(AI_CLASS) and "in memory" or "not in memory (a walk loads it)"))
    Out(Ar, "pace: " .. PaceText())
    local Why = Refusal(Ar, Player, Pawn)
    Out(Ar, Why and "a walk would be refused now: " .. Why or "a walk can start here")
    Out(Ar, "last walk: " .. (Last or "none yet"))
end)

print(TAG .. " " .. VERSION .. " loaded: walkto X Y Z, walkto_mark, walkto_back, walkto_speed, walkto_stop, walkto_info\n")
