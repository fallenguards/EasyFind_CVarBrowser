# EasyFind: CVar Browser Extension

Find any of the game's console variables (CVars) in EasyFind's search bar and change it right on its row.

## Requirements

- EasyFind

Retail, WoW Forever, Classic Era, TBC Anniversary and Mists Classic.

## What it does

- Type a few words in the search bar, such as "camera distance" or "nameplate", and the matching variables show up beside EasyFind's other results. Each one is found by the words in its name and by the game's own description of it.
- A variable that is either on or off has a switch on its row. Any other has a box on its row: click it, type the new value and press Enter. Whole numbers also have arrows that step them by 1.
- Each row shows the variable's current value, and its default once you have changed it.
- Type @cvar before your words to search only CVars. Type @cvar changed for the ones that are not at their default.
- A row's tooltip holds the game's description, the value and the default. For a change made while the extension is on, it also says who made it: you, the game's Settings window, a /console command, or the addon that set it.
- Right-click a row to reset it to its default, or to see its /console line, ready to copy into chat or a macro. After a reset, the same menu can undo it. Variables that change how the game draws its window ask before they reset.
- The first row of @cvar changed, also found by typing reset cvars, puts every variable that is not at its default back to it. That includes your choices in the game's Settings window and values other addons set, so it asks first and names how many will change.
- "Copy your changed CVars" under it gives you one line to paste on another character or computer with "Paste copied CVars" (EasyFind 5.14.0 or later).
- Variables the game does not let addons change show their value and their /console line, with the reason on hover.
- A variable the game's Settings window already shows is listed once: where EasyFind's own row for that setting is in your results, the variable's row is left out.
- Nothing can be changed during a fight.
