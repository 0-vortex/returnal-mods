-- AtropianBlade: the move. One melee press makes up to three fast slashes, in one of three ways:
--
--   fan     at the enemy in front: the second slash turns a little left, the third a little right
--   hop     each further slash starts next to another enemy near you
--   circle  each further slash starts on another side of the same enemy
--
-- The first slash is the game's own. Each time a slash's hit window closes, the mod makes room
-- for the next and starts it. The last slash plays out as the game plays it. The game's cooldown
-- and its items are not touched, and nothing the mod writes outlives a move.
--
-- How it makes room: it cancels the slash (as the probe's chain did, seen in game on 24 Dec 2026)
-- and starts the next "gap" frames later. Not in the same frame: a cancelled slash's montage ends
-- once more later in that frame, and that ends the next slash too and leaves its loop pose playing
-- when the next slash turned to an enemy first (RE-P018, read in code; it fits the break seen in
-- the test of 24 Dec).
--
-- The melee ability's end is not a slash's end: the game ends the ability when the cooldown runs
-- out and the slash goes on (RE-P016). So the mod follows the blade's own end call instead.
--
-- Seen in game: cancel and restart, the play rate, the turn (for a standing slash), the view turn,
-- the writes of the per-jump limit and of the targeting angle. Not yet seen in game: the gap, the
-- list of enemies with enemies near, the teleport of hop and circle and its look for walls, the
-- invulnerability hold (RE-P019, read in code), the test for a dash or a jump.
--
-- Returns function(Game, Core) -> Blade. Game is main.lua's table of finders; Core is ab_core.

return function(Game, Core)
    local Out, Valid = Game.Out, Game.Valid

    local Blade = { hooks = {}, on = true, moves = 0, last = "none yet" }

    local ORDER = { "start", "notify_begin", "notify_end", "ended" }
    local HOOKS = {
        start = "/Script/Returnal.MeleeWeaponBase:MulticastStartMelee",
        notify_begin = "/Script/Returnal.MeleeWeaponBase:OnNotifyBeginReceived",
        notify_end = "/Script/Returnal.MeleeWeaponBase:OnNotifyEndReceived",
        ended = "/Script/Returnal.MeleeWeaponBase:MulticastEndMelee",
    }
    for _, Key in ipairs(ORDER) do
        Blade.hooks[Key] = { path = HOOKS[Key], ok = false, err = nil, fired = 0 }
    end

    local Move = nil       -- the move in progress, or nil
    local Starting = false -- true while the mod itself starts a slash
    local SawStart = false -- the game's start event came during that call
    local Cutting = false  -- true while the mod itself cuts a slash
    local Held = nil       -- the health component the mod asked for invulnerability
    local Starts = 0       -- counts every slash that starts, the game's own included
    local Manager = nil    -- the game's enemy manager, kept

    -- Small readers. Each is in pcall and gives nil when it can't read. ---------------------------

    local function NameOf(Object)
        local Ok, Name = pcall(function() return Object:GetFName():ToString() end)
        return Ok and Name or nil
    end

    local function ClassNameOf(Object)
        local Ok, Name = pcall(function() return Object:GetClass():GetFName():ToString() end)
        return Ok and Name or nil
    end

    local function Same(A, B)
        if not Valid(A) or not Valid(B) then return false end
        local Ok, Equal = pcall(function() return A:GetAddress() == B:GetAddress() end)
        return Ok and Equal or false
    end

    -- A failure is said once for each distinct text, so the log shows it without filling up.
    local Said = {}
    local function Problem(What, Err)
        local Line = What .. ": " .. tostring(Err)
        if not Said[Line] then
            Said[Line] = true
            Out(nil, "move: " .. Line .. " (said once)")
        end
    end

    -- F on the game thread, some milliseconds from now. UE4SS 4.0.0 has a timer that stays on the
    -- game thread; it is used when this build has it. The older ExecuteWithDelay runs its function
    -- on UE4SS's own thread, which only hands F over here.
    local function After(Milliseconds, F)
        local function Run()
            local Ok, Err = pcall(F)
            if not Ok then Problem("a delayed step", Err) end
        end
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, Milliseconds, Run) then
            return
        end
        ExecuteWithDelay(Milliseconds, function() ExecuteInGameThread(Run) end)
    end

    -- F at the start of an engine tick, Count ticks from now. Tick by tick, since each function
    -- handed over in a tick runs at the next one. Without UE4SS's tick hook: about the time it takes.
    local function AfterTicks(Count, F)
        if EngineTickAvailable ~= true then
            After(Count * 17 + 16, F)
            return
        end
        Game.AtTick(function()
            if Count > 1 then
                AfterTicks(Count - 1, F)
                return
            end
            local Ok, Err = pcall(F)
            if not Ok then Problem("a delayed step", Err) end
        end)
    end

    -- A game call in pcall. Gives ok and the call's first result.
    local function Call(What, F)
        local Ok, Result = pcall(F)
        if not Ok then Problem(What .. " failed", Result) end
        return Ok, Result
    end

    local function AnimInstance()
        local Player = Game.Player()
        if not Player then return nil end
        local Ok, Anim = pcall(function() return Player.Mesh:GetAnimInstance() end)
        return (Ok and Valid(Anim)) and Anim or nil
    end

    -- The montage the character plays now with its name and position, or nil.
    local function Montage()
        local Anim = AnimInstance()
        if not Anim then return nil end
        local Ok, Current = pcall(function() return Anim:GetCurrentActiveMontage() end)
        if not Ok or not Valid(Current) then return nil end
        local Position = nil
        pcall(function() Position = tonumber(Anim:Montage_GetPosition(Current)) end)
        return Anim, Current, NameOf(Current), Position
    end

    local function Yaw()
        local Player = Game.Player()
        if not Player then return nil end
        local Ok, Value = pcall(function() return Player:K2_GetActorRotation().Yaw end)
        return Ok and tonumber(Value) or nil
    end

    local function Location(Actor)
        local Ok, Where = pcall(function()
            local L = Actor:K2_GetActorLocation()
            return { X = tonumber(L.X), Y = tonumber(L.Y), Z = tonumber(L.Z) }
        end)
        if Ok and Where and Where.X and Where.Y and Where.Z then return Where end
        return nil
    end

    -- Whether the move may run now: switched on, more than one slash asked, and not in the Tower or
    -- a daily challenge.
    local function May()
        local S = Game.Settings
        if not Blade.on or not S or S.swings < 2 then return false end
        local Allowed = Game.Allowed()
        return Allowed == true
    end

    -- Invulnerability across the move (RE-P019, read in code: a counter of requests on the player's
    -- health component; above 0 no hit lands; nothing but the matching call takes a request back).
    -- The game itself holds one only while a slash's hit window is open. The mod asks once, when the
    -- first slash's hit window opens, and gives it back when the last slash's closes, or whenever
    -- the move ends another way. No move lasts more than three seconds (OnStart).
    local function GiveBack()
        local Health = Held
        Held = nil
        if not Health or not Valid(Health) then return end -- gone with its character
        Call("RequestInvulnerabilityDisable", function() Health:RequestInvulnerabilityDisable() end)
    end

    local EndMove -- below

    local function Hold()
        local S = Game.Settings
        if Held or not S or not S.iframes then return end
        local Health = Game.Health()
        if not Health then return end
        if not Call("RequestInvulnerabilityEnable", function() Health:RequestInvulnerabilityEnable() end) then return end
        Held = Health
    end

    -- Turning the character and the view -----------------------------------------------------------

    -- The direction the player holds, as X and Y, or nil.
    local function Stick()
        local X, Y = nil, nil
        pcall(function()
            local Input = Game.Player().MovementInputWorldSpace
            X, Y = tonumber(Input.X), tonumber(Input.Y)
        end)
        return X, Y
    end

    -- Faces the character along a yaw. A movement direction that is held is pointed the same way,
    -- since a slash follows it before the facing. A slash reads it inside the start call only, so
    -- Start puts the player's own back right after: a dash pressed in this frame reads it too
    -- (RE-P057).
    local function Face(YawDegrees)
        local Player = Game.Player()
        if not Player then return end
        Call("K2_SetActorRotation", function()
            local R = Player:K2_GetActorRotation()
            Player:K2_SetActorRotation({ Pitch = tonumber(R.Pitch) or 0, Yaw = YawDegrees, Roll = tonumber(R.Roll) or 0 }, false)
        end)
        Call("turning MovementInputWorldSpace", function()
            local Input = Player.MovementInputWorldSpace
            local X, Y = tonumber(Input.X), tonumber(Input.Y)
            local Length = math.sqrt(X * X + Y * Y)
            if Length == 0 then return end
            Input.X = math.cos(math.rad(YawDegrees)) * Length
            Input.Y = math.sin(math.rad(YawDegrees)) * Length
        end)
    end

    -- Turns the view by Delta degrees, keeping what the player's own hand has added since.
    local function TurnView(Delta)
        if Delta == 0 then return end
        local Controller = Game.Controller()
        if not Controller then return end
        Call("SetControlRotation", function()
            local R = Controller:GetControlRotation()
            Controller:SetControlRotation({ Pitch = tonumber(R.Pitch) or 0, Yaw = Core.Wrap((tonumber(R.Yaw) or 0) + Delta), Roll = tonumber(R.Roll) or 0 })
        end)
    end

    -- Points the view along a yaw.
    local function LookAlong(YawDegrees)
        local Controller = Game.Controller()
        if not Controller then return end
        Call("SetControlRotation", function()
            local R = Controller:GetControlRotation()
            Controller:SetControlRotation({ Pitch = tonumber(R.Pitch) or 0, Yaw = Core.Wrap(YawDegrees), Roll = tonumber(R.Roll) or 0 })
        end)
    end

    -- Whether an enemy has health left. A body stays in the world for some seconds.
    local function Alive(Enemy)
        local Living = true
        pcall(function()
            local Health = Enemy.HealthComponent
            if Valid(Health) then Living = (tonumber(Health:GetHealth()) or 1) > 0 end
        end)
        return Living
    end

    -- The living enemies near a point that a slash from there can reach: { x, y, z, id, actor }.
    -- From the game's own query (RE-158); every enemy the engine lists only when that can't be asked.
    -- Core.Nearest applies the reach along the ground. In height a slash reaches less: an enemy far
    -- above or below, a flyer or one on another floor, is left out.
    local function Enemies(Player, Here, Reach)
        local Found, Seen = {}, {}
        local Height = 300
        pcall(function() if Player:GetIsGrounded() == false then Height = 700 end end)
        local function Add(Element)
            local Enemy = nil
            if not pcall(function() Enemy = Element:get() end) or not Valid(Enemy) then Enemy = Element end
            if not Valid(Enemy) then return end
            local Where, Id = Location(Enemy), nil
            pcall(function() Id = Enemy:GetAddress() end)
            if not Where or Id == nil or Seen[Id] then return end
            if math.abs(Where.Z - Here.Z) > Height or not Alive(Enemy) then return end
            Seen[Id] = true
            Found[#Found + 1] = { x = Where.X, y = Where.Y, z = Where.Z, id = Id, actor = Enemy }
        end
        local function Walk(List)
            if type(List) == "table" then
                for _, Element in ipairs(List) do Add(Element) end
            elseif List ~= nil then
                pcall(function() List:ForEach(function(_, Element) Add(Element) end) end)
            end
        end
        -- The manager is looked for once and kept: looking through every object costs a hitch.
        if not Valid(Manager) then
            Manager = nil
            pcall(function() Manager = FindFirstOf("EnemyManager") end)
        end
        local Asked = Valid(Manager) and Call("GetNearbyEnemies", function()
            Walk(Manager:GetNearbyEnemies({ X = Here.X, Y = Here.Y, Z = Here.Z }, Reach + 0.0, nil, false))
        end)
        if not Asked then
            Call("FindAllOf(EnemyBase)", function() Walk(FindAllOf("EnemyBase")) end)
        end
        return Found
    end

    -- The move -------------------------------------------------------------------------------------

    EndMove = function(Why)
        local M = Move
        Move = nil
        GiveBack()
        if not M then return end
        if M.air ~= nil and Valid(M.sword) then
            Call("writing MaxAirAttacksPerFlight back", function() M.sword.MaxAirAttacksPerFlight = M.air end)
        end
        if M.view ~= 0 then TurnView(-M.view) end
        Blade.last = string.format("move %d, %s: %d of %d slashes, %s", M.id, M.mode, M.n, M.total, tostring(Why))
        Out(nil, Blade.last)
    end

    -- Whether no wall stands between a point and an enemy. The teleport itself only looks for room at
    -- the landing spot. Only a plain "no" counts, so that the modes work where this can't be asked.
    local function Sees(X, Y, Z, Actor)
        local Clear = nil
        Call("LineOfSightTo", function()
            Clear = Game.Controller():LineOfSightTo(Actor, { X = X, Y = Y, Z = Z }, false)
        end)
        return Clear ~= false
    end

    -- The nearest enemy of List that is not in Skip and not behind a wall, or nil.
    local function NearestInView(Here, List, Skip, Reach)
        local Left = {}
        for Id in pairs(Skip) do Left[Id] = true end
        while true do
            local Index = Core.Nearest(Here.X, Here.Y, List, Left, Reach)
            if not Index then return nil end
            if Sees(Here.X, Here.Y, Here.Z, List[Index].actor) then return List[Index] end
            Left[List[Index].id] = true
        end
    end

    -- At the first slash's hit window: where the fan's middle is, for hop which enemies the first
    -- slash is at, and for circle which one.
    local function TakeBearings(M)
        M.base = Yaw()
        if M.mode == "fan" then return end
        local Player = Game.Player()
        local Here = Player and Location(Player) or nil
        if not Here then return end
        local Reach, Facing = Game.Settings.reach, M.base or 0
        local List = Enemies(Player, Here, Reach)
        if M.mode == "hop" then
            -- What the first slash sweeps over counts as visited. It has lunged by now.
            for _, Enemy in ipairs(List) do
                if Core.Swept(Here.X, Here.Y, Facing, Enemy) then M.hit[Enemy.id] = true end
            end
            return
        end
        -- The enemy the first slash went at; with none in front, the nearest.
        local Index = Core.Ahead(Here.X, Here.Y, Facing, List, Reach)
        local Enemy = Index and List[Index] or NearestInView(Here, List, {}, Reach)
        if not Enemy then return end
        M.target = Enemy.actor
        M.side = Core.YawTo(Enemy.x, Enemy.y, Here.X, Here.Y)
    end

    -- Hop and circle: puts the character at a point beside an enemy, when both it and that point have
    -- a clear line to the enemy, and turns it to face the enemy. A slash started with no direction
    -- held is a standing one, which reaches only what is close (RE-P016), so the mod moves the
    -- character there itself.
    local function Beside(Player, Here, Actor, Enemy, X, Y)
        if Sees(Here.X, Here.Y, Here.Z, Actor) and Sees(X, Y, Here.Z, Actor) then
            Call("K2_TeleportTo", function()
                Player:K2_TeleportTo({ X = X, Y = Y, Z = Here.Z }, { Pitch = 0, Yaw = Core.YawTo(X, Y, Enemy.X, Enemy.Y), Roll = 0 })
            end)
        end
        -- Wherever the game let the character land, it faces the enemy from there.
        local Now = Location(Player) or Here
        local Facing = Core.YawTo(Now.X, Now.Y, Enemy.X, Enemy.Y)
        if Game.Settings.camera == "locked" then LookAlong(Facing) end
        Face(Facing)
    end

    -- Where slash N goes.
    local function Aim(M, N)
        local S = Game.Settings
        if M.mode == "fan" then
            local Offset = Core.Offset(S, N)
            if M.base and Offset ~= 0 then Face(Core.Direction(M.base, Offset)) end
            if S.camera == "locked" then
                TurnView(Offset - M.view)
                M.view = Offset
            end
            return
        end
        local Player = Game.Player()
        local Here = Player and Location(Player) or nil
        if not Here then return end
        if M.mode == "hop" then
            local List = Enemies(Player, Here, S.reach)
            local Enemy = NearestInView(Here, List, M.hit, S.reach)
            if not Enemy then return end -- no other enemy: the slash goes where you face
            M.hit[Enemy.id] = true
            -- The side of that enemy the character comes from. Closer than that already, it stays.
            local X, Y = Here.X, Here.Y
            if Core.Off(Here.X, Here.Y, 0, Enemy) > S.radius then
                X, Y = Core.CirclePoint(Enemy.x, Enemy.y, Core.YawTo(Enemy.x, Enemy.y, Here.X, Here.Y), 1, S.radius)
            end
            Beside(Player, Here, Enemy.actor, { X = Enemy.x, Y = Enemy.y }, X, Y)
            return
        end
        -- circle
        local Target = Valid(M.target) and Alive(M.target) and Location(M.target) or nil
        if not Target or not M.side then return end -- no enemy: the slash goes where you face
        local X, Y = Core.CirclePoint(Target.X, Target.Y, M.side, N, S.radius)
        Beside(Player, Here, M.target, Target, X, Y)
    end

    -- A slash's loop pose that plays on with no slash running (RE-P018): stopped, so the character
    -- is free again. Looked at a few ticks later, outside the game's own end call, and only when no
    -- other slash has started since.
    local function Unstick()
        local Seen = Starts
        AfterTicks(3, function()
            if Starts ~= Seen then return end
            local Anim, Current, Name = Montage()
            if Anim and Current and type(Name) == "string" and Name:find("melee", 1, true) and Name:find("_Loop", 1, true) then
                Call("Montage_Stop", function() Anim:Montage_Stop(0.15, Current) end)
            end
        end)
    end

    -- The dash and jump abilities that run now: { [path] = true }. A slash cancels both as it starts,
    -- so one that runs later is the player's, and the next slash would cancel it. The game itself
    -- ends a slash on a dash or a jump only while the melee ability runs, and a press it had queued
    -- makes a slash without that (RE-P017; 24 Dec's log has a dash over such a slash).
    local ESCAPES = { "/Game/Gameplay/Abilities/GA_Dash.GA_Dash_C", "/Game/Gameplay/Abilities/GA_Jump.GA_Jump_C" }
    local function Escapes(Abilities)
        local Running = {}
        for _, Path in ipairs(ESCAPES) do
            pcall(function()
                local Class = StaticFindObject(Path)
                if Valid(Class) and Abilities:IsAbilityActive(Class) >= 0 then Running[Path] = true end
            end)
        end
        return Running
    end

    -- Whether a dash or a jump has begun since move M's running slash started.
    local function Escaped(M, Abilities)
        for Path in pairs(Escapes(Abilities)) do
            if not M.escapes[Path] then return true end
        end
        return false
    end

    -- The blade's attack sets. Each holds how far to the side a slash looks for its target.
    local ATTACK_SETS = {
        "AttackSetIdle", "AttackSetMoving", "AttackSetAir", "AdrenalineAttackSetIdle",
        "AdrenalineAttackSetMoving", "AdrenalineAttackSetMovingShort", "AdrenalineAttackSetAir",
    }

    -- Runs F while a slash looks no further than Half degrees to each side, and puts the game's
    -- angles back at once: the game reads them inside the start call only, and turns the character
    -- to the target it finds there, or else keeps the way it faces (RE-P057).
    local function Narrowed(Sword, Half, F)
        local Was = {}
        for _, Name in ipairs(ATTACK_SETS) do
            Call("narrowing " .. Name, function()
                local Set = Sword[Name]
                local Before = tonumber(Set.TargetingMaxAngleHorizontal)
                if Before ~= nil and Before > Half then
                    Set.TargetingMaxAngleHorizontal = Half + 0.0
                    Was[Name] = Before
                end
            end)
        end
        local Ok, Result = F()
        for Name, Before in pairs(Was) do
            Call("putting " .. Name .. " back", function() Sword[Name].TargetingMaxAngleHorizontal = Before end)
        end
        return Ok, Result
    end

    -- Starts the next slash, a moment after the cut.
    local function Start()
        local M = Move
        if not M or not M.cut then return end
        M.cut = false
        if not May() then
            EndMove("switched off, or not allowed here")
            return
        end
        local Sword, Abilities, Class = Game.Blade(), Game.Abilities(), Game.MeleeClass()
        if not Sword or not Abilities or not Class then
            EndMove("no blade")
            return
        end
        if Escaped(M, Abilities) then
            EndMove("a dash or a jump")
            return
        end
        local Left = nil
        pcall(function() Left = tonumber(Sword.CoolDownRemaining) end)
        Call("clearing CoolDownRemaining", function() Sword.CoolDownRemaining = 0.0 end)
        local function Refused()
            -- No slash: the cooldown the game was counting goes back.
            if Left ~= nil and Left > 0 then pcall(function() Sword.CoolDownRemaining = Left end) end
            if Move == M then EndMove("the game refused the next slash") end
        end
        -- Asked before the character is turned or moved. Only a plain "no" counts.
        local Can = nil
        pcall(function() Can = Abilities:CanActivateAbility(Class) end)
        if Can == false then
            Refused()
            return
        end
        local StickX, StickY = Stick()
        Aim(M, M.n + 1)
        local function Activate()
            return Call("TryActivateAbilityByClass", function() return Abilities:TryActivateAbilityByClass(Class, true) end)
        end
        Starting, SawStart = true, false
        local Ok, Started = nil, nil
        local Offset = M.mode == "fan" and Core.Offset(Game.Settings, M.n + 1) or 0
        if Offset ~= 0 then
            -- With the enemy in front still in view the game would turn the slash back to it.
            Ok, Started = Narrowed(Sword, math.abs(Offset) / 2, Activate)
        else
            Ok, Started = Activate()
        end
        Starting = false
        if StickX ~= nil and StickY ~= nil then
            Call("putting MovementInputWorldSpace back", function()
                local Input = Game.Player().MovementInputWorldSpace
                Input.X = StickX
                Input.Y = StickY
            end)
        end
        if not Ok or Started ~= true then
            Refused()
            return
        end
        if Move ~= M then return end -- the game ended the move inside that call
        M.n = M.n + 1
        M.window = false
        M.left = Left
        M.escapes = Escapes(Abilities)
        if not SawStart then M.expect = Game.Time() end
    end

    -- Cuts the running slash. Runs at the start of an engine tick, so nothing is cancelled from
    -- inside the game's own notify call.
    local function Cut()
        local M = Move
        if not M or not M.pending then return end
        M.pending = false
        if not May() then
            EndMove("switched off, or not allowed here")
            return
        end
        local Abilities, Class = Game.Abilities(), Game.MeleeClass()
        if not Abilities or not Class then
            EndMove("no blade")
            return
        end
        if Escaped(M, Abilities) then
            EndMove("a dash or a jump") -- the slash under it plays out as the game's own
            return
        end
        -- The live ability object; the class's default object must never be cancelled (RE-158).
        local Ability = nil
        pcall(function() Ability = Abilities:GetAbilityByClass(Class, true) end)
        if Valid(Ability) then
            local Name, ClassName = tostring(NameOf(Ability)), tostring(ClassNameOf(Ability))
            if ClassName:find("^GA_Melee") ~= nil and Name:find("^Default__") == nil then
                Cutting = true
                Call("K2_CancelAbility", function() Ability:K2_CancelAbility() end)
                Cutting = false
            end
        end
        if Move ~= M then return end
        M.cut = true
        AfterTicks(math.floor(Game.Settings.gap), function()
            if Move ~= M then return end
            local Ok, Err = pcall(Start)
            if not Ok then
                Problem("the next slash", Err)
                pcall(EndMove, "an error")
            end
        end)
    end

    -- The hooks ----------------------------------------------------------------------------------

    local function OnStart()
        Starts = Starts + 1
        if Starting then
            SawStart = true
            return
        end
        if Move and Move.expect and Game.Time() - Move.expect < 0.25 then
            Move.expect = nil -- the mod's own start, a tick late
            return
        end
        if Move then EndMove("a new press") end
        if not May() then return end
        Blade.moves = Blade.moves + 1
        Move = {
            id = Blade.moves, mode = Game.Settings.mode, n = 1, total = Game.Settings.swings,
            base = nil, view = 0, hit = {}, target = nil, side = nil,
            window = false, pending = false, cut = false, expect = nil,
            sword = nil, air = nil, left = nil, over = nil, escapes = {},
        }
        local M, Abilities = Move, Game.Abilities()
        if Abilities then M.escapes = Escapes(Abilities) end
        After(3000, function()
            if Move == M then EndMove("three seconds passed") end
        end)
        -- In the air the game allows one slash a jump. For this move only, it allows the move's
        -- slashes; the game's number goes back when the move ends.
        local Sword = Game.Blade()
        local Limit = nil
        pcall(function() Limit = tonumber(Sword.MaxAirAttacksPerFlight) end)
        if Sword and Limit ~= nil and Limit < Move.total then
            if Call("writing MaxAirAttacksPerFlight", function() Sword.MaxAirAttacksPerFlight = M.total end) then
                M.sword, M.air = Sword, math.floor(Limit)
            end
        end
    end

    local function OnNotifyBegin(Name)
        local M = Move
        if not M then return end
        if Name == "MeleeDamageWindow" then
            M.window = true
            M.left = nil -- this slash has attacked: the game has set its own cooldown
            if M.n == 1 then Hold() end
            if M.n == 1 and M.base == nil then TakeBearings(M) end
            local Speed = Game.Settings.speed
            local Anim, Current, Playing = Montage()
            -- Hit just before, the character plays the knock over the slash, and the slash goes on.
            M.over = not Core.IsSlash(Playing) and Playing or nil
            if Speed > 1 and Anim and Current and not M.over then
                Call("Montage_SetPlayRate", function() Anim:Montage_SetPlayRate(Current, Speed + 0.0) end)
            end
        elseif Name == "MeleeAllowExit" and M.n >= M.total then
            EndMove("done") -- the last slash is at the point where the game lets you act
        end
    end

    local function OnNotifyEnd(Name)
        local M = Move
        if not M or Name ~= "MeleeDamageWindow" or not M.window then return end
        -- Not this window's own close: the late end of a slash this one replaced, or this one broken
        -- off (then the blade's end call ends the move).
        local _, _, Playing, Position = Montage()
        if not Core.NaturalClose(Playing, Position) and not (M.over ~= nil and Playing == M.over) then return end
        M.window = false
        if M.n >= M.total then
            GiveBack() -- the last slash's hit window has closed; it plays out as the game's own
            return
        end
        M.pending = true
        Game.AtTick(function()
            local Ok, Err = pcall(Cut)
            if not Ok then
                Problem("the cut", Err)
                pcall(EndMove, "an error")
            end
        end)
    end

    local function OnEnded()
        local M = Move
        if not M or Cutting or Starting or M.pending or M.cut then return end
        -- A dash, a jump, a grab or the break. A last slash that plays out has ended the move before
        -- this, at its MeleeAllowExit.
        if M.left ~= nil and M.left > 0 then
            -- Ended before its attack: the cooldown the mod cleared for it goes back.
            pcall(function()
                local Sword = Game.Blade()
                if Sword.CoolDownRemaining == 0 then Sword.CoolDownRemaining = M.left end
            end)
        end
        EndMove("the game ended a slash early")
        Unstick()
    end

    local function Fire(Key, Context, A1)
        local Hook = Blade.hooks[Key]
        Hook.fired = Hook.fired + 1
        if Key ~= "start" and not Move then return end -- nothing to follow: the game's own melee
        local Ok, Err = pcall(function()
            if not Same(Context:get(), Game.Blade()) then return end -- another blade's call
            if Key == "start" then
                OnStart()
            elseif Key == "ended" then
                OnEnded()
            else
                local Name = "?"
                pcall(function() Name = A1:get():ToString() end)
                if Key == "notify_begin" then OnNotifyBegin(Name) else OnNotifyEnd(Name) end
            end
        end)
        if not Ok then
            Problem("the handler of hook " .. Key, Err)
            pcall(EndMove, "an error")
        end
    end

    -- Registers each hook that isn't in yet, each in its own pcall. Safe to call again: main.lua
    -- calls it at start-up and at every pawn restart, since the game's classes may not exist yet.
    function Blade.RegisterHooks()
        for _, Key in ipairs(ORDER) do
            local Hook = Blade.hooks[Key]
            if not Hook.ok then
                local Ok, Err = pcall(RegisterHook, Hook.path, function() end,
                    function(Context, A1) Fire(Key, Context, A1) end)
                Hook.ok = Ok
                Hook.err = (not Ok) and tostring(Err) or nil
                if Ok then
                    Out(nil, "hook " .. Key .. " is in: " .. Hook.path)
                elseif not Hook.reported then
                    Out(nil, "hook " .. Key .. " is not in: " .. Hook.path .. ": " .. tostring(Err))
                end
                Hook.reported = true
            end
        end
    end

    -- A pawn restart, or the Tower or a daily challenge entered: a move in progress ends.
    function Blade.Left(Why)
        if Move then EndMove(Why) else GiveBack() end
    end

    -- A short notice on screen, and the same line in the log.
    local function Notice(Ar, Text)
        Out(Ar, Text)
        if not Game.Allowed() then return end -- no call in the Tower, in a challenge or at the title
        pcall(function()
            local Hud, Controller = StaticFindObject("/Script/Returnal.Default__TouristHUD"), Game.Controller()
            if Valid(Hud) and Controller then Hud:HUDShowOverlayNotification(Controller, FText(Text), 2.0) end
        end)
    end

    function Blade.Toggle(Ar, On)
        if On == nil then On = not Blade.on end
        Blade.on = On
        if not On then Blade.Left("switched off") end
        Notice(Ar, On and ("Blade: " .. Game.Settings.mode) or "Blade: off")
    end

    function Blade.NextMode(Ar)
        if Move then EndMove("the mode changed") end
        Game.Settings.mode = Core.NextMode(Game.Settings.mode)
        Notice(Ar, "Blade: " .. Game.Settings.mode)
    end

    function Blade.Status(Ar)
        for _, Line in ipairs(Core.StatusLines(Game.Settings, Game.Warnings, Blade.on)) do Out(Ar, Line) end
        Out(Ar, Game.AllowedLine())
        Out(Ar, Game.Blade() and "blade: found" or "blade: none (are you in a cycle, with the sword?)")
        for _, Key in ipairs(ORDER) do
            local Hook = Blade.hooks[Key]
            Out(Ar, string.format("%s: %s, fired %d", Key, Hook.ok and "in" or ("not in: " .. tostring(Hook.err)), Hook.fired))
        end
        Out(Ar, "last: " .. Blade.last)
    end

    -- Words[1] is the sub-command; none is the status.
    function Blade.Command(Ar, Words)
        local Word, Value = Words[1], Words[2]
        if Word == nil then return Blade.Status(Ar) end
        if Word == "on" or Word == "off" then return Blade.Toggle(Ar, Word == "on") end
        if Word == "fan" or Word == "hop" or Word == "circle" then Word, Value = "mode", Word end
        if Value == nil then
            Out(Ar, "blade: the status. blade on|off, blade fan|hop|circle, blade swings <1-3>, blade speed <1-4>, "
                .. "blade angle <0-90>, blade reach <100-3000>, blade radius <100-300>, "
                .. "blade gap <1-12>, blade camera free|locked, blade iframes on|off, blade reload, blade test")
            return
        end
        if Move then EndMove("a setting changed") end
        local Ok, Line = Core.Set(Game.Settings, Word, Value)
        if Ok and Word == "mode" then Notice(Ar, "Blade: " .. Game.Settings.mode) else Out(Ar, Line) end
    end

    -- The keys. A key's function runs on another thread, so it hands over to the game thread.
    local function Bind(Name, What, F)
        local Code = nil
        pcall(function() Code = Key[Name] end)
        if Code == nil then
            Out(nil, "keys: " .. tostring(Name) .. " is not a key UE4SS knows; " .. What .. " has no key")
            return
        end
        local Ok, Err = pcall(RegisterKeyBind, Code, function()
            ExecuteInGameThread(function() pcall(F) end)
        end)
        if not Ok then Out(nil, "keys: " .. What .. " could not be bound to " .. Name .. ": " .. tostring(Err)) end
    end

    Blade.on = Game.Settings.enabled
    Bind(Game.Settings.keys.toggle, "on/off", function() Blade.Toggle(nil, nil) end)
    Bind(Game.Settings.keys.mode, "next mode", function() Blade.NextMode(nil) end)

    return Blade
end
