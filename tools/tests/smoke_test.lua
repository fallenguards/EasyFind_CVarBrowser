-- Loads the addon's toc files against a stubbed game and a recording EasyFind.API, then checks what it
-- registered. Usage: lua smoke_test.lua <addon dir> <toc> <addon name> [noapi|oldapi|noconsole]
-- noapi: no EasyFind; oldapi: EasyFind before API MINOR 16 (no controls on rows); noconsole: a client
-- without the console's variable list.
-- luacheck: ignore 111 112 113
local dir, tocName, addon, mode = arg[1], arg[2], arg[3], arg[4] or "normal"

local function Say(s) io.stdout:write(s, "\n") end
local failed = false
local function Check(ok, what)
    Say((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = true end
end

local frames = {}
local env = setmetatable({}, { __index = _G })
env.CreateFrame = function()
    local f = { scripts = {}, events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(which, fn) self.scripts[which] = fn end
    frames[#frames + 1] = f
    return f
end
env.GetLocale = function() return "enUS" end
env.hooksecurefunc = function() end
env.InCombatLockdown = function() return false end
env.C_CVar = {
    GetCVarInfo = function(name) if name == "autoLootDefault" then return "0", "0", false, false, false, false, false end end,
    SetCVar = function() end,
}
if mode ~= "noconsole" then
    env.ConsoleGetAllCommands = function()
        return { { command = "autoLootDefault", help = "Loot", category = 4, commandType = 0 } }
    end
end
local printed = {}
env.print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end

local registered = { providers = {} }
if mode ~= "noapi" then
    env.EasyFind = { API = {
        VERSION = 1, MINOR = mode == "oldapi" and 15 or 16,
        RegisterExtension = function(def) registered.extension = def end,
        RegisterSearchProvider = function(def) registered.providers[def.key] = def end,
        ShowDialog = function() end,
    } }
end

local toc = assert(io.open(dir .. "/" .. tocName)):read("a")
local ns, count = {}, 0
for line in toc:gmatch("[^\r\n]+") do
    if line:match("%.lua$") and not line:match("^#") then
        local path = dir .. "/" .. line:gsub("\\", "/")
        local chunk, err = loadfile(path, "t", env)
        if not chunk then Say("LOAD " .. err) os.exit(1) end
        local ok, runErr = pcall(chunk, addon, ns)
        if not ok then Say("RUN " .. line .. ": " .. tostring(runErr)) os.exit(1) end
        count = count + 1
    end
end
Say("loaded " .. count .. " files (" .. mode .. ")")

for _, f in ipairs(frames) do
    if f.scripts.OnEvent then
        local ok, err = pcall(f.scripts.OnEvent, f, "ADDON_LOADED", addon)
        if not ok then Check(false, "ADDON_LOADED: " .. tostring(err)) end
    end
end

local ext, provider = registered.extension, registered.providers.cvars
if mode == "noapi" or mode == "noconsole" then
    Check(ext == nil and provider == nil, "nothing registered without EasyFind or the console's list")
else
    Check(ext ~= nil and type(ext.name) == "string" and ext.icon ~= nil and ext.scope == "cvars",
        "the extension, with its name, icon and scope")
    Check(provider ~= nil and provider.extension == "cvars" and provider.lowResults == true,
        "its rows, found by plain search")
    local rows = provider and provider.rows() or {}
    Check(#rows == 2 and rows[1].resetAll and rows[2].name == "Auto Loot Default",
        "the reset-all row, then one row per variable, by its words")
    local row = rows[2]
    if mode == "oldapi" then
        Check(row and row.control == nil, "no control for an EasyFind without them: a click types a value")
    else
        Check(row and row.control and row.control.kind == "check", "a switch on the row")
    end
    Check(#printed == 0, "nothing printed at load")
end
os.exit(failed and 1 or 0)
