-- srk_menu: SpeedrunKit's page in the game's own Settings menu (0.8.0; README, "The Settings page"). A
-- category, SPEEDRUNKIT, is added under GAMEPLAY on the Gameplay tab, made of the game's own widgets the
-- way Native Gyro (lud-berthe/Returnal-Native-Gyro, MIT, by neolud) adds one to the Controls tab in C++: a
-- category button like the tab's own, a scroll box page like its own, and rows of the game's setting row
-- with its spinner. The rows are srk_ui's; a row's change goes to main.lua's Actions. The game writes its
-- settings only from the spinners its Gameplay tab binds when it is made (its ValueAimAssist and others),
-- so spinners made here are bound to nothing and change none of them.
--
-- Everything here runs on the game thread: the tab is seen made (NotifyOnNewObject), built a few ticks
-- later, and its rows read every POLL_MS while it is shown. The Blueprint facts (the tab's widgets, the
-- row's and the spinner's functions) are from the game's own Blueprints, read from their dumps on 24 Dec
-- 2026; what the native code does with an added category is seen only in game.

local Menu = {}

local UI = nil
Menu.UI = nil

local TAB_CLASS = "/Script/Returnal.SysSettingsTab"
local HOST_TAB = "WBP_GameplaySettings_C" -- not Controls, where Native Gyro adds its own category
-- The classes, should the tab's own widgets not give them.
local PATHS = {
    button = "/Game/UI/SystemMenu/WBP_SettingsTabBtn.WBP_SettingsTabBtn_C",
    row = "/Game/UI/SystemMenu/WBP_SettingBase.WBP_SettingBase_C",
    spinner = "/Game/UI/SystemMenu/WBP_SettingSpinner.WBP_SettingSpinner_C",
}
local SCROLL_CLASS = "/Script/UMG.ScrollBox"
local WIDGET_LIB = "/Script/UMG.Default__WidgetBlueprintLibrary"
local STATICS = "/Script/Engine.Default__GameplayStatics"
local CATEGORY = "SPEEDRUNKIT"
local POLL_MS = 100
local SAVE_MS = 400 -- a rules change is written this long after the last one
local ACT_MS = 700 -- a row that does something (a template, a set, a switch) does it once its value rests this long
local BUILD_TRIES = 40 -- the tab's own widgets come a few ticks after it is made: every 50 ms, for 2 s
local STOP, DIRECTIONS = 3, { 0, 1, 2, 3, 4, 5 } -- EUINavigationRule::Stop; Left, Right, Up, Down, Next, Previous

-- The tab's own widgets copied: its page's look (the scroll box MainSettingsScrollBox; Native Gyro's list
-- plus its visibility) and its category button's (MainButton).
local SCROLL_STYLE = { "WidgetStyle", "WidgetBarStyle", "ScrollbarThickness", "ScrollbarPadding", "ScrollBarVisibility",
    "NavigationDestination", "NavigationScrollPadding", "ScrollWhenFocusChanges", "Visibility" }
local BUTTON_STYLE = { "IsButton", "ToggleTopLine", "ExpectedPreviewState", "Opacity", "FocusKeeperTab" }

local Actions = nil
local Page = {
    tab = nil, button = nil, box = nil, rows = {}, index = nil, loop = 0,
    weapon = nil, kept = {}, pending = nil, saveAt = nil, queued = {}, message = nil,
    steps = {}, seen = {}, builds = 0, problems = 0, last = "not built yet", watched = false, indexFixed = 0,
}

local function Out(Line, Ar)
    if Actions and Actions.Out then Actions.Out(Ar, "Settings page: " .. Line) else print("[SpeedrunKit] Settings page: " .. Line .. "\n") end
end

local function Valid(Object)
    return Object ~= nil and type(Object) == "userdata" and Object:IsValid()
end

local function Try(F)
    local Ok, A = pcall(F)
    if Ok then return A end
    return nil
end

local function ClassName(Object)
    return Try(function() return Object:GetClass():GetFName():ToString() end) or "?"
end

-- A step of the build, for srk_status, srk_page and the log: its name and whether it worked.
local function Step(Name, Ok, Detail)
    Page.steps[#Page.steps + 1] = Name .. (Ok and "" or " FAILED") .. (Detail and (" (" .. tostring(Detail) .. ")") or "")
    if not Ok then Page.problems = Page.problems + 1 end
    return Ok
end

-- The modules: main.lua's srk_core, srk_seeds and srk_overlay, and its loader for srk_ui.
function Menu.Init(Core, Seeds, Overlay, Load)
    UI = Load("srk_ui")
    UI.Use(Core, Seeds, Overlay)
    Menu.UI, Menu.Overlay = UI, Overlay
end

local function Now()
    return os.clock()
end

-- What srk_ui's rows are built from: main.lua's Context, with what the page holds for itself (the weapon
-- shown, the seeds kept, a change not written yet, the last message).
local function Context()
    local Ctx = Actions.Context()
    if Page.pending then
        Ctx.rules, Ctx.set, Ctx.meta = Page.pending.rules, UI.SET, Page.pending.meta
        Ctx.changed = UI.Changed(Ctx.rules, Ctx.meta)
        Ctx.label = UI.Label(UI.SET, Ctx.rules, Ctx.meta)
        Ctx.fingerprint = Menu.Overlay.RulesFingerprint(UI.FileText(Ctx.rules, Ctx.meta))
        Ctx.error, Ctx.off = nil, false
    end
    Page.kept = UI.Kept(Ctx.rules, Page.kept)
    Ctx.kept = Page.kept
    Ctx.weapon = Page.weapon
    return Ctx
end

-- A change's result, for the log and srk_page: the page's own rows keep their length, so it isn't shown there.
local function Say(Message)
    Page.message = Message
    Out(Message)
end

-- Widgets ------------------------------------------------------------------------------------------

local function Find(Path)
    local Object = Try(function() return StaticFindObject(Path) end)
    return Valid(Object) and Object or nil
end

local function Player()
    local PC = Actions and Actions.Player and Try(Actions.Player) or nil
    if not Valid(PC) then PC = Try(function() return FindFirstOf("PlayerController") end) end
    return Valid(PC) and PC or nil
end

-- A class default or a Blueprint's template of the tab (inside a class's widget tree): never built on, since
-- every menu made later copies a template, and a widget added there would get two parents.
local function IsTemplate(Object)
    local Flagged = Try(function() return Object:HasAnyFlags(0x30) end) -- RF_ClassDefaultObject | RF_ArchetypeObject
    if Flagged == true then return true end
    local Name = Try(function() return Object:GetFullName() end) or ""
    return Name:find("Default__", 1, true) ~= nil or Name:find("_C:WidgetTree", 1, true) ~= nil
end

-- The class of one of the tab's own widgets (by its Blueprint variable), else the one at Path.
local function ClassOf(Tab, Member, Path)
    local W = Try(function() return Tab[Member] end)
    local Class = Valid(W) and Try(function() return W:GetClass() end) or nil
    if Valid(Class) then return Class end
    return Path and Find(Path) or nil
end

-- A user widget of the game's, made like the overlay's (WidgetBlueprintLibrary's Create).
local function Create(Class)
    local Lib, PC = Find(WIDGET_LIB), Player()
    if not (Valid(Class) and Lib and PC) then
        return nil, "class " .. (Valid(Class) and "found" or "not loaded") .. ", player " .. (PC and "found" or "not found")
    end
    local W = Try(function() return Lib:Create(PC, Class, PC) end)
    if not Valid(W) then return nil, "not created" end
    return W
end

-- A plain UMG widget inside the tab's widget tree (GameplayStatics' SpawnObject, as Str4ng3us' menus do).
local function Spawn(Path, Outer)
    local Class, Statics = Find(Path), Find(STATICS)
    if not (Class and Statics) then return nil, "class not loaded" end
    local W = Try(function() return Statics:SpawnObject(Class, Outer) end)
    if not Valid(W) then return nil, "not created" end
    return W
end

local function Copy(To, From, Names)
    local Done = 0
    for _, Name in ipairs(Names) do
        if pcall(function() To[Name] = From[Name] end) then Done = Done + 1 end
    end
    return Done
end

local function Margin(M)
    return { Left = M.Left, Top = M.Top, Right = M.Right, Bottom = M.Bottom }
end

-- A new child's slot laid out like a sibling's: its padding and alignment.
local function SameSlot(New, Old)
    local NS, OS = Try(function() return New.Slot end), Try(function() return Old.Slot end)
    if not (Valid(NS) and Valid(OS)) then return false end
    local Ok = pcall(function() NS:SetPadding(Margin(OS.Padding)) end)
    pcall(function() NS:SetHorizontalAlignment(OS.HorizontalAlignment) end)
    pcall(function() NS:SetVerticalAlignment(OS.VerticalAlignment) end)
    return Ok
end

-- The game's own widgets move focus by their index in the page, with every Slate navigation rule at Stop.
local function StopNavigation(W)
    local Done = 0
    for _, D in ipairs(DIRECTIONS) do
        if pcall(function() W:SetNavigationRuleBase(D, STOP) end)
            or pcall(function() W:SetNavigationRule(D, STOP, FName("None")) end) then Done = Done + 1 end
    end
    return Done == #DIRECTIONS
end

local function Children(Panel)
    local List = {}
    local N = Try(function() return Panel:GetChildrenCount() end) or 0
    for i = 0, N - 1 do
        local C = Try(function() return Panel:GetChildAt(i) end)
        if Valid(C) then List[#List + 1] = C end
    end
    return List
end

-- A spinner's options: its Values array (TArray<FText>, as the game's own fill it at runtime: emptied, then
-- one by one), and its count after.
local function FillValues(Spinner, Values)
    local Ok, Err = pcall(function()
        local Array = Spinner.Values
        Array:Empty()
        for i, S in ipairs(Values) do Array[i] = FText(S) end
    end)
    local Count = Try(function() return Spinner.Values:GetArrayNum() end) or 0
    if Count ~= #Values then
        local Table = {}
        for i, S in ipairs(Values) do Table[i] = FText(S) end
        pcall(function() Spinner.Values = Table end) -- UE4SS sets a whole array from a Lua table too
        Count = Try(function() return Spinner.Values:GetArrayNum() end) or 0
    end
    return Count, (not Ok) and Err or nil
end

-- A spinner showing Index (1-based here, 0-based in the game): SetSelectedIndexWithoutEnabledCheck also
-- redraws the value's text. Its default is the same index, so nothing would move it back.
local function Show(Spinner, Index)
    pcall(function() Spinner.DefaultValue = Index - 1 end)
    if pcall(function() Spinner:SetSelectedIndexWithoutEnabledCheck(Index - 1) end) then return true end
    return pcall(function() Spinner.SelectedIndex = Index - 1 end)
end

local function Selected(Spinner)
    local I = Try(function() return tonumber(Spinner.SelectedIndex) end)
    return I and (math.floor(I) + 1) or nil
end

-- A row's title: the first row of a section carries the section's name. No "<" or ">": titles are rich text.
local function Title(Spec)
    local T = Spec.first and (Spec.section:upper() .. ": " .. Spec.label) or Spec.label
    return (T:gsub("[<>]", ""))
end

-- One row of the page: the game's setting row with its spinner, laid out like the tab's own (a spinner
-- that takes no focus, the row moved through by index), and given no game setting.
local function MakeRow(Spec, Parts, Tab)
    local Row, Why = Create(Parts.row)
    if not Row then return nil, "row " .. tostring(Why) end
    local Spinner, Why2 = Create(Parts.spinner)
    if not Spinner then return nil, "spinner " .. tostring(Why2) end
    pcall(function() Row.Title = FText(Title(Spec)) end)
    pcall(function() Row.BodyTitle = FText("") end)
    pcall(function() Row.BodyDescription = FText(((Spec.help or ""):gsub("[<>]", ""))) end)
    pcall(function() Row.OwningSysSettingsTab = Tab end)
    pcall(function() Spinner.bIsFocusable = false end)
    if Parts.cursorFrom then
        pcall(function() Spinner.bOverride_Cursor = Parts.cursorFrom.bOverride_Cursor end)
        pcall(function() Spinner.Cursor = Parts.cursorFrom.Cursor end)
    end
    local Count, Err = FillValues(Spinner, Spec.values)
    -- in its row before the row is built: the row binds the spinner's mouse arrows when it is built
    local Placed = pcall(function() Row.SettingValue:SetContent(Spinner) end)
    if not Placed then Placed = pcall(function() Row:SetContentForSlot(FName("SettingValue"), Spinner) end) end
    Show(Spinner, Spec.index)
    local Stopped = StopNavigation(Row)
    return { row = Row, spinner = Spinner, id = Spec.id, values = Spec.values, index = Spec.index,
        count = Count, placed = Placed, stopped = Stopped, err = Err }
end

-- The page --------------------------------------------------------------------------------------

local function Build(Tab)
    Page.steps, Page.builds = {}, Page.builds + 1
    local Left = Try(function() return Tab.LeftHandVBox end)
    local Switcher = Try(function() return Tab.VerticalOptionSwitcher end)
    local Tree = Try(function() return Tab.WidgetTree end)
    if not Step("the tab's category box, page switcher and widget tree", Valid(Left) and Valid(Switcher) and Valid(Tree)) then return false end
    local Buttons, Pages = Children(Left), Children(Switcher)
    if not Step(string.format("the tab has %d categories and %d pages", #Buttons, #Pages), #Buttons > 0 and #Buttons == #Pages) then
        return false
    end
    local Model = Try(function() return Tab.MainSettingsScrollBox end)
    if not Valid(Model) then Model = Pages[1] end
    local ModelButton = Try(function() return Tab.MainButton end)
    if not Valid(ModelButton) then ModelButton = Buttons[1] end
    local Parts = {
        row = ClassOf(Tab, "SettingAimAssist", PATHS.row),
        spinner = ClassOf(Tab, "ValueAimAssist", PATHS.spinner),
        button = ClassOf(Tab, "MainButton", PATHS.button),
        line = ClassOf(Tab, "LineBottom", nil),
        cursorFrom = Try(function() return Tab.ValueAimAssist end),
    }
    if not Step("the row, spinner and button classes", Valid(Parts.row) and Valid(Parts.spinner) and Valid(Parts.button)) then return false end
    -- the page: a scroll box like the tab's own, its rows straight inside it (the menu finds a row's
    -- category from the row's parent's parent)
    local Box, Why = Spawn(SCROLL_CLASS, Tree)
    if not Step("the page's scroll box", Box ~= nil, Why) then return false end
    Step("its look copied from " .. ClassName(Model), Copy(Box, Model, SCROLL_STYLE) > 0)
    local Line = Try(function() return Tab.LineBottom end)
    local Rows, Lines, Section = {}, 0, nil
    for _, Spec in ipairs(UI.Rows(Context())) do
        -- a new section after the first: a line like the game's, and its name on its first row
        Spec.first = Section ~= nil and Spec.section ~= Section
        if Spec.first and Valid(Parts.line) then
            local L = Create(Parts.line)
            if L then
                if Valid(Line) then Copy(L, Line, { "Opaque", "WidgetStyle" }) end
                -- the menu collects every user widget of a page and stops on the focusable ones (RE-P038)
                pcall(function() L.bIsFocusable = false end)
                if pcall(function() Box:AddChild(L) end) then
                    Lines = Lines + 1
                    if Valid(Line) then SameSlot(L, Line) end
                end
            end
        end
        Section = Spec.section
        local R, Err = MakeRow(Spec, Parts, Tab)
        if not R then
            Step("row " .. Spec.id, false, Err)
            return false
        end
        if not pcall(function() Box:AddChild(R.row) end) then
            Step("row " .. Spec.id .. " added", false)
            return false
        end
        Rows[#Rows + 1] = R
    end
    local Filled, Placed, Stopped = 0, 0, 0
    for _, R in ipairs(Rows) do
        if R.count == #R.values then Filled = Filled + 1 end
        if R.placed then Placed = Placed + 1 end
        if R.stopped then Stopped = Stopped + 1 end
    end
    Step(string.format("%d rows and %d lines: %d with all their values, %d spinners in their row, %d with the game's navigation",
        #Rows, Lines, Filled, Placed, Stopped), Filled == #Rows and Placed == #Rows, Rows[1] and Rows[1].err)
    -- the category button, last, so a failure above leaves the tab as it was
    local Button, Why3 = Create(Parts.button)
    if not Step("the category button", Button ~= nil, Why3) then return false end
    Step("its look copied from " .. ClassName(ModelButton), Copy(Button, ModelButton, BUTTON_STYLE) > 0)
    pcall(function() Button.ToggleBottomLine = true end) -- the last category closes the list, as Controls' does on PC
    -- A category button, like the tab's own: not one of the menu's top tabs, and with an owning tab but no
    -- owning menu. A click then focuses its category (SetFocusToTab); with bIsTabButton and a menu it would
    -- switch the menu's top tabs to one that isn't there (RE-P038). The menu sets the owning tab only on the
    -- widgets it finds when it is entered, so it is set here.
    pcall(function() Button.bIsTabButton = false end)
    pcall(function() Button.bIsSetting = false end)
    pcall(function() Button.OwningSysSettingsTab = Tab end)
    Step("its text", pcall(function() Button.Text = FText(CATEGORY) end))
    StopNavigation(Button)
    -- the page and its button at the same index, which is how the menu ties them
    if not Step("the page in the tab's switcher", pcall(function() Switcher:AddChild(Box) end)) then return false end
    SameSlot(Box, Model)
    if not Step("the button in the tab's category box", pcall(function() Left:AddChild(Button) end)) then
        pcall(function() Box:RemoveFromParent() end)
        return false
    end
    SameSlot(Button, ModelButton)
    pcall(function() Button:BPOnUpdatedVisuals(false, false) end)
    for _, R in ipairs(Rows) do pcall(function() R.row:UpdateColor() end) end
    Page.tab, Page.button, Page.box, Page.rows, Page.index = Tab, Button, Box, Rows, #Pages
    Page.seenVisible, Page.hidden = false, 0
    Page.last = string.format("built on %s: category %d, %d rows", ClassName(Tab), #Pages + 1, #Rows)
    Out(Page.last .. "; " .. table.concat(Page.steps, "; "))
    return true
end

-- A rules change not written yet, written now: state/ui.lua, ui in use, and kept for the next start.
local function Flush()
    local P = Page.pending
    if not P then return end
    Page.pending, Page.saveAt = nil, nil
    local Ok, Err = Actions.WriteUi(P.rules, P.meta, P.replacing)
    local Ctx = Actions.Context()
    if Ok then
        Say("saved: " .. tostring(Ctx.label) .. " " .. (type(Ctx.fingerprint) == "string" and Ctx.fingerprint:sub(1, 6) or "-"))
    else
        Say("not saved: " .. tostring(Err))
    end
end

-- What a row's change asks for (srk_ui's UI.Choose), done.
local function Do(Act)
    if Act.kind == "rules" then
        local Ctx = Context()
        local Meta = (Page.pending and Page.pending.meta) or (Ctx.set == UI.SET and Ctx.meta) or Actions.CopyMeta()
        Page.pending = { rules = Act.rules, meta = Meta,
            replacing = (Page.pending and Page.pending.replacing) or Ctx.set ~= UI.SET }
        Page.saveAt = Now() + SAVE_MS / 1000
        return
    end
    if Act.kind == "weapon" then
        Page.weapon = Act.row
        return
    end
    Flush()
    local Ok, Err = true, nil
    if Act.kind == "use" then
        Ok, Err = Actions.UseAndSave(Act.set)
        if Ok then Say("rules set " .. Act.set .. ", kept for the next start") end
    elseif Act.kind == "template" then
        Ok, Err = Actions.Template(Act.set)
        if Ok then Say("ui is a copy of " .. Act.set .. " now") end
    elseif Act.kind == "off" then
        Actions.Off(Act.off, nil)
        Say(Act.off and "rules off until restart" or "rules on")
    elseif Act.kind == "lock" then
        Actions.Lockdowns(Act.word)
        Say("lockdowns: " .. (Act.word == "off" and "the set's own" or Act.word) .. " until restart")
    elseif Act.kind == "practice" then
        local Lines, Why = Actions.Practice(Act.level)
        Ok, Err = Lines ~= nil, Why
        if Ok then Say(Act.level and ("practice start: proficiency " .. Act.level) or "practice start off") end
    elseif Act.kind == "mode" then
        Actions.Mode(Act.mode)
    elseif Act.kind == "overlay" then
        Ok, Err = Actions.OverlaySetting(Act.key, Act.value)
        if Ok then Say("overlay " .. Act.key .. " " .. tostring(Act.value) .. (Act.key == "key" and ", from the next start" or "")) end
    end
    if not Ok then Say(tostring(Act.kind) .. ": " .. tostring(Err)) end
end

-- Every row's values and index as srk_ui gives them now; a spinner's values are filled again only when
-- they differ. A row whose change waits (Page.queued) keeps the value picked on it.
local function Refresh()
    local Specs = UI.Rows(Context())
    for i, R in ipairs(Page.rows) do
        local Spec = Specs[i]
        if Spec and Spec.id == R.id and not Page.queued[R.id] then
            local Same = #Spec.values == #R.values
            for j = 1, #Spec.values do
                if Same and Spec.values[j] ~= R.values[j] then Same = false end
            end
            if not Same then
                FillValues(R.spinner, Spec.values)
                R.values, R.index = Spec.values, nil
            end
            if R.index ~= Spec.index then
                Show(R.spinner, Spec.index)
                R.index = Spec.index
            end
        end
    end
end

local function Alive()
    return Valid(Page.tab) and Valid(Page.button) and Valid(Page.box)
end

-- The changes that wait, done: those whose row has rested (or all of them, Now = nil). True if any was.
local function RunQueued(At)
    local Due = {}
    for Id, Q in pairs(Page.queued) do
        if At == nil or At >= Q.at then Due[#Due + 1] = { id = Id, q = Q } end
    end
    table.sort(Due, function(A, B) return A.q.at < B.q.at end)
    for _, D in ipairs(Due) do
        Page.queued[D.id] = nil
        Do(D.q.act)
    end
    return #Due > 0
end

-- The page's widgets forgotten: the menu that held them was closed, and they go when the game frees it.
local function Forget()
    Page.tab, Page.button, Page.box, Page.rows, Page.index = nil, nil, nil, {}, nil
    Page.loop = Page.loop + 1
end

-- Before the page goes: what was picked on it is done, and written.
local function Finish()
    RunQueued(nil)
    Flush()
end

-- While our page is the one shown, the tab's category index should be ours: the tab's Restore Defaults
-- resets the game's Gameplay settings only when it is 0, and the menu moves through the rows of the page
-- at that index. The game's own code sets it (RE-P038: every link is by child index); should it still be
-- another for two reads in a row, it is set here, and srk_page counts it.
local function KeepIndex()
    local Shown = Try(function() return Page.tab.VerticalOptionSwitcher:GetActiveWidgetIndex() end)
    local Index = Try(function() return Page.tab.VerticalTabIndex end)
    if Shown ~= Page.index or Index == nil or Index == Page.index then
        Page.wrongIndex = 0
        return
    end
    Page.wrongIndex = (Page.wrongIndex or 0) + 1
    if Page.wrongIndex < 2 then return end
    if pcall(function() Page.tab.VerticalTabIndex = Page.index end) then
        Page.indexFixed = Page.indexFixed + 1
        if Page.indexFixed == 1 then Out("the tab's category index was " .. tostring(Index) .. " with our page shown; set to " .. Page.index) end
    end
    Page.wrongIndex = 0
end

-- The page's loop: each row's index read; a change done, then every row refreshed.
local function Poll(Mine)
    ExecuteWithDelay(POLL_MS, function()
        Actions.AtTick(function()
            if Page.loop ~= Mine then return end
            if not Alive() then
                Finish()
                Forget()
                return
            end
            -- A menu that is closed has no Slate widgets left, so its page reads as not visible: a few
            -- ticks of that, after it was seen once (or a minute without), and the page is forgotten
            -- before the game frees it.
            local Visible = Try(function() return Page.box:IsVisible() end) == true
            if Visible then
                Page.seenVisible, Page.hidden = true, 0
            else
                Page.hidden = (Page.hidden or 0) + 1
                if (Page.seenVisible and Page.hidden >= 3) or Page.hidden >= 600 then
                    Finish()
                    Page.last = Page.last .. "; the menu was closed"
                    Forget()
                    return
                end
            end
            local Ok, Problem = pcall(function()
                local Changed = false
                if Visible then
                    KeepIndex()
                    for _, R in ipairs(Page.rows) do
                        local I = Selected(R.spinner)
                        if I and R.index and I ~= R.index then
                            local Act = UI.Choose(Context(), R.id, I)
                            R.index = I
                            if Act and Act.kind ~= "rules" and Act.kind ~= "weapon" then
                                -- done once the value rests: going through a list does only the last one
                                Page.queued[R.id] = { act = Act, at = Now() + ACT_MS / 1000 }
                            else
                                Page.queued[R.id] = nil -- back on the value in effect: nothing waits
                                if Act then Do(Act) end
                            end
                            Changed = true
                            break -- one change a tick: the rows are built again from it
                        end
                    end
                end
                if RunQueued(Now()) then Changed = true end
                if Page.saveAt and Now() >= Page.saveAt then
                    Flush()
                    Changed = true
                end
                if Changed then Refresh() end
            end)
            if not Ok then
                Page.problems = Page.problems + 1
                Out("the page's loop: " .. tostring(Problem))
            end
            Poll(Mine)
        end)
    end)
end

local function Attach(Tab, Tries)
    if not Valid(Tab) or ClassName(Tab) ~= HOST_TAB or IsTemplate(Tab) then return end
    if Page.tab == Tab and Alive() then return end
    if Page.tab ~= nil and Page.tab ~= Tab then
        Finish()
        Forget() -- a new menu: the old one's page is gone with it
    end
    local Left = Try(function() return Tab.LeftHandVBox end)
    if not Valid(Left) or (Try(function() return Left:GetChildrenCount() end) or 0) == 0 then
        if Tries < BUILD_TRIES then
            ExecuteWithDelay(50, function() Actions.AtTick(function() Attach(Tab, Tries + 1) end) end)
        else
            Page.last = "the Gameplay tab's categories never came; no page"
            Out(Page.last)
        end
        return
    end
    local Ok, Built = pcall(Build, Tab)
    if not Ok then
        Page.problems = Page.problems + 1
        Page.last = "the build failed: " .. tostring(Built)
        Out(Page.last .. "; " .. table.concat(Page.steps, "; "))
        return
    end
    if not Built then
        Page.last = "not built: " .. table.concat(Page.steps, "; ")
        Out(Page.last)
        return
    end
    Page.loop = Page.loop + 1
    Poll(Page.loop)
end

-- The structure of a live Gameplay tab, for srk_page.
local function Dump(Line)
    local Tabs = Try(function() return FindAllOf(HOST_TAB) end) or {}
    Line(string.format("%d %s alive", #Tabs, HOST_TAB))
    for _, Tab in ipairs(Tabs) do
        if Valid(Tab) and not IsTemplate(Tab) then
            local Left = Try(function() return Tab.LeftHandVBox end)
            local Switcher = Try(function() return Tab.VerticalOptionSwitcher end)
            local Names = {}
            for _, C in ipairs(Valid(Left) and Children(Left) or {}) do Names[#Names + 1] = ClassName(C) end
            Line(string.format("  %s: categories [%s], pages %d, page shown %s, category index %s, visible %s, ours %s",
                Try(function() return Tab:GetFName():ToString() end) or "?", table.concat(Names, ", "),
                Valid(Switcher) and #Children(Switcher) or -1,
                tostring(Try(function() return Switcher:GetActiveWidgetIndex() end)),
                tostring(Try(function() return Tab.VerticalTabIndex end)),
                tostring(Try(function() return Tab:IsVisible() end)), tostring(Tab == Page.tab)))
        end
    end
end

-- Start-up: the watch for the Settings menu's tabs (main.lua, after the rules are read), and srk_page.
function Menu.Start(A)
    Actions = A
    pcall(RegisterConsoleCommandHandler, "srk_page", function(FullCommand, Parameters, Ar)
        local Ok, Err = pcall(function()
            local Word = type(Parameters) == "table" and Parameters[1] or nil
            if Word == nil and type(FullCommand) == "string" then Word = FullCommand:match("^%S+%s+(%S+)") end
            if Word == "prints" then
                -- what the overlay shows for ui copied from each shipped set and left unchanged
                for _, Name in ipairs(UI.TEMPLATES) do
                    local Rules, Text = Actions.LoadSet(Name)
                    if Rules then
                        local C, Meta = UI.CopyOf(Rules, Name, Text)
                        local Print = Menu.Overlay.RulesFingerprint(UI.FileText(C, Meta)) or "-"
                        Actions.Out(Ar, string.format("ui copied from %s: %s (the file's fingerprint %s; %s's own %s)", Name,
                            Print:sub(1, 6), Print, Name, tostring(Meta.fromPrint)))
                    else
                        Actions.Out(Ar, "ui copied from " .. Name .. ": " .. tostring(Text))
                    end
                end
                return
            end
            if Word == "build" then
                for _, Tab in ipairs(Try(function() return FindAllOf(HOST_TAB) end) or {}) do
                    if Valid(Tab) and Tab ~= Page.tab and not IsTemplate(Tab) then Attach(Tab, BUILD_TRIES) end
                end
            end
            Menu.StatusLines(function(L) Actions.Out(Ar, L) end)
            Dump(function(L) Out(L, Ar) end)
        end)
        if not Ok then Out("srk_page failed: " .. tostring(Err), Ar) end
        return true
    end)
    if Actions.Saved().page == false then
        Page.last = "off (page = false in settings.lua or mods-settings.lua)"
        Out(Page.last)
        return
    end
    local Ok, Err = pcall(NotifyOnNewObject, TAB_CLASS, function(Tab)
        local Name = ClassName(Tab)
        if not Page.seen[Name] then
            Page.seen[Name] = true
            Out("a settings tab is made: " .. Name)
        end
        if Name == HOST_TAB and not IsTemplate(Tab) then
            ExecuteWithDelay(50, function() Actions.AtTick(function() Attach(Tab, 0) end) end)
        end
    end)
    Page.watched = Ok
    Out("NotifyOnNewObject " .. TAB_CLASS .. ": " .. tostring(Ok) .. (Ok and "" or (" " .. tostring(Err))))
end

-- srk_status' lines about the page.
function Menu.StatusLines(Line)
    Line(string.format("Settings page: %s; tab watch %s, builds %d, problems %d, category index set by SpeedrunKit %d times%s%s", Page.last,
        Page.watched and "registered" or "not registered", Page.builds, Page.problems, Page.indexFixed,
        Page.pending and ", a change waits to be written" or "", Page.message and ("; last change: " .. Page.message) or ""))
    if #Page.steps > 0 then Line("Settings page, last build: " .. table.concat(Page.steps, "; ")) end
    if Menu.fromPage ~= nil then
        Line("Settings page's choices (" .. UI.PAGE .. "): " .. (Menu.fromPage and "in effect over settings.lua and mods-settings.lua"
            or "not in effect: mods-settings.lua's SpeedrunKit section was changed after them"))
    end
end

return Menu
