-- SpeedrunKit's Settings page in a simulated game (compose.yaml: docker compose run --rm srk-page-sim).
-- The real main.lua, srk_menu.lua and srk_ui.lua run on tools/lua/fake/ue4ss.lua's stand-in for UE4SS,
-- in a copy of the SpeedrunKit folder in the container's /tmp, so the files the page writes are real
-- files. The Settings menu is opened, rows are changed as the game's spinners change them, the menu is
-- closed and opened again, and the console commands are run. What it checks is SpeedrunKit's own logic and
-- its calls on the game's widgets as the Blueprint facts describe them; how the game's menu takes the page
-- is seen only in game. Exits 1 if any check fails.

package.path = "/repo/tools/lua/fake/?.lua;/tmp/srk/Scripts/?.lua;" .. package.path
local Fake = require("ue4ss")
assert(os.execute("rm -rf /tmp/srk && cp -r /repo/SpeedrunKit /tmp/srk && rm -f /tmp/srk/state/*.lua /tmp/mods.txt /tmp/mods-settings.lua"))

local Passed, Failed = 0, 0
local function Check(Name, Ok, Detail)
    if Ok then
        Passed = Passed + 1
    else
        Failed = Failed + 1
        Fake.print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
    end
end

local function Read(Path)
    local F = io.open(Path, "rb")
    if not F then return nil end
    local Text = F:read("a")
    F:close()
    return Text
end

local function Logged(Pattern)
    for _, Line in ipairs(Fake.log) do
        if Line:find(Pattern, 1, true) then return Line end
    end
    return nil
end

local function Output(Text)
    local Lines = Fake.Command(Text) or {}
    return table.concat(Lines, "\n")
end

-- The page's rows on a tab: title, spinner, the values' texts and the one shown.
local function Rows(Tab)
    local Page = Tab.VerticalOptionSwitcher:GetChildAt(1)
    local List = {}
    if not Page then return List end
    for i = 0, Page:GetChildrenCount() - 1 do
        local W = Page:GetChildAt(i)
        if W.__classname == "WBP_SettingBase_C" then
            local Spinner = W.SettingValue:GetContent()
            local Values = {}
            for j = 1, Spinner.Values:GetArrayNum() do Values[j] = Spinner.Values[j]:ToString() end
            List[#List + 1] = { title = W.Title:ToString(), row = W, spinner = Spinner, values = Values,
                shown = Values[Spinner.SelectedIndex + 1] }
        end
    end
    return List
end

local function Row(Tab, Title)
    for _, R in ipairs(Rows(Tab)) do
        if R.title == Title or R.title:match(": (.+)$") == Title then return R end
    end
    return nil
end

local function Shown(Tab, Title)
    local R = Row(Tab, Title)
    return R and R.shown or nil
end

-- A value picked on a row as the game's spinner does it (its SetSelectedIndex), then the game's time.
local function Pick(Tab, Title, Value, Seconds)
    local R = Row(Tab, Title)
    if not R then return false, "no row " .. Title end
    for i, V in ipairs(R.values) do
        if V == Value then
            R.spinner.SelectedIndex = i - 1
            Fake.Run(Seconds or 1) -- a row that acts does so once its value rests 0.7 s
            return true
        end
    end
    return false, Title .. " has no value " .. Value .. " (" .. table.concat(R.values, ", ") .. ")"
end

-- Start-up, as UE4SS loads the mod --------------------------------------------------------------------
local Main = assert(loadfile("/tmp/srk/Scripts/main.lua"))
local OkMain, ErrMain = pcall(Main)
Check("main.lua loads", OkMain, ErrMain)
Fake.Run(1)
Check("the version", Logged("SpeedrunKit 0.11.0 loaded") ~= nil, Logged("loaded, rules set"))
Check("the tab watch", Logged("NotifyOnNewObject /Script/Returnal.SysSettingsTab: true") ~= nil)
Check("no page module error", Logged("could not be loaded") == nil, Logged("could not be loaded"))

-- The class default and a template are never built on
local CDO = Fake.GameplayTabDefault()
Fake.Made("/Script/Returnal.SysSettingsTab", CDO)
Fake.Run(0.5)
Check("not on the class default", Logged("built on") == nil)

-- The Settings menu opens --------------------------------------------------------------------------
local Tab = Fake.GameplayTab()
Fake.Made("/Script/Returnal.SysSettingsTab", Tab)
Fake.Run(0.5)
Check("built", Logged("built on WBP_GameplaySettings_C") ~= nil, Logged("Settings page:"))
local Left, Switcher = Tab.LeftHandVBox, Tab.VerticalOptionSwitcher
Check("two categories", Left:GetChildrenCount() == 2)
Check("two pages", Switcher:GetChildrenCount() == 2)
local Button = Left:GetChildAt(1)
Check("the category's text", Button and Button.Text:ToString() == "SPEEDRUNKIT")
Check("the category drawn", Button and Button.__drawnText == "SPEEDRUNKIT")
Check("the category is no top tab", Button and Button.bIsTabButton == false and Button.bIsSetting == false)
Check("the category's owner: the tab, and no menu, as the game's own", Button and Button.OwningSysSettingsTab == Tab and Button.OwningSysSettingsMenu == nil)
Check("the category's look", Button and Button.IsButton == true and Button.ToggleTopLine == true and Button.ToggleBottomLine == true)
local Page = Switcher:GetChildAt(1)
Check("the page's look", Page and Page.Visibility == 3)
Check("the page's slot", Page and Page.Slot.Padding.Right == 60)
local All = Rows(Tab)
-- 8 SpeedrunKit, 5 overlay, 4 switches, 11 alt-fires, 4 Disgorgers, the weapon and its 6 pools, 8 layout, 3 Tower
Check("rows", #All == 52, #All)
-- A value fits one line of the game's spinner: 18 characters for the page's own texts (the game's trait names aside)
local Long = {}
local Pools = { ["Alt-fire"] = true, ["Tier 1"] = true, ["Tier 2"] = true, ["Tier 3"] = true, ["Tier 4"] = true, ["Never"] = true }
for _, R in ipairs(All) do
    if not Pools[R.title:match(": (.+)$") or R.title] then
        for _, V in ipairs(R.values) do
            if #V > 18 then Long[#Long + 1] = R.title .. ": " .. V end
        end
    end
end
Check("the page's own values are short", #Long == 0, table.concat(Long, "; "))
local Lines = 0
for i = 0, Page:GetChildrenCount() - 1 do
    if Page:GetChildAt(i).__classname == "WBP_HorizontalLinePlain_C" then Lines = Lines + 1 end
end
Check("section lines", Lines >= 5, Lines)
local Bad = {}
for _, R in ipairs(All) do
    if #R.values == 0 or R.shown == nil then Bad[#Bad + 1] = R.title end
    if R.spinner.bIsFocusable ~= false then Bad[#Bad + 1] = R.title .. " focusable" end
    if R.row.OwningSysSettingsTab ~= Tab then Bad[#Bad + 1] = R.title .. " owner" end
    local Nav = R.row.__navigation or {}
    for D = 0, 5 do
        if Nav[D] ~= 3 then Bad[#Bad + 1] = R.title .. " navigation"; break end
    end
    if R.spinner.SettingType ~= nil and R.spinner.SettingType ~= 0 then Bad[#Bad + 1] = R.title .. " setting type" end
    if R.title:find("[<>]") then Bad[#Bad + 1] = R.title .. " markup" end
end
Check("every row filled, unfocusable, owned and moved through by index", #Bad == 0, table.concat(Bad, "; "))
Check("the status row", Shown(Tab, "SpeedrunKit 0.11.0") == "default", Shown(Tab, "SpeedrunKit 0.11.0"))
Check("the fingerprint row", Shown(Tab, "Fingerprint") == "65c862", Shown(Tab, "Fingerprint"))
Check("no section name on the first section", All[1].title == "SpeedrunKit 0.11.0", All[1].title)
Check("a section's first row names it", Row(Tab, "OVERLAY: Overlay at start-up") ~= nil)
Check("the Disgorgers", Row(Tab, "Absolution Disgorger") ~= nil)
Check("the rules set", Shown(Tab, "Rules set") == "default")
Check("the game's own rows untouched", Tab.ValueAimAssist.Values:GetArrayNum() == 4 and Tab.MainSettingsScrollBox:GetChildrenCount() == 2)

-- A template copied into ui ------------------------------------------------------------------------
-- Going through the template list: only the value it rests on is copied
Check("pass glitchless", Pick(Tab, "Template of ui", "glitchless", 0.25))
Check("the row keeps the value picked while it waits", Shown(Tab, "Template of ui") == "glitchless")
Check("pass tower", Pick(Tab, "Template of ui", "tower", 0.25))
Check("pick glitched", Pick(Tab, "Template of ui", "glitched"))
Check("only glitched was copied", Logged("ui is a copy of glitchless") == nil and Logged("ui is a copy of tower") == nil
    and Logged("ui is a copy of glitched") ~= nil)
local Ui = Read("/tmp/srk/state/ui.lua")
Check("ui.lua written", Ui ~= nil)
Check("ui.lua names its template", Ui and Ui:find("\n-- from: glitched 0cbbeff9\n", 1, true) ~= nil)
local Shipped = Read("/repo/SpeedrunKit/settings.lua")
Check("settings.lua never written", Read("/tmp/srk/settings.lua") == Shipped)
local function PageFile() return Read("/tmp/srk/state/page.lua") or "" end
Check("state/page.lua: rules = ui", PageFile():find('rules = "ui"', 1, true) ~= nil, PageFile())
Check("state/page.lua: the section's fingerprint", PageFile():find('settings = "%x+"') ~= nil)
Check("the status", Shown(Tab, "SpeedrunKit 0.11.0") == "ui:glitched", Shown(Tab, "SpeedrunKit 0.11.0"))
Check("the fingerprint", Shown(Tab, "Fingerprint") == "4444c2", Shown(Tab, "Fingerprint"))
Check("the rules set row", Shown(Tab, "Rules set") == "ui")
Check("the template row", Shown(Tab, "Template of ui") == "glitched")
Check("glitched's lockdowns", Shown(Tab, "Lockdowns") == "forced only")
Check("glitched's Citadel seeds", Shown(Tab, "Derelict Citadel") == "103 seeds", Shown(Tab, "Derelict Citadel"))
local Status = Output("srk_status")
Check("srk_status names ui's copy", Status:find('"ui"', 1, true) ~= nil and Status:find("shown as ui:glitched", 1, true) ~= nil,
    Status:match("[^\n]*rules: [^\n]*"))

-- A rule changed: written after a moment, and ui is changed -------------------------------------------
Check("the Spitmaw", Pick(Tab, "Weapon", "Spitmaw Blaster"))
Check("its tier 2 shown", Shown(Tab, "Tier 2") == "Rapid Spitter", Shown(Tab, "Tier 2"))
Check("tier 2 Explosive Spit", Pick(Tab, "Tier 2", "Explosive Spit", 0.15))
Check("not written at once", (Read("/tmp/srk/state/ui.lua") or ""):find('tier2 = "Explosive Spit"', 1, true) == nil)
Check("the template row says changed at once", Shown(Tab, "Template of ui") == "glitched*", Shown(Tab, "Template of ui"))
Fake.Run(0.6)
Ui = Read("/tmp/srk/state/ui.lua") or ""
Check("written after the pause", Ui:find('["Spitmaw Blaster"] = { altfire = "Trackerswarm", tier1 = "Slug Shot", tier2 = "Explosive Spit" },', 1, true) ~= nil)
Check("the header kept", Ui:find("\n-- from: glitched 0cbbeff9\n", 1, true) ~= nil)
Fake.Run(7)
Check("ui:glitched*", Shown(Tab, "SpeedrunKit 0.11.0") == "ui:glitched*" and (Shown(Tab, "Fingerprint") or ""):find("^%x%x%x%x%x%x$") ~= nil
    and Shown(Tab, "Fingerprint") ~= "4444c2", Shown(Tab, "SpeedrunKit 0.11.0"))
Check("the same pick again", Pick(Tab, "Tier 2", "Rapid Spitter", 1))
Fake.Run(7)
Check("is the copy again", Shown(Tab, "SpeedrunKit 0.11.0") == "ui:glitched" and Shown(Tab, "Fingerprint") == "4444c2", Shown(Tab, "SpeedrunKit 0.11.0"))
Check("a custom value can't be picked", Row(Tab, "Tier 2") and #Row(Tab, "Tier 2").values == 3)

-- Alt-fires, layouts, the Tower -----------------------------------------------------------------------
Check("Proximity Mine never", Pick(Tab, "ALT-FIRES: Blast Shell", "allowed") and Pick(Tab, "Proximity Mine", "never", 1))
Fake.Run(1)
Check("in ui.lua", (Read("/tmp/srk/state/ui.lua") or ""):find('"Proximity Mine"', 1, true) ~= nil)
Check("Citadel the game's", Pick(Tab, "Derelict Citadel", "the game's", 1))
Check("the kept list still offered", Row(Tab, "Derelict Citadel") and Row(Tab, "Derelict Citadel").values[3] == "103 seeds")
Check("a Tower part", Pick(Tab, "Tower part", "on", 1))
Check("its start weapon", Pick(Tab, "Start weapon", "Electropylon", 1))
Fake.Run(1)
Check("the Tower part in ui.lua", (Read("/tmp/srk/state/ui.lua") or ""):find('tower = { start_weapon = "Electropylon Driver" },', 1, true) ~= nil)

-- Overlay settings and the console's switches ----------------------------------------------------------
Check("overlay size 14", Pick(Tab, "Overlay font size", "14"))
Check("state/page.lua: the overlay size", PageFile():find("overlay = { size = 14 }", 1, true) ~= nil, PageFile())
Check("state/page.lua: rules kept", PageFile():find('rules = "ui"', 1, true) ~= nil)
Check("the size in effect now", Output("srk_status"):find("size 14", 1, true) ~= nil)
Check("a new key from the next start", Pick(Tab, "Overlay key", "F7"))
Check("the key in state/page.lua", PageFile():find('key = "F7"', 1, true) ~= nil, PageFile())
Check("the key in effect only from the next start", Output("srk_status"):find("(F6 cycles it)", 1, true) ~= nil)
Check("lockdowns forced now", Pick(Tab, "Lockdowns now", "forced only"))
Check("srk_lockdowns agrees", Output("srk_lockdowns"):find("forced", 1, true) ~= nil)
Check("practice start 12", Pick(Tab, "Practice start", "12"))
Check("practice: refused at the title screen", Logged("practice: the game's proficiency settings are not loaded yet") ~= nil)
Check("practice: the row back to off", Shown(Tab, "Practice start") == "off", Shown(Tab, "Practice start"))
Check("rules off", Pick(Tab, "Rules", "off until restart"))
Check("srk_status says off", Output("srk_status"):find("rules: off", 1, true) ~= nil)
Check("rules on", Pick(Tab, "Rules", "on"))
Check("the overlay now", Pick(Tab, "Overlay now", "minimal"))

-- The tab's category index while our page is shown --------------------------------------------------
Switcher:SetActiveWidgetIndex(1)
Tab.VerticalTabIndex = 0
Fake.Run(0.3)
Check("the category index kept", Tab.VerticalTabIndex == 1, Tab.VerticalTabIndex)
Switcher:SetActiveWidgetIndex(0)
Tab.VerticalTabIndex = 0
Fake.Run(0.3)
Check("left alone on GAMEPLAY", Tab.VerticalTabIndex == 0)

-- The menu closes and opens again --------------------------------------------------------------------
Fake.Close(Tab)
Fake.Run(1)
Check("the closed menu forgotten", Output("srk_page"):find("the menu was closed", 1, true) ~= nil)
local Tab2 = Fake.GameplayTab()
Fake.Made("/Script/Returnal.SysSettingsTab", Tab2)
Fake.Run(0.5)
Check("built again", Tab2.LeftHandVBox:GetChildrenCount() == 2)
Check("the same rules shown", Shown(Tab2, "Template of ui") == "glitched*" and Shown(Tab2, "Proximity Mine") == "never")
Check("the weapon kept for the session", Shown(Tab2, "Weapon") == "Spitmaw Blaster")
Check("the old tab untouched", Tab.LeftHandVBox:GetChildrenCount() == 2)

-- A template over a changed ui keeps the old one -------------------------------------------------------
Check("glitchless over the changed ui", Pick(Tab2, "Template of ui", "glitchless"))
Check("ui-backup.lua kept", (Read("/tmp/srk/state/ui-backup.lua") or ""):find('"Proximity Mine"', 1, true) ~= nil)
Check("ui is glitchless", (Read("/tmp/srk/state/ui.lua") or ""):find("\n-- from: glitchless ", 1, true) ~= nil)
Fake.Run(7)
Check("ui:glitchless", Shown(Tab2, "SpeedrunKit 0.11.0") == "ui:glitchless" and Shown(Tab2, "Fingerprint") == "be51fe", Shown(Tab2, "SpeedrunKit 0.11.0"))

-- 0.7.0's trait level by the weapon's level, in the tower set
Check("the trait level offers by weapon level", Row(Tab2, "Trait level") and Row(Tab2, "Trait level").values[2] == "by weapon level")
Check("tower into ui", Pick(Tab2, "Template of ui", "tower"))
Check("tower's trait level shown", Shown(Tab2, "Trait level") == "by weapon level", Shown(Tab2, "Trait level"))
Check("tower's locked traits shown", Shown(Tab2, "Locked traits") == "none locked", Shown(Tab2, "Locked traits"))
Check("tower's part shown", Shown(Tab2, "Tower part") == "on" and Shown(Tab2, "Tower only") == "yes")
Check("tower in ui.lua", (Read("/tmp/srk/state/ui.lua") or ""):find("trait_level = 0,", 1, true) ~= nil)

-- The console ----------------------------------------------------------------------------------------
local Prints = Output("srk_page prints")
for Name, Print in pairs({ default = "6e4109", glitched = "4444c2", glitchless = "be51fe", tower = "3cb16e" }) do
    Check("srk_page prints " .. Name, Prints:find("ui copied from " .. Name .. ": " .. Print, 1, true) ~= nil, Prints)
end
local PageLines = Output("srk_page")
Check("srk_page: no problem", PageLines:find("problems 0", 1, true) ~= nil, PageLines:match("[^\n]*problems[^\n]*"))
Check("srk_page: the tab's index", PageLines:find("category index", 1, true) ~= nil)
Check("srk_use from the console", Output("srk_use glitched") ~= nil)
Check("the console's set is not kept", PageFile():find('rules = "ui"', 1, true) ~= nil and Read("/tmp/srk/settings.lua") == Shipped)
local SelfTest = Output("srk_selftest")
Check("srk_selftest runs srk_ui_tests", SelfTest:find("srk_ui_tests could not run", 1, true) == nil, SelfTest:match("[^\n]*could not[^\n]*"))
Check("srk_selftest's count", SelfTest:find("self%-test: %d+ passed") ~= nil, SelfTest:match("[^\n]*self%-test:[^\n]*$"))

-- The next start: the page's choices over settings.lua; then a changed mods-settings.lua section wins ----
local function Restart()
    Fake.queue, Fake.notify, Fake.commands = {}, {}, {}
    local From = #Fake.log
    local Ok, Err = pcall(assert(loadfile("/tmp/srk/Scripts/main.lua")))
    Fake.Run(1)
    local Since = {}
    for i = From + 1, #Fake.log do Since[#Since + 1] = Fake.log[i] end
    return Ok, Err, table.concat(Since, "\n")
end
local Ok2, Err2, Second = Restart()
Check("a second start", Ok2, Err2)
Check("the page's rules set at the next start", Second:find('loaded, rules set "ui"', 1, true) ~= nil, Second:match("[^\n]*loaded, rules set[^\n]*"))
Check("the page's overlay key at the next start", Second:find("overlay key F7: true", 1, true) ~= nil, Second:match("[^\n]*overlay key[^\n]*"))
local Edited = assert(io.open("/tmp/mods-settings.lua", "wb"))
Edited:write('return { srk = { rules = "glitched" } }\n')
Edited:close()
local Ok3, Err3, Third = Restart()
Check("a third start", Ok3, Err3)
Check("a changed mods-settings.lua section wins", Third:find('loaded, rules set "glitched"', 1, true) ~= nil, Third:match("[^\n]*loaded, rules set[^\n]*"))
Check("and says so", Third:find("mods-settings.lua's SpeedrunKit section was changed after the Settings page's last change", 1, true) ~= nil)
Check("the page's key no longer", Third:find("overlay key F6: true", 1, true) ~= nil)

-- Nothing went wrong on the way ----------------------------------------------------------------------
local Errors = {}
for _, Line in ipairs(Fake.log) do
    if Line:find("TASK ERROR", 1, true) or Line:find("NOTIFY ERROR", 1, true) or Line:find("the page's loop:", 1, true)
        or Line:find("FAILED", 1, true) or Line:find("failed:", 1, true) then
        Errors[#Errors + 1] = Line
    end
end
Check("no error in the log", #Errors == 0, table.concat(Errors, "\n  "))

Fake.print(string.format("srk-page-sim: %d passed, %d failed", Passed, Failed))
if Failed > 0 then
    Fake.print("log:")
    for _, Line in ipairs(Fake.log) do Fake.print("  " .. Line) end
end
os.exit(Failed == 0 and 0 or 1)
