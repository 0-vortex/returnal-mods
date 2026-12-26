-- The tests of srk_ui: the rules set "ui", its file and the Settings page's rows. No UE4SS call, so they run
-- in any Lua 5.4 (README, "For developers") as well as in game with srk_selftest.
-- Called as Run(Core, Log, Sets, Seeds, Overlay, UI); returns the passed and failed counts.

return function(Core, Log, Sets, Seeds, Overlay, UI)
    UI.Use(Core, Seeds, Overlay)
    local Passed, Failed = 0, 0
    local function Check(Name, Ok, Detail)
        if Ok then
            Passed = Passed + 1
        else
            Failed = Failed + 1
            Log("FAIL ui: " .. Name .. (Detail and (": " .. tostring(Detail)) or ""))
        end
    end

    local function Load(Text)
        local Chunk, Err = load(Text, "ui", "t", {})
        if not Chunk then return nil, Err end
        local Ok, R = pcall(Chunk)
        if not Ok then return nil, R end
        return R
    end

    local function RowOf(Rows, Id)
        for _, R in ipairs(Rows) do
            if R.id == Id then return R end
        end
        return nil
    end

    local function IndexOf(List, Value)
        for i, V in ipairs(List) do
            if V == Value then return i end
        end
        return nil
    end

    -- Every shipped set: its canonical file loads back to the same rules, with the same fingerprint.
    for _, Name in ipairs({ "default", "glitched", "glitchless", "tower", "template" }) do
        local Set = Sets[Name]
        if Set then
            local C, Meta = UI.CopyOf(Set, Name, "-- " .. Name)
            local Text = UI.FileText(C, Meta)
            local Back, Err = Load(Text)
            Check(Name .. ": the ui file loads", Back ~= nil, Err)
            if Back then
                Check(Name .. ": the same rules come back", UI.Body((UI.Canonical(Back))) == UI.Body(C))
                Check(Name .. ": the same rules print", UI.RulesPrint(Back) == UI.RulesPrint(Set))
                Check(Name .. ": the copy is not changed", not UI.Changed(Back, UI.ReadMeta(Text)))
                local _, Warnings = Core.Resolve(Back, Core.ShippedPools())
                local _, Before = Core.Resolve(Set, Core.ShippedPools())
                Check(Name .. ": the copy warns as the set does", #Warnings == #Before, #Warnings .. " against " .. #Before)
            end
            local Meta2 = UI.ReadMeta(Text)
            Check(Name .. ": the header names the set", Meta2 and Meta2.from == Name, Meta2 and Meta2.from)
            Check(Name .. ": the header keeps the copy's print", Meta2 and Meta2.copy == Meta.copy)
            Check(Name .. ": the label", UI.Label(UI.SET, Set, Meta2) == "ui:" .. Name, UI.Label(UI.SET, Set, Meta2))
            Check(Name .. ": another set keeps its name", UI.Label(Name, Set, Meta2) == Name)
        end
    end

    -- The canonical form.
    Check("default is empty", UI.Body((UI.Canonical({}))) == "return {\n}\n", UI.Body((UI.Canonical({}))))
    local G = Sets.glitched and UI.Canonical(Sets.glitched) or nil
    if G then
        Check("glitched: the game's trait level is left out", G.trait_level == nil)
        Check("glitched: locked traits as in the game are left out", G.disable_locked_traits == nil)
        Check("glitched: forced lockdowns stay", G.random_lockdowns == false)
        Check("glitched: alt-fires in the game's order",
            table.concat(G.disabled_altfires or {}, ",") == "Shockstream,Shieldbreaker,Killsight,Trackerswarm,Horizontal Barrage",
            table.concat(G.disabled_altfires or {}, ","))
        Check("glitched: weapons by row", G.weapons and G.weapons.BP_Player_BionicShotgun_WithTraits_C
            and G.weapons.BP_Player_BionicShotgun_WithTraits_C.altfire == "Trackerswarm")
        Check("glitched: seeds.enabled = true is left out", G.seeds and G.seeds.enabled == nil)
        Check("glitched: the boss tower's H", G.rooms and G.rooms.SW_Boss_Tower_05 == "H")
        Check("glitched: the 103 seeds stay in order", G.seeds and #G.seeds["Derelict Citadel"] == 103
            and G.seeds["Derelict Citadel"][1] == 13089526)
    end
    local Messy = UI.Canonical({ Trait_Level = 2.0, Disabled_AltFires = { ["Killsight"] = true, "Blast Shell" },
        weapons = { BionicShotgun = { Tier1 = { "Slug Shot" }, tier2 = { "Explosive Spit", "Rapid Spitter" } } },
        tower = { Enabled = true, start_weapon = "pylon launcher" }, seeds = { others = "Default", enabled = true } })
    Check("spelling: trait_level", Messy.trait_level == 2)
    Check("spelling: names as keys become a list", table.concat(Messy.disabled_altfires or {}, ",") == "Blast Shell,Killsight",
        table.concat(Messy.disabled_altfires or {}, ","))
    local Spit = Messy.weapons and Messy.weapons.BP_Player_BionicShotgun_WithTraits_C or {}
    Check("a list of one name is the name", Spit.tier1 == "Slug Shot", Spit.tier1)
    Check("a list of names in the pool's order", type(Spit.tier2) == "table" and Spit.tier2[1] == "Rapid Spitter")
    Check("tower: the default enabled is left out and the weapon named", Messy.tower and Messy.tower.enabled == nil
        and Messy.tower.start_weapon == "Electropylon Driver", Messy.tower and Messy.tower.start_weapon)
    Check("seeds: the defaults are left out", Messy.seeds and next(Messy.seeds) == nil)
    Check("the same rules, the same print", UI.RulesPrint({ trait_level = 2, disabled_altfires = { "Killsight", "Blast Shell" } })
        == UI.RulesPrint({ disabled_altfires = { "blast shell", ["killsight"] = true }, Trait_Level = 2.0, one_kill_level_up = false }))
    Check("internal names become in-game names", UI.Body((UI.Canonical({ disabled_altfires = { "AltFire_Grenade" } })))
        :find('"Blast Shell"', 1, true) ~= nil)
    Check("numbers", UI.Body({ trait_level = 2.0 }):find("trait_level = 2,", 1, true) ~= nil)
    local Chances = UI.Canonical({ weapons = { KineticRifle = { tier3 = { ["Leech Rounds"] = 1, ["Payload Rounds"] = 0.5 } } } })
    local Back = Load(UI.FileText(Chances, nil))
    Check("chances survive", Back and Back.weapons and Back.weapons["Tachyomatic Carbine"]
        and Back.weapons["Tachyomatic Carbine"].tier3["Payload Rounds"] == 0.5)
    Check("no header without a copy", UI.ReadMeta(UI.FileText(Chances, nil)) == nil)
    Check("a header read with Windows line endings", (UI.ReadMeta(("-- x\r\n-- from: glitched 1234abcd\r\n-- copy: 0badf00d\r\nreturn {}\r\n")) or {}).copy == "0badf00d")

    -- The rows.
    local function Ctx(Rules, Extra)
        local C = { rules = UI.Canonical(Rules or {}), set = UI.SET, meta = nil, changed = false,
            weapon = "BP_Player_BionicShotgun_WithTraits_C", off = false, lock = nil, practice = nil,
            mode = "none", overlay = Overlay.DEFAULTS, kept = UI.Kept(UI.Canonical(Rules or {}), {}) }
        for K, V in pairs(Extra or {}) do C[K] = V end
        return C
    end
    local Ids = {}
    for _, R in ipairs(UI.Rows(Ctx(Sets.tower or {}))) do
        Check("row " .. R.id .. " has values", #R.values >= 1)
        Check("row " .. R.id .. " has its index", type(R.index) == "number" and R.index >= 1 and R.index <= #R.values,
            tostring(R.index) .. " of " .. #R.values)
        Check("row " .. R.id .. " once", not Ids[R.id])
        Ids[R.id] = true
        for _, V in ipairs(R.values) do Check("row " .. R.id .. ": a short value", #V <= 30, V) end
    end

    if Sets.glitched then
        local Meta = { from = "glitched", copy = UI.RulesPrint(Sets.glitched) }
        local C0 = Ctx(Sets.glitched, { meta = Meta })
        local Rows = UI.Rows(C0)
        local T2 = RowOf(Rows, "w_tier2")
        Check("glitched: Spitmaw tier 2 shows Rapid Spitter", T2 and T2.values[T2.index] == "Rapid Spitter", T2 and T2.values[T2.index])
        local Act = UI.Choose(C0, "w_tier2", IndexOf(T2.values, "Explosive Spit"))
        Check("a pick writes the rules", Act and Act.kind == "rules")
        local New = Act and Act.rules or {}
        Check("the pick is in the rules", New.weapons and New.weapons.BP_Player_BionicShotgun_WithTraits_C.tier2 == "Explosive Spit")
        Check("then ui is changed", UI.Changed(New, Meta))
        Check("the label says so", UI.Label(UI.SET, New, Meta) == "ui:glitched*")
        local C1 = Ctx(New, { meta = Meta, changed = true })
        local T2b = RowOf(UI.Rows(C1), "w_tier2")
        local Undo = UI.Choose(C1, "w_tier2", IndexOf(T2b.values, "Rapid Spitter"))
        Check("the same pick again is the copy again", Undo and not UI.Changed(Undo.rules, Meta))
        -- an alt-fire turned off and on again
        local Mine = RowOf(UI.Rows(C0), "altfire:15")
        Check("Proximity Mine allowed in glitched", Mine and Mine.index == 1)
        local Off = UI.Choose(C0, "altfire:15", 2)
        Check("Proximity Mine never", Off and IndexOf(Off.rules.disabled_altfires, "Proximity Mine") ~= nil)
        local OnAgain = UI.Choose(Ctx(Off.rules), "altfire:15", 1)
        Check("Proximity Mine allowed again is the copy again", OnAgain and not UI.Changed(OnAgain.rules, Meta))
        -- the layouts: the drawn list is kept for the session
        local Citadel = RowOf(Rows, "seed:Derelict Citadel")
        Check("Derelict Citadel shows the kept list", Citadel and Citadel.values[Citadel.index] == "103 seeds",
            Citadel and Citadel.values[Citadel.index])
        local Game = UI.Choose(C0, "seed:Derelict Citadel", 1)
        Check("the game's layout", Game and Game.rules.seeds and Game.rules.seeds["Derelict Citadel"] == nil)
        local C2 = Ctx(Game.rules, { meta = Meta, kept = UI.Kept(G, {}) })
        local Citadel2 = RowOf(UI.Rows(C2), "seed:Derelict Citadel")
        Check("the kept list is still offered", Citadel2 and IndexOf(Citadel2.values, "103 seeds") ~= nil)
        local Again = UI.Choose(C2, "seed:Derelict Citadel", IndexOf(Citadel2.values, "103 seeds"))
        Check("and gives the copy again", Again and not UI.Changed(Again.rules, Meta))
        -- the template row
        local Tpl = RowOf(UI.Rows(Ctx(New, { meta = Meta, changed = true })), "template")
        Check("the template row says changed", Tpl and Tpl.values[Tpl.index] == "glitched*", Tpl and Tpl.values[Tpl.index])
        local Copy = UI.Choose(Ctx(New, { meta = Meta, changed = true }), "template", IndexOf(Tpl.values, "glitchless"))
        Check("a template", Copy and Copy.kind == "template" and Copy.set == "glitchless")
        Check("the changed value asks for nothing", UI.Choose(Ctx(New, { meta = Meta, changed = true }), "template", Tpl.index) == nil)
    end

    -- Switches, levels, the Tower, the live rows.
    local C = Ctx({})
    local LevelRow = RowOf(UI.Rows(C), "trait_level")
    Check("the trait levels", LevelRow and table.concat(LevelRow.values, ",") == "the game's,by weapon level,1,2,3",
        LevelRow and table.concat(LevelRow.values, ","))
    local Level = UI.Choose(C, "trait_level", 3)
    Check("trait level 1", Level and Level.rules.trait_level == 1)
    local Level0 = UI.Choose(C, "trait_level", 2)
    Check("trait level by weapon level", Level0 and Level0.rules.trait_level == 0)
    if Sets.tower then
        local Tower = RowOf(UI.Rows(Ctx(Sets.tower)), "trait_level")
        Check("the set tower's trait level shown", Tower and Tower.values[Tower.index] == "by weapon level", Tower and Tower.values[Tower.index])
    end
    local Back2 = UI.Choose(Ctx({ trait_level = 2 }), "trait_level", 1)
    Check("the game's trait level is no setting", Back2 and Back2.rules.trait_level == nil)
    local Forced = UI.Choose(C, "random_lockdowns", 2)
    Check("forced lockdowns", Forced and Forced.rules.random_lockdowns == false)
    local Tower = UI.Choose(C, "tower", 2)
    Check("a Tower part", Tower and type(Tower.rules.tower) == "table" and Tower.rules.tower.enabled == nil)
    local TowerOff = UI.Choose(Ctx({ tower = {} }), "tower", 3)
    Check("a Tower part off", TowerOff and TowerOff.rules.tower.enabled == false)
    local Start = RowOf(UI.Rows(Ctx({ tower = {} })), "tower_start")
    local Pylon = UI.Choose(Ctx({ tower = {} }), "tower_start", IndexOf(Start.values, "Electropylon"))
    Check("a start weapon", Pylon and Pylon.rules.tower.start_weapon == "Electropylon Driver")
    Check("without a part the Tower rows have one value", #RowOf(UI.Rows(C), "tower_only").values == 1
        and #RowOf(UI.Rows(C), "tower_start").values == 1)
    Check("the page keeps its rows", #UI.Rows(C) == #UI.Rows(Ctx({ tower = { only = true } })))
    -- The Tower's fixed layouts (0.9.0): their own row, which keeps the seeds.
    local Lists = Ctx({ tower = { layouts = { phase1 = { 4183399820 }, later = 2929453093 } } })
    Check("the Tower layouts row", #RowOf(UI.Rows(Lists), "tower_layouts").values == 2
        and RowOf(UI.Rows(Lists), "tower_layouts").index == 2 and #RowOf(UI.Rows(C), "tower_layouts").values == 1
        and #RowOf(UI.Rows(Ctx({ tower = {} })), "tower_layouts").values == 1)
    local ListsOff = UI.Choose(Lists, "tower_layouts", 1)
    Check("Tower layouts off", ListsOff and ListsOff.rules.tower.layouts.enabled == false
        and ListsOff.rules.tower.layouts.phase1[1] == 4183399820 and ListsOff.rules.tower.layouts.later == 2929453093)
    local Written = Ctx({ tower = { layouts = { Enabled = false, phase2 = 1951375291 } } })
    Check("Tower layouts off as written", RowOf(UI.Rows(Written), "tower_layouts").index == 1)
    local ListsOn = UI.Choose(Written, "tower_layouts", 2)
    Check("Tower layouts on again", ListsOn and ListsOn.rules.tower.layouts.Enabled == nil
        and ListsOn.rules.tower.layouts.enabled == nil and ListsOn.rules.tower.layouts.phase2 == 1951375291)
    Check("no Tower layouts to switch", UI.Choose(Ctx({ tower = {} }), "tower_layouts", 2) == nil)
    -- Room versions (0.10.0): a row for the boss tower, the game's own or one version by letter.
    local Room = RowOf(UI.Rows(C), "room:SW_Boss_Tower_05")
    Check("the boss tower's row", Room ~= nil and #Room.values == 7 and Room.index == 1 and Room.values[7] == "H")
    local H = UI.Choose(C, "room:SW_Boss_Tower_05", 7)
    Check("the boss tower's H", H and H.rules.rooms and H.rules.rooms.SW_Boss_Tower_05 == "H")
    Check("a letter shows as itself", RowOf(UI.Rows(Ctx(H.rules)), "room:SW_Boss_Tower_05").index == 7
        and RowOf(UI.Rows(Ctx({ rooms = { SW_Boss_Tower_05 = { "e" } } })), "room:SW_Boss_Tower_05").index == 4)
    local Unset = H and UI.Choose(Ctx(H.rules), "room:SW_Boss_Tower_05", 1)
    Check("the boss tower back to the game's own", Unset and Unset.rules.rooms == nil)
    local Custom = RowOf(UI.Rows(Ctx({ rooms = { SW_Boss_Tower_05 = { "E", "H" } } })), "room:SW_Boss_Tower_05")
    Check("two versions are custom", Custom ~= nil and #Custom.values == 8 and Custom.index == 8, Custom and Custom.values[8])
    -- The switch in one form: tower's own enabled = true is no key, so off and on again gives its copy back.
    local Shipped = Ctx({ tower = { only = true, layouts = { enabled = true, phase1 = { 4183399820, 909153734 } } } })
    Check("Tower layouts on is no key", Shipped.rules.tower.layouts.enabled == nil and Shipped.rules.tower.layouts.phase1 ~= nil)
    local Off = UI.Choose(Shipped, "tower_layouts", 1)
    local Again = Off and UI.Choose(Ctx(Off.rules), "tower_layouts", 2)
    Check("Tower layouts off and on again give the same rules", Again ~= nil and UI.Body(Again.rules) == UI.Body(Shipped.rules),
        Again and UI.Body(Again.rules))
    Check("a switch that is not true is off", Ctx({ tower = { layouts = { enabled = "no", later = 5 } } }).rules.tower.layouts.enabled == false)
    Check("the set row", (UI.Choose(C, "set", IndexOf(UI.SetNames("ui"), "glitched")) or {}).set == "glitched")
    Check("practice 12", (UI.Choose(C, "practice", 14) or {}).level == 12)
    Check("practice off", (UI.Choose(Ctx({}, { practice = 3 }), "practice", 1) or {}).kind == "practice"
        and UI.Choose(Ctx({}, { practice = 3 }), "practice", 1).level == nil)
    Check("lockdowns now", (UI.Choose(C, "lock", 2) or {}).word == "forced")
    Check("the overlay now", (UI.Choose(C, "mode", 3) or {}).mode == "extended")
    local Size = RowOf(UI.Rows(C), "ov_size")
    local Big = UI.Choose(C, "ov_size", IndexOf(Size.values, "14"))
    Check("an overlay setting", Big and Big.kind == "overlay" and Big.key == "size" and Big.value == 14)
    Check("the weapon row", (UI.Choose(C, "weapon", 1) or {}).row == "BP_Player_Pistol_WithTraits_C")
    Check("the same index asks for nothing", UI.Choose(C, "mode", 1) == nil)
    if Core.DISGORGERS then
        local Quad = UI.Choose(C, "consumable:BP_ColCon_SuperWeapon_Minigun", 2)
        Check("a Disgorger left out", Quad and Quad.rules.disabled_consumables and Quad.rules.disabled_consumables[1] == "Quad-Swarm Disgorger")
    end
    local Custom = RowOf(UI.Rows(Ctx({ weapons = { KineticRifle = { tier3 = { ["Leech Rounds"] = 1, ["Payload Rounds"] = 0.5 } } } },
        { weapon = "BP_Player_KineticRifle_WithTraits_C" })), "w_tier3")
    Check("a rule with chances shows as custom", Custom and Custom.values[Custom.index]:find("^custom: ") ~= nil,
        Custom and Custom.values[Custom.index])

    -- Where the page keeps things: state/, which updates keep.
    Check("ui in state/", UI.SetPath("ui") == "state/ui.lua" and UI.SetPath("ui-backup") == "state/ui-backup.lua")
    Check("the shipped sets in rules/", UI.SetPath("glitched") == "rules/glitched.lua")
    -- mods-settings.lua's SpeedrunKit section (0.11.0): its text stands where settings.lua's did.
    do
    Check("the section's text", UI.SectionText(nil) == ""
        and UI.SectionText({ rules = "glitched" }) ~= UI.SectionText({ rules = "tower" })
        and UI.SectionText({ rules = "glitched", overlay = { key = "F7", size = 12 } })
            == UI.SectionText({ overlay = { size = 12, key = "F7" }, rules = "glitched" }))
    local Seen = UI.SectionText({ rules = "glitched" })
    local Chosen = { rules = "tower", settings = Overlay.RulesFingerprint(Seen) }
    local E4, Applies4 = UI.Effective({ rules = "glitched" }, Seen, Chosen)
    Check("the page over the section it saw", Applies4 and E4.rules == "tower", E4.rules)
    local E5, Applies5 = UI.Effective({ rules = "glitchless" }, UI.SectionText({ rules = "glitchless" }), Chosen)
    Check("a section changed after the page wins", not Applies5 and E5.rules == "glitchless", E5.rules)
    local SawGlitched = { rules = "tower", section = Overlay.RulesFingerprint(UI.SectionText({ rules = "glitched" })) }
    local E6, Applies6 = UI.Effective({ rules = "glitched" }, UI.SectionText({ rules = "glitched" }), SawGlitched)
    Check("the page over the section it saw (0.11.0 page)", Applies6 and E6.rules == "tower", E6.rules)
    local E7, Applies7 = UI.Effective({ rules = "default" }, UI.SectionText({ rules = "default" }), SawGlitched)
    Check("a section set back to default after the page wins", not Applies7 and E7.rules == "default", E7.rules)
    local E8, Applies8 = UI.Effective({ rules = "default" }, UI.SectionText(nil), SawGlitched)
    Check("a section removed after the page wins", not Applies8 and E8.rules == "default", E8.rules)
    local E9, Applies9 = UI.Effective({ rules = "default" }, UI.SectionText(nil), { rules = "tower", settings = "an old fingerprint" })
    Check("a page saved before 0.11.0 still applies over plain settings", Applies9 and E9.rules == "tower", E9.rules)
    Check("the page's text keeps the section's fingerprint", UI.PageText({ rules = "tower", section = "abc" }):find('section = "abc"', 1, true) ~= nil)
    end
    local SettingsText = "return { rules = \"glitchless\" }\n"
    local Mine = { rules = "glitchless" }
    local Page = Load(UI.PageText({ rules = "ui", overlay = { size = 14 }, settings = Overlay.RulesFingerprint(SettingsText) }))
    Check("state/page.lua loads", Page and Page.rules == "ui" and Page.overlay.size == 14)
    local E, Applies = UI.Effective(Mine, SettingsText, Page)
    Check("the page's choices over settings.lua", Applies and E.rules == "ui" and E.overlay.size == 14, E.rules)
    local E2, Applies2 = UI.Effective({ rules = "glitched" }, "return { rules = \"glitched\" }\n", Page)
    Check("settings.lua changed by hand since: its own values", not Applies2 and E2.rules == "glitched" and E2.overlay == nil)
    local E3, Applies3 = UI.Effective({ rules = "default" }, "-- a newer shipped file\nreturn { rules = \"default\" }\n", Page)
    Check("a plain settings.lua takes the page's choices", Applies3 and E3.rules == "ui")
    local E4 = UI.Effective({ rules = "glitched", overlay = { corner = "left" } }, "x", nil)
    Check("no page: settings.lua alone", E4.rules == "glitched" and E4.overlay.corner == "left")
    local E5 = UI.Effective({ overlay = { corner = "left" } }, "y", Load(UI.PageText({ overlay = { size = 20 }, settings = Overlay.RulesFingerprint("y") })))
    Check("the page's overlay settings over settings.lua's, key by key", E5.overlay.corner == "left" and E5.overlay.size == 20)
    Check("settings.lua's table is not changed", Mine.overlay == nil)

    return Passed, Failed
end
