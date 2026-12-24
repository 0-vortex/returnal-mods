-- Checks of ab_core.lua. No UE4SS call. In game: blade test.
return function(Core, Print)
    local Passed, Failed = 0, 0
    local function Check(Name, Ok, Detail)
        if Ok then
            Passed = Passed + 1
        else
            Failed = Failed + 1
            Print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
        end
    end
    local function Eq(A, B)
        if type(A) ~= "table" or type(B) ~= "table" or #A ~= #B then return false end
        for i = 1, #A do
            if A[i] ~= B[i] then return false end
        end
        return true
    end
    local function Near(A, B) return type(A) == "number" and math.abs(A - B) < 1e-9 end
    local function Has(Warnings, Needle)
        for _, W in ipairs(Warnings) do
            if W:find(Needle, 1, true) then return true end
        end
        return false
    end

    -- settings
    local S, W = Core.Settings(nil)
    Check("settings: defaults", S.enabled == true and S.speed == 0 and S.rate == 0 and S.cleave == 0
        and S.hold == true and S.hit_stop == true and S.camera == "locked" and S.air_swings == 99
        and S.chain.swings == 12 and S.chain.range == 2000 and S.kit.at_cycle_start == true
        and Eq(S.kit.items, Core.KIT) and #Core.KIT == 7 and next(S.items) == nil and S.repair.on == false
        and S.repair.hold_at == 0.99 and S.melee_key == "auto" and S.keys.toggle == "F4"
        and S.keys.cleave == "F3" and #W == 0, #W)
    Check("settings: default numbers", Eq(S.levels.speed, { 1, 1.5, 2, 3, 4 })
        and Eq(S.levels.cooldown, { 1.0, 0.5, 0.25, 0.1, 0 }) and Eq(S.patterns[1], { 0, -15, 15 })
        and Eq(S.patterns[2], { 0, -15, 15, -30, 30 }) and Eq(S.patterns[3], { 0, 45, 90, 135, 180, 225, 270, 315 }))
    S, W = Core.Settings({ speed = 9, rate = "fast", cleave = 2.5, hold = "yes", camera = "side",
        levels = { speed = "fast", cooldown = { 1, 0.5 } }, air_swings = 0, patterns = {},
        chain = { swings = 0, range = 50 }, repair = { on = "y", hold_at = 2 }, bogus = 1 })
    Check("settings: wrong values get their defaults", S.speed == 0 and S.rate == 0 and S.cleave == 0
        and S.hold == true and S.camera == "locked" and Eq(S.levels.speed, { 1, 1.5, 2, 3, 4 })
        and Eq(S.levels.cooldown, { 1.0, 0.5, 0.25, 0.1, 0 }) and S.air_swings == 99 and #S.patterns == 3
        and S.chain.swings == 12 and S.chain.range == 2000 and S.repair.on == false and S.repair.hold_at == 0.99)
    Check("settings: one warning for each wrong value", #W == 14 and Has(W, "speed") and Has(W, "bogus"), #W)
    S, W = Core.Settings({ enabled = false, speed = 4, rate = 4, cleave = 3, hold = false, hit_stop = false,
        camera = "free", levels = { speed = { 1, 2, 3, 5, 10 }, cooldown = { 1, 0.4, 0.2, 0.05, 0 } },
        air_swings = 3, patterns = { { 0, -20, 20 }, { 0, 90, 180, 270 }, { 0 } },
        chain = { swings = 20, range = 3000 },
        kit = { at_cycle_start = false, items = { "Emergency Melee", "Adrenaline Fury", "Sword Of Doom" } },
        items = { emergency_melee_cooldown = 0.1, melee_response_damage = 4, made_up = 1 },
        repair = { on = true, hold_at = 0.5 }, melee_key = "N", keys = { toggle = "F1", cleave = "F3" } })
    Check("settings: valid values are kept", S.enabled == false and S.speed == 4 and S.rate == 4 and S.cleave == 3
        and S.hold == false and S.hit_stop == false and S.camera == "free" and Eq(S.levels.speed, { 1, 2, 3, 5, 10 })
        and Eq(S.levels.cooldown, { 1, 0.4, 0.2, 0.05, 0 }) and S.air_swings == 3 and Eq(S.patterns[2], { 0, 90, 180, 270 })
        and Eq(S.patterns[3], { 0 }) and S.chain.swings == 20 and S.chain.range == 3000
        and S.kit.at_cycle_start == false and Eq(S.kit.items, { "Emergency Melee", "Adrenaline Fury" })
        and S.items.emergency_melee_cooldown == 0.1 and S.items.melee_response_damage == 4 and S.items.made_up == nil
        and S.repair.on == true and S.repair.hold_at == 0.5 and S.melee_key == "N" and S.keys.toggle == "F1")
    Check("settings: an unknown item and an unknown scale are dropped", #W == 2 and Has(W, "Sword Of Doom")
        and Has(W, "made_up"), #W)
    S, W = Core.Settings("text")
    Check("settings: not a table", S.speed == 0 and #W == 1, #W)
    S, W = Core.Settings({ patterns = { { 5, 10 }, { 0, 15 }, { 0 } }, items = { emergency_melee_cooldown = 11 } })
    Check("settings: a pattern must start at 0, a scale must be in range", Eq(S.patterns[1], { 0, -15, 15 })
        and S.items.emergency_melee_cooldown == nil and #W == 2, #W)

    -- the numbers behind the levels
    local V = Core.Values((Core.Settings(nil)))
    Check("values: level 0 asks for nothing", V.speed == nil and V.cooldown == nil and V.clearCooldown == false
        and V.airSwings == nil and V.hitStop == true)
    V = Core.Values((Core.Settings({ speed = 2, rate = 2, hit_stop = false })))
    Check("values: level 2", V.speed == 2 and V.cooldown == 0.25 and V.clearCooldown == false and V.airSwings == 99
        and V.hitStop == false)
    V = Core.Values((Core.Settings({ speed = 4, rate = 4 })))
    Check("values: level 4 has no cooldown", V.speed == 4 and V.cooldown == nil and V.clearCooldown == true
        and V.airSwings == 99)
    V = Core.Values((Core.Settings({ enabled = false, speed = 4, rate = 4, hit_stop = false })))
    Check("values: off asks for nothing", V.speed == nil and V.cooldown == nil and V.clearCooldown == false
        and V.airSwings == nil and V.hitStop == true)

    -- the status
    local L = Core.StatusLines(Core.Settings({ speed = 2, rate = 1, cleave = 1,
        items = { emergency_melee_cooldown = 0.1 } }))
    Check("status: lines", #L == 9 and L[1] == "AtropianBlade " .. Core.VERSION .. ": on" and L[2] == "speed 2: x2"
        and L[3] == "rate 1: cooldown 0.5 s, swings per jump 99" and L[4] == "cleave 1: 3 swings at 0, -15, 15"
        and L[5] == "hold on, hit-stop on, camera locked"
        and L[6] == "kit at cycle start: Blade Balancer, Emergency Melee, Melee Response, Execution Bolts, "
            .. "Execution Blast, Execution Rush, Execution Coolant"
        and L[7] == "scaled items: emergency_melee_cooldown 0.1" and L[8] == "auto-repair off (holds 0.99)"
        and L[9] == "warnings: 0", table.concat(L, " | "))
    L = Core.StatusLines(Core.Settings({ enabled = false, speed = 7, rate = 4, cleave = 4, hold = false,
        hit_stop = false, camera = "free", kit = { at_cycle_start = false }, repair = { on = true } }))
    Check("status: off, a warning, no cooldown and the chain", #L == 10
        and L[1] == "AtropianBlade " .. Core.VERSION .. ": off" and L[2] == "speed 0: the game's"
        and L[3] == "rate 4: no cooldown, swings per jump 99"
        and L[4] == "cleave 4: chain of up to 12 swings within 2000" and L[5] == "hold off, hit-stop off, camera free"
        and L[6]:find("^kit on command only: Blade Balancer, ") ~= nil and L[7] == "scaled items: none"
        and L[8] == "auto-repair on (holds 0.99)" and L[9] == "warnings: 1" and L[10]:find("speed", 1, true) ~= nil,
        table.concat(L, " | "))

    -- the command's words
    Check("words", Eq(Core.Words("blade Probe SPEED 2", nil), { "probe", "speed", "2" })
        and Eq(Core.Words("blade", {}), {}) and Eq(Core.Words("blade x", { "Kit" }), { "kit" })
        and Eq(Core.Words(nil, nil), {}))

    -- angles
    Check("angles: wrap", Core.Wrap(0) == 0 and Core.Wrap(180) == 180 and Core.Wrap(-180) == 180
        and Core.Wrap(190) == -170 and Core.Wrap(-190) == 170 and Core.Wrap(540) == 180 and Core.Wrap(720) == 0)
    Check("angles: difference", Core.AngleDiff(10, 350) == 20 and Core.AngleDiff(-170, 170) == 20
        and Core.AngleDiff(0, 180) == 180 and Core.AngleDiff(90, 90) == 0)
    Check("angles: yaw to a point", Near(Core.YawTo(0, 0, 100, 0), 0) and Near(Core.YawTo(0, 0, 0, 100), 90)
        and Near(Core.YawTo(0, 0, -100, 0), 180) and Near(Core.YawTo(0, 0, 0, -100), -90)
        and Core.YawTo(5, 5, 5, 5) == 0)
    Check("angles: direction", Core.Direction(170, 15) == -175 and Core.Direction(-170, -15) == 175
        and Core.Direction(0, -15) == -15)

    -- patterns
    local P = Core.Pattern((Core.Settings(nil)))
    Check("pattern: off at level 0", P.kind == "none")
    P = Core.Pattern((Core.Settings({ cleave = 1 })))
    Check("pattern: the fan of 3", P.kind == "fan" and Eq(P.directions, { 0, -15, 15 }) and Eq(P.slices, { 7.5, 7.5, 7.5 }))
    P = Core.Pattern((Core.Settings({ cleave = 2 })))
    Check("pattern: the fan of 5", Eq(P.directions, { 0, -15, 15, -30, 30 })
        and Eq(P.slices, { 7.5, 7.5, 7.5, 7.5, 7.5 }))
    P = Core.Pattern((Core.Settings({ cleave = 3 })))
    Check("pattern: the whirl", P.kind == "fan" and #P.directions == 8
        and Eq(P.slices, { 22.5, 22.5, 22.5, 22.5, 22.5, 22.5, 22.5, 22.5 }))
    P = Core.Pattern((Core.Settings({ cleave = 4 })))
    Check("pattern: the chain", P.kind == "chain" and P.swings == 12 and P.range == 2000 and P.slice == 10)
    Check("pattern: slices of an uneven list", Core.Slice({ 0, 10, 90 }, 1) == 5 and Core.Slice({ 0, 10, 90 }, 3) == 40
        and Core.Slice({ 0 }, 1) == 180 and Core.Slice({ 0, 350 }, 1) == 5)
    P = Core.Pattern((Core.Settings({ enabled = false, cleave = 2 })))
    Check("pattern: off when the mod is off", P.kind == "none")

    -- the repair rule
    Check("repair: under, at, above, at 0, below 0, unknown", Near(Core.Repair(0.5, 0.99), 0.49)
        and Core.Repair(0.99, 0.99) == 0 and Core.Repair(2, 0.99) == 0 and Near(Core.Repair(0, 0.99), 0.99)
        and Near(Core.Repair(-1, 0.99), 0.99) and Core.Repair(nil, 0.99) == 0)

    return Passed, Failed
end
