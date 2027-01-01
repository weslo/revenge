-- Test runner: loads Revenge into the mock world fresh for every test.
-- Run with:  .venv\Scripts\python.exe -I tests\run.py [filter]
local ROOT, FILTER = ...

dofile(ROOT .. "/tests/wow_mock.lua")

local function TocFiles(folder)
    local files = {}
    for line in io.lines(ROOT .. "/" .. folder .. "/" .. folder .. ".toc") do
        line = line:match("^%s*(.-)%s*$")
        -- XML files hold frame templates, which the mock doesn't need.
        if line ~= "" and not line:match("^#") and not line:lower():match("%.xml$") then
            files[#files + 1] = ROOT .. "/" .. folder .. "/" .. line:gsub("\\", "/")
        end
    end
    return files
end

local MODULE = "RevengeTracker_OtherAddons"

-- The optional module, loaded when Revenge asks the game for it (C_AddOns.LoadAddOn).
-- Its namespace is kept as Mock.module so tests can register fake adapters.
local function LoadModuleFiles()
    local mod = {}
    Mock.module = mod
    for _, path in ipairs(TocFiles(MODULE)) do
        local chunk = assert(loadfile(path))
        chunk(MODULE, mod)
    end
end

-- Loads the addon as the game would: each file gets (addonName, ns).
-- savedDB is what RevengeTrackerDB held on disk, or nil for a first run.
function LoadAddon(savedDB, skipLogin)
    Mock.Reset()
    Mock.addonFiles[MODULE] = LoadModuleFiles
    Mock.module = nil
    RevengeTrackerDB = savedDB
    RevengeTracker = nil
    DeathNoteDB, KillOnSightDB, HeadHunter_DB = nil, nil, nil
    local ns = {}
    for _, path in ipairs(TocFiles("RevengeTracker")) do
        local chunk = assert(loadfile(path))
        chunk("RevengeTracker", ns)
    end
    Mock.Fire("ADDON_LOADED", "RevengeTracker")
    if not skipLogin then Mock.Fire("PLAYER_LOGIN") end
    return ns
end

---------------------------------------------------------------------------
-- A tiny test framework
---------------------------------------------------------------------------
local tests = {}
function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

local function Show(v)
    if type(v) == "string" then return string.format("%q", v) end
    return tostring(v)
end

function eq(actual, expected, label)
    if actual ~= expected then
        error((label and (label .. ": ") or "") .. "expected " .. Show(expected) .. ", got " .. Show(actual), 2)
    end
end

-- A line without its colour codes, to check what it says apart from how it's coloured.
function Plain(text)
    return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- A line without the dishonorable mark and the blank that lines others up with it; `mark`
-- (if given) stands in for the mark.
function NoMark(text, mark)
    text = text:gsub("|TInterface\\AddOns\\RevengeTracker\\Media\\Crossbones:0:0:0:0:64:64:0:64:0:64:255:69:69|t ", mark or "")
    return (text:gsub("|TInterface\\AddOns\\RevengeTracker\\Media\\Crossbones:[^|]*|t ", ""))
end

function ok(value, label)
    if not value then error((label or "expected a true value") .. ", got " .. Show(value), 2) end
end

function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

for _, file in ipairs({ "test_identity", "test_names", "test_merge", "test_foreign", "test_deaths", "test_tooltip", "test_store", "test_wanted", "test_list", "test_share", "test_alerts", "test_friends", "test_markers",
                       "test_others", "test_adapters", "test_log", "test_demo", "test_maplink", "test_dishonor", "test_avenge" }) do
    dofile(ROOT .. "/tests/" .. file .. ".lua")
end

local passed, failed = 0, 0
for _, t in ipairs(tests) do
    if not FILTER or FILTER == "" or t.name:find(FILTER, 1, true) then
        local success, err = pcall(t.fn)
        if success then
            passed = passed + 1
        else
            failed = failed + 1
            print("FAIL " .. t.name .. "\n     " .. tostring(err))
        end
    end
end
print(string.format("%d passed, %d failed", passed, failed))
return failed
