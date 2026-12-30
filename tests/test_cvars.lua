-- CVars.lua against a stand-in game and EasyFind API: which variables become
-- rows, their names, words, controls and subtext, what a change records, and
-- who changed what. Run: lua tests/test_cvars.lua
local ROOT = (arg and arg[0] or ""):match("^(.-)tests[/\\]") or "./"

local pass, fail = 0, 0
local function check(name, fn)
    local ok, err = pcall(fn)
    if ok then pass = pass + 1 else fail = fail + 1 io.write("FAIL ", name, "\n  ", tostring(err), "\n") end
end
local function eq(a, b, what)
    if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

-- The game: its variables, a debug one, a binary one and a command.
local cvars = {
    nameplateMaxDistance = { "60", "60" },
    autoLootDefault = { "0", "0" },
    cameraDistanceMaxZoomFactor = { "2.600000", "1.900000" },
    trackedQuests = { "\1\2", "" },
    lockedThing = { "1", "1", locked = true },
    secureThing = { "0", "0", secure = true },
    statusText = { "1", "0" },
    debugDraw = { "0", "0" },
    gxMaximize = { "0", "1" },
    noDefaultThing = { "5" },
    chatStyle = { "im", "im" },
    accountName = { "", "" },
    lastCharacterIndex = { "0", "0" },
}
local commands = {
    { command = "nameplateMaxDistance", help = "Distance nameplates show at", category = 4, commandType = 0 },
    { command = "autoLootDefault", help = "Automatically loot items", category = 4, commandType = 0 },
    { command = "cameraDistanceMaxZoomFactor", help = "", category = 1, commandType = 0 },
    { command = "trackedQuests", help = "", category = 4, commandType = 0 },
    { command = "lockedThing", help = "", category = 4, commandType = 0 },
    { command = "secureThing", help = "", category = 4, commandType = 0 },
    { command = "statusText", help = "", category = 4, commandType = 0 },
    { command = "debugDraw", help = "", category = 0, commandType = 0 },
    { command = "gxMaximize", help = "", category = 1, commandType = 0 },
    { command = "noDefaultThing", help = "", category = 4, commandType = 0 },
    { command = "chatStyle", help = "", category = 4, commandType = 0 },
    { command = "accountName", help = "", category = 4, commandType = 0 },
    { command = "lastCharacterIndex", help = "", category = 4, commandType = 0 },
    { command = "reloadui", help = "", category = 4, commandType = 1 },
}
local combat, errors = false, {}
local traceNow = ""

local env = setmetatable({}, { __index = _G })
env.Enum = { ConsoleCommandType = { Cvar = 0 }, ConsoleCategory = { Debug = 0, Graphics = 1, Gm = 8, Net = 6, Sound = 7, Combat = 3 } }
env.ConsoleGetAllCommands = function() return commands end
env.C_CVar = {
    GetCVarInfo = function(name)
        local c = cvars[name]
        if not c then return nil end
        return c[1], c[2], false, false, c.locked or false, c.secure or false, false
    end,
    SetCVar = function(name, value)
        local c = cvars[name]
        if not c or c.secure then error("refused") end
        c[1] = tostring(value)
    end,
}
env.SetCVar = env.C_CVar.SetCVar
env.ConsoleExec = function() end
env.InCombatLockdown = function() return combat end
env.UIErrorsFrame = { AddMessage = function(_, text) errors[#errors + 1] = text end }
env.ERR_NOT_IN_COMBAT = "You can't do that while in combat"
env.GetLocale = function() return "enUS" end
env.canaccessvalue = function() return true end
env.debugstack = function() return traceNow end
env.time = function() return 1000 end
env.hooksecurefunc = function(a, b, c)
    if type(a) == "table" then
        local orig = a[b]
        a[b] = function(...) orig(...) c(...) end
    else
        local orig = env[a]
        env[a] = function(...) orig(...) b(...) end
    end
end
local eventFrame
env.CreateFrame = function()
    eventFrame = { RegisterEvent = function() end, SetScript = function(self, _, fn) self.fn = fn end }
    return eventFrame
end

local registered = { providers = {} }
local repaints = 0
local dialog
env.EasyFind = { API = {
    VERSION = 1, MINOR = 25,
    RegisterExtension = function(def) registered.extension = def end,
    RegisterSearchProvider = function(def) registered.providers[def.key] = def end,
    RefreshRowDecorations = function() repaints = repaints + 1 end,
    ShowDialog = function(opts) dialog = opts end,
}, _ns = { ShowPasteDialog = function(opts) dialog = opts end } }
env.CLOSE = "Close"

local ns = {}
for _, file in ipairs({ "Locales/enUS.lua", "CVars.lua" }) do
    assert(loadfile(ROOT .. file, "t", env))("EasyFind_CVarBrowser", ns)
end
eventFrame.fn(eventFrame, "ADDON_LOADED", "EasyFind_CVarBrowser")
local provider = registered.providers.cvars
local rows = provider.rows()
local byCVar = {}
local allRows = {}
for _, row in ipairs(rows) do
    if row.cvar then byCVar[row.cvar] = row else allRows[#allRows + 1] = row end
end
local resetRow, copyRow, pasteRow = allRows[1], allRows[2], allRows[3]

check("names_readAsWords", function()
    eq(ns.Words("nameplateMaxDistance"), "Nameplate Max Distance")
    eq(ns.Words("MSAAQuality"), "MSAA Quality")
    eq(ns.Words("test_cameraDynamicPitch"), "Test Camera Dynamic Pitch")
    eq(ns.Words("raidFramesDisplayAggroHighlight"), "Raid Frames Display Aggro Highlight")
    eq(ns.Words("floatingCombatTextCombatDamageDirectionalOffset_v2"),
        "Floating Combat Text Combat Damage Directional Offset V2", "a lone letter keeps its number")
    eq(ns.Words("graphicsQuality2"), "Graphics Quality 2")
end)

check("values_readAsAPersonWritesThem", function()
    eq(ns.Shown("2.600000"), "2.6")
    eq(ns.Shown("1.000000"), "1")
    eq(ns.Shown("60"), "60")
    eq(ns.Same("1.000000", "1"), true)
    eq(ns.Same("abc", "abd"), false)
end)

check("rows_areTheGamesVariables_withoutItsOwnTools", function()
    eq(byCVar.debugDraw, nil, "debug category left out")
    eq(byCVar.reloadui, nil, "a command is no variable")
    eq(byCVar.trackedQuests, nil, "binary bookkeeping left out")
    eq(byCVar.nameplateMaxDistance.name, "Nameplate Max Distance")
end)

check("aRow_answersToItsNameHelpAndCategory", function()
    local words = byCVar.cameraDistanceMaxZoomFactor.keywordsLower
    eq(words[1], "cameradistancemaxzoomfactor")
    eq(words[2], "graphics", "the category's word")
    eq(byCVar.nameplateMaxDistance.keywordsLower[2], "distance nameplates show at", "the game's help text")
end)

check("everyRow_saysWhichVariableItIs", function()
    eq(byCVar.autoLootDefault.cvar, "autoLootDefault", "EasyFind drops it beside its own Auto Loot row")
    eq(byCVar.autoLootDefault.scopedName, nil)
end)

check("controls_byValue", function()
    eq(byCVar.autoLootDefault.control.kind, "check", "0 or 1 is a switch")
    eq(byCVar.nameplateMaxDistance.control.kind, "input", "a number is typed")
    eq(byCVar.nameplateMaxDistance.control.step, 1, "a whole number steps by 1")
    eq(byCVar.cameraDistanceMaxZoomFactor.control.step, nil, "a fraction has no arrows")
    eq(byCVar.lockedThing.control, nil, "locked: none")
    eq(byCVar.secureThing.control, nil, "secure: none")
    eq(byCVar.statusText.control, nil, "the unit frames' text: the game's Settings sets it")
end)

-- One the game gives no default (2026-12-07: the index stopped on it): a box
-- to type in, never off its default, so never reset (the Changed page and
-- Reset all checks below leave it out too).
check("noDefault_aBoxToTypeIn_neverReset", function()
    local row = byCVar.noDefaultThing
    eq(row.control.kind, "input")
    eq(row.control.step, 1, "a whole number still steps")
    eq(row.searchCommandDesc, "noDefaultThing", "no default to name")
    eq(#provider.menu(row), 1, "its console line only")
    dialog = nil
    provider.select(row)
    eq(dialog.text, "New value for noDefaultThing")
    local lines = {}
    local tip = { SetText = function() end, AddLine = function() end,
                  AddDoubleLine = function(_, a) lines[#lines + 1] = a end }
    provider.tooltip(row, tip)
    eq(table.concat(lines, ","), "Value", "no Default line")
end)

check("subtext_namesTheVariable_andTheDefaultWhenChanged", function()
    eq(byCVar.nameplateMaxDistance.searchCommandDesc, "nameplateMaxDistance", "the box shows the value")
    eq(byCVar.cameraDistanceMaxZoomFactor.searchCommandDesc, "cameraDistanceMaxZoomFactor (default 1.9)")
    eq(byCVar.lockedThing.searchCommandDesc, "lockedThing = 1", "no control: the value under the name")
end)

check("theScope_isASearch_listingNothingUntilTyped", function()
    eq(provider.browse(byCVar.cameraDistanceMaxZoomFactor), false)
    eq(provider.browse(byCVar.nameplateMaxDistance), false)
    eq(provider.browse(resetRow), false)
end)

check("theChangedPage_listsTheCVarsOffTheirDefault", function()
    local page = provider.pages()[1]
    eq(page.title, "Changed")
    eq(page.words[1], "changed")
    local listed = page.rows()
    eq(listed[1], resetRow, "the reset-all row over them")
    eq(listed[2] == copyRow and listed[3] == pasteRow, true, "then copy and paste")
    local names = {}
    for i = 4, #listed do names[#names + 1] = listed[i].cvar end
    table.sort(names)
    eq(table.concat(names, ","), "cameraDistanceMaxZoomFactor,gxMaximize,statusText", "only the CVars off their default")
end)

check("aSwitch_writesAndRecordsThePlayer", function()
    local control = byCVar.autoLootDefault.control
    control.set(true)
    eq(cvars.autoLootDefault[1], "1")
    eq(control.get(), true)
    eq(EasyFindCVarBrowserDB, nil, "kept in the addon's env")
    eq(env.EasyFindCVarBrowserDB.changedBy.autolootdefault.by, "!you")
end)

check("aTypedValue_isWritten_andTheSubtextFollows", function()
    local control = byCVar.nameplateMaxDistance.control
    eq(control.get(), "60", "the box shows the value")
    control.set("41")
    eq(cvars.nameplateMaxDistance[1], "41")
    eq(byCVar.nameplateMaxDistance.searchCommandDesc, "nameplateMaxDistance (default 60)")
end)

check("inAFight_nothingIsWritten", function()
    combat = true
    byCVar.autoLootDefault.control.set(false)
    combat = false
    eq(cvars.autoLootDefault[1], "1", "unchanged")
    eq(errors[#errors], env.ERR_NOT_IN_COMBAT)
end)

check("reset_isOfferedOnlyWhenChanged_andCanBeUndone", function()
    local menu = provider.menu(byCVar.cameraDistanceMaxZoomFactor)
    eq(menu[1].label, "Reset to default (1.9)")
    dialog = nil
    menu[1].onClick()
    eq(dialog, nil, "one variable: no box")
    eq(cvars.cameraDistanceMaxZoomFactor[1], "1.900000")
    menu = provider.menu(byCVar.cameraDistanceMaxZoomFactor)
    eq(menu[1].label, "Undo reset (was 2.6)", "the value it replaced")
    menu[1].onClick()
    eq(cvars.cameraDistanceMaxZoomFactor[1], "2.600000", "set back")
    eq(provider.menu(byCVar.cameraDistanceMaxZoomFactor)[1].label, "Reset to default (1.9)")
end)

check("theWindowsVariables_askBeforeAReset", function()
    dialog = nil
    provider.menu(byCVar.gxMaximize)[1].onClick()
    eq(cvars.gxMaximize[1], "0", "nothing yet")
    eq(dialog.acceptText, "Reset to default (1)")
    dialog.onAccept()
    eq(cvars.gxMaximize[1], "1")
end)

check("theResetAllRow_leadsTheChangedPage", function()
    eq(rows[1], resetRow, "first")
    eq(provider.tooltip(resetRow, {}), false)
    eq(provider.menu(resetRow), nil)
    eq(provider.hint(resetRow), "Asks before it changes anything")
    eq(resetRow.keywordsLower[2], "reset cvars", "typing reset cvars finds it")
end)

check("resetAll_asksWithTheCount_thenPutsEveryChangeableOneBack", function()
    dialog = nil
    provider.select(resetRow)
    -- Off default and changeable: cameraDistanceMaxZoomFactor, autoLootDefault, nameplateMaxDistance.
    -- statusText is the game's Settings', secureThing the game's own.
    eq(dialog.acceptText, "Reset 3 CVars")
    eq(cvars.autoLootDefault[1], "1", "nothing before the button")
    dialog.onAccept()
    eq(cvars.cameraDistanceMaxZoomFactor[1], "1.900000")
    eq(cvars.autoLootDefault[1], "0")
    eq(cvars.nameplateMaxDistance[1], "60")
    eq(cvars.statusText[1], "1", "left to the game's Settings")
    eq(provider.menu(byCVar.nameplateMaxDistance)[1].label, "Undo reset (was 41)", "each one can be undone")
    dialog = nil
    provider.select(resetRow)
    eq(dialog.single, true, "nothing left: it says so")
end)

-- Copied here, pasted on another character: what differs is set after a
-- question with the count, each one undone from its row.
check("changedCVars_goToAnotherCharacterAsOneLine", function()
    cvars.nameplateMaxDistance[1], cvars.chatStyle[1] = "41", "a b;c"
    cvars.accountName[1], cvars.lastCharacterIndex[1], cvars.gxMaximize[1] = "me", "7", "0"
    provider.select(copyRow)
    local line = dialog.text
    eq(line, "EFCV1 nameplateMaxDistance=41;chatStyle=a%20b%3Bc", "no account, bookkeeping or window, nothing locked")
    cvars.nameplateMaxDistance[1], cvars.chatStyle[1] = "60", "im"
    provider.select(pasteRow)
    dialog.onAccept(line)
    eq(dialog.acceptText, "Set CVars (2)", "asks first")
    eq(cvars.nameplateMaxDistance[1], "60", "nothing before the button")
    dialog.onAccept()
    eq(cvars.nameplateMaxDistance[1], "41")
    eq(cvars.chatStyle[1], "a b;c", "a value keeps its spaces and signs")
    local menu = provider.menu(byCVar.nameplateMaxDistance)
    local undoRow
    for _, entry in ipairs(menu) do if entry.label == "Undo paste (was 60)" then undoRow = entry end end
    undoRow.onClick()
    eq(cvars.nameplateMaxDistance[1], "60")
    cvars.chatStyle[1] = "im"
end)

check("aPastedLine_setsOnlyWhatTravels", function()
    local function Paste(text)
        provider.select(pasteRow)
        dialog.onAccept(text)
        return dialog
    end
    eq(Paste("hello").text, "That is not a line of copied CVars.")
    eq(Paste("EFCV1 nameplateMaxDistance=60").text, "Every CVar in that line already has its value here.")
    eq(#ns.ReadLine("EFCV1 gxMaximize=1;secureThing=1;lockedThing=0;accountName=x;unknownThing=1;statusText=0"), 0,
        "window, locked, secure, account and unknown ones are passed over")
    combat = true
    Paste("EFCV1 nameplateMaxDistance=20").onAccept()
    combat = false
    eq(cvars.nameplateMaxDistance[1], "60", "nothing in a fight")
    cvars.gxMaximize[1], cvars.accountName[1], cvars.lastCharacterIndex[1] = "1", "", "0"
end)

check("anotherAddonsChange_isBlamedOnItsFolder", function()
    traceNow = '[string "@Interface/AddOns/Blizzard_SharedXMLBase/CvarUtil.lua"]:13: in function\n'
        .. '[string "@Interface/AddOns/SomePlates/Core.lua"]:88: in main chunk'
    env.SetCVar("nameplateMaxDistance", "50")
    eq(env.EasyFindCVarBrowserDB.changedBy.nameplatemaxdistance.by, "SomePlates")
    eq(byCVar.nameplateMaxDistance.control.get(), "50", "the row follows")
end)

check("theGamesSettingsAndConsole_areNamed", function()
    eq(ns.Blame('[string "@Interface/AddOns/Blizzard_Settings_Shared/Panel.lua"]:1: in function'), "!settings")
    eq(ns.Blame('[string "@Interface/AddOns/Blizzard_UnitFrame/Frame.lua"]:1: in function'), "!game")
    traceNow = '[string "@Interface/AddOns/Blizzard_ChatFrameBase/SlashCommands.lua"]:5: in function'
    env.ConsoleExec("nameplateMaxDistance 45")
    eq(env.EasyFindCVarBrowserDB.changedBy.nameplatemaxdistance.by, "!console")
end)

check("theTooltip_saysWhoChangedIt", function()
    local lines = {}
    local tip = { SetText = function(_, t) lines[#lines + 1] = t end, AddLine = function(_, t) lines[#lines + 1] = t end,
                  AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " " .. b end }
    eq(provider.tooltip(byCVar.nameplateMaxDistance, tip), true)
    eq(lines[1], "nameplateMaxDistance")
    eq(lines[#lines], "Last changed by a /console command")
end)

check("aLockedRow_showsItsConsoleLine", function()
    provider.select(byCVar.secureThing)
    eq(dialog.editBoxDefault, "/console secureThing 0")
    eq(provider.hint(byCVar.secureThing).click, "Show its /console line")
end)

io.write(string.format("%d passed, %d failed\n", pass, fail))
os.exit(fail == 0 and 0 or 1)
