-- A stand-in for the part of UE4SS 4.0.0's Lua API that SpeedrunKit calls, so its main.lua and its Settings
-- page run outside the game (tools/lua/srk-page-sim.lua). Game objects are Lua tables that the global type()
-- reports as "userdata", as UE4SS's are. A method an object doesn't have raises an error, as a missing
-- function does in game, and SpeedrunKit's own pcalls catch it. Time is the simulation's: os.clock() and
-- ExecuteWithDelay follow Fake.Run. Nothing here says how the game itself behaves: the widgets are built
-- from the Blueprint facts SpeedrunKit relies on (SpeedrunKit README, "The Settings page").

local Fake = { now = 0, queue = {}, hooks = {}, notify = {}, commands = {}, keybinds = {}, paths = {}, live = {}, log = {}, searches = {} }

local RealType = type
function type(V)
    if RealType(V) == "table" and rawget(V, "__fake") then return "userdata" end
    return RealType(V)
end
os.clock = function() return Fake.now end

local RealPrint = print
Fake.quiet = true
function print(...)
    local Parts = {}
    for i = 1, select("#", ...) do Parts[i] = tostring((select(i, ...))) end
    local Line = table.concat(Parts, "\t"):gsub("\n$", "")
    Fake.log[#Fake.log + 1] = Line
    if not Fake.quiet then RealPrint(Line) end
end
Fake.print = RealPrint

-- Objects ------------------------------------------------------------------------------------------

local Common = {}
local Meta = {}
Meta.__index = function(Object, Key)
    local Own = rawget(Object, "__methods")
    if Own and Own[Key] then return Own[Key] end
    return Common[Key]
end

local function Name(Text)
    return setmetatable({ __fake = true, text = Text, __methods = { ToString = function(Self) return Self.text end } }, Meta)
end

function FName(Text) return Name(tostring(Text)) end
function FText(Text) return Name(tostring(Text)) end

function Common.IsValid(Self) return rawget(Self, "__alive") ~= false end
function Common.GetClass(Self) return rawget(Self, "__class") end
function Common.GetFName(Self) return Name(rawget(Self, "__name") or "?") end
function Common.GetFullName(Self) return rawget(Self, "__full") or ((rawget(Self, "__classname") or "Object") .. " /Engine/Transient." .. (rawget(Self, "__name") or "?")) end
function Common.HasAnyFlags(Self, Flags) return ((rawget(Self, "__flags") or 0) & Flags) ~= 0 end
function Common.type(Self) return rawget(Self, "__type") or "UObject" end

-- A class: Make(Outer) gives an instance.
local Count = 0
function Fake.Class(ClassName, Path, Methods, Init)
    local Class = setmetatable({ __fake = true, __name = ClassName, __classname = "Class" }, Meta)
    Class.Make = function(Outer, ObjectName)
        Count = Count + 1
        local Object = setmetatable({ __fake = true, __class = Class, __classname = ClassName, __methods = Methods or {},
            __name = ObjectName or (ClassName .. "_" .. Count), __outer = Outer }, Meta)
        if Init then Init(Object) end
        Fake.live[#Fake.live + 1] = Object
        return Object
    end
    if Path then Fake.paths[Path] = Class end
    return Class
end

local function Merge(...)
    local T = {}
    for _, Part in ipairs({ ... }) do
        for K, V in pairs(Part) do T[K] = V end
    end
    return T
end

-- A TArray, 1-based as UE4SS gives it; an index one past the end adds an element.
local ArrayMethods = {
    Empty = function(Self) rawset(Self, "items", {}) end,
    GetArrayNum = function(Self) return #rawget(Self, "items") end,
    ForEach = function(Self, F) for i, V in ipairs(rawget(Self, "items")) do F(i, V) end end,
}
local ArrayMeta = {
    __index = function(Self, Key)
        if math.type(Key) == "integer" then return rawget(Self, "items")[Key] end
        return ArrayMethods[Key] or Common[Key]
    end,
    __newindex = function(Self, Key, Value)
        local Items = rawget(Self, "items")
        if math.type(Key) ~= "integer" or Key < 1 or Key > #Items + 1 then error("TArray index " .. tostring(Key) .. " out of range") end
        Items[Key] = Value
    end,
}
function Fake.Array(Items) return setmetatable({ __fake = true, items = Items or {}, __type = "TArray" }, ArrayMeta) end

-- Widgets.
local Widget = {
    IsVisible = function(Self) return rawget(Self, "__alive") ~= false and Self.__shown ~= false end,
    RemoveFromParent = function(Self)
        local Parent = Self.__parent
        if not Parent then return end
        for i, C in ipairs(Parent.__children) do
            if C == Self then table.remove(Parent.__children, i); break end
        end
        Self.__parent, Self.Slot = nil, nil
    end,
    GetParent = function(Self) return Self.__parent end,
    SetNavigationRuleBase = function(Self, Direction, Rule)
        Self.__navigation = Self.__navigation or {}
        Self.__navigation[Direction] = Rule
    end,
    SetVisibility = function(Self, V) Self.Visibility = V end,
}
local SlotClass = Fake.Class("PanelSlot", nil, {
    SetPadding = function(Self, M) Self.Padding = M end,
    SetHorizontalAlignment = function(Self, A) Self.HorizontalAlignment = A end,
    SetVerticalAlignment = function(Self, A) Self.VerticalAlignment = A end,
}, function(S) S.Padding = { Left = 0, Top = 0, Right = 0, Bottom = 0 }; S.HorizontalAlignment = 0; S.VerticalAlignment = 0 end)
local Panel = Merge(Widget, {
    GetChildrenCount = function(Self) return #Self.__children end,
    GetChildAt = function(Self, i) return Self.__children[i + 1] end,
    AddChild = function(Self, Child)
        if Child.__parent then error("the widget already has a parent") end
        Self.__children[#Self.__children + 1] = Child
        Child.__parent = Self
        Child.Slot = SlotClass.Make(Self)
        return Child.Slot
    end,
})
local function PanelInit(W) W.__children = {} end

Fake.ScrollBox = Fake.Class("ScrollBox", "/Script/UMG.ScrollBox", Panel, function(W)
    PanelInit(W)
    W.WidgetStyle, W.WidgetBarStyle, W.ScrollbarThickness = {}, {}, { X = 9, Y = 9 }
    W.ScrollbarPadding, W.ScrollBarVisibility, W.Visibility = { Left = 0, Top = 0, Right = 0, Bottom = 0 }, 0, 0
end)
Fake.VerticalBox = Fake.Class("VerticalBox", "/Script/UMG.VerticalBox", Panel, PanelInit)
Fake.Switcher = Fake.Class("WidgetSwitcher", "/Script/UMG.WidgetSwitcher", Merge(Panel, {
    GetActiveWidgetIndex = function(Self) return Self.__active or 0 end,
    SetActiveWidgetIndex = function(Self, i) Self.__active = i end,
}), PanelInit)
local NamedSlot = Fake.Class("NamedSlot", "/Script/UMG.NamedSlot", Merge(Widget, {
    SetContent = function(Self, W) Self.__content = W; W.__parent = Self end,
    GetContent = function(Self) return Self.__content end,
}))
Fake.Spinner = Fake.Class("WBP_SettingSpinner_C", "/Game/UI/SystemMenu/WBP_SettingSpinner.WBP_SettingSpinner_C", Merge(Widget, {
    SetSelectedIndexWithoutEnabledCheck = function(Self, N)
        if N >= 0 and N < Self.Values:GetArrayNum() then Self.SelectedIndex = N end
    end,
}), function(W)
    W.Values, W.SelectedIndex, W.DefaultValue, W.bIsFocusable = Fake.Array(), 0, 0, true
    W.bOverride_Cursor, W.Cursor = false, 1
end)
Fake.Row = Fake.Class("WBP_SettingBase_C", "/Game/UI/SystemMenu/WBP_SettingBase.WBP_SettingBase_C", Merge(Widget, {
    UpdateColor = function(Self) Self.__drawnTitle = Self.Title:ToString() end,
}), function(W)
    W.Title, W.BodyTitle, W.BodyDescription = FText("SettingName"), FText(""), FText("")
    W.SettingValue = NamedSlot.Make(W)
    W.SettingType, W.CanChangeValue = 0, true
end)
Fake.Button = Fake.Class("WBP_SettingsTabBtn_C", "/Game/UI/SystemMenu/WBP_SettingsTabBtn.WBP_SettingsTabBtn_C", Merge(Widget, {
    BPOnUpdatedVisuals = function(Self) Self.__drawnText = Self.Text:ToString() end,
}), function(W)
    W.Text, W.IsButton, W.ToggleTopLine, W.ToggleBottomLine, W.ExpectedPreviewState, W.Opacity = FText("TITLE"), false, false, false, 0, 1
    W.bIsTabButton, W.bIsSetting = false, false
end)
Fake.Line = Fake.Class("WBP_HorizontalLinePlain_C", nil, Widget, function(W) W.Opaque, W.WidgetStyle = false, nil end)
local Tree = Fake.Class("WidgetTree", nil, {})
Fake.Tab = Fake.Class("WBP_GameplaySettings_C", nil, Widget)
local Menu3 = Fake.Class("WBP_SystemSettings_3Panel_C", nil, Widget)

-- A Gameplay tab as the game's Blueprint makes it: one category (MainButton) and one page
-- (MainSettingsScrollBox) with a row, its spinner, and a separator.
function Fake.GameplayTab()
    local Tab = Fake.Tab.Make(nil, "WBP_GameplaySettings")
    Tab.__full = "WBP_GameplaySettings_C /Engine/Transient.GameEngine_0:BP_TouristGameInstance_C_0.WBP_SystemSettings_3Panel_C_0.WidgetTree.WBP_GameplaySettings"
    Tab.WidgetTree = Tree.Make(Tab)
    Tab.OwningSysSettingsMenu = Menu3.Make()
    Tab.VerticalTabIndex = 0
    Tab.LeftHandVBox = Fake.VerticalBox.Make(Tab.WidgetTree)
    Tab.VerticalOptionSwitcher = Fake.Switcher.Make(Tab.WidgetTree)
    Tab.MainButton = Fake.Button.Make(Tab.WidgetTree, "MainButton")
    Tab.MainButton.Text, Tab.MainButton.IsButton, Tab.MainButton.ToggleTopLine = FText("GAMEPLAY"), true, true
    Tab.LeftHandVBox:AddChild(Tab.MainButton)
    Tab.MainSettingsScrollBox = Fake.ScrollBox.Make(Tab.WidgetTree, "MainSettingsScrollBox")
    Tab.MainSettingsScrollBox.Visibility = 3
    Tab.VerticalOptionSwitcher:AddChild(Tab.MainSettingsScrollBox)
    Tab.MainSettingsScrollBox.Slot.Padding = { Left = 0, Top = 0, Right = 60, Bottom = 0 }
    Tab.SettingAimAssist = Fake.Row.Make(Tab.WidgetTree, "SettingAimAssist")
    Tab.ValueAimAssist = Fake.Spinner.Make(Tab.WidgetTree, "ValueAimAssist")
    for i, V in ipairs({ "Off", "Low", "Medium", "High" }) do Tab.ValueAimAssist.Values[i] = FText(V) end
    Tab.ValueAimAssist.bIsFocusable, Tab.ValueAimAssist.bOverride_Cursor, Tab.ValueAimAssist.Cursor = false, true, 9
    Tab.SettingAimAssist.SettingValue:SetContent(Tab.ValueAimAssist)
    Tab.MainSettingsScrollBox:AddChild(Tab.SettingAimAssist)
    Tab.LineBottom = Fake.Line.Make(Tab.WidgetTree, "LineBottom")
    Tab.LineBottom.Opaque, Tab.LineBottom.WidgetStyle = true, "DA_WS_Settings_White"
    Tab.MainSettingsScrollBox:AddChild(Tab.LineBottom)
    Tab.LineBottom.Slot.Padding = { Left = 0, Top = 10, Right = 0, Bottom = 10 }
    return Tab
end

-- The class default of the tab, which NotifyOnNewObject also reports.
function Fake.GameplayTabDefault()
    local CDO = Fake.Tab.Make(nil, "Default__WBP_GameplaySettings_C")
    CDO.__flags = 0x10
    CDO.__full = "WBP_GameplaySettings_C /Game/UI/SystemMenu/WBP_GameplaySettings.Default__WBP_GameplaySettings_C"
    return CDO
end

-- A menu closed: its widgets are no longer drawn.
function Fake.Close(Tab)
    local function Hide(W)
        if type(W) ~= "userdata" then return end
        rawset(W, "__shown", false)
        for _, C in ipairs(rawget(W, "__children") or {}) do Hide(C) end
    end
    rawset(Tab, "__shown", false)
    Hide(Tab.LeftHandVBox)
    Hide(Tab.VerticalOptionSwitcher)
end

-- The engine ----------------------------------------------------------------------------------------

Fake.PC = Fake.Class("PlayerController", "/Script/Engine.PlayerController").Make(nil, "BP_TouristPlayerController_C_0")
Fake.PC.Pawn = nil
local WidgetLib = Fake.Class("WidgetBlueprintLibrary", nil, {
    Create = function(_, _, Class) return Class.Make() end,
}).Make(nil, "Default__WidgetBlueprintLibrary")
Fake.paths["/Script/UMG.Default__WidgetBlueprintLibrary"] = WidgetLib
local Statics = Fake.Class("GameplayStatics", nil, {
    SpawnObject = function(_, Class, Outer) return Class.Make(Outer) end,
}).Make(nil, "Default__GameplayStatics")
Fake.paths["/Script/Engine.Default__GameplayStatics"] = Statics

-- A lookup by path: in this game each one walks the object list (UE4SS found no hash tables), so each is noted.
Fake.lookups = {}
function StaticFindObject(Path)
    Fake.lookups[#Fake.lookups + 1] = { path = Path, at = Fake.now, found = Fake.paths[Path] ~= nil }
    return Fake.paths[Path]
end
-- UE4SS's hook on every actor's begin play (AActor::BeginPlay, after it).
Fake.beginPlay = {}
function RegisterBeginPlayPostHook(F) Fake.beginPlay[#Fake.beginPlay + 1] = F end
function LoadAsset() return nil end
-- An object is of a class when the class is its own or one its own is made from (a class's __super), as
-- UE4SS's searches count it. Every search is noted in Fake.searches: each one goes through every object.
local function IsOf(O, ClassName)
    if O.__classname == ClassName then return true end
    local C = rawget(O, "__class")
    while C do
        if rawget(C, "__name") == ClassName then return true end
        C = rawget(C, "__super")
    end
    return false
end
function FindFirstOf(ClassName)
    Fake.searches[#Fake.searches + 1] = { name = ClassName, at = Fake.now }
    if ClassName == "PlayerController" then return Fake.PC end
    for _, O in ipairs(Fake.live) do
        if IsOf(O, ClassName) and O:IsValid() then return O end
    end
    return nil
end
function FindAllOf(ClassName)
    Fake.searches[#Fake.searches + 1] = { name = ClassName, at = Fake.now }
    local List = {}
    for _, O in ipairs(Fake.live) do
        if IsOf(O, ClassName) and O:IsValid() then List[#List + 1] = O end
    end
    return List
end

local HookIds = 0
function RegisterHook(Path, Pre, Post)
    HookIds = HookIds + 2
    Fake.hooks[Path] = { pre = Pre, post = Post, ids = { HookIds - 1, HookIds } }
    return HookIds - 1, HookIds
end
function UnregisterHook(Path, PreId, PostId)
    local H = Fake.hooks[Path]
    if H and H.ids[1] == PreId and H.ids[2] == PostId then Fake.hooks[Path] = nil end
end
function NotifyOnNewObject(ClassPath, Callback)
    Fake.notify[ClassPath] = Fake.notify[ClassPath] or {}
    table.insert(Fake.notify[ClassPath], Callback)
end
function RegisterConsoleCommandHandler(Name0, Handler) Fake.commands[Name0] = Handler end
function RegisterKeyBind(K, Handler) Fake.keybinds[#Fake.keybinds + 1] = { key = K, handler = Handler } end
Key = setmetatable({}, { __index = function(_, K)
    if RealType(K) == "string" and (K:match("^F%d%d?$") or K:match("^[A-Z]$") or K == "INS") then return K end
    return nil
end })

function ExecuteInGameThread(F) table.insert(Fake.queue, { at = Fake.now, f = F }) end
function ExecuteWithDelay(Ms, F) table.insert(Fake.queue, { at = Fake.now + Ms / 1000, f = F }) end
ExecuteInGameThreadWithDelay = function(Ms, F) ExecuteWithDelay(Ms, F) end

-- The game's time: every task due by then runs, in time order, the ones it queues included.
function Fake.Run(Seconds)
    local Until = Fake.now + Seconds
    while true do
        local Best, BestAt = nil, nil
        for i, T in ipairs(Fake.queue) do
            if T.at <= Until and (not BestAt or T.at < BestAt) then Best, BestAt = i, T.at end
        end
        if not Best then break end
        local Task = table.remove(Fake.queue, Best)
        if Task.at > Fake.now then Fake.now = Task.at end
        local Ok, Err = pcall(Task.f)
        if not Ok then Fake.log[#Fake.log + 1] = "TASK ERROR: " .. tostring(Err) end
    end
    Fake.now = Until
end

-- An object being made, as NotifyOnNewObject reports it.
function Fake.Made(ClassPath, Object)
    for _, Callback in ipairs(Fake.notify[ClassPath] or {}) do
        local Ok, Err = pcall(Callback, Object)
        if not Ok then Fake.log[#Fake.log + 1] = "NOTIFY ERROR: " .. tostring(Err) end
    end
end

-- A console command, with an output device that keeps its lines.
function Fake.Command(Text)
    local Word, Rest = Text:match("^(%S+)%s*(.*)$")
    local Params = {}
    for P in Rest:gmatch("%S+") do Params[#Params + 1] = P end
    local Lines = {}
    local Ar = setmetatable({ __fake = true, __type = "FOutputDevice", __methods = { Log = function(_, L) Lines[#Lines + 1] = L end } }, Meta)
    local Handler = Fake.commands[Word]
    if not Handler then return nil, "no command " .. Word end
    Handler(Text, Params, Ar)
    return Lines
end

return Fake
