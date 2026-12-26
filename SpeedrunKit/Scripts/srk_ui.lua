-- srk_ui: the rules set "ui" and the rows of SpeedrunKit's page in the game's Settings menu, without any
-- UE4SS call (README, "The Settings page"). srk_menu.lua draws the rows; main.lua carries out what a row's
-- change asks for.
--
-- state/ui.lua is the one set the page writes. It is always written in one canonical form: the same rules
-- give the same file, so the same fingerprint on the overlay, whatever order the edits came in. Its header
-- names the set it was copied from (a template, or the set in use when the page was first used) and the
-- fingerprint of the rules as copied, so the overlay can say "ui:glitched" or, once anything differs,
-- "ui:glitched*". An edit made to the file by hand is read like any set's; the page keeps it.

local UI = {}

UI.SET = "ui"
UI.BACKUP = "ui-backup" -- the ui a template copy replaced when it had been changed (state/ui-backup.lua): srk_use ui-backup
UI.TEMPLATES = { "default", "glitched", "glitchless", "tower" }

local Core, Seeds, Overlay = nil, nil, nil

-- The modules this one reads: srk_core, srk_seeds and srk_overlay.
function UI.Use(CoreModule, SeedsModule, OverlayModule)
    Core, Seeds, Overlay = CoreModule, SeedsModule, OverlayModule
end

-- The canonical order of a rules file's settings, of a weapon's keys and of a Tower part's keys.
local TOP = { "disable_locked_traits", "trait_level", "one_kill_level_up", "random_lockdowns", "disabled_altfires",
    "disabled_consumables", "weapons", "seeds", "rooms", "tower" }
local POOL_KEYS = { "altfire", "tier1", "tier2", "tier3", "tier4", "never" }
local POOL_OF = { altfire = "AltFire", tier1 = "Tier1", tier2 = "Tier2", tier3 = "Tier3", tier4 = "Tier4" }
local TOWER_KEYS = { "enabled", "only", "start_weapon", "layouts" } -- layouts: kept as written (0.9.0)
-- A setting left at the game's own value is left out of the canonical form: it means the same as no setting.
local TOP_DEFAULTS = { disable_locked_traits = false, trait_level = -1, one_kill_level_up = false, random_lockdowns = true }
local TOWER_DEFAULTS = { enabled = true, only = false, start_weapon = "" }

-- Names compare like srk_core's: case, spaces, "_", "-", "." and "'" don't count.
local function Key(Name)
    return (string.lower(tostring(Name)):gsub("[%s_%-%.']", ""))
end

local function Copy(V)
    if type(V) ~= "table" then return V end
    local T = {}
    for K, X in pairs(V) do T[K] = Copy(X) end
    return T
end

-- Numbers first, by value; then everything else by its text.
local function Before(A, B)
    local NA, NB = type(A) == "number", type(B) == "number"
    if NA and NB then return A < B end
    if NA ~= NB then return NA end
    return tostring(A) < tostring(B)
end

local function SortedKeys(T)
    local Keys = {}
    for K in pairs(T) do Keys[#Keys + 1] = K end
    table.sort(Keys, Before)
    return Keys
end

-- A table whose keys are exactly 1 to #T.
local function IsList(T)
    local N, Count = #T, 0
    for K in pairs(T) do
        if math.type(K) ~= "integer" or K < 1 or K > N then return false end
        Count = Count + 1
    end
    return Count == N
end

local function IsNameList(T)
    if type(T) ~= "table" or not IsList(T) then return false end
    for _, V in ipairs(T) do
        if type(V) ~= "string" then return false end
    end
    return true
end

-- The names a list of names holds (a name, a list, or names as keys set to true, as srk_core reads
-- them), and whether it is one the page can edit: nothing in it that isn't a name.
local function Members(V)
    if V == nil then return {}, true end
    if type(V) == "string" then return { V }, true end
    if type(V) ~= "table" then return {}, false end
    local Out = {}
    for _, N in ipairs(V) do
        if type(N) == "string" then Out[#Out + 1] = N end
    end
    local Ok = true
    for _, K in ipairs(SortedKeys(V)) do
        local X = V[K]
        if type(K) == "string" and X == true then
            Out[#Out + 1] = K
        elseif not (math.type(K) == "integer" and K >= 1 and K <= #V and type(X) == "string") then
            Ok = false
        end
    end
    return Out, Ok
end

-- The in-game name of a trait or alt-fire on a weapon (Row), or of an alt-fire (Row nil).
local function TraitName(Row, Type)
    return Row and Core.NameOf(Row, Type) or (Core.ALTFIRE_DISPLAY[Type] or Core.TRAITS[Type] or tostring(Type))
end

-- Whether a name in a rules file means a trait value, as srk_core reads names: the in-game name on that
-- weapon, or the internal name (an alt-fire's also without "AltFire_").
local function Means(Row, Type, Name)
    if type(Name) ~= "string" then return false end
    local K = Key(Name)
    if Key(TraitName(Row, Type)) == K then return true end
    if Core.ALTFIRE_DISPLAY[Type] and Key(Core.ALTFIRE_DISPLAY[Type]) == K then return true end
    local Internal = Core.TRAITS[Type]
    if not Internal then return false end
    if Key(Internal) == K then return true end
    local Short = Internal:match("^AltFire_(.+)$")
    return Short ~= nil and Key(Short) == K
end

-- A list of names in the order of a list of trait values, each by its in-game name; names that mean none
-- of them come last, as they were written, in their own order.
local function SortNames(Names, Row, Types)
    local Rank = {}
    for i, N in ipairs(Names) do
        Rank[i] = { name = N, at = #Types + i }
        for j, T in ipairs(Types) do
            if Means(Row, T, N) then Rank[i] = { name = TraitName(Row, T), at = j }; break end
        end
    end
    table.sort(Rank, function(A, B) return A.at < B.at end)
    local Out = {}
    for i, R in ipairs(Rank) do Out[i] = R.name end
    return Out
end

local function Shipped(Row, Pool)
    if Pool == "altfire" then return Core.ALTFIRES end
    return Core.SHIPPED[Row] and Core.SHIPPED[Row][POOL_OF[Pool]] or {}
end

-- Every trait value of a weapon's four tiers, in tier order.
local function TierTypes(Row)
    local Types = {}
    for _, Pool in ipairs({ "tier1", "tier2", "tier3", "tier4" }) do
        for _, T in ipairs(Shipped(Row, Pool)) do Types[#Types + 1] = T end
    end
    return Types
end

-- A pool's rule in canonical form: names by their in-game names, a list of names in the pool's order, and
-- a list of one as that name (never stays a list).
local function CanonPool(Row, Pool, Spec)
    local Types = Pool == "never" and TierTypes(Row) or Shipped(Row, Pool)
    if Pool == "never" then
        for _, T in ipairs(Core.ALTFIRES) do Types[#Types + 1] = T end
    end
    local Names, Ok = Members(Spec)
    if type(Spec) == "string" then
        local Sorted = SortNames(Names, Row, Types)
        return Pool == "never" and Sorted or Sorted[1]
    end
    if not (IsNameList(Spec) or (Pool == "never" and Ok)) then return Copy(Spec) end
    local Sorted = SortNames(Names, Row, Types)
    if #Sorted == 1 and Pool ~= "never" then return Sorted[1] end
    return Sorted
end

local function ConsumableOrder(Names)
    if not Core.CONSUMABLES then return Copy(Names) end
    local Rank = {}
    for i, N in ipairs(Names) do
        Rank[i] = { name = N, at = #Core.CONSUMABLES + i }
        local C = Core.FindConsumable and Core.FindConsumable(N) or nil
        for j, Known in ipairs(Core.CONSUMABLES) do
            if C and Known.row == C.row then Rank[i] = { name = Known.name, at = j }; break end
        end
    end
    table.sort(Rank, function(A, B) return A.at < B.at end)
    local Out = {}
    for i, R in ipairs(Rank) do Out[i] = R.name end
    return Out
end

local function CanonSeeds(Raw)
    if type(Raw) ~= "table" then return Copy(Raw) end
    local S = {}
    for K, V in pairs(Raw) do
        local KK = type(K) == "string" and Key(K) or nil
        if KK == "enabled" then
            if V ~= true then S.enabled = V end
        elseif KK == "others" then
            S.others = (type(V) == "string" and (Key(V) == "default" or Key(V) == "random")) and Key(V) or V
        else
            local B = Seeds.FindBiome(K)
            if B then S[B.name] = Copy(V) end -- a key that is no biome is ignored by srk_seeds too
        end
    end
    if S.others == "default" then S.others = nil end
    return S
end

local function CanonTower(Raw)
    if type(Raw) ~= "table" then return Copy(Raw) end
    local T = {}
    for K, V in pairs(Raw) do
        for _, Name in ipairs(TOWER_KEYS) do
            if type(K) == "string" and Key(K) == Key(Name) and V ~= TOWER_DEFAULTS[Name] then T[Name] = Copy(V) end
        end
    end
    if type(T.start_weapon) == "string" then
        local W = Core.FindWeapon(T.start_weapon)
        if W then T.start_weapon = Core.WeaponName(W.row) end
    end
    -- tower.layouts as written, but with its switch in one form: on is no key, off is enabled = false, read as
    -- srk_seeds' TowerNormalize reads it (the last in sorted order wins, and one that is not true is off). So the
    -- page's Tower layouts row, off and on again, gives the copy's own rules back (the review, 25 Dec 2026).
    if type(T.layouts) == "table" then
        local On = true
        for _, K in ipairs(SortedKeys(T.layouts)) do
            if type(K) == "string" and Key(K) == "enabled" then
                On = T.layouts[K] == true
                T.layouts[K] = nil
            end
        end
        if not On then T.layouts.enabled = false end
    end
    return T
end

-- A rules table in canonical form, with srk_core's warnings for what it leaves out: every key spelled the
-- canonical way, weapons by row, the game's own values left out, and lists of names in the game's order.
-- A key srk_core doesn't know is left out; srk_core ignores it too.
function UI.Canonical(Rules)
    local Norm, Warnings = Core.Normalize(Rules)
    local C = {}
    for K, V in pairs(Norm) do
        if K ~= "weapons" and V ~= nil and V ~= TOP_DEFAULTS[K] then C[K] = Copy(V) end
    end
    if type(C.trait_level) == "number" and C.trait_level == -1 then C.trait_level = nil end
    -- A name list may be a name, a list, or names as keys set to true (srk_core's NameList): one form, a list.
    local Altfires, AltfiresOk = Members(C.disabled_altfires)
    if C.disabled_altfires ~= nil and AltfiresOk then
        C.disabled_altfires = #Altfires > 0 and SortNames(Altfires, nil, Core.ALTFIRES) or nil
    end
    local Left, LeftOk = Members(C.disabled_consumables)
    if C.disabled_consumables ~= nil and LeftOk then
        C.disabled_consumables = #Left > 0 and ConsumableOrder(Left) or nil
    end
    local W = {}
    for _, Weapon in ipairs(Core.WEAPONS) do
        local R = Norm.weapons[Weapon.row]
        if R then
            local NR = {}
            for _, Pool in ipairs(POOL_KEYS) do
                if R[Pool] ~= nil then NR[Pool] = CanonPool(Weapon.row, Pool, R[Pool]) end
            end
            if type(NR.never) == "table" and next(NR.never) == nil then NR.never = nil end
            if next(NR) ~= nil then W[Weapon.row] = NR end
        end
    end
    C.weapons = next(W) ~= nil and W or nil
    if Norm.seeds ~= nil then C.seeds = CanonSeeds(Norm.seeds) end
    if Norm.tower ~= nil then C.tower = CanonTower(Norm.tower) end
    return C, Warnings
end

-- Writing ------------------------------------------------------------------------------------------

local KEYWORDS = {}
for W in ("and break do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do
    KEYWORDS[W] = true
end

local function Number(N)
    if math.type(N) == "integer" then return string.format("%d", N) end
    if N ~= N then return "0/0" end
    if N == math.huge then return "1/0" end
    if N == -math.huge then return "-1/0" end
    if N == math.floor(N) and math.abs(N) < 2 ^ 53 then return string.format("%d", math.floor(N)) end
    for Digits = 15, 17 do
        local Text = string.format("%." .. Digits .. "g", N)
        if tonumber(Text) == N then return Text end
    end
    return string.format("%.17g", N)
end

local function KeyText(K)
    if type(K) == "string" and K:match("^[%a_][%w_]*$") and not KEYWORDS[K] then return K end
    if type(K) == "number" then return "[" .. Number(K) .. "]" end
    return "[" .. string.format("%q", tostring(K)) .. "]"
end

-- A value as Lua source on one line.
local function Inline(V)
    local T = type(V)
    if T == "string" then return string.format("%q", V) end
    if T == "number" then return Number(V) end
    if T == "boolean" then return tostring(V) end
    if T ~= "table" then return "nil" end
    if next(V) == nil then return "{}" end
    local Parts = {}
    if IsList(V) then
        for i = 1, #V do Parts[i] = Inline(V[i]) end
    else
        for _, K in ipairs(SortedKeys(V)) do Parts[#Parts + 1] = KeyText(K) .. " = " .. Inline(V[K]) end
    end
    return "{ " .. table.concat(Parts, ", ") .. " }"
end

local SEEDS_PER_LINE = 6

-- The canonical rules (UI.Canonical) as the Lua source of a rules file's table: "return { ... }".
function UI.Body(C)
    local Lines = { "return {" }
    local function Add(Line) Lines[#Lines + 1] = Line end
    local Done = {}
    for _, K in ipairs(TOP) do
        Done[K] = true
        local V = C[K]
        if V == nil then
            -- left out
        elseif K == "weapons" and type(V) == "table" then
            Add("    weapons = {")
            for _, W in ipairs(Core.WEAPONS) do
                local R = V[W.row]
                if R then
                    local Parts = {}
                    for _, Pool in ipairs(POOL_KEYS) do
                        if R[Pool] ~= nil then Parts[#Parts + 1] = Pool .. " = " .. Inline(R[Pool]) end
                    end
                    Add(string.format("        [%q] = %s,", Core.WeaponName(W.row),
                        #Parts > 0 and ("{ " .. table.concat(Parts, ", ") .. " }") or "{}"))
                end
            end
            Add("    },")
        elseif K == "seeds" and type(V) == "table" and next(V) ~= nil then
            Add("    seeds = {")
            if V.enabled ~= nil then Add("        enabled = " .. Inline(V.enabled) .. ",") end
            for _, B in ipairs(Seeds.BIOMES) do
                local S = V[B.name]
                if type(S) == "table" and IsList(S) and #S > SEEDS_PER_LINE then
                    Add(string.format("        [%q] = {", B.name))
                    for i = 1, #S, SEEDS_PER_LINE do
                        local Parts = {}
                        for j = i, math.min(i + SEEDS_PER_LINE - 1, #S) do Parts[#Parts + 1] = Inline(S[j]) end
                        Add("            " .. table.concat(Parts, ", ") .. ",")
                    end
                    Add("        },")
                elseif S ~= nil then
                    Add(string.format("        [%q] = %s,", B.name, Inline(S)))
                end
            end
            if V.others ~= nil then Add("        others = " .. Inline(V.others) .. ",") end
            Add("    },")
        elseif K == "tower" and type(V) == "table" then
            local Parts = {}
            for _, Name in ipairs(TOWER_KEYS) do
                if V[Name] ~= nil then Parts[#Parts + 1] = Name .. " = " .. Inline(V[Name]) end
            end
            Add("    tower = " .. (#Parts > 0 and ("{ " .. table.concat(Parts, ", ") .. " }") or "{}") .. ",")
        else
            Add("    " .. K .. " = " .. Inline(V) .. ",")
        end
    end
    for _, K in ipairs(SortedKeys(C)) do
        if not Done[K] then Add("    " .. KeyText(K) .. " = " .. Inline(C[K]) .. ",") end
    end
    Add("}")
    return table.concat(Lines, "\n") .. "\n"
end

-- The fingerprint of the rules themselves (their canonical form's), 8 hex digits: two files with the same
-- rules have the same one, whatever their comments and spelling.
function UI.RulesPrint(Rules)
    return Overlay.Fingerprint(UI.Body((UI.Canonical(Rules))))
end

local HEADER = {
    "-- SpeedrunKit rules set \"ui\": the one SpeedrunKit's page in the game's Settings menu reads and writes",
    "-- (README, \"The Settings page\"). The page writes this whole file again at each change, in one fixed",
    "-- form, so the same rules always give the same fingerprint. An edit made here by hand is read at the",
    "-- next start, srk_apply or srk_use ui, and the page keeps it.",
}

-- rules/ui.lua's whole text: the header, the set it was copied from (Meta.from, with the fingerprint of
-- that set's file, Meta.fromPrint) and the fingerprint of the rules as copied (Meta.copy), then the rules.
function UI.FileText(C, Meta)
    local Lines = {}
    for i, Line in ipairs(HEADER) do Lines[i] = Line end
    if type(Meta) == "table" and type(Meta.from) == "string" then
        Lines[#Lines + 1] = string.format("-- from: %s %s", Meta.from, Meta.fromPrint or "-")
        Lines[#Lines + 1] = string.format("-- copy: %s", Meta.copy or "-")
    end
    return table.concat(Lines, "\n") .. "\n" .. UI.Body(C)
end

-- The set ui was copied from, read from its file's header: { from, fromPrint, copy }, or nil.
function UI.ReadMeta(Text)
    if type(Text) ~= "string" then return nil end
    local Head = ("\n" .. Text:gsub("\r\n", "\n")):match("^(.-)\nreturn") or ""
    local From, Print = Head:match("\n%-%- from: ([%w_%-]+) (%S+)")
    if not From then return nil end
    local CopyPrint = Head:match("\n%-%- copy: (%x+)")
    return { from = From, fromPrint = (Print ~= "-") and Print or nil, copy = CopyPrint }
end

-- Whether the rules differ from the copy their header names; false when the header names none.
function UI.Changed(Rules, Meta)
    if type(Meta) ~= "table" or type(Meta.copy) ~= "string" then return false end
    return UI.RulesPrint(Rules) ~= Meta.copy
end

-- The set's name as the overlay and srk_status show it: "ui:glitched", "ui:glitched*" once changed, "ui"
-- without a header; any other set by its name.
function UI.Label(Name, Rules, Meta)
    if Name ~= UI.SET or type(Meta) ~= "table" or type(Meta.from) ~= "string" then return tostring(Name) end
    return Name .. ":" .. Meta.from .. (UI.Changed(Rules, Meta) and "*" or "")
end

-- A set copied into ui: its canonical rules and the header for them. Text is the set's file text, for its
-- fingerprint.
function UI.CopyOf(Rules, Name, Text)
    local C = UI.Canonical(Rules)
    local Print = Overlay.RulesFingerprint(Text)
    return C, { from = Name, fromPrint = Print, copy = Overlay.Fingerprint(UI.Body(C)) }
end

-- Where the page keeps things --------------------------------------------------------------------
-- An update of SpeedrunKit replaces its folder but keeps state/, and Mods/mods-settings.lua is outside it,
-- so the page writes only into state/: the set ui (state/ui.lua), the ui a template copy replaced
-- (state/ui-backup.lua), and its own
-- choices (state/page.lua): the rules set it chose last and the overlay settings changed on it. It never
-- writes settings.lua (the shipped settings) or mods-settings.lua (yours).

UI.PAGE = "state/page.lua"

-- The file a rules set is read from: the page's two in state/, any other in rules/.
function UI.SetPath(Name)
    if Name == UI.SET or Name == UI.BACKUP then return "state/" .. Name .. ".lua" end
    return "rules/" .. tostring(Name) .. ".lua"
end

-- settings.lua at its plain values, as it is shipped: no rules set but "default", no overlay table.
local function Plain(Settings)
    if type(Settings) ~= "table" then return true end
    return (Settings.rules == nil or Settings.rules == "default") and Settings.overlay == nil
end

-- The text of mods-settings.lua's SpeedrunKit section, "" for none: its keys sorted, so the same section
-- always gives the same text, whatever the file's order, comments and spacing.
function UI.SectionText(Section)
    if Section == nil then return "" end
    return Inline(Section)
end

-- The settings SpeedrunKit starts with: Settings (settings.lua's with mods-settings.lua's SpeedrunKit
-- section over them) with the page's choices (Page, state/page.lua's table) over them, unless the section
-- (SettingsText, UI.SectionText's) was changed after the page's last change: the page keeps the section's
-- fingerprint as it was then, under section. A page saved before 0.11.0 has only settings, settings.lua's
-- fingerprint then: it applies when that matches SettingsText's, or over settings at their plain values, as
-- they are shipped. Returns the table and whether the page's choices are in it.
function UI.Effective(Settings, SettingsText, Page)
    local S = Copy(type(Settings) == "table" and Settings or {})
    if type(Page) ~= "table" then return S, false end
    if Page.section ~= nil then
        if Page.section ~= Overlay.RulesFingerprint(SettingsText) then return S, false end
    elseif Page.settings ~= Overlay.RulesFingerprint(SettingsText) and not Plain(Settings) then
        return S, false
    end
    if type(Page.rules) == "string" then S.rules = Page.rules end
    if type(Page.overlay) == "table" then
        S.overlay = type(S.overlay) == "table" and S.overlay or {}
        for K, V in pairs(Page.overlay) do S.overlay[K] = Copy(V) end
    end
    return S, true
end

-- state/page.lua's text: the page's choices, with the fingerprint of mods-settings.lua's SpeedrunKit section
-- when they were made.
function UI.PageText(Page)
    local Parts = {}
    if Page.rules ~= nil then Parts[#Parts + 1] = "rules = " .. Inline(Page.rules) end
    if type(Page.overlay) == "table" and next(Page.overlay) ~= nil then Parts[#Parts + 1] = "overlay = " .. Inline(Page.overlay) end
    if Page.section ~= nil then
        Parts[#Parts + 1] = "section = " .. Inline(Page.section)
    elseif Page.settings ~= nil then
        Parts[#Parts + 1] = "settings = " .. Inline(Page.settings)
    end
    return "-- SpeedrunKit's Settings page: the rules set it chose last and the overlay settings changed on it. They\n"
        .. "-- apply at start-up over settings.lua and mods-settings.lua, unless the SpeedrunKit section of\n"
        .. "-- mods-settings.lua was changed after this was written (section is its fingerprint then). Delete this\n"
        .. "-- file to go back to those two alone.\n"
        .. "return { " .. table.concat(Parts, ", ") .. " }\n"
end

-- The page's rows ---------------------------------------------------------------------------------
-- A row: { id, section, label, help, values = { texts }, index }. UI.Choose turns a row's new index into
-- what main.lua does: { kind = "rules", rules } (write ui and use it), "use" (set), "template" (set),
-- "off" (off), "lock" (word), "practice" (level), "mode" (mode), "overlay" (key, value), "weapon" (row),
-- or nil for nothing. Ctx, from main.lua: rules (the canonical rules shown), set (the set in use), meta
-- and changed (ui's header and whether it differs), weapon (the row of the weapon shown), off, lock (nil,
-- "forced" or "all"), practice (nil or 0 to 30), mode (the
-- overlay's), overlay (its settings), kept (seeds values kept for the session, by biome name).

UI.SIZES = { 8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 40, 48 }
UI.REFRESH = { 100, 150, 250, 500, 1000, 2000 }
UI.KEYS = { "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12" }
-- SpeedrunKit 0.2.0's single picks (template.lua): the shortest route to each biome's boss in its story state.
UI.PICKS = {
    ["Overgrown Ruins"] = 3273257192, ["Crimson Wastes"] = 1061790627, ["Derelict Citadel"] = 3397508375,
    ["Echoing Ruins"] = 2570108076, ["Fractured Wastes"] = 2261624291, ["Abyssal Scar"] = 2947551009,
}
local GAME = "the game's"
-- A value's text is cut to this many characters. The game's spinner wraps its text at 240 px, and a row
-- whose value goes from one line to two moves every row below it, so the page's own texts stay short; the
-- game's trait names are shown as the game writes them.
local MAX_TEXT = 18
-- The weapons by shorter names, for the page's values.
UI.SHORT = {
    BP_Player_Pistol_WithTraits_C = "Sidearm SD-M8", BP_Player_BionicShotgun_WithTraits_C = "Spitmaw Blaster",
    BP_Player_GooGun_WithTraits_C = "Rotgland Lobber", BP_Player_KineticRifle_WithTraits_C = "Tachyomatic",
    BP_Player_PinPointer_WithTraits_C = "Hollowseeker", BP_Player_ShellCaster_WithTraits_C = "Pyroshell Caster",
    BP_Player_PylonLauncher_WithTraits_C = "Electropylon", BP_Player_RocketLauncher_WithTraits_C = "Thermogenic",
    BP_Player_DiscLauncher_WithTraits_C = "Coilspine", BP_Player_CrystalGun_WithTraits_C = "Dreadbound",
}
local function ShortWeapon(Row) return UI.SHORT[Row] or Core.WeaponName(Row) end

local function Short(Text)
    Text = tostring(Text)
    if #Text <= MAX_TEXT then return Text end
    return Text:sub(1, MAX_TEXT - 3) .. "..."
end

local function IndexIn(List, Value)
    for i, V in ipairs(List) do
        if V == Value then return i end
    end
    return nil
end

-- A rule's value as a short text, for a "custom" choice.
local function Describe(V)
    if type(V) ~= "table" then return Short(Inline(V)) end
    if IsNameList(V) then return Short(table.concat(V, ", ")) end
    return Short(Inline(V):gsub("[{}]", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- A list of numbers or names with Value in it, in order.
local function With(List, Value)
    local Out = {}
    for i, V in ipairs(List) do Out[i] = V end
    if Value ~= nil and not IndexIn(Out, Value) then
        Out[#Out + 1] = Value
        if type(Value) == "number" then table.sort(Out) end
    end
    return Out
end

local function Texts(List)
    local Out = {}
    for i, V in ipairs(List) do Out[i] = tostring(V) end
    return Out
end

local function Holds(Names, Row, Type)
    for i, N in ipairs(Names) do
        if Means(Row, Type, N) then return i end
    end
    return nil
end

-- The rows of one section.
local function Section(Rows, Name)
    local Out = {}
    for _, R in ipairs(Rows) do
        R.section = R.section or Name
        Out[#Out + 1] = R
    end
    return Out
end

local function Bool(Id, Label, Help, Value, No, Yes)
    return { id = Id, label = Label, help = Help, values = { No, Yes }, index = Value and 2 or 1 }
end

-- The sets the set row offers: ui, the shipped ones, and the set in use if it is another.
function UI.SetNames(Current)
    local Names = { UI.SET }
    for _, N in ipairs(UI.TEMPLATES) do Names[#Names + 1] = N end
    if type(Current) == "string" and not IndexIn(Names, Current) then Names[#Names + 1] = Current end
    return Names
end

-- The sets the template row offers: the shipped ones, and the set ui came from or the one in use if another.
local function TemplateNames(Ctx)
    local Names = {}
    for _, N in ipairs(UI.TEMPLATES) do Names[#Names + 1] = N end
    local From = (Ctx.set == UI.SET and type(Ctx.meta) == "table") and Ctx.meta.from or Ctx.set
    if type(From) == "string" and From ~= UI.SET and not IndexIn(Names, From) then Names[#Names + 1] = From end
    return Names, From
end

local function LiveRows(Ctx)
    local Rows = {}
    -- What the overlay's first line shows, on two rows that keep one line each: the set, then the fingerprint.
    local Print = type(Ctx.fingerprint) == "string" and Ctx.fingerprint:sub(1, 6) or "-"
    local Status = Ctx.error and "rules error" or (Ctx.off and "rules off") or tostring(Ctx.label or Ctx.set)
    Rows[#Rows + 1] = { id = "status", label = "SpeedrunKit " .. tostring(Ctx.version or Core.VERSION),
        help = "The rules in effect, as the overlay's first line names them: \"*\" after a set's name means ui was"
            .. " changed since it was copied from it. srk_status says more, and why a change did nothing.",
        values = { Short(Status) }, index = 1 }
    Rows[#Rows + 1] = { id = "print", label = "Fingerprint",
        help = "The start of the rules file's fingerprint, as the overlay shows it: an unchanged copy of a shipped set"
            .. " always has the same one (README, \"Checking a run's rules\").",
        values = { Print }, index = 1 }
    local Sets = UI.SetNames(Ctx.set)
    Rows[#Rows + 1] = { id = "set", label = "Rules set",
        help = "The rules set in use, kept for the next start (state/page.lua). Any change below writes the set \"ui\" and uses it.",
        values = Sets, index = IndexIn(Sets, Ctx.set) or 1 }
    local Names, From = TemplateNames(Ctx)
    local Values, Index = Texts(Names), IndexIn(Names, From) or 1
    if Ctx.set == UI.SET and Ctx.changed then
        Values[#Values + 1] = Short(tostring(From) .. "*")
        Index = #Values
    elseif Ctx.set == UI.SET and not (type(Ctx.meta) == "table" and Ctx.meta.from) then
        Values[#Values + 1] = "ui, by hand"
        Index = #Values
    end
    Rows[#Rows + 1] = { id = "template", label = "Template of ui",
        help = "Copies a set into ui and uses ui. Later changes on this page write ui again; a changed ui that a copy replaces is kept as ui-backup.",
        values = Values, index = Index, names = Names }
    Rows[#Rows + 1] = Bool("off", "Rules", "Off: weapons roll as in the game until the game is restarted (srk_off).",
        Ctx.off, "on", "off until restart")
    local Lock = { "the set's own", "forced only", "every lockdown" }
    Rows[#Rows + 1] = { id = "lock", label = "Lockdowns now",
        help = "Forced lockdowns only, or every lockdown as in the game, whatever the set says, until the game is restarted (srk_lockdowns).",
        values = Lock, index = Ctx.lock == "forced" and 2 or (Ctx.lock == "all" and 3 or 1) }
    local Levels = { "off" }
    for L = 0, 30 do Levels[#Levels + 1] = tostring(L) end
    Rows[#Rows + 1] = { id = "practice", label = "Practice start",
        help = "Cycles started in Overgrown Ruins or Echoing Ruins begin at this proficiency, until the game is restarted (srk_proficiency).",
        values = Levels, index = type(Ctx.practice) == "number" and (math.floor(Ctx.practice) + 2) or 1 }
    Rows[#Rows + 1] = { id = "mode", label = "Overlay now",
        help = "The overlay's mode now, like its key (srk_overlay).",
        values = Texts(Overlay.MODES), index = IndexIn(Overlay.MODES, Ctx.mode) or 1 }
    return Section(Rows, "SpeedrunKit")
end

local function OverlayRows(Ctx)
    local S = type(Ctx.overlay) == "table" and Ctx.overlay or Overlay.DEFAULTS
    local Rows = {}
    Rows[#Rows + 1] = { id = "ov_start", label = "Overlay at start-up", help = "The overlay's mode when the game starts (kept in state/page.lua).",
        values = Texts(Overlay.MODES), index = IndexIn(Overlay.MODES, S.start) or 1, setting = "start", list = Overlay.MODES }
    Rows[#Rows + 1] = { id = "ov_corner", label = "Overlay place",
        help = "upper-right and upper-left: that edge, a fifth of the way down; right and left: its middle; or a corner (kept in state/page.lua).",
        values = Texts(Overlay.CORNERS), index = IndexIn(Overlay.CORNERS, S.corner) or 1, setting = "corner", list = Overlay.CORNERS }
    local Sizes = With(UI.SIZES, S.size)
    Rows[#Rows + 1] = { id = "ov_size", label = "Overlay font size", help = "8 to 48 (kept in state/page.lua).",
        values = Texts(Sizes), index = IndexIn(Sizes, S.size) or 1, setting = "size", list = Sizes }
    local Refresh = With(UI.REFRESH, S.refresh_ms)
    Rows[#Rows + 1] = { id = "ov_refresh", label = "Overlay refresh (ms)", help = "How often the overlay reads its values (kept in state/page.lua).",
        values = Texts(Refresh), index = IndexIn(Refresh, S.refresh_ms) or 1, setting = "refresh_ms", list = Refresh }
    local Keys = With(UI.KEYS, S.key)
    Rows[#Rows + 1] = { id = "ov_key", label = "Overlay key", help = "The key that cycles the overlay, from the next start (kept in state/page.lua).",
        values = Texts(Keys), index = IndexIn(Keys, S.key) or 1, setting = "key", list = Keys }
    return Section(Rows, "Overlay")
end

-- A pool's row for one weapon: the game's own, each entry by itself, or the rule as it is ("custom").
local function PoolRow(Row, Pool, Spec)
    local Types = Pool == "never" and TierTypes(Row) or Shipped(Row, Pool)
    local Values, Index = { Pool == "never" and "nothing" or GAME }, 1
    local NameRow = nil -- an alt-fire has one name on every weapon
    if Pool ~= "altfire" then NameRow = Row end
    for _, T in ipairs(Types) do Values[#Values + 1] = TraitName(NameRow, T) end
    if Spec ~= nil then
        Index = nil
        local Single = type(Spec) == "string" and Spec or (IsNameList(Spec) and #Spec == 1 and Spec[1]) or nil
        if Single then
            for i, T in ipairs(Types) do
                if Means(Row, T, Single) then Index = i + 1 end
            end
        end
        if not Index then
            Values[#Values + 1] = Short("custom: " .. Describe(Spec))
            Index = #Values
        end
    end
    local Labels = { altfire = "Alt-fire", tier1 = "Tier 1", tier2 = "Tier 2", tier3 = "Tier 3", tier4 = "Tier 4", never = "Never" }
    local Help = Pool == "never" and "A trait this weapon never rolls, in whichever tier has it."
        or (Pool == "altfire" and "The weapon's only alt-fire; the game's own: any not in the never list above."
        or "The tier's only trait; the game's own: any of them.")
    return { id = "w_" .. Pool, label = Labels[Pool], help = Help, values = Values, index = Index, pool = Pool, types = Types }
end

local function SeedText(V)
    if type(V) == "table" and IsList(V) then
        if #V == 1 then return tostring(V[1]) end
        return #V .. " seeds"
    end
    return Describe(V)
end

local function RuleRows(Ctx)
    local C = type(Ctx.rules) == "table" and Ctx.rules or {}
    local Rows = {}
    Rows[#Rows + 1] = Bool("disable_locked_traits", "Locked traits",
        "None locked: any trait of a tier can roll unlocked, so the picks below also come on a fresh profile.",
        C.disable_locked_traits == true, "as in the game", "none locked")
    local Levels, Words = { -1 }, { GAME }
    Levels[#Levels + 1], Words[#Words + 1] = 0, "by weapon level" -- 0.7.0: speedrun.com's table
    for L = 1, 3 do Levels[#Levels + 1], Words[#Words + 1] = L, tostring(L) end
    local Level = type(C.trait_level) == "number" and C.trait_level or -1
    local LevelIndex = IndexIn(Levels, Level)
    if not LevelIndex then
        Levels[#Levels + 1], Words[#Words + 1] = Level, Short("custom: " .. Describe(C.trait_level))
        LevelIndex = #Levels
    end
    Rows[#Rows + 1] = { id = "trait_level", label = "Trait level",
        help = "By weapon level: speedrun.com's table for the weapon's level. 1 to 3: every trait and alt-fire at that level. The game's own: up to what your profile and the weapon level allow.",
        values = Words, index = LevelIndex, levels = Levels }
    Rows[#Rows + 1] = Bool("one_kill_level_up", "One-kill unlock", "A locked trait unlocks after one kill (may do nothing: untested).",
        C.one_kill_level_up == true, "off", "on")
    Rows[#Rows + 1] = Bool("random_lockdowns", "Lockdowns",
        "Forced only: the lockdowns that come every time close the doors, a room whose lock comes from its enemy draw stays open.",
        C.random_lockdowns == false, "every lockdown", "forced only")
    local Disabled, Editable = Members(C.disabled_altfires)
    for _, T in ipairs(Core.ALTFIRES) do
        local Name = TraitName(nil, T)
        local Row = Bool("altfire:" .. T, Name, "Never rolls on any weapon; a weapon's own alt-fire pick wins.",
            Holds(Disabled, nil, T) ~= nil, "allowed", "never")
        Row.section, Row.type, Row.editable = "Alt-fires", T, Editable
        Rows[#Rows + 1] = Row
    end
    if Core.CONSUMABLES and Core.DISGORGERS then
        local Left = Members(C.disabled_consumables)
        for _, R in ipairs(Core.DISGORGERS) do
            local Name = Core.ConsumableName(R)
            local Banned = false
            for _, N in ipairs(Left) do
                local Found = Core.FindConsumable(N)
                if Found and Found.row == R then Banned = true end
            end
            local Row = Bool("consumable:" .. R, Name, "Replaced by an allowed Disgorger; they come only in the Tower. One has to stay.",
                Banned, "allowed", "never")
            Row.section, Row.consumable = "Disgorgers", R
            Rows[#Rows + 1] = Row
        end
    end
    local Weapons, Selected = {}, 1
    for i, W in ipairs(Core.WEAPONS) do
        Weapons[i] = ShortWeapon(W.row)
        if W.row == Ctx.weapon then Selected = i end
    end
    local Row = Core.WEAPONS[Selected].row
    Rows[#Rows + 1] = { id = "weapon", section = "Weapons", label = "Weapon",
        help = "The weapon the rows below are for: Modified Sidearm SD-M8, Spitmaw Blaster, Rotgland Lobber, Tachyomatic Carbine, Hollowseeker, Pyroshell Caster, Electropylon Driver, Thermogenic Launcher, Coilspine Shredder or Dreadbound.",
        values = Weapons, index = Selected, rows = Core.WEAPONS }
    local R = C.weapons and C.weapons[Row] or {}
    for _, Pool in ipairs(POOL_KEYS) do
        local P = PoolRow(Row, Pool, R[Pool])
        P.section, P.weapon = "Weapons", Row
        Rows[#Rows + 1] = P
    end
    local S = type(C.seeds) == "table" and C.seeds or nil
    local Layouts = Bool("seeds_enabled", "Fixed layouts", "Off: the seeds below stay in the set, and the game makes every layout of the six biomes (the Tower's: Tower layouts, below).",
        S ~= nil and S.enabled ~= false, "off", "on")
    Layouts.section = "Layouts"
    Rows[#Rows + 1] = Layouts
    for _, B in ipairs(Seeds.BIOMES) do
        local V = S and S[B.name] or nil
        local Values, Choices = { GAME }, { false }
        local Pick = UI.PICKS[B.name]
        if Pick then Values[#Values + 1], Choices[#Choices + 1] = tostring(Pick), Pick end
        local Kept = type(Ctx.kept) == "table" and Ctx.kept[B.name] or nil
        local Index = 1
        if V ~= nil then
            if V == Pick or (type(V) == "table" and IsList(V) and #V == 1 and V[1] == Pick) then Index = 2
            else Kept = V end
        end
        if Kept ~= nil and Kept ~= Pick then
            Values[#Values + 1], Choices[#Choices + 1] = Short(SeedText(Kept)), Kept
            if V ~= nil and Index == 1 then Index = #Values end
        end
        Rows[#Rows + 1] = { id = "seed:" .. B.name, section = "Layouts", label = B.name,
            help = "This biome's layout: the game's own; " .. (Pick and (tostring(Pick) .. ", SpeedrunKit 0.2.0's pick (the shortest route in its story state); ") or "")
                .. "or the seed or list of seeds the set had (\"103 seeds\": one is drawn at each read of the rules).",
            values = Values, index = Index, choices = Choices, biome = B.name }
    end
    Rows[#Rows + 1] = { id = "seeds_others", section = "Layouts", label = "Other story states",
        help = "The story states no seed above belongs to: the layout table's default for each, or random.",
        values = { "default", "random" }, index = (S and S.others == "random") and 2 or 1 }
    -- Room versions (0.10.0): one row for each room srk_seeds knows, the game's own draw or one version by letter.
    local RoomSet = type(C.rooms) == "table" and C.rooms or nil
    for _, Room in ipairs(Seeds.ROOMS) do
        local V = nil
        for K, X in pairs(RoomSet or {}) do
            if Seeds.FindRoom(K) == Room then V = X end
        end
        local One = type(V) == "table" and #V == 1 and V[1] or V
        local Values, Index = { GAME }, 1
        for i, L in ipairs(Room.versions) do
            Values[i + 1] = L
            if type(One) == "string" and One:upper() == L then Index = i + 1 end
        end
        if V ~= nil and V ~= false and Index == 1 then
            Values[#Values + 1] = Short("custom: " .. Describe(V))
            Index = #Values
        end
        Rows[#Rows + 1] = { id = "room:" .. Room.room, section = "Layouts", label = Room.name,
            help = "Its version, steered as the room first loads: the game's own draw, or one by its letter, as the layout viewer names them. Not after a daily challenge.",
            values = Values, index = Index, room = Room.room, letters = #Room.versions }
    end
    local T = C.tower
    local Part = type(T) == "table" and T or nil
    Rows[#Rows + 1] = { id = "tower", section = "Tower of Sisyphus", label = "Tower part",
        help = "None: the Tower is left to the game. On: while the game is offline, the set's picks apply in the Tower and its door hands out the start weapon. Off: the part stays in the set, unused.",
        values = { "none", "on", "off" },
        index = Part == nil and 1 or (Part.enabled == false and 3 or 2) }
    -- Without a Tower part its two rows stay, with one value, so the page keeps the same rows.
    local Only = Bool("tower_only", "Tower only", "Yes: the main game is left to the game. No: the set applies there too.",
        Part and Part.only == true, "no", "yes")
    local Starts, StartIndex, StartRows = { GAME }, 1, { false }
    for i, W in ipairs(Core.WEAPONS) do
        Starts[#Starts + 1], StartRows[#StartRows + 1] = ShortWeapon(W.row), W.row
        if Part and type(Part.start_weapon) == "string" and Part.start_weapon ~= "" then
            local Found = Core.FindWeapon(Part.start_weapon)
            if Found and Found.row == W.row then StartIndex = i + 1 end
        end
    end
    if Part and StartIndex == 1 and Part.start_weapon ~= nil and Part.start_weapon ~= "" then
        Starts[#Starts + 1] = Short("custom: " .. Describe(Part.start_weapon)) -- no entry in StartRows
        StartIndex = #Starts
    end
    local Start = { id = "tower_start", label = "Start weapon",
        help = "The gun the Tower's door hands out, at every restart inside the Tower too; the game's own: the Modified Sidearm SD-M8.",
        values = Starts, index = StartIndex, rows = StartRows }
    -- The Tower's fixed layouts (0.9.0): on, or the game's own with the seeds kept as the set has them. As
    -- srk_seeds' TowerNormalize reads it: off once an enabled key is anything but true.
    local Lists = Part and type(Part.layouts) == "table" and Part.layouts or nil
    local ListsOn = true
    for K, V in pairs(Lists or {}) do
        if type(K) == "string" and Key(K) == "enabled" and V ~= true then ListsOn = false end
    end
    local TowerLayouts = Bool("tower_layouts", "Tower layouts",
        "Fixed: each Tower section gets a seed of the set's list for its phase. The game's own: the seeds stay in the set, and the game makes every Tower layout.",
        ListsOn, "the game's own", "fixed")
    if not Part then
        Only.values, Only.index = { "(no Tower part)" }, 1
        Start.values, Start.index = { "(no Tower part)" }, 1
    end
    if not Lists then TowerLayouts.values, TowerLayouts.index = { "(no Tower layouts)" }, 1 end
    Only.section, Start.section, TowerLayouts.section = "Tower of Sisyphus", "Tower of Sisyphus", "Tower of Sisyphus"
    Rows[#Rows + 1] = Only
    Rows[#Rows + 1] = Start
    Rows[#Rows + 1] = TowerLayouts
    return Section(Rows, "Rules of ui")
end

-- Every row of the page, in order.
function UI.Rows(Ctx)
    local Rows = {}
    for _, Part in ipairs({ LiveRows(Ctx), OverlayRows(Ctx), RuleRows(Ctx) }) do
        for _, R in ipairs(Part) do Rows[#Rows + 1] = R end
    end
    return Rows
end

local function RowOf(Rows, Id)
    for _, R in ipairs(Rows) do
        if R.id == Id then return R end
    end
    return nil
end

local function SetIn(C, Name, Value)
    if Value == nil or Value == TOP_DEFAULTS[Name] then C[Name] = nil else C[Name] = Value end
end

-- A list of names with Name added (at the end) or every name that means Type taken out.
local function Toggle(List, Row, Type, Name, On)
    local Names = Members(List)
    local Out = {}
    for _, N in ipairs(Names) do
        if not Means(Row, Type, N) then Out[#Out + 1] = N end
    end
    if On then Out[#Out + 1] = Name end
    return #Out > 0 and Out or nil
end

-- What a row's new index asks for (see above), from the rows as they were built from Ctx.
function UI.Choose(Ctx, Id, Index)
    local Rows = UI.Rows(Ctx)
    local R = RowOf(Rows, Id)
    if not R or type(Index) ~= "number" or Index < 1 or Index > #R.values or Index == R.index then return nil end
    if Id == "set" then return { kind = "use", set = R.values[Index] } end
    if Id == "status" or Id == "print" then return nil end
    if Id == "template" then
        local Name = R.names[Index]
        if Name == nil then return nil end -- the "changed" value: what ui is now
        return { kind = "template", set = Name }
    end
    if Id == "off" then return { kind = "off", off = Index == 2 } end
    if Id == "lock" then return { kind = "lock", word = ({ "off", "forced", "all" })[Index] } end
    if Id == "practice" then return { kind = "practice", level = Index > 1 and (Index - 2) or nil } end
    if Id == "mode" then return { kind = "mode", mode = Overlay.MODES[Index] } end
    if R.setting then return { kind = "overlay", key = R.setting, value = R.list[Index] } end
    if Id == "weapon" then return { kind = "weapon", row = R.rows[Index].row } end
    local C = Copy(type(Ctx.rules) == "table" and Ctx.rules or {})
    if Id == "disable_locked_traits" or Id == "one_kill_level_up" then
        SetIn(C, Id, Index == 2)
    elseif Id == "trait_level" then
        SetIn(C, Id, R.levels[Index])
    elseif Id == "random_lockdowns" then
        SetIn(C, Id, Index ~= 2)
    elseif R.type then -- an alt-fire row
        if not R.editable then return nil end
        C.disabled_altfires = Toggle(C.disabled_altfires, nil, R.type, R.label, Index == 2)
        if C.disabled_altfires then C.disabled_altfires = SortNames(C.disabled_altfires, nil, Core.ALTFIRES) end
    elseif R.consumable then
        local Out = {}
        for _, N in ipairs((Members(C.disabled_consumables))) do
            local Found = Core.FindConsumable(N)
            if not (Found and Found.row == R.consumable) then Out[#Out + 1] = N end
        end
        if Index == 2 then Out[#Out + 1] = R.label end
        C.disabled_consumables = #Out > 0 and ConsumableOrder(Out) or nil
    elseif R.pool then
        local Custom = Index == #R.values and R.values[Index]:find("^custom: ") ~= nil
        if Custom then return nil end
        C.weapons = C.weapons or {}
        local W = C.weapons[R.weapon] or {}
        W[R.pool] = Index > 1 and R.values[Index] or nil
        if R.pool == "never" and W.never then W.never = { W.never } end
        C.weapons[R.weapon] = next(W) ~= nil and W or nil
        if next(C.weapons) == nil then C.weapons = nil end
    elseif Id == "seeds_enabled" then
        if Index == 2 then
            C.seeds = C.seeds or {}
            C.seeds.enabled = nil
        elseif C.seeds then
            C.seeds.enabled = false
        else
            return nil
        end
    elseif R.biome then
        local V = R.choices[Index]
        C.seeds = C.seeds or {}
        if V == false then C.seeds[R.biome] = nil else C.seeds[R.biome] = Copy(V) end
    elseif Id == "seeds_others" then
        C.seeds = C.seeds or {}
        C.seeds.others = Index == 2 and "random" or nil
    elseif R.room then
        if Index > R.letters + 1 then return nil end -- the custom value: what the set has now
        local Rooms = type(C.rooms) == "table" and C.rooms or {}
        for K in pairs(Rooms) do
            local Known = Seeds.FindRoom(K)
            if Known and Known.room == R.room then Rooms[K] = nil end
        end
        if Index > 1 then Rooms[R.room] = R.values[Index] end
        C.rooms = next(Rooms) ~= nil and Rooms or nil
    elseif Id == "tower" then
        if Index == 1 then
            C.tower = nil
        else
            C.tower = C.tower or {}
            if Index == 3 then C.tower.enabled = false else C.tower.enabled = nil end
        end
    elseif Id == "tower_only" then
        if not C.tower then return nil end
        C.tower.only = Index == 2 or nil
    elseif Id == "tower_start" then
        if not C.tower then return nil end
        local Row = R.rows[Index]
        if Row == nil then return nil end -- the custom value: what the set has now
        C.tower.start_weapon = Row and Core.WeaponName(Row) or nil
    elseif Id == "tower_layouts" then
        local Lists = type(C.tower) == "table" and C.tower.layouts or nil
        if type(Lists) ~= "table" then return nil end
        for K in pairs(Lists) do
            if type(K) == "string" and Key(K) == "enabled" then Lists[K] = nil end
        end
        if Index == 1 then Lists.enabled = false end
    else
        return nil
    end
    return { kind = "rules", rules = (UI.Canonical(C)) }
end

-- The values a seed row keeps for the session: what the rules give each biome now, unless it is the pick.
function UI.Kept(Rules, Kept)
    local Out = type(Kept) == "table" and Kept or {}
    local S = type(Rules) == "table" and type(Rules.seeds) == "table" and Rules.seeds or {}
    for _, B in ipairs(Seeds.BIOMES) do
        local V = S[B.name]
        if V ~= nil and V ~= UI.PICKS[B.name] then Out[B.name] = Copy(V) end
    end
    return Out
end

return UI
