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
-- Two ways to make room (the setting "cut"):
--   cancel  cancels the slash, as the probe's chain did (seen in game on 24 Dec 2026). That broke
--           when the next slash's attack came one frame after the cut: the cut leaves the old
--           montage's end handler bound, and that handler then ends the new slash and leaves its
--           loop pose playing (RE-P018, read in code). So the next slash starts "gap" frames
--           later, after that handler has run.
--   end     ends only the melee ability, as the game does when a cooldown runs out, and starts the
--           next slash over the old one: the path of the game's own next press (RE-P018). The old
--           slash's montage plays on until the new attack replaces it, and what its exit notify
--           does to the new slash in that time is not read. Not yet seen in game.
--
-- The melee ability's end is not a slash's end: the game ends the ability when the cooldown runs
-- out and the slash goes on (RE-P016). So the mod follows the blade's own end call instead.
--
-- Seen in game: cancel and restart, the play rate, the turn (for a standing slash), the view turn,
-- the write of the per-jump limit. Not yet seen in game: end, the gap, the list of enemies with
-- enemies near, the teleport of hop and circle, the invulnerability hold (RE-P019, read in code).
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
    local HeldSerial = 0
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

    -- F on the game thread, some frames or milliseconds from now. UE4SS 4.0.0 has timers that stay
    -- on the game thread; they are used when this build has them. The older ExecuteWithDelay runs
    -- its function on UE4SS's own thread, which only hands F over here.
    local function Later(Frames, Milliseconds, F)
        local function Run()
            local Ok, Err = pcall(F)
            if not Ok then Problem("a delayed step", Err) end
        end
        if Frames ~= nil and type(ExecuteInGameThreadAfterFrames) == "function" and EngineTickAvailable == true
            and pcall(ExecuteInGameThreadAfterFrames, Frames, Run) then
            return
        end
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, Milliseconds, Run) then
            return
        end
        ExecuteWithDelay(Milliseconds, function() ExecuteInGameThread(Run) end)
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
    -- the move ends another way, or after two seconds at the latest.
    local function GiveBack()
        local Health = Held
        Held = nil
        if not Health or not Valid(Health) then return end -- gone with its character
        local Count = nil
        pcall(function() Count = tonumber(Health.InvulnerabilityRequests) end)
        if Count ~= nil and Count < 1 then return end -- the game has cleared it already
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
        HeldSerial = HeldSerial + 1
        local Serial = HeldSerial
        Later(nil, 2000, function()
            if Held and HeldSerial == Serial then
                pcall(EndMove, "two seconds passed")
                pcall(GiveBack)
            end
        end)
    end

    -- Turning the character and the view -----------------------------------------------------------

    -- Faces the character along a yaw. A movement direction that is held is pointed the same way,
    -- since a slash follows it before the facing (RE-152).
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

    -- The living enemies near a point: { x, y, z, id, actor }. The game's own query first (RE-158);
    -- if it gives none, every enemy the engine lists. Core.Nearest applies the reach.
    local function Enemies(Here, Reach)
        local Found, Seen = {}, {}
        local function Add(Element)
            local Enemy = nil
            if not pcall(function() Enemy = Element:get() end) or not Valid(Enemy) then Enemy = Element end
            if not Valid(Enemy) then return end
            local Where, Id = Location(Enemy), nil
            pcall(function() Id = Enemy:GetAddress() end)
            if not Where or Id == nil or Seen[Id] then return end
            local Alive = true
            pcall(function()
                local Health = Enemy.HealthComponent
                if Valid(Health) then Alive = (tonumber(Health:GetHealth()) or 1) > 0 end
            end)
            if not Alive then return end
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

    -- At the first slash's hit window: where the fan's middle is, and for hop and circle which
    -- enemy the first slash is at (the nearest one).
    local function TakeBearings(M)
        M.base = Yaw()
        if M.mode == "fan" then return end
        local Player = Game.Player()
        local Here = Player and Location(Player) or nil
        if not Here then return end
        local List = Enemies(Here, Game.Settings.reach)
        local Index = Core.Nearest(Here.X, Here.Y, List, nil, Game.Settings.reach)
        if not Index then return end
        local Enemy = List[Index]
        M.hit[Enemy.id] = true
        M.target = Enemy.actor
        M.side = Core.YawTo(Enemy.x, Enemy.y, Here.X, Here.Y)
    end

    -- Hop and circle: puts the character at a point beside an enemy, facing it. A slash started
    -- with no direction held is a standing one, which reaches only what is close (RE-P016), so the
    -- mod moves the character there itself. Closer than the point already, it only turns.
    local function Beside(Player, Here, Enemy, X, Y)
        local DX, DY = Enemy.X - Here.X, Enemy.Y - Here.Y
        if math.sqrt(DX * DX + DY * DY) > Game.Settings.radius then
            local Toward = Core.YawTo(X, Y, Enemy.X, Enemy.Y)
            Call("K2_TeleportTo", function()
                Player:K2_TeleportTo({ X = X, Y = Y, Z = Here.Z }, { Pitch = 0, Yaw = Toward, Roll = 0 })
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
            local List = Enemies(Here, S.reach)
            local Index = Core.Nearest(Here.X, Here.Y, List, M.hit, S.reach)
            if not Index then return end -- no other enemy: the slash goes where you face
            local Enemy = List[Index]
            M.hit[Enemy.id] = true
            -- The side of that enemy the character comes from.
            local X, Y = Core.CirclePoint(Enemy.x, Enemy.y, Core.YawTo(Enemy.x, Enemy.y, Here.X, Here.Y), 1, S.radius)
            Beside(Player, Here, { X = Enemy.x, Y = Enemy.y }, X, Y)
            return
        end
        -- circle
        local Target = Valid(M.target) and Location(M.target) or nil
        if not Target or not M.side then return end -- no enemy: the slash goes where you face
        local X, Y = Core.CirclePoint(Target.X, Target.Y, M.side, N, S.radius)
        Call("K2_TeleportTo", function()
            Player:K2_TeleportTo({ X = X, Y = Y, Z = Here.Z }, { Pitch = 0, Yaw = Core.YawTo(X, Y, Target.X, Target.Y), Roll = 0 })
        end)
        local Now = Location(Player) or Here
        local Facing = Core.YawTo(Now.X, Now.Y, Target.X, Target.Y)
        if S.camera == "locked" then LookAlong(Facing) end
        Face(Facing)
    end

    -- A slash's loop pose that plays on with no slash running (RE-P018): stopped, so the character
    -- is free again.
    local function Unstick()
        local Anim, Current, Name = Montage()
        if Anim and Current and type(Name) == "string" and Name:find("melee", 1, true) and Name:find("_Loop$") then
            Call("Montage_Stop", function() Anim:Montage_Stop(0.15, Current) end)
        end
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
        Aim(M, M.n + 1)
        local Left = nil
        pcall(function() Left = tonumber(Sword.CoolDownRemaining) end)
        Call("clearing CoolDownRemaining", function() Sword.CoolDownRemaining = 0.0 end)
        Starting, SawStart = true, false
        local Ok, Started = Call("TryActivateAbilityByClass", function()
            return Abilities:TryActivateAbilityByClass(Class, true)
        end)
        Starting = false
        if not Ok or Started ~= true then
            -- No slash: the cooldown the game was counting goes back.
            if Left ~= nil and Left > 0 then pcall(function() Sword.CoolDownRemaining = Left end) end
            if Move == M then EndMove("the game refused the next slash") end
            return
        end
        if Move ~= M then return end -- the game ended the move inside that call
        M.n = M.n + 1
        M.window = false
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
        -- The live ability object; the class's default object must never be cancelled (RE-158).
        local Ability = nil
        pcall(function() Ability = Abilities:GetAbilityByClass(Class, true) end)
        local Way = Game.Settings.cut
        if Valid(Ability) then
            local Name, ClassName = tostring(NameOf(Ability)), tostring(ClassNameOf(Ability))
            if ClassName:find("^GA_Melee") ~= nil and Name:find("^Default__") == nil then
                Cutting = true
                if Way == "end" and not Call("K2_EndAbility", function() Ability:K2_EndAbility() end) then
                    Way = "cancel" -- the call can't be made: the other way, for this slash
                end
                if Way == "cancel" then
                    Call("K2_CancelAbility", function() Ability:K2_CancelAbility() end)
                end
                Cutting = false
            end
        end
        if Move ~= M then return end
        M.cut = true
        local Gap = Way == "cancel" and math.floor(Game.Settings.gap) or 0
        if Gap <= 0 then
            Start()
            return
        end
        -- Frames where UE4SS counts them; else about the time they take.
        Later(Gap, Gap * 17 + 16, function()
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
            sword = nil, air = nil,
        }
        -- In the air the game allows one slash a jump. For this move only, it allows the move's
        -- slashes; the game's number goes back when the move ends.
        local Sword = Game.Blade()
        local Limit = nil
        pcall(function() Limit = tonumber(Sword.MaxAirAttacksPerFlight) end)
        if Sword and Limit ~= nil and Limit < Move.total then
            local M = Move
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
            if M.n == 1 then Hold() end
            if M.n == 1 and M.base == nil then TakeBearings(M) end
            local Speed = Game.Settings.speed
            if Speed > 1 then
                local Anim, Current = Montage()
                if Anim and Current then
                    Call("Montage_SetPlayRate", function() Anim:Montage_SetPlayRate(Current, Speed + 0.0) end)
                end
            end
        elseif Name == "MeleeAllowExit" and M.n >= M.total then
            EndMove("done") -- the last slash is at the point where the game lets you act
        end
    end

    local function OnNotifyEnd(Name)
        local M = Move
        if not M or Name ~= "MeleeDamageWindow" or not M.window then return end
        M.window = false
        if M.n >= M.total then
            GiveBack() -- the last slash's hit window has closed; it plays out as the game's own
            return
        end
        local _, _, MontageName, Position = Montage()
        if not Core.NaturalClose(MontageName, Position) then return end -- broken off: MeleeEnded ends the move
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
        if M.n < M.total then
            local Restarted = M.n > 1
            EndMove("the game ended a slash early") -- a dash, a jump, a grab, or the break
            if Restarted then Unstick() end
        else
            EndMove("done")
        end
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
                .. "blade angle <0-90>, blade reach <100-3000>, blade radius <100-1000>, blade cut end|cancel, "
                .. "blade gap <0-12>, blade camera free|locked, blade iframes on|off, blade reload, blade test")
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
