# Changelog

All notable changes to EasyFind: CVar Browser Extension are documented in this file.

---

## [0.2.0] - 2026-12-31

### Added
- **Copy your CVars**: type @cvar changed and click "Copy your changed CVars" for one line holding every CVar that is not at its default. On another character or computer, click "Paste copied CVars" and paste it there. It asks before it sets anything, and CVars that belong to one computer or account are left out. Needs EasyFind 5.14.0 or later
- **Undo paste**: right-click a CVar you pasted to put its old value back

---

## [0.1.1] - 2026-12-09

### Changed
- **Ranking**: CVar rows rank below a closer name in EasyFind 5.12.0 unless you typed theirs

---

## [0.1.0] - 2026-12-08

### Added
- **Every console variable (CVar) in EasyFind's search**: type a few words, such as "camera distance" or "nameplate", and the matching variables show up beside EasyFind's other results, found by their names and by the game's own description of them
- **Change it on its row**: a switch for a variable that is on or off, a box for any other (type the value, press Enter; whole numbers also step with the arrows)
- **@cvar** keeps a search to CVar rows; **@cvar changed** lists the ones not at their default
- **Hover** a row for the game's description, the value, the default, and who last changed it: you, the game's Settings window, a /console command or another addon
- **Right-click** a row to reset it to its default (and undo that reset) or to copy its /console line; variables that change how the game draws its window ask before they reset
- **Reset every CVar**: the first row of @cvar changed, also found by typing reset cvars, puts every variable back to its default after asking, and names how many will change
- Variables the game does not let addons change show their value and their /console line; nothing changes during a fight
