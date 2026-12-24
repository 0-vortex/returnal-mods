-- AtropianBlade's probe, for the design's check 1 (DESIGN.md, "In-game checks"; PLAN-1.md).
--
-- It changes nothing by itself. Its hooks only log, and a write or a call to the game happens only
-- inside a "blade probe ..." command the user typed, or inside a state such a command switched on.
-- Nothing in the Tower or a daily challenge: every command refuses there, every state does nothing.
-- It never writes an attack asset or an animation asset, and never reads a value of a type this
-- file does not name (a number, a boolean, a name, a vector, a rotator, an object).
--
-- Returns function(Game, Core) -> Probe. Game is main.lua's table of finders; Core is ab_core.

return function(Game, Core)
    local Out, Valid = Game.Out, Game.Valid

    local Probe = {
        hooks = {},
        -- The states a command can switch on. All off here; Probe.Restarted puts them back.
        state = { speed = 1, chain = nil, repair = false },
    }

    local STATICS_CDO = "/Script/Returnal.Default__TouristGameplayStatics"

    -- The hooks, in the order they are tried and shown. "own" says whose calls are logged:
    -- the player's blade, the melee ability, the player's health component, or every call.
    local ORDER = {
        "start", "attack", "end_multicast", "notify_begin", "notify_end", "montage_out",
        "ended", "cooldown_ended", "damage", "cycle", "setup",
    }
    local HOOKS = {
        start = { path = "/Script/Returnal.MeleeWeaponBase:MulticastStartMelee", own = "blade" },
        attack = { path = "/Script/Returnal.MeleeWeaponBase:MulticastDoMeleeAttack", own = "blade" },
        end_multicast = { path = "/Script/Returnal.MeleeWeaponBase:MulticastEndMelee", own = "blade" },
        notify_begin = { path = "/Script/Returnal.MeleeWeaponBase:OnNotifyBeginReceived", own = "blade" },
        notify_end = { path = "/Script/Returnal.MeleeWeaponBase:OnNotifyEndReceived", own = "blade" },
        montage_out = { path = "/Script/Returnal.MeleeWeaponBase:OnMontageBlendingOut", own = "blade" },
        ended = { path = "/Script/Returnal.GameplayAbility_Melee:MeleeEnded", own = "ability" },
        cooldown_ended = { path = "/Script/Returnal.GameplayAbility_Melee:MeleeCooldownEnded", own = "ability" },
        damage = { path = "/Script/Returnal.HealthComponent:MulticastDamageTaken", own = "health" },
        cycle = { path = "/Script/Returnal.TouristHUD:GameplayStarted", own = "any" },
        setup = { path = "/Script/Returnal.PlayerWeapon:MulticastSetupWeaponForPlayer", own = "any" },
    }
    for _, Key in ipairs(ORDER) do
        Probe.hooks[Key] = { path = HOOKS[Key].path, ok = false, err = nil, fired = 0 }
    end

    local Handlers = {} -- hook key -> the handlers Probe.On added
    local Commands = {} -- sub-command -> function(Ar, Words)
    local CommandOrder = {}

    -- Small readers. Each is in pcall and gives nil when it can't read. ---------------------------

    local function NameOf(Object)
        local Ok, Name = pcall(function() return Object:GetFName():ToString() end)
        return Ok and Name or nil
    end

    local function ClassNameOf(Object)
        local Ok, Name = pcall(function() return Object:GetClass():GetFName():ToString() end)
        return Ok and Name or nil
    end

    local function FullNameOf(Object)
        local Ok, Name = pcall(function() return Object:GetFullName() end)
        return Ok and Name or nil
    end

    local function Same(A, B)
        if not Valid(A) or not Valid(B) then return false end
        local Ok, Equal = pcall(function() return A:GetAddress() == B:GetAddress() end)
        return Ok and Equal or false
    end

    -- A number, boolean or object property of an object, by a name this file gives. nil if unreadable.
    local function Read(Object, Name)
        if not Valid(Object) then return nil end
        local Ok, Value = pcall(function() return Object[Name] end)
        if Ok then return Value end
        return nil
    end

    local function Show(Value)
        if type(Value) == "number" then return string.format("%g", Value) end
        if Value == nil then return "-" end
        return tostring(Value)
    end

    -- "about to ..." before a call, so a crash leaves its cause as the last line of UE4SS.log; then
    -- the call in pcall. Gives ok and the call's first result, and logs a failure.
    local function Try(Ar, What, F)
        Out(nil, "about to " .. What)
        local Ok, Result = pcall(F)
        if not Ok then Out(Ar, What .. " failed: " .. tostring(Result)) end
        return Ok, Result
    end

    -- The same line, but only the first time: for the reads every event line makes.
    local Announced = {}
    local function Once(What)
        if not Announced[What] then
            Announced[What] = true
            Out(nil, "about to " .. What .. " (said once; it is read at every event line)")
        end
    end

    local function AnimInstance()
        local Player = Game.Player()
        if not Player then return nil end
        local Ok, Anim = pcall(function() return Player.Mesh:GetAnimInstance() end)
        return Ok and Valid(Anim) and Anim or nil
    end

    -- The montage the character plays now, or nil.
    local function CurrentMontage(Anim)
        if not Anim then return nil end
        local Ok, Montage = pcall(function() return Anim:GetCurrentActiveMontage() end)
        return Ok and Valid(Montage) and Montage or nil
    end

    local function Yaw()
        local Player = Game.Player()
        if not Player then return nil end
        local Ok, Value = pcall(function() return Player:K2_GetActorRotation().Yaw end)
        return Ok and tonumber(Value) or nil
    end

    -- t: real seconds. cd: the blade's remaining cooldown. pos: how far the character's current
    -- montage has played, with its name. yaw: where the character faces. "-" for what can't be read.
    local function Stamp()
        local Cd, Pos, Facing = "-", "-", "-"
        Once("read the blade's CoolDownRemaining")
        local Remaining = Read(Game.Blade(), "CoolDownRemaining")
        if type(Remaining) == "number" then Cd = string.format("%.3f", Remaining) end
        Once("call Mesh:GetAnimInstance, GetCurrentActiveMontage and Montage_GetPosition")
        local Anim = AnimInstance()
        local Montage = CurrentMontage(Anim)
        if Montage then
            pcall(function()
                Pos = string.format("%.3f(%s)", Anim:Montage_GetPosition(Montage), tostring(NameOf(Montage)))
            end)
        end
        Once("call K2_GetActorRotation on the character")
        local Y = Yaw()
        if Y then Facing = string.format("%.1f", Y) end
        return string.format("t=%.3f cd=%s pos=%s yaw=%s", Game.Time(), Cd, Pos, Facing)
    end

    -- The hooks ----------------------------------------------------------------------------------

    -- Whether a hook's object is the player's own.
    local function Own(Kind, Object)
        if Kind == "any" then return true end
        if Kind == "blade" then return Same(Object, Game.Blade()) end
        if Kind == "health" then return Same(Object, Game.Health()) end
        if Kind == "ability" then
            local Class = ClassNameOf(Object)
            return Class ~= nil and Class:find("^GA_Melee") ~= nil
        end
        return false
    end

    local function RunHandlers(Key, A, B)
        for _, Handler in ipairs(Handlers[Key] or {}) do Handler(A, B) end
    end

    -- After the game's own function has run. The second argument of the two notify hooks and of
    -- damage is a struct: it is never read.
    local function Handle(Key, Context, A1, A2, A3)
        local Object = Context:get()
        if not Own(HOOKS[Key].own, Object) then return end
        if Key == "notify_begin" or Key == "notify_end" then
            local Name = "?"
            pcall(function() Name = A1:get():ToString() end)
            Out(nil, string.format("event %s %s %s", Key, Name, Stamp()))
            RunHandlers(Key, Name)
        elseif Key == "damage" then
            local Actor, NewHealth = nil, nil
            pcall(function() Actor = A1:get() end)
            pcall(function() NewHealth = tonumber(A3:get()) end)
            Out(nil, string.format("event damage new=%s %s", Show(NewHealth), Stamp()))
            RunHandlers(Key, Actor, NewHealth)
        elseif Key == "cycle" then
            local Time = nil
            pcall(function()
                Time = tonumber(StaticFindObject(STATICS_CDO):GetGameplayTime(Game.Controller()))
            end)
            Out(nil, "event cycle time=" .. Show(Time))
            RunHandlers(Key)
        elseif Key == "setup" then
            Out(nil, "event setup " .. tostring(ClassNameOf(Object)))
            RunHandlers(Key)
        else
            Out(nil, string.format("event %s %s", Key, Stamp()))
            RunHandlers(Key)
        end
    end

    local function Fire(Key, Context, A1, A2, A3)
        local Hook = Probe.hooks[Key]
        Hook.fired = Hook.fired + 1
        local Ok, Err = pcall(Handle, Key, Context, A1, A2, A3)
        if not Ok and not Hook.handlerError then
            Hook.handlerError = tostring(Err)
            Out(nil, "probe: the handler of hook " .. Key .. " failed (said once): " .. tostring(Err))
        end
    end

    -- Registers each hook that isn't in yet, each in its own pcall. Safe to call again: main.lua
    -- calls it at start-up and at every pawn restart, since the game's classes may not exist yet.
    -- The line is logged in the callback after the game's function, when that has done its work.
    function Probe.RegisterHooks()
        for _, Key in ipairs(ORDER) do
            local Hook = Probe.hooks[Key]
            if not Hook.ok then
                local Ok, Err = pcall(RegisterHook, Hook.path, function() end,
                    function(Context, A1, A2, A3) Fire(Key, Context, A1, A2, A3) end)
                Hook.ok = Ok
                Hook.err = (not Ok) and tostring(Err) or nil
                if Ok then
                    Out(nil, "probe: hook " .. Key .. " is in: " .. Hook.path)
                elseif not Hook.reported then
                    Out(nil, "probe: hook " .. Key .. " is not in: " .. Hook.path .. ": " .. tostring(Err))
                end
                Hook.reported = true
            end
        end
    end

    -- Adds a handler that runs after a hook's log line, for the player's own object only.
    -- notify_begin and notify_end: Handler(Name). damage: Handler(Actor, NewHealth). Others: Handler().
    function Probe.On(Key, Handler)
        Handlers[Key] = Handlers[Key] or {}
        table.insert(Handlers[Key], Handler)
    end

    -- Every state off: at a pawn restart, and when the Tower or a daily challenge is entered.
    function Probe.Restarted()
        Probe.state.speed = 1
        Probe.state.chain = nil
        Probe.state.repair = false
    end

    -- The commands -------------------------------------------------------------------------------

    local function Command(Word, Help, Handler)
        Commands[Word] = Handler
        CommandOrder[#CommandOrder + 1] = Word .. (Help ~= "" and (" " .. Help) or "")
    end

    -- The two tests every command that touches the game starts with. true when it may go on.
    local function Ready(Ar)
        local Allowed, Reason = Game.Allowed()
        if not Allowed then
            Probe.Restarted()
            Out(Ar, "not allowed: " .. tostring(Reason))
            return false
        end
        if not Game.Blade() then
            Out(Ar, "no blade: are you in a cycle, with the sword?")
            return false
        end
        return true
    end

    -- blade probe names: the reflected functions and properties, by name and type only, of the
    -- objects the design builds on. To UE4SS.log; no property value is read.
    local function TypeOf(Property)
        local Type = "?"
        pcall(function() Type = Property:GetClass():GetFName():ToString() end)
        if Type == "StructProperty" then
            pcall(function() Type = Type .. " " .. Property:GetStruct():GetFName():ToString() end)
        elseif Type == "ObjectProperty" or Type == "ClassProperty" then
            pcall(function() Type = Type .. " " .. Property:GetPropertyClass():GetFName():ToString() end)
        end
        return Type
    end

    local function ListClass(Class, Count)
        local ClassName = tostring(NameOf(Class))
        pcall(function()
            Class:ForEachFunction(function(Function)
                local Params = {}
                pcall(function()
                    Function:ForEachProperty(function(Param)
                        Params[#Params + 1] = tostring(NameOf(Param)) .. ": " .. TypeOf(Param)
                    end)
                end)
                Out(nil, string.format("fn %s:%s(%s)", ClassName, tostring(NameOf(Function)), table.concat(Params, ", ")))
                Count.lines = Count.lines + 1
            end)
        end)
        pcall(function()
            Class:ForEachProperty(function(Property)
                Out(nil, string.format("prop %s.%s: %s", ClassName, tostring(NameOf(Property)), TypeOf(Property)))
                Count.lines = Count.lines + 1
            end)
        end)
    end

    -- An object's class and its parents, while they are the game's own (/Game/ or /Script/Returnal.).
    local function ListObject(Label, Object, Count)
        if not Valid(Object) then
            Out(nil, "names: " .. Label .. ": not found")
            Count.lines = Count.lines + 1
            return
        end
        local Class = nil
        pcall(function() Class = Object:GetClass() end)
        local Depth = 0
        while Valid(Class) and Depth < 12 do
            local Path = FullNameOf(Class) or ""
            if not (Path:find(" /Game/", 1, true) or Path:find(" /Script/Returnal.", 1, true)) then break end
            Out(nil, "names: " .. Label .. ": " .. Path)
            Count.lines = Count.lines + 1
            ListClass(Class, Count)
            local Parent = nil
            pcall(function() Parent = Class:GetSuperStruct() end)
            Class = Parent
            Depth = Depth + 1
        end
    end

    Command("names", "", function(Ar)
        local Count = { lines = 0 }
        local Player, Abilities = Game.Player(), Game.Abilities()
        local Ability, Manager = nil, nil
        if Abilities and Game.MeleeClass() then
            Try(Ar, "call GetAbilityByClass(GA_Melee, true)", function()
                Ability = Abilities:GetAbilityByClass(Game.MeleeClass(), true)
            end)
        end
        Try(Ar, "call FindFirstOf(EnemyManager)", function() Manager = FindFirstOf("EnemyManager") end)
        Out(nil, "names: start")
        ListObject("the blade", Game.Blade(), Count)
        ListObject("the melee ability", Ability, Count)
        ListObject("the health component", Game.Health(), Count)
        ListObject("the ability system", Abilities, Count)
        ListObject("the player", Player, Count)
        ListObject("the inventory", Game.Part(Player, "Inventory"), Count)
        ListObject("the modifier owner", Game.Part(Player, "MetaModifierOwnerComponent"), Count)
        ListObject("the enemy manager", Manager, Count)
        Out(nil, "names: end")
        Out(Ar, Count.lines .. " lines of names are in UE4SS.log")
    end)

    -- blade probe: the status.
    local BLADE_VALUES = {
        "CoolDown", "CoolDownRemaining", "MaxAirAttacksPerFlight", "bUseTimeDilations",
        "bInterruptByComboButton", "MaxElevationForGroundTargets",
    }
    local function Status(Ar)
        local Allowed, Reason = Game.Allowed()
        Out(Ar, Allowed and "allowed: yes" or ("allowed: no (" .. tostring(Reason) .. ")"))
        for _, Key in ipairs(ORDER) do
            local Hook = Probe.hooks[Key]
            if Hook.ok then
                Out(Ar, string.format("%s: in, fired %d%s", Key, Hook.fired,
                    Hook.handlerError and (" (handler error: " .. Hook.handlerError .. ")") or ""))
            else
                Out(Ar, string.format("%s: not in (%s)", Key, tostring(Hook.err or "not tried yet")))
            end
        end
        local Blade = Game.Blade()
        if not Blade then
            Out(Ar, "no blade: are you in a cycle, with the sword?")
        else
            local Parts = {}
            for _, Name in ipairs(BLADE_VALUES) do Parts[#Parts + 1] = Name .. " " .. Show(Read(Blade, Name)) end
            Out(Ar, "blade " .. tostring(ClassNameOf(Blade)) .. ": " .. table.concat(Parts, ", "))
        end
        local Health = Game.Health()
        if Health then
            local Now, Max = nil, nil
            pcall(function() Now = tonumber(Health:GetHealth()) end)
            pcall(function() Max = tonumber(Health:GetMaxHealth()) end)
            Out(Ar, "integrity " .. Show(Now) .. " of " .. Show(Max))
        end
        local Abilities, Class = Game.Abilities(), Game.MeleeClass()
        if Abilities and Class then
            local Active = nil
            pcall(function() Active = Abilities:IsAbilityActive(Class) end)
            Out(Ar, "melee ability active: " .. Show(Active))
        else
            Out(Ar, "melee ability: " .. (Class and "no ability system" or "class GA_Melee_C not found"))
        end
        local On = {}
        if Probe.state.speed ~= 1 then On[#On + 1] = "speed x" .. Show(Probe.state.speed) end
        if Probe.state.chain then On[#On + 1] = "chain, " .. Show(Probe.state.chain.left) .. " left" end
        if Probe.state.repair then On[#On + 1] = "repair" end
        Out(Ar, "states on: " .. (#On > 0 and table.concat(On, "; ") or "none"))
    end

    -- Words[1] is the sub-command; none is the status.
    function Probe.Command(Ar, Words)
        local Word = Words[1]
        if Word == nil then return Status(Ar) end
        local Handler = Commands[Word]
        if not Handler then
            Out(Ar, "blade probe: the status. Sub-commands: " .. table.concat(CommandOrder, "; "))
            return
        end
        table.remove(Words, 1)
        Handler(Ar, Words)
    end

    return Probe
end
