-- Every console variable the game lists, as rows in EasyFind's search: found
-- by its name's words and the game's own help text, changed on its row.
local _, ns = ...
local API = EasyFind and EasyFind.API
if not (API and API.VERSION == 1) then return end

local L = ns.L
local KEY = "cvars"
local ICON = "Interface\\AddOns\\EasyFind_CVarBrowser\\cvars"
local OWN_FOLDER = "easyfind_cvarbrowser"

local sformat, slower, supper, sfind = string.format, string.lower, string.upper, string.find
local GetAllCommands = ConsoleGetAllCommands or (C_Console and C_Console.GetAllCommands)
local GetCVarInfo = C_CVar and C_CVar.GetCVarInfo
local SetCVar = C_CVar and C_CVar.SetCVar or SetCVar
local InCombatLockdown = InCombatLockdown
if not (GetAllCommands and GetCVarInfo and SetCVar) then return end

local CVAR = Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
local CATEGORY = Enum and Enum.ConsoleCategory or {}
-- The game's own tools: debugging and game masters'.
local HIDDEN_CATEGORY = { [CATEGORY.Debug or 0] = true, [CATEGORY.Gm or 8] = true }
-- Words a player types for a category, beside the variable's own.
local CATEGORY_WORDS = {
    [CATEGORY.Graphics or 1] = "graphics", [CATEGORY.Combat or 3] = "combat",
    [CATEGORY.Net or 6] = "network", [CATEGORY.Sound or 7] = "sound",
}
-- Read by the unit frames, whose numbers are hidden from addons on clients
-- with secret values: set from addon code, their text redraw is refused
-- (EasyFind's Status Text row, 2026-11-17). The game's Settings sets them.
local UNIT_TEXT = { statustext = true, statustextdisplay = true }
local SECRET_VALUES = canaccessvalue ~= nil
-- Switches and value buttons on the rows: EasyFind with API MINOR 16.
local CONTROLS = (API.MINOR or 0) >= 16

local db
local rows, byName = nil, {}
local pending = {}      -- who changed what before the saved data loaded
local writing = false   -- our own write: the player's, never another addon's
local quiet = false     -- a reset of many: one repaint after, not one each
local undo = {}         -- lowered cvar -> its value before a reset, this session

-- ==== values ===================================================================

-- "nameplateMaxDistance" -> "Nameplate Max Distance".
function ns.Words(cvar)
    -- A lone letter keeps its number ("_v2" -> "V2").
    local s = cvar:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"):gsub("(%u)(%u%l)", "%1 %2"):gsub("(%a%a)(%d)", "%1 %2")
    return (s:gsub("(%a)(%w*)", function(first, rest) return supper(first) .. rest end))
end

-- A float as the game keeps it ("1.000000") read as a person writes it.
function ns.Shown(value)
    if type(value) ~= "string" then return "" end
    if value:find("^%-?%d+%.%d+$") then
        value = value:gsub("0+$", ""):gsub("%.$", "")
    end
    return value
end

function ns.Same(a, b)
    local x, y = tonumber(a), tonumber(b)
    if x and y then return x == y end
    return a == b
end

-- Off its default; one the game gives no default never is.
function ns.IsChanged(value, default)
    return value ~= nil and default ~= nil and not ns.Same(value, default)
end

-- value, default, and why it cannot be changed here (nil when it can).
local function Info(cvar)
    local ok, value, default, _, _, locked, secure, readOnly = pcall(GetCVarInfo, cvar)
    if not ok or value == nil then return nil end
    local blocked = (readOnly or locked) and "readonly" or secure and "secure"
        or (SECRET_VALUES and UNIT_TEXT[slower(cvar)]) and "unittext" or nil
    return value, default, blocked
end

local function IsSwitch(value, default)
    return (value == "0" or value == "1") and (default == "0" or default == "1")
end

-- Under the name: the variable, and its value where no control on the row
-- shows it already; the default once it is off it.
function ns.Subtext(cvar, value, default, shownOnRow)
    local changed = ns.IsChanged(value, default)
    if shownOnRow then
        return changed and sformat(L["SUBTEXT_DEFAULT"], cvar, ns.Shown(default)) or cvar
    end
    if changed then return sformat(L["SUBTEXT_CHANGED"], cvar, ns.Shown(value), ns.Shown(default)) end
    return sformat(L["SUBTEXT"], cvar, ns.Shown(value))
end

-- ==== who changed it ===========================================================

-- The first file outside the game's CVar helpers and this addon: an addon's
-- folder, or the game's own.
function ns.Blame(trace)
    for path in trace:gmatch("Interface[/\\]([^:\"%]]+)") do
        local low = slower(path)
        if not sfind(low, "cvarutil", 1, true) and not sfind(low, OWN_FOLDER, 1, true) then
            local folder = low:match("^addons[/\\]([^/\\]+)")
            if folder and not folder:find("^blizzard_") then return path:match("^[Aa]dd[Oo]ns[/\\]([^/\\]+)") end
            if folder == "blizzard_settings" or folder == "blizzard_settings_shared" then return "!settings" end
            return "!game"
        end
    end
    return nil
end

local function Record(cvar, by)
    if not by then return end
    local entry = { by = by, at = time() }
    if db then db.changedBy[slower(cvar)] = entry else pending[slower(cvar)] = entry end
end

local function Refresh(cvar)
    local row = byName[slower(cvar)]
    if not row then return end
    local value, default = Info(row.cvar)
    if value == nil then return end
    row.searchCommandDesc = ns.Subtext(row.cvar, value, default, row.control ~= nil)
    if not quiet and API.RefreshRowDecorations then API.RefreshRowDecorations() end
end

local function Heard(cvar, viaConsole)
    if type(cvar) ~= "string" or writing then return end
    local trace = debugstack and debugstack(2) or ""
    if SECRET_VALUES and not canaccessvalue(trace) then trace = "" end
    local by = ns.Blame(trace)
    if viaConsole and (by == nil or by == "!game") then by = "!console" end
    Record(cvar, by)
    Refresh(cvar)
end

hooksecurefunc("SetCVar", function(cvar) Heard(cvar) end)
if C_CVar and C_CVar.SetCVar then hooksecurefunc(C_CVar, "SetCVar", function(cvar) Heard(cvar) end) end
if ConsoleExec then
    hooksecurefunc("ConsoleExec", function(line)
        if type(line) ~= "string" then return end
        local first, second = line:match("^%s*(%S+)%s+(%S+)")
        if first and slower(first) == "set" then Heard(second, true) else Heard(first, true) end
    end)
end

-- ==== changing it ==============================================================

local function Write(cvar, value)
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1)
        return false
    end
    writing = true
    local ok = pcall(SetCVar, cvar, value)
    writing = false
    if ok then Record(cvar, "!you") end
    Refresh(cvar)
    return ok
end
ns.Write = Write

local function EditValue(row)
    local value, default, blocked = Info(row.cvar)
    if value == nil or blocked then return end
    API.ShowDialog({
        text = default and sformat(L["EDIT_PROMPT"], row.cvar, ns.Shown(default))
            or sformat(L["EDIT_PROMPT_NO_DEFAULT"], row.cvar),
        hasEditBox = true, editBoxDefault = ns.Shown(value),
        onAccept = function(typed) Write(row.cvar, typed or "") end,
    })
end

local function ShowLine(row)
    local value = Info(row.cvar)
    API.ShowDialog({ text = L["COPY_PROMPT"], hasEditBox = true, single = true,
                     editBoxDefault = sformat("/console %s %s", row.cvar, ns.Shown(value)) })
end

-- ==== back to the default =====================================================

-- The display device's variables (graphics API, window, monitor,
-- resolution): a wrong value can leave the game's window unusable.
local function DrawsTheWindow(cvar) return slower(cvar):find("^gx") ~= nil end

local function ResetRow(row)
    local value, default, blocked = Info(row.cvar)
    if blocked or not ns.IsChanged(value, default) then return end
    local function Go()
        if Write(row.cvar, default) then undo[slower(row.cvar)] = value end
    end
    if not DrawsTheWindow(row.cvar) then return Go() end
    API.ShowDialog({ text = sformat(L["RESET_GX_PROMPT"], row.cvar, ns.Shown(default)),
                     acceptText = sformat(L["RESET"], ns.Shown(default)), onAccept = Go })
end

-- Every variable addons may change that is off its default: { row, value, default }.
local function OffDefault(list)
    local out = {}
    for i = 1, #list do
        local row = list[i]
        if row.cvar then
            local value, default, blocked = Info(row.cvar)
            if not blocked and ns.IsChanged(value, default) then
                out[#out + 1] = { row, value, default }
            end
        end
    end
    return out
end

local function NotInFight()
    if not InCombatLockdown() then return true end
    UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1)
    return false
end

local function ResetAll(list)
    if not NotInFight() then return end
    local count = #OffDefault(list)
    if count == 0 then
        API.ShowDialog({ text = L["RESET_ALL_NONE"], single = true })
        return
    end
    API.ShowDialog({
        text = L["RESET_ALL_PROMPT"], acceptText = sformat(L["RESET_ALL_BUTTON"], count),
        onAccept = function()
            if not NotInFight() then return end
            quiet = true
            for _, item in ipairs(OffDefault(list)) do
                local row, value, default = item[1], item[2], item[3]
                if Write(row.cvar, default) then undo[slower(row.cvar)] = value end
            end
            quiet = false
            if API.RefreshRowDecorations then API.RefreshRowDecorations() end
        end,
    })
end
ns.ResetAll = ResetAll

-- ==== rows =====================================================================

-- A switch for 0 or 1; else a box to type in, with arrows stepping a
-- whole number by 1 (the game keeps no range for these, so no slider).
local function Control(row, value, default, blocked)
    if blocked or not CONTROLS then return nil end
    if IsSwitch(value, default) then
        return { kind = "check",
                 get = function() return (Info(row.cvar)) == "1" end,
                 set = function(on) Write(row.cvar, on and "1" or "0") end }
    end
    local whole = value:find("^%-?%d+$") and (default == nil or default:find("^%-?%d+$"))
    return { kind = "input", step = whole and 1 or nil,
             get = function() return ns.Shown((Info(row.cvar))) end,
             set = function(text) Write(row.cvar, text or "") end }
end

local RESET_WORDS = { "reset cvars", "reset all cvars", "cvar defaults", "default cvars" }

local function Build()
    -- First: the Changed page lists it over the CVars off their default.
    local resetWords = { slower(L["RESET_ALL"]) }
    for i = 1, #RESET_WORDS do resetWords[#resetWords + 1] = RESET_WORDS[i] end
    local out = { { name = L["RESET_ALL"], nameLower = slower(L["RESET_ALL"]), resetAll = true,
                    keywords = resetWords, keywordsLower = resetWords } }
    byName = {}
    local list = GetAllCommands() or {}
    for i = 1, #list do
        if API.SliceCheckpoint then API.SliceCheckpoint() end
        local info = list[i]
        local cvar = info and info.command
        if type(cvar) == "string" and info.commandType == CVAR and not HIDDEN_CATEGORY[info.category]
           and not byName[slower(cvar)] then
            local value, default, blocked = Info(cvar)
            -- Binary values are the game's own bookkeeping (tracking, filters).
            if value and not value:find("[%z\1-\8\11\12\14-\31]") then
                local help = type(info.help) == "string" and info.help or ""
                local name = ns.Words(cvar)
                local row = { name = name, nameLower = slower(name), cvar = cvar, help = help }
                -- Beside EasyFind's row for the game's setting of it, this
                -- one drops (its cvar, API MINOR 16).
                local words = { slower(cvar) }
                if help ~= "" then words[#words + 1] = slower(help) end
                words[#words + 1] = CATEGORY_WORDS[info.category]
                row.keywords, row.keywordsLower = words, words
                row.control = Control(row, value, default, blocked)
                row.searchCommandDesc = ns.Subtext(cvar, value, default, row.control ~= nil)
                out[#out + 1] = row
                byName[slower(cvar)] = row
            end
        end
    end
    rows = out
    return out
end

local function Changed(row)
    local value, default = Info(row.cvar)
    return ns.IsChanged(value, default)
end

-- @cvar is a search kept to CVar rows: with nothing typed it lists none.
local function Browse() return false end

-- @cvar changed (or @cvar @changed): the CVars off their default, the
-- reset-all row over them.
local CHANGED_WORDS = { "changed", "modified", "custom", "nondefault" }
local changedPages
local function Pages()
    if changedPages then return changedPages end
    local words = { slower(L["PAGE_CHANGED"]) }
    for i = 1, #CHANGED_WORDS do words[#words + 1] = CHANGED_WORDS[i] end
    changedPages = { { title = L["PAGE_CHANGED"], words = words, rows = function()
        local list = rows or Build()
        local out = {}
        for i = 1, #list do
            local row = list[i]
            if row.resetAll or Changed(row) then out[#out + 1] = row end
        end
        return out
    end } }
    return changedPages
end
ns.Pages = Pages

local function ByLine(entry)
    if not entry then return nil end
    local by = entry.by
    local who = by == "!you" and L["BY_YOU"] or by == "!settings" and L["BY_SETTINGS"]
        or by == "!console" and L["BY_CONSOLE"] or by == "!game" and L["BY_GAME"] or by
    return sformat(L["CHANGED_BY"], who)
end

local function Tooltip(row, tooltip)
    if row.resetAll then return false end
    local value, default, blocked = Info(row.cvar)
    if value == nil then return false end
    tooltip:SetText(row.cvar, 1, 1, 1)
    if row.help ~= "" then tooltip:AddLine(row.help, 1, 0.82, 0, true) end
    tooltip:AddLine(" ")
    tooltip:AddDoubleLine(L["VALUE"], ns.Shown(value), 0.7, 0.7, 0.7, 1, 1, 1)
    if default ~= nil then tooltip:AddDoubleLine(L["DEFAULT"], ns.Shown(default), 0.7, 0.7, 0.7, 1, 1, 1) end
    local by = ByLine(db and db.changedBy[slower(row.cvar)] or pending[slower(row.cvar)])
    if by then tooltip:AddLine(by, 0.7, 0.7, 0.7, true) end
    if blocked then
        tooltip:AddLine(" ")
        tooltip:AddLine(L[blocked == "readonly" and "TT_READONLY" or blocked == "secure" and "TT_SECURE" or "TT_UNIT_TEXT"],
            1, 0.5, 0.25, true)
    end
    return true
end

local function Menu(row)
    if row.resetAll then return nil end
    local value, default, blocked = Info(row.cvar)
    if value == nil then return nil end
    local out = {}
    if not blocked and ns.IsChanged(value, default) then
        out[#out + 1] = { kind = "action", label = sformat(L["RESET"], ns.Shown(default)),
                          onClick = function() ResetRow(row) end }
    end
    -- The value a reset replaced, while it still stands at the default.
    local was = undo[slower(row.cvar)]
    if was and not blocked and ns.Same(value, default) and not ns.Same(was, default) then
        out[#out + 1] = { kind = "action", label = sformat(L["UNDO_RESET"], ns.Shown(was)),
                          onClick = function() if Write(row.cvar, was) then undo[slower(row.cvar)] = nil end end }
    end
    out[#out + 1] = { kind = "action", label = L["COPY_LINE"], onClick = function() ShowLine(row) end }
    return out
end

local function Hint(row)
    if row.resetAll then return L["RESET_ALL_HINT"] end
    local _, _, blocked = Info(row.cvar)
    if blocked then return { click = L["HINT_COPY"] } end
    if row.control and row.control.kind == "check" then return { click = L["HINT_SWITCH"], alt = L["HINT_TYPE"] } end
    return { click = L["HINT_TYPE"] }
end

-- A click without a control: the value box, or its /console line where
-- addons cannot change it.
local function Select(row)
    if row.resetAll then return ResetAll(rows or {}) end
    local _, _, blocked = Info(row.cvar)
    if blocked then ShowLine(row) else EditValue(row) end
end

API.RegisterExtension({
    id = KEY, name = L["EXT_NAME"], description = L["EXT_DESC"], icon = ICON, scope = KEY,
    keywords = { "cvar", "cvars", "console" },
})
API.RegisterSearchProvider({
    key = KEY, label = L["LABEL"], extension = KEY, category = "CVar", icon = ICON,
    catalog = true,
    words = { "cvar", "cvars", "console" }, aliases = { "cvar", "cvars" }, lowResults = true,
    rows = function() return rows or Build() end,
    browse = Browse, pages = Pages, select = Select, tooltip = Tooltip, menu = Menu, hint = Hint,
})

-- ==== saved data and the game's own changes ===================================

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("CVAR_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name ~= "EasyFind_CVarBrowser" then return end
        EasyFindCVarBrowserDB = type(EasyFindCVarBrowserDB) == "table" and EasyFindCVarBrowserDB or {}
        db = EasyFindCVarBrowserDB
        db.changedBy = type(db.changedBy) == "table" and db.changedBy or {}
        for cvar, entry in pairs(pending) do db.changedBy[cvar] = entry end
        pending = {}
    elseif type(name) == "string" then
        Refresh(name)
    end
end)
