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
    local function Near(A, B) return type(A) == "number" and math.abs(A - B) < 1e-6 end
    local function Has(Warnings, Needle)
        for _, W in ipairs(Warnings) do
            if W:find(Needle, 1, true) then return true end
        end
        return false
    end

    -- settings
    local S, W = Core.Settings(nil)
    Check("settings: defaults", S.enabled == true and S.mode == "fan" and S.swings == 3 and S.speed == 2
        and S.angle == 15 and S.reach == 1000 and S.radius == 250 and S.gap == 2 and S.camera == "free" and S.iframes == true
        and S.probe == false and S.keys.toggle == "F4" and S.keys.mode == "F3" and #W == 0)
    S, W = Core.Settings({ swings = 6, mode = "whirl", speed = "fast", camera = "locked", extra = 1 })
    Check("settings: more than three slashes is refused", S.swings == 3 and Has(W, "swings"))
    Check("settings: an unknown mode is refused", S.mode == "fan" and Has(W, "mode"))
    Check("settings: a wrong speed is refused", S.speed == 2 and Has(W, "speed"))
    Check("settings: a right value is kept", S.camera == "locked")
    Check("settings: an unknown key is named", Has(W, "extra: not a setting"))
    S, W = Core.Settings({ radius = 400 })
    Check("settings: a radius a standing slash can't bridge is refused", S.radius == 250 and Has(W, "radius"))
    S, W = Core.Settings("nonsense")
    Check("settings: not a table", S.swings == 3 and #W == 1)

    -- one setting changed from the console
    S = Core.Settings(nil)
    local Ok = Core.Set(S, "swings", "2")
    Check("set: swings 2", Ok and S.swings == 2)
    Ok = Core.Set(S, "swings", "4")
    Check("set: swings 4 is refused", not Ok and S.swings == 2)
    Ok = Core.Set(S, "swings", "2.5")
    Check("set: swings 2.5 is refused", not Ok and S.swings == 2)
    Ok = Core.Set(S, "mode", "circle")
    Check("set: mode circle", Ok and S.mode == "circle")
    Ok = Core.Set(S, "iframes", "off")
    Check("set: iframes off", Ok and S.iframes == false)
    Ok = Core.Set(S, "gap", "0")
    Check("set: gap 0 is refused, since it breaks the next slash", not Ok and S.gap == 2)
    Ok = Core.Set(S, "cooldown", "0")
    Check("set: not a setting", not Ok)
    Check("next mode", Core.NextMode("fan") == "hop" and Core.NextMode("hop") == "circle"
        and Core.NextMode("circle") == "fan" and Core.NextMode("x") == "fan")

    -- angles
    Check("wrap", Core.Wrap(190) == -170 and Core.Wrap(-190) == 170 and Core.Wrap(180) == 180 and Core.Wrap(360) == 0)
    Check("yaw to", Near(Core.YawTo(0, 0, 10, 0), 0) and Near(Core.YawTo(0, 0, 0, 10), 90)
        and Near(Core.YawTo(0, 0, -10, 0), 180) and Core.YawTo(5, 5, 5, 5) == 0)
    S = Core.Settings(nil)
    Check("fan: left, then right", Core.Offset(S, 1) == 0 and Core.Offset(S, 2) == -15 and Core.Offset(S, 3) == 15)
    S.angle = 40
    Check("fan: as far as the angle says", Core.Offset(S, 2) == -40 and Core.Offset(S, 3) == 40)
    Check("direction wraps", Core.Direction(170, 15) == -175)

    -- the hit window's end
    Check("natural close: a slash's end montage, past the window", Core.NaturalClose("AM_melee2_0_sword_slash_1st_Idle_End", 0.259)
        and Core.NaturalClose("AM_melee2_0_Air_End", 0.261) and Core.NaturalClose("AM_melee2_0_Adrenaline_End_ShortHalf", 0.27))
    Check("natural close: not another montage", not Core.NaturalClose("AM_kockback", 0.5)
        and not Core.NaturalClose("AM_melee2_0_sword_slash_1st_Idle_Loop", 0.3) and not Core.NaturalClose("AM_HookShot_End", 0.3))
    Check("natural close: not before the window's end, not without a montage", not Core.NaturalClose("AM_melee2_0_Air_End", 0.19)
        and not Core.NaturalClose(nil, 0.3) and not Core.NaturalClose("AM_melee2_0_Air_End", nil))

    -- the nearest enemy
    local List = { { x = 500, y = 0, id = 1 }, { x = 100, y = 0, id = 2 }, { x = 0, y = 2000, id = 3 } }
    Check("nearest", Core.Nearest(0, 0, List, nil, 1000) == 2)
    Check("nearest: leaves out the ones already hit", Core.Nearest(0, 0, List, { [2] = true }, 1000) == 1)
    Check("nearest: none in reach", Core.Nearest(0, 0, List, { [1] = true, [2] = true }, 1000) == nil
        and Core.Nearest(0, 0, {}, nil, 1000) == nil)

    -- the enemies the first slash is at
    local Around = { { x = -120, y = 0, id = 1 }, { x = 150, y = 10, id = 2 }, { x = 400, y = 150, id = 3 } }
    Check("ahead: the one in front, not the nearest", Core.Ahead(0, 0, 0, Around, 1000) == 2)
    Check("ahead: none in front", Core.Ahead(0, 0, 90, Around, 1000) == nil and Core.Ahead(0, 0, 0, Around, 100) == nil)
    Check("ahead: across the turn from 180 to -180", Core.Ahead(0, 0, -175, Around, 1000) == 1)
    Check("swept: close and in front", Core.Swept(0, 0, 0, Around[2]) and not Core.Swept(0, 0, 0, Around[1])
        and not Core.Swept(0, 0, 0, Around[3]))

    -- round the enemy
    local X, Y, Facing = Core.CirclePoint(0, 0, 0, 1, 300)
    Check("circle: the first slash's own side", Near(X, 300) and Near(Y, 0) and Facing == 180)
    X, Y, Facing = Core.CirclePoint(100, 100, 0, 2, 300)
    Check("circle: a third of the way round", Near(X, 100 + 300 * math.cos(math.rad(120)))
        and Near(Y, 100 + 300 * math.sin(math.rad(120))) and Near(Facing, -60))

    -- the status
    S = Core.Settings({ swings = 1 })
    Check("status: one slash is the game's own", Has(Core.StatusLines(S, {}, true), "the game's own slash"))

    -- the console's words
    local Words = Core.Words("blade Mode HOP", nil)
    Check("words", #Words == 2 and Words[1] == "mode" and Words[2] == "hop")
    Check("words: parameters win", Core.Words("blade x", { "Speed", "3" })[1] == "speed")

    -- the probe's
    Check("repair", Near(Core.Repair(0.39, 0.99), 0.6) and Core.Repair(2, 0.99) == 0 and Near(Core.Repair(-1, 0.99), 0.99))

    return Passed, Failed
end
