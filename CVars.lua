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
local undo = {}         -- lowered cvar -> { was, now, pasted }: a reset or a paste, this session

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
        if Write(row.cvar, default) then undo[slower(row.cvar)] = { was = value, now = default } end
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

-- Many at once, one repaint after: { row, value before, value to set } each.
local function WriteMany(list, pasted)
    if not NotInFight() then return end
    quiet = true
    for _, item in ipairs(list) do
        local cvar = item[1].cvar
        if Write(cvar, item[3]) then undo[slower(cvar)] = { was = item[2], now = item[3], pasted = pasted } end
    end
    quiet = false
    if API.RefreshRowDecorations then API.RefreshRowDecorations() end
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
        onAccept = function() WriteMany(OffDefault(list)) end,
    })
end
ns.ResetAll = ResetAll

-- ==== copied to another character or computer ==================================

-- The game's own bookkeeping, a computer's hardware and an account's name
-- stay behind, whichever way the line goes.
local STAYS = { "^gx", "^hw", "^last", "^seen", "^account", "^portal", "^agent", "^engine", "^realm", "locale$",
                "version", "^sound_output", "^sound_input", "^kiosk", "^currentgamemode", "^unlocked", "tutorial" }
local function Travels(cvar)
    local low = slower(cvar)
    for i = 1, #STAYS do
        if low:find(STAYS[i]) then return false end
    end
    return true
end

local COPY_HEAD = "EFCV1 "
local function Escape(value)
    return (value:gsub("[^%w%.%-_]", function(c) return sformat("%%%02X", c:byte()) end))
end
local function Unescape(text)
    return (text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

function ns.CopyLine(list)
    local parts = {}
    for _, item in ipairs(OffDefault(list)) do
        local cvar = item[1].cvar
        if Travels(cvar) then parts[#parts + 1] = cvar .. "=" .. Escape(item[2]) end
    end
    return #parts > 0 and COPY_HEAD .. table.concat(parts, ";") or nil
end

-- The line's variables that differ here and that addons may set, as
-- { row, value here, value there }; nil for a text that is no such line.
function ns.ReadLine(text)
    local body = type(text) == "string" and text:match("^%s*" .. COPY_HEAD .. "(.-)%s*$")
    if not body then return nil end
    local out = {}
    for cvar, raw in body:gmatch("([%w_%.]+)=([^;]*)") do
        local row = byName[slower(cvar)]
        if row and Travels(cvar) then
            local value, _, blocked = Info(row.cvar)
            local there = Unescape(raw)
            if value and not blocked and not there:find("%c") and not ns.Same(value, there) then
                out[#out + 1] = { row, value, there }
            end
        end
    end
    return out
end

-- EasyFind's box for a long text (its share codes'): ShowDialog's holds 128 letters.
local function CodeBox()
    return (API.MINOR or 0) >= 20 and EasyFind._ns and EasyFind._ns.ShowPasteDialog or nil
end

local function CopyAll()
    local line = ns.CopyLine(rows or {})
    if not line then return API.ShowDialog({ text = L["RESET_ALL_NONE"], single = true }) end
    CodeBox()({ title = L["COPY_ALL"], hint = L["COPY_ALL_PROMPT"], acceptText = CLOSE, text = line })
end

local function PasteAll()
    CodeBox()({ title = L["PASTE_ALL"], hint = L["PASTE_PROMPT"], acceptText = L["PASTE_READ"], onAccept = function(text)
        local found = ns.ReadLine(text)
        if not found then return API.ShowDialog({ text = L["PASTE_BAD"], single = true }) end
        if #found == 0 then return API.ShowDialog({ text = L["PASTE_SAME"], single = true }) end
        API.ShowDialog({ text = sformat(L["PASTE_CONFIRM"], #found), acceptText = sformat(L["PASTE_BUTTON"], #found),
                         onAccept = function() WriteMany(found, true) end })
    end })
end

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

-- The rows over the Changed page: what each does, and the words finding it.
local ALL_ROWS = {
    { label = "RESET_ALL", hint = "RESET_ALL_HINT", words = RESET_WORDS, run = function() ResetAll(rows or {}) end },
    { label = "COPY_ALL", hint = "COPY_ALL_HINT", words = { "copy cvars", "export cvars", "share cvars" },
      needsBox = true, run = CopyAll },
    { label = "PASTE_ALL", hint = "RESET_ALL_HINT", words = { "paste cvars", "import cvars" },
      needsBox = true, run = PasteAll },
}

local function Build()
    -- First: the Changed page lists them over the CVars off their default.
    local out = {}
    for i = 1, #ALL_ROWS do
        local all = ALL_ROWS[i]
        if not all.needsBox or CodeBox() then
            local name = L[all.label]
            local words = { slower(name) }
            for w = 1, #all.words do words[#words + 1] = all.words[w] end
            out[#out + 1] = { name = name, nameLower = slower(name), all = all, keywords = words, keywordsLower = words }
        end
    end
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
-- rows for all of them on top.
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
            if row.all or Changed(row) then out[#out + 1] = row end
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
    if row.all then return false end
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
    if row.all then return nil end
    local value, default, blocked = Info(row.cvar)
    if value == nil then return nil end
    local out = {}
    if not blocked and ns.IsChanged(value, default) then
        out[#out + 1] = { kind = "action", label = sformat(L["RESET"], ns.Shown(default)),
                          onClick = function() ResetRow(row) end }
    end
    -- The value a reset or a paste replaced, while what it set still stands.
    local last = undo[slower(row.cvar)]
    if last and not blocked and ns.Same(value, last.now) and not ns.Same(last.was, last.now) then
        out[#out + 1] = { kind = "action", label = sformat(L[last.pasted and "UNDO_PASTE" or "UNDO_RESET"], ns.Shown(last.was)),
                          onClick = function() if Write(row.cvar, last.was) then undo[slower(row.cvar)] = nil end end }
    end
    out[#out + 1] = { kind = "action", label = L["COPY_LINE"], onClick = function() ShowLine(row) end }
    return out
end

local function Hint(row)
    if row.all then return L[row.all.hint] end
    local _, _, blocked = Info(row.cvar)
    if blocked then return { click = L["HINT_COPY"] } end
    if row.control and row.control.kind == "check" then return { click = L["HINT_SWITCH"], alt = L["HINT_TYPE"] } end
    return { click = L["HINT_TYPE"] }
end

-- A click without a control: the value box, or its /console line where
-- addons cannot change it.
local function Select(row)
    if row.all then return row.all.run() end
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
