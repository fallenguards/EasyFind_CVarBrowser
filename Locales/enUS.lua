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
L["EDIT_PROMPT_NO_DEFAULT"] = "New value for %s"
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
L["RESET_ALL"] = "Reset every CVar to its default"
L["RESET_ALL_HINT"] = "Asks before it changes anything"
L["RESET_ALL_PROMPT"] = "Put every CVar that is not at its default back to it? This includes your graphics, sound and interface choices from the game's Settings window, and values other addons set."
L["RESET_ALL_BUTTON"] = "Reset %d CVars"
L["RESET_ALL_NONE"] = "Every CVar that addons can change is already at its default."
L["RESET_GX_PROMPT"] = "Reset %s to %s? It changes how the game draws its window, and a wrong value can leave the window unusable."
L["UNDO_RESET"] = "Undo reset (was %s)"
L["UNDO_PASTE"] = "Undo paste (was %s)"
L["COPY_ALL"] = "Copy your changed CVars"
L["COPY_ALL_HINT"] = "One line to paste on another character or computer"
L["COPY_ALL_PROMPT"] = "Copy it with Ctrl+C. On another character or computer, choose \"Paste copied CVars\" and paste it there."
L["PASTE_ALL"] = "Paste copied CVars"
L["PASTE_PROMPT"] = "Paste the line from \"Copy your changed CVars\" with Ctrl+V."
L["PASTE_READ"] = "Read it"
L["PASTE_BAD"] = "That is not a line of copied CVars."
L["PASTE_SAME"] = "Every CVar in that line already has its value here."
L["PASTE_CONFIRM"] = "Set the copied values (%d)? Right-click a CVar to undo its change."
L["PASTE_BUTTON"] = "Set CVars (%d)"
L["PAGE_CHANGED"] = "Changed"
