std = "lua51"
max_line_length = false

ignore = {
    "431",  -- shadowing upvalue (self in nested callbacks is standard WoW pattern)
    "432",  -- shadowing upvalue argument
}

globals = {
    "EasyFind", "EasyFindCVarBrowserDB",
}

read_globals = {
    -- WoW API
    "C_CVar", "C_Console", "ConsoleGetAllCommands", "ConsoleExec", "SetCVar", "Enum", "Settings",
    "InCombatLockdown", "UIErrorsFrame", "ERR_NOT_IN_COMBAT", "CreateFrame", "GetLocale", "hooksecurefunc",
    "debugstack", "canaccessvalue", "time",
}

unused_args = false
self = false

-- The tests set up stand-in globals for the game and EasyFind.
files["tests"] = { std = "max", ignore = { "1" } }
files["tools/tests"] = { std = "max", ignore = { "1" } }
