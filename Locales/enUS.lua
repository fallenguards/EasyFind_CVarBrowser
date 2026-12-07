local _, ns = ...

-- Every string the player sees. Other locales override keys in files of
-- their own; a missing key falls back to this one.
local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

L["EXT_NAME"] = "CVar Browser"
L["EXT_DESC"] = "Find any of the game's console variables by its name or description and change it on its row."
L["LABEL"] = "CVars"

L["SUBTEXT"] = "%s = %s"
L["SUBTEXT_CHANGED"] = "%s = %s (default %s)"
L["SUBTEXT_DEFAULT"] = "%s (default %s)"
L["VALUE"] = "Value"
L["DEFAULT"] = "Default"
L["EDIT_PROMPT"] = "New value for %s (default %s)"
L["RESET"] = "Reset to default (%s)"
L["COPY_LINE"] = "Show its /console line"
L["COPY_PROMPT"] = "Copy it with Ctrl+C, then paste it into chat or a macro."

L["CHANGED_BY"] = "Last changed by %s"
L["BY_YOU"] = "you, in EasyFind"
L["BY_SETTINGS"] = "the game's Settings window"
L["BY_CONSOLE"] = "a /console command"
L["BY_GAME"] = "the game"

L["HINT_SWITCH"] = "Turn on or off"
L["HINT_TYPE"] = "Type a value"
L["HINT_COPY"] = "Show its /console line"

L["TT_READONLY"] = "The game does not allow changing this one."
L["TT_SECURE"] = "Addons cannot change this one. Its /console line typed in chat can."
L["TT_UNIT_TEXT"] = "Change this one in the game's Settings window. When an addon changes it, the game's unit frames show errors."
