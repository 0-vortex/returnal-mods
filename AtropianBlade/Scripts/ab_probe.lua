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

    -- Why a read gave nothing, said once for each distinct reason, so a "-" in the log can be explained.
    local Problems = {}
    local function Problem(What, Err)
        local Line = What .. ": " .. tostring(Err)
        if not Problems[Line] then
            Problems[Line] = true
            Out(nil, "probe: " .. Line .. " (said once)")
        end
    end

    -- A number, boolean or object property of an object, by a name this file gives. nil if unreadable.
    local function Read(Object, Name)
        if not Valid(Object) then return nil end
        local Ok, Value = pcall(function() return Object[Name] end)
        if Ok then return Value end
        Problem("reading " .. tostring(Name), Value)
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
            Out(nil, "about to " .. What .. " (said once)")
        end
    end

    local function AnimInstance()
        local Player = Game.Player()
        if not Player then return nil end
        local Ok, Anim = pcall(function() return Player.Mesh:GetAnimInstance() end)
        if not Ok then
            Problem("calling Mesh:GetAnimInstance", Anim)
            return nil
        end
        if not Valid(Anim) then
            Problem("calling Mesh:GetAnimInstance", "no valid animation instance")
            return nil
        end
        return Anim
    end

    -- The montage the character plays now, or nil.
    local function CurrentMontage(Anim)
        if not Anim then return nil end
        local Ok, Montage = pcall(function() return Anim:GetCurrentActiveMontage() end)
        if not Ok then
            Problem("calling GetCurrentActiveMontage", Montage)
            return nil
        end
        return Valid(Montage) and Montage or nil
    end

    local function Yaw()
        local Player = Game.Player()
        if not Player then return nil end
        local Ok, Value = pcall(function() return Player:K2_GetActorRotation().Yaw end)
        if not Ok then
            Problem("calling K2_GetActorRotation", Value)
            return nil
        end
        return tonumber(Value)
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
            local Ok, Err = pcall(function()
                Pos = string.format("%.3f(%s)", Anim:Montage_GetPosition(Montage), tostring(NameOf(Montage)))
            end)
            if not Ok then Problem("calling Montage_GetPosition", Err) end
        end
        Once("call K2_GetActorRotation on the character")
        local Y = Yaw()
        if Y then Facing = string.format("%.1f", Y) end
        return string.format("t=%.3f cd=%s pos=%s yaw=%s", Game.Time(), Cd, Pos, Facing)
    end

    -- What the probe wrote on a blade, kept so it can be written back ------------------------------

    -- By the blade's address: { name = that blade's object name, values = { [property] = the game's
    -- value }, order = { property, ... }, angles = { [attack set] = the game's targeting angle } }.
    -- A record stays until its values are back on its blade. Nothing is ever written to a blade that
    -- is not the player's current one: a blade that is gone may be someone else's memory by now.
    local Kept = {}

    local function AddressOf(Object)
        local Ok, Address = pcall(function() return Object:GetAddress() end)
        return Ok and Address or nil
    end

    -- The record of this blade and its address; with Make, a new record when there is none. A record
    -- under this address with another blade's name belonged to a blade that is gone: it is dropped.
    local function SlotOf(Blade, Make)
        local Address, Name = AddressOf(Blade), NameOf(Blade)
        if Address == nil or Name == nil then return nil, nil end
        local Slot = Kept[Address]
        if Slot and Slot.name ~= Name then
            Kept[Address] = nil
            Slot = nil
        end
        if not Slot and Make then
            Slot = { name = Name, values = {}, order = {}, angles = {} }
            Kept[Address] = Slot
        end
        return Slot, Address
    end

    -- How many values are recorded for the player's current blade, and for other blades.
    local function KeptCounts()
        local Mine, Others = 0, 0
        local Blade = Game.Blade()
        local Current = nil
        if Blade then Current = SlotOf(Blade, false) end
        for _, Slot in pairs(Kept) do
            local Count = #Slot.order
            for _ in pairs(Slot.angles) do Count = Count + 1 end
            if Slot == Current then Mine = Mine + Count else Others = Others + Count end
        end
        return Mine, Others
    end

    -- Keeps the current blade's value of a property the first time, then writes the new one.
    -- The caller has run Ready.
    local function WriteBlade(Ar, Name, Value)
        local Blade = Game.Blade()
        local Before = Read(Blade, Name)
        if type(Before) ~= "number" and type(Before) ~= "boolean" then
            Out(Ar, string.format("%s can't be read as a number or a switch on this blade (it reads as %s); nothing is written",
                Name, type(Before)))
            return false
        end
        local Slot = SlotOf(Blade, true)
        if not Slot then
            Out(Ar, "the blade's address or name can't be read; nothing is written")
            return false
        end
        if Slot.values[Name] == nil then
            Slot.values[Name] = Before
            Slot.order[#Slot.order + 1] = Name
        end
        local Ok = Try(Ar, string.format("write the blade's %s = %s", Name, Show(Value)), function()
            Blade[Name] = Value
        end)
        if Ok then
            Out(Ar, string.format("%s is now %s (it was %s; the game's %s is kept for reset)", Name,
                Show(Read(Blade, Name)), Show(Before), Show(Slot.values[Name])))
        end
        return Ok
    end

    -- Writes the narrowed targeting angles of the player's current blade back. Gives how many.
    local function RestoreAngles(Ar)
        local Blade = Game.Blade()
        if not Blade then return 0 end
        local Slot, Address = SlotOf(Blade, false)
        if not Slot then return 0 end
        local Written = 0
        for SetName, Angle in pairs(Slot.angles) do
            local Ok = Try(Ar, string.format("write %s.TargetingMaxAngleHorizontal back to %s", SetName, Show(Angle)), function()
                Blade[SetName].TargetingMaxAngleHorizontal = Angle
            end)
            if Ok then
                Slot.angles[SetName] = nil
                Written = Written + 1
            end
        end
        if #Slot.order == 0 and next(Slot.angles) == nil then Kept[Address] = nil end
        return Written
    end

    -- Writes every value recorded for the player's current blade back to it, and switches every
    -- state off. A value whose write fails stays recorded. Records of other blades stay too: they
    -- go back when that blade is the player's again. Also run when the Tower or a daily challenge is
    -- entered, at a pawn restart, and before a swing starts where the probe isn't allowed.
    local function RestoreAll(Ar, Why)
        local Blade = Game.Blade()
        local Written = 0
        if Blade then
            Written = RestoreAngles(Ar)
            local Slot, Address = SlotOf(Blade, false)
            if Slot then
                local Left = {}
                for _, Name in ipairs(Slot.order) do
                    local Value = Slot.values[Name]
                    local Ok = Try(Ar, string.format("write the blade's %s back to %s", Name, Show(Value)), function()
                        Blade[Name] = Value
                    end)
                    if Ok then
                        Slot.values[Name] = nil
                        Written = Written + 1
                    else
                        Left[#Left + 1] = Name
                    end
                end
                Slot.order = Left
                if #Left == 0 and next(Slot.angles) == nil then Kept[Address] = nil end
            end
        end
        local HadState = Probe.state.speed ~= 1 or Probe.state.chain ~= nil or Probe.state.repair
        Probe.state.speed, Probe.state.chain, Probe.state.repair = 1, nil, false
        local Mine, Others = KeptCounts()
        if Written > 0 or HadState or Mine > 0 then
            Out(Ar, string.format("probe reset (%s): %d value(s) written back, every state off%s", tostring(Why), Written,
                Mine > 0 and (", " .. Mine .. " value(s) could not be written back and stay recorded") or ""))
        end
        if Others > 0 and Ar ~= nil then
            Out(Ar, Others .. " value(s) are recorded for a blade that is not yours now; they go back when it is yours again")
        end
        return Written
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
        if not Ok then
            Hook.errors = (Hook.errors or 0) + 1
            if not Hook.handlerError then
                Hook.handlerError = tostring(Err)
                Out(nil, "probe: the handler of hook " .. Key .. " failed (said once): " .. tostring(Err))
            end
        end
    end

    -- Before a swing starts: where the probe isn't allowed, what it wrote goes back first, so not
    -- even one swing in the Tower or a daily challenge reads a probe's number.
    local function Guard()
        if next(Kept) == nil and Probe.state.speed == 1 and Probe.state.chain == nil and not Probe.state.repair then
            return
        end
        local Allowed, Reason = Game.Allowed()
        if not Allowed then RestoreAll(nil, Reason) end
    end

    -- Registers each hook that isn't in yet, each in its own pcall. Safe to call again: main.lua
    -- calls it at start-up and at every pawn restart, since the game's classes may not exist yet.
    -- The line is logged in the callback after the game's function, when that has done its work.
    function Probe.RegisterHooks()
        for _, Key in ipairs(ORDER) do
            local Hook = Probe.hooks[Key]
            if not Hook.ok then
                local Before = function() end
                if Key == "start" then Before = function() pcall(Guard) end end
                local Ok, Err = pcall(RegisterHook, Hook.path, Before,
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

    -- At a pawn restart: every state off, and what was written on a blade that is still the player's
    -- is put back.
    function Probe.Restarted()
        RestoreAll(nil, "a pawn restart")
    end

    -- When the Tower or a daily challenge is entered (main.lua's hooks): the same, with the reason.
    function Probe.Left(Why)
        RestoreAll(nil, Why)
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
            RestoreAll(Ar, Reason)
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
        local Ok, Err = pcall(function() Type = Property:GetClass():GetFName():ToString() end)
        if not Ok then Problem("names: reading a property's type", Err) end
        if Type == "StructProperty" then
            Ok, Err = pcall(function() Type = Type .. " " .. Property:GetStruct():GetFName():ToString() end)
            if not Ok then Problem("names: reading a struct property's struct", Err) end
        elseif Type == "ObjectProperty" or Type == "ClassProperty" then
            Ok, Err = pcall(function() Type = Type .. " " .. Property:GetPropertyClass():GetFName():ToString() end)
            if not Ok then Problem("names: reading an object property's class", Err) end
        end
        return Type
    end

    local function ListClass(Class, Count)
        local ClassName = tostring(NameOf(Class))
        local Ok, Err = pcall(function()
            Class:ForEachFunction(function(Function)
                local Params = {}
                local OkParams, ErrParams = pcall(function()
                    Function:ForEachProperty(function(Param)
                        Params[#Params + 1] = tostring(NameOf(Param)) .. ": " .. TypeOf(Param)
                    end)
                end)
                local List = table.concat(Params, ", ")
                if not OkParams then
                    -- "?" is "the list could not be read", not "no parameters".
                    List = "?"
                    Problem("names: listing a function's parameters", ErrParams)
                end
                Out(nil, string.format("fn %s:%s(%s)", ClassName, tostring(NameOf(Function)), List))
                Count.lines = Count.lines + 1
            end)
        end)
        if not Ok then Problem("names: listing the functions of " .. ClassName, Err) end
        Ok, Err = pcall(function()
            Class:ForEachProperty(function(Property)
                Out(nil, string.format("prop %s.%s: %s", ClassName, tostring(NameOf(Property)), TypeOf(Property)))
                Count.lines = Count.lines + 1
            end)
        end)
        if not Ok then Problem("names: listing the properties of " .. ClassName, Err) end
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
        if not Ready(Ar) then return end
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
    local function StatusOfGame(Ar)
        local Blade = Game.Blade()
        if not Blade then
            Out(Ar, "no blade: are you in a cycle, with the sword?")
        else
            local Parts = {}
            for _, Name in ipairs(BLADE_VALUES) do
                Once("read the blade's " .. Name)
                Parts[#Parts + 1] = Name .. " " .. Show(Read(Blade, Name))
            end
            Out(Ar, "blade " .. tostring(ClassNameOf(Blade)) .. ": " .. table.concat(Parts, ", "))
        end
        local Health = Game.Health()
        if Health then
            local Now, Max = nil, nil
            Once("call GetHealth and GetMaxHealth on the health component")
            pcall(function() Now = tonumber(Health:GetHealth()) end)
            pcall(function() Max = tonumber(Health:GetMaxHealth()) end)
            Out(Ar, "integrity " .. Show(Now) .. " of " .. Show(Max))
        end
        local Abilities, Class = Game.Abilities(), Game.MeleeClass()
        if Abilities and Class then
            local Active = nil
            Once("call IsAbilityActive(GA_Melee) on the ability system")
            pcall(function() Active = Abilities:IsAbilityActive(Class) end)
            Out(Ar, "melee ability active: " .. Show(Active))
        else
            Out(Ar, "melee ability: " .. (Class and "no ability system" or "class GA_Melee_C not found"))
        end
    end

    local function Status(Ar)
        local Allowed = Game.Allowed()
        Out(Ar, Game.AllowedLine())
        for _, Key in ipairs(ORDER) do
            local Hook = Probe.hooks[Key]
            if Hook.ok then
                Out(Ar, string.format("%s: in, fired %d%s", Key, Hook.fired, Hook.handlerError
                    and string.format(" (%d handler error(s), the first: %s)", Hook.errors or 1, Hook.handlerError) or ""))
            else
                Out(Ar, string.format("%s: not in (%s)", Key, tostring(Hook.err or "not tried yet")))
            end
        end
        if Allowed then
            StatusOfGame(Ar)
        else
            Out(Ar, "the blade's values, your integrity and the ability are not read here")
        end
        local Mine, Others = KeptCounts()
        Out(Ar, string.format("kept for reset: %d value(s) of this blade, %d of another blade", Mine, Others))
        local On = {}
        if Probe.state.speed ~= 1 then On[#On + 1] = "speed x" .. Show(Probe.state.speed) end
        if Probe.state.chain then On[#On + 1] = "chain, " .. Show(Probe.state.chain.left) .. " left" end
        if Probe.state.repair then On[#On + 1] = "repair" end
        Out(Ar, "states on: " .. (#On > 0 and table.concat(On, "; ") or "none"))
    end

    -- The swing commands (PLAN-1.md, Task 5) ------------------------------------------------------

    -- A number argument within a range, or nil after saying what is wanted.
    local function NumberArg(Ar, Words, Min, Max, Usage)
        local Value = tonumber(Words[1])
        if Value == nil or Value ~= Value or Value < Min or Value > Max then
            Out(Ar, "usage: blade probe " .. Usage)
            return nil
        end
        return Value
    end

    -- true for "on", false for "off", or nil after saying what is wanted.
    local function OnOffArg(Ar, Words, Usage)
        if Words[1] == "on" then return true end
        if Words[1] == "off" then return false end
        Out(Ar, "usage: blade probe " .. Usage)
        return nil
    end

    Command("cooldown", "<seconds, 0 to 10>", function(Ar, Words)
        if not Ready(Ar) then return end
        local Seconds = NumberArg(Ar, Words, 0, 10, "cooldown <seconds, 0 to 10>")
        if Seconds ~= nil then WriteBlade(Ar, "CoolDown", Seconds + 0.0) end -- a float, for a float property
    end)

    Command("air", "<swings per jump, 1 to 999>", function(Ar, Words)
        if not Ready(Ar) then return end
        local Count = NumberArg(Ar, Words, 1, 999, "air <swings per jump, 1 to 999>")
        if Count ~= nil then WriteBlade(Ar, "MaxAirAttacksPerFlight", math.floor(Count)) end
    end)

    Command("hitstop", "on|off", function(Ar, Words)
        if not Ready(Ar) then return end
        local On = OnOffArg(Ar, Words, "hitstop on|off")
        if On ~= nil then WriteBlade(Ar, "bUseTimeDilations", On) end
    end)

    Command("interrupt", "on|off", function(Ar, Words)
        if not Ready(Ar) then return end
        local On = OnOffArg(Ar, Words, "interrupt on|off")
        if On ~= nil then WriteBlade(Ar, "bInterruptByComboButton", On) end
    end)

    -- The swing's own animation plays faster from the moment its hit window opens. The rate is set
    -- on the playing montage of the character's animation instance: no asset is written, and the
    -- next swing starts at the game's rate again.
    Command("speed", "<factor, 1 to 10; 1 is off>", function(Ar, Words)
        if not Ready(Ar) then return end
        local Factor = NumberArg(Ar, Words, 1, 10, "speed <factor, 1 to 10; 1 is off>")
        if Factor == nil then return end
        Probe.state.speed = Factor
        Out(Ar, Factor == 1 and "speed is off: swings play at the game's rate"
            or ("speed x" .. Show(Factor) .. ": set at each swing's MeleeDamageWindow notify"))
    end)

    Probe.On("notify_begin", function(Name)
        if Name ~= "MeleeDamageWindow" or Probe.state.speed == 1 then return end
        local Allowed, Reason = Game.Allowed()
        if not Allowed then
            RestoreAll(nil, Reason)
            return
        end
        local Anim = AnimInstance()
        local Montage = CurrentMontage(Anim)
        if not Montage then
            Out(nil, "speed: no current montage on the character; nothing set")
            return
        end
        local Factor = Probe.state.speed
        Try(nil, string.format("call Montage_SetPlayRate(%s, %s)", tostring(NameOf(Montage)), Show(Factor)), function()
            Anim:Montage_SetPlayRate(Montage, Factor)
        end)
    end)

    -- Starts one swing through the game's melee ability, as a press does (RE-153).
    local function StartSwing(Ar)
        local Abilities, Class = Game.Abilities(), Game.MeleeClass()
        if not Abilities or not Class then
            Out(Ar, "swing: " .. (Class and "no ability system on the player" or "class GA_Melee_C not found"))
            return nil
        end
        local Ok, Started = Try(Ar, "call TryActivateAbilityByClass(GA_Melee, true)", function()
            return Abilities:TryActivateAbilityByClass(Class, true)
        end)
        if not Ok then return nil end
        return Started
    end

    Command("swing", "", function(Ar)
        if not Ready(Ar) then return end
        Out(Ar, "swing: TryActivateAbilityByClass returned " .. Show(StartSwing(Ar)))
    end)

    -- The live melee ability object, or nil with the reason. The class's default object must never
    -- be cancelled (RE-158).
    local function LiveAbility()
        local Abilities, Class = Game.Abilities(), Game.MeleeClass()
        if not Abilities or not Class then return nil, "no ability system, or class GA_Melee_C not found" end
        local Ok, Ability = Try(nil, "call GetAbilityByClass(GA_Melee, true)", function()
            return Abilities:GetAbilityByClass(Class, true)
        end)
        if not Ok or not Valid(Ability) then return nil, "GetAbilityByClass gave no object" end
        local Name, ClassName = tostring(NameOf(Ability)), tostring(ClassNameOf(Ability))
        if ClassName:find("^GA_Melee") == nil or Name:find("^Default__") ~= nil then
            return nil, "GetAbilityByClass gave " .. Name .. " of class " .. ClassName .. ", not a live GA_Melee"
        end
        return Ability, Name
    end

    -- One cut and restart: cancel the running swing, clear the cooldown, start the next (RE-153).
    local function CutAndRestart()
        local Chain = Probe.state.chain
        if not Chain or Chain.left <= 0 then return end
        local Allowed, Reason = Game.Allowed()
        if not Allowed then
            RestoreAll(nil, Reason)
            return
        end
        local Blade = Game.Blade()
        local Ability, Name = LiveAbility()
        if not Blade or not Ability then
            Probe.state.chain = nil
            Out(nil, "chain: stopped, " .. (Blade and tostring(Name) or "no blade"))
            return
        end
        local Before = Game.Time()
        local CutOk = Try(nil, "call K2_CancelAbility on " .. Name, function() Ability:K2_CancelAbility() end)
        Try(nil, "write the blade's CoolDownRemaining = 0", function() Blade.CoolDownRemaining = 0.0 end)
        local Started = StartSwing(nil)
        local After = Game.Time()
        Chain.done = Chain.done + 1
        Chain.left = Chain.left - 1
        Chain.first = Chain.first or Before
        Chain.lastCut = After
        Out(nil, string.format("chain: swing %d of %d, cut ok=%s, start returned %s, t=%.3f to %.3f",
            Chain.done, Chain.total, tostring(CutOk), Show(Started), Before, After))
        if Started ~= true then
            -- Left on, the chain would cut whatever swing comes next.
            Probe.state.chain = nil
            Out(nil, "chain: stopped, the start was refused")
            return
        end
        if Chain.left <= 0 then
            local Elapsed = After - Chain.first
            Out(nil, string.format("chain: %d swings in %.3f s, %s a second", Chain.total, Elapsed,
                (Chain.total > 1 and Elapsed > 0) and string.format("%.2f", (Chain.total - 1) / Elapsed) or "-"))
            Probe.state.chain = nil
        end
    end

    -- Each time the hit window of a swing closes, while a chain is on. By default the steps are only
    -- scheduled here and run at the next engine tick, so nothing is cancelled or started from inside
    -- the game's own notify call; with "now" they run here.
    Probe.On("notify_end", function(Name)
        local Chain = Probe.state.chain
        if Name ~= "MeleeDamageWindow" or not Chain or Chain.left <= 0 then return end
        if Chain.lastCut and Game.Time() - Chain.lastCut > 2 then
            Probe.state.chain = nil
            Out(nil, "chain: stopped, more than 2 s since its last cut")
            return
        end
        if Chain.now then CutAndRestart() else Game.AtTick(CutAndRestart) end
    end)

    Command("chain", "<swings, 1 to 50> [now]", function(Ar, Words)
        if not Ready(Ar) then return end
        local Count = NumberArg(Ar, Words, 1, 50, "chain <swings, 1 to 50> [now]")
        if Count == nil then return end
        Count = math.floor(Count)
        Probe.state.chain = { left = Count, total = Count, done = 0, now = Words[2] == "now", first = nil, lastCut = nil }
        Out(Ar, string.format("chain of %d is on (%s): press melee once at an enemy. Each time a hit window closes, the "
            .. "swing is cut and the next is started.", Count,
            Probe.state.chain.now and "inside the notify" or "at the next tick"))
    end)

    -- Writes back what the probe wrote, and switches every state off. Allowed everywhere: it only
    -- gives the blade its own values back.
    Command("reset", "", function(Ar)
        local Written = RestoreAll(Ar, "blade probe reset")
        local Mine, Others = KeptCounts()
        Out(Ar, string.format("reset: %d value(s) written back; speed, chain and repair are off; still recorded: %d of this blade, %d of another",
            Written, Mine, Others))
    end)

    -- The other commands (PLAN-1.md, Task 6) ------------------------------------------------------

    local HOLD_AT = 0.99 -- the top of the low band, where the design's auto-repair holds integrity

    local function Integrity()
        local Health, Value = Game.Health(), nil
        if not Health then return nil end
        pcall(function() Value = tonumber(Health:GetHealth()) end)
        return Value
    end

    Command("repair", "on|off", function(Ar, Words)
        if not Ready(Ar) then return end
        local On = OnOffArg(Ar, Words, "repair on|off")
        if On == nil then return end
        Probe.state.repair = On
        Out(Ar, On and "repair is on: each hit that leaves integrity under 0.99 is repaired inside the game's damage event"
            or "repair is off")
    end)

    -- Inside the game's damage event, which comes after the integrity is taken and before the test
    -- for death (RE-154). Only for the player, only while repair is on, never where it isn't allowed.
    Probe.On("damage", function(Actor, NewHealth)
        if not Probe.state.repair then return end
        local Allowed, Reason = Game.Allowed()
        if not Allowed then
            RestoreAll(nil, Reason)
            return
        end
        local Health = Game.Health()
        if not Health then return end
        -- The hook has already matched the player's own health component, and the heal goes to that
        -- component. An event actor that is not the player's pawn is only logged.
        if Valid(Actor) and not Same(Actor, Game.Player()) then
            Problem("repair: the event's actor is " .. tostring(ClassNameOf(Actor)) .. ", not the player's pawn",
                "repaired anyway, since the health component is the player's")
        end
        local Before = Integrity()
        local Now, Heals = Before, 0
        while Heals < 3 and Core.Repair(Now, HOLD_AT) > 0 do
            local Amount = Core.Repair(Now, HOLD_AT)
            local Ok = Try(nil, string.format("call Heal(%s, false, false, 0)", Show(Amount)), function()
                Health:Heal(Amount, false, false, 0)
            end)
            Heals = Heals + 1
            if not Ok then break end
            Now = Integrity()
        end
        Out(nil, string.format("repair: integrity %s -> %s after %d heal(s); the event said %s",
            Show(Before), Show(Now), Heals, Show(NewHealth)))
    end)

    Command("low", "", function(Ar)
        if not Ready(Ar) then return end
        local Health, Now = Game.Health(), Integrity()
        if not Health or Now == nil then
            Out(Ar, "low: integrity can't be read")
            return
        end
        if Now <= HOLD_AT then
            Out(Ar, "low: integrity is already " .. Show(Now))
            return
        end
        local Change = HOLD_AT - Now
        Try(Ar, string.format("call ModifyHealth(%s)", Show(Change)), function() Health:ModifyHealth(Change) end)
        Out(Ar, "low: integrity " .. Show(Now) .. " -> " .. Show(Integrity()))
    end)

    -- The blade's attack sets, by name: every struct property of its class chain that starts with
    -- AttackSet (RE-152 names three of the seven).
    local function AttackSetNames(Blade)
        local Names, Seen = {}, {}
        pcall(function()
            local Class, Depth = Blade:GetClass(), 0
            while Valid(Class) and Depth < 12 do
                Class:ForEachProperty(function(Property)
                    local Name, Type = NameOf(Property), nil
                    pcall(function() Type = Property:GetClass():GetFName():ToString() end)
                    if Name and Name:find("^AttackSet") and Type == "StructProperty" and not Seen[Name] then
                        Seen[Name] = true
                        Names[#Names + 1] = Name
                    end
                end)
                Class = Class:GetSuperStruct()
                Depth = Depth + 1
            end
        end)
        return Names
    end

    -- When the turned swing ends, the narrowed angles go back.
    Probe.On("ended", function()
        if next(Kept) ~= nil then RestoreAngles(nil) end
    end)

    -- Turns the character, points the game's movement direction the same way when a movement key is
    -- held, narrows the blade's targeting angle, and starts one swing (RE-152). The angles go back
    -- when that swing ends, after 3 seconds at the latest, or at a reset.
    Command("turn", "<degrees, -180 to 180; minus is left> [targeting angle, 1 to 180; 10 if left out]", function(Ar, Words)
        if not Ready(Ar) then return end
        local Degrees = NumberArg(Ar, Words, -180, 180, "turn <degrees, -180 to 180; minus is left> [targeting angle, 1 to 180]")
        if Degrees == nil then return end
        local Angle = tonumber(Words[2]) or 10
        if Angle ~= Angle or Angle < 1 or Angle > 180 then Angle = 10 end
        local Player, Blade = Game.Player(), Game.Blade()

        local Rotation = nil
        Try(Ar, "call K2_GetActorRotation on the character", function()
            local R = Player:K2_GetActorRotation()
            Rotation = { Pitch = tonumber(R.Pitch), Yaw = tonumber(R.Yaw), Roll = tonumber(R.Roll) }
        end)
        if not Rotation or not Rotation.Yaw then
            Out(Ar, "turn: the character's rotation can't be read; nothing is done")
            return
        end
        local NewYaw = Core.Direction(Rotation.Yaw, Degrees)

        Try(Ar, string.format("call K2_SetActorRotation(yaw %s, was %s)", Show(NewYaw), Show(Rotation.Yaw)), function()
            Player:K2_SetActorRotation({ Pitch = Rotation.Pitch or 0, Yaw = NewYaw, Roll = Rotation.Roll or 0 }, false)
        end)

        Try(Ar, "read and, when it isn't zero, turn the player's MovementInputWorldSpace", function()
            local Move = Player.MovementInputWorldSpace
            local X, Y = tonumber(Move.X), tonumber(Move.Y)
            if X ~= 0 or Y ~= 0 then
                local Length = math.sqrt(X * X + Y * Y)
                Move.X = math.cos(math.rad(NewYaw)) * Length
                Move.Y = math.sin(math.rad(NewYaw)) * Length
                Out(Ar, string.format("turn: the movement direction was (%s, %s) and is now (%s, %s)",
                    Show(X), Show(Y), Show(tonumber(Move.X)), Show(tonumber(Move.Y))))
            else
                Out(Ar, "turn: no movement key is held; the swing goes by the character's facing")
            end
        end)

        local Slot, Address = SlotOf(Blade, true)
        local Sets = AttackSetNames(Blade)
        if not Slot or #Sets == 0 then
            Out(Ar, "turn: no attack set found on the blade; the targeting angle is not narrowed")
        else
            for _, SetName in ipairs(Sets) do
                Try(Ar, string.format("write %s.TargetingMaxAngleHorizontal = %s", SetName, Show(Angle)), function()
                    local Set = Blade[SetName]
                    local Before = tonumber(Set.TargetingMaxAngleHorizontal)
                    if Before == nil then error("the angle of " .. SetName .. " can't be read as a number") end
                    if Slot.angles[SetName] == nil then Slot.angles[SetName] = Before end
                    Set.TargetingMaxAngleHorizontal = Angle + 0.0
                    Out(Ar, string.format("turn: %s angle %s -> %s", SetName, Show(Before),
                        Show(tonumber(Blade[SetName].TargetingMaxAngleHorizontal))))
                end)
            end
            -- At the latest 3 seconds from now, should the end of the swing not be seen.
            ExecuteWithDelay(3000, function()
                ExecuteInGameThread(function() pcall(RestoreAngles, nil) end)
            end)
        end
        -- A record that holds nothing is not kept.
        if Slot and #Slot.order == 0 and next(Slot.angles) == nil then Kept[Address] = nil end

        Out(Ar, string.format("turn: the character faces %s (was %s); swing: TryActivateAbilityByClass returned %s",
            Show(NewYaw), Show(Rotation.Yaw), Show(StartSwing(Ar))))
    end)

    Command("view", "<degrees, -180 to 180; minus is left>", function(Ar, Words)
        if not Ready(Ar) then return end
        local Degrees = NumberArg(Ar, Words, -180, 180, "view <degrees, -180 to 180; minus is left>")
        if Degrees == nil then return end
        local Controller = Game.Controller()
        local Before = nil
        Try(Ar, "call GetControlRotation", function()
            local R = Controller:GetControlRotation()
            Before = { Pitch = tonumber(R.Pitch), Yaw = tonumber(R.Yaw), Roll = tonumber(R.Roll) }
        end)
        if not Before or not Before.Yaw then
            Out(Ar, "view: the control rotation can't be read; nothing is done")
            return
        end
        local NewYaw = Core.Direction(Before.Yaw, Degrees)
        Try(Ar, string.format("call SetControlRotation(yaw %s, was %s)", Show(NewYaw), Show(Before.Yaw)), function()
            Controller:SetControlRotation({ Pitch = Before.Pitch or 0, Yaw = NewYaw, Roll = Before.Roll or 0 })
        end)
        local After = nil
        pcall(function() After = tonumber(Controller:GetControlRotation().Yaw) end)
        Out(Ar, string.format("view: the control rotation's yaw was %s and is now %s. Did the camera follow?",
            Show(Before.Yaw), Show(After)))
    end)

    -- Gives one item directly, with the call that writes no flag and no statistic (RE-157).
    Command("give", "<words of an item's name>", function(Ar, Words)
        if not Ready(Ar) then return end
        local Wanted = table.concat(Words, " ")
        local Matches, All = {}, {}
        for Name in pairs(Core.ITEMS) do
            All[#All + 1] = Name
            if Wanted ~= "" and Name:lower():find(Wanted, 1, true) then Matches[#Matches + 1] = Name end
        end
        table.sort(All)
        table.sort(Matches)
        if #Matches ~= 1 then
            Out(Ar, "give: name one item. " .. (#Matches > 1 and ("These fit: " .. table.concat(Matches, ", "))
                or ("The items: " .. table.concat(All, ", "))))
            return
        end
        local Item, Code = Matches[1], Core.ITEMS[Matches[1]]
        local Player = Game.Player()
        local Inventory, Owner = Game.Part(Player, "Inventory"), Game.Part(Player, "MetaModifierOwnerComponent")
        if not Inventory or not Owner then
            Out(Ar, "give: the player's Inventory or MetaModifierOwnerComponent is not found")
            return
        end
        local Name = nil
        Try(Ar, "build FName(" .. Code .. ", EFindName.FNAME_Add) from a Lua string", function()
            Name = FName(Code, EFindName.FNAME_Add)
        end)
        if Name == nil then return end
        local function Held()
            local Ok, Has = Try(Ar, "call Inventory:HasArtefact(" .. Code .. ")", function()
                return Inventory:HasArtefact(Name)
            end)
            if Ok then return Has end
            return nil
        end
        local Before = Held()
        if Before == true then
            Out(Ar, "give: you hold " .. Item .. " already; the game refuses a second copy (RE-155), so nothing is given")
            return
        end
        Try(Ar, "call MetaModifierOwnerComponent:SpawnMetaModifier(" .. Code .. ")", function()
            Owner:SpawnMetaModifier(Name)
        end)
        Out(Ar, string.format("give: %s (%s): held before %s, held now %s", Item, Code, Show(Before), Show(Held())))
    end)

    -- The query the blade itself makes of the enemy manager (RE-158).
    Command("enemies", "[range, 100 to 20000; 2000 if left out]", function(Ar, Words)
        if not Ready(Ar) then return end
        local Range = tonumber(Words[1]) or 2000
        if Range ~= Range or Range < 100 or Range > 20000 then Range = 2000 end
        local Player, Manager, Here = Game.Player(), nil, nil
        Try(Ar, "call FindFirstOf(EnemyManager)", function() Manager = FindFirstOf("EnemyManager") end)
        Try(Ar, "call K2_GetActorLocation on the character", function()
            local L = Player:K2_GetActorLocation()
            Here = { X = tonumber(L.X), Y = tonumber(L.Y), Z = tonumber(L.Z) }
        end)
        if not Valid(Manager) or not Here or not Here.X then
            Out(Ar, "enemies: " .. (Valid(Manager) and "the player's location can't be read" or "no EnemyManager found"))
            return
        end
        local List = nil
        local Ok = Try(Ar, string.format("call GetNearbyEnemies(here, %s, nil, false)", Show(Range)), function()
            List = Manager:GetNearbyEnemies({ X = Here.X, Y = Here.Y, Z = Here.Z }, Range + 0.0, nil, false)
        end)
        if not Ok then
            Ok = Try(Ar, string.format("call GetNearbyEnemies(here, %s, an invalid object, false)", Show(Range)), function()
                List = Manager:GetNearbyEnemies({ X = Here.X, Y = Here.Y, Z = Here.Z }, Range + 0.0, CreateInvalidObject(), false)
            end)
        end
        if not Ok then return end
        if List == nil then
            Out(Ar, "enemies: GetNearbyEnemies returned nothing")
            return
        end
        Out(Ar, "enemies: GetNearbyEnemies returned a " .. type(List))
        local Count, Lines = 0, 0
        -- An element is the enemy itself (a plain table of results), or a wrapper to unwrap (a TArray).
        local function Visit(Index, Element)
            Count = Count + 1
            if Lines >= 30 then return end
            local Enemy = nil
            if not pcall(function() Enemy = Element:get() end) or not Valid(Enemy) then Enemy = Element end
            local Distance = nil
            pcall(function()
                local L = Enemy:K2_GetActorLocation()
                local DX, DY, DZ = tonumber(L.X) - Here.X, tonumber(L.Y) - Here.Y, tonumber(L.Z) - Here.Z
                Distance = math.sqrt(DX * DX + DY * DY + DZ * DZ)
            end)
            Out(Ar, string.format("enemy %d: %s, %s units away, EnemyType %s", Count, tostring(ClassNameOf(Enemy)),
                Distance and string.format("%.0f", Distance) or "-", Show(Read(Enemy, "EnemyType"))))
            Lines = Lines + 1
        end
        Try(Ar, "walk the returned list of enemies", function()
            if type(List) == "table" then
                for Index, Element in ipairs(List) do Visit(Index, Element) end
            else
                List:ForEach(Visit)
            end
        end)
        Out(Ar, string.format("enemies: %d within %s units", Count, Show(Range)))
    end)

    -- Whether the mod can tell that melee is held: the engine's IsInputKeyDown on the key named in
    -- settings.lua, read every 100 ms for 3 seconds and logged when it changes.
    Command("key", "", function(Ar)
        if not Ready(Ar) then return end
        local KeyName = Game.Settings and Game.Settings.melee_key or "auto"
        if KeyName == "auto" then
            Out(Ar, "key: set melee_key in settings.lua to your melee key's Unreal name (for example \"N\" or \"LeftMouseButton\"), type blade reload, then try again")
            return
        end
        local Controller = Game.Controller()
        local Name, First = nil, nil
        Try(Ar, "build FName(" .. KeyName .. ") from a Lua string", function() Name = FName(KeyName, EFindName.FNAME_Add) end)
        if Name == nil then return end
        local Ok = Try(Ar, "call IsInputKeyDown({ KeyName = " .. KeyName .. " })", function()
            First = Controller:IsInputKeyDown({ KeyName = Name })
        end)
        if not Ok then return end
        Out(Ar, "key: " .. KeyName .. " is " .. (First and "down" or "up") .. ". Press and hold melee now; changes are logged for 3 seconds.")
        local Last, Ticks = First, 0
        local function Tick()
            Ticks = Ticks + 1
            local Down = nil
            pcall(function() Down = Controller:IsInputKeyDown({ KeyName = Name }) end)
            if Down ~= nil and Down ~= Last then
                Last = Down
                Out(nil, string.format("key: %s is %s t=%.3f", KeyName, Down and "down" or "up", Game.Time()))
            end
            if Ticks < 30 then
                ExecuteWithDelay(100, function() ExecuteInGameThread(Tick) end)
            else
                Out(nil, "key: done")
            end
        end
        ExecuteWithDelay(100, function() ExecuteInGameThread(Tick) end)
    end)

    -- An FText argument, and the game's own notice. Community mods on UE4SS 2.5.2 report crashes on
    -- FText parameters, so the README runs this last.
    Command("notice", "", function(Ar)
        if not Ready(Ar) then return end
        local Hud, Controller = nil, Game.Controller()
        pcall(function() Hud = StaticFindObject("/Script/Returnal.Default__TouristHUD") end)
        if not Valid(Hud) then
            Out(Ar, "notice: TouristHUD's default object is not found")
            return
        end
        Out(nil, "about to pass an FText")
        local Ok = Try(Ar, "call HUDShowOverlayNotification(Controller, FText, 2)", function()
            Hud:HUDShowOverlayNotification(Controller, FText("AtropianBlade probe"), 2.0)
        end)
        if Ok then Out(Ar, "notice: called. Did \"AtropianBlade probe\" show on screen?") end
    end)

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
