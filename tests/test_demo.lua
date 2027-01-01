-- /revenge demo: every gallery screenshot staged on your target by one player alone, never
-- shared, and removed again by /revenge demo clear or /revenge test clear.

local GORVAK_UNIT = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41, faction = "Horde" }
local DARROK_UNIT = { name = "Darrok", surname = "Vane", guid = "Player-1-0000DARR", class = "MAGE", level = 30, faction = "Horde" }

local function Strip(line) return line and (line:gsub("^|T[^|]*|t ", "")) end

-- Chat lines since the last call, without the "Revenge: " prefix.
local function Lines()
    local out = {}
    for i, line in ipairs(Mock.chat) do out[i] = line:gsub("^.-: ", "", 1) end
    Mock.chat = {}
    return out
end

local function Demo(unit)
    Mock.units.target = unit or GORVAK_UNIT
    SlashCmdList.REVENGETRACKER("demo")
end

local function Hover(unit)
    Mock.units.target = unit or GORVAK_UNIT
    local lines = {}
    for i, line in ipairs(Mock.Hover("target")) do lines[i] = Plain(Strip(NoMark(line, "[x] "))) end
    return table.concat(lines, " / ")
end

-- The tooltip it stages: Mira is 12 levels below her killer.
local STAGED = "(3) You, Mira, Tavish / [x] 1 dishonorable kill / Wanted by Mira"

local function ShownPopups(ns)
    local out = {}
    for _, frame in ipairs(ns.Popup.frames) do
        if frame:IsShown() then out[#out + 1] = frame end
    end
    return out
end

local function ShowPlate(unitData, token)
    token = token or "nameplate1"
    Mock.units[token] = unitData
    Mock.plates[token] = Mock.plates[token] or CreateFrame("Frame")
    Mock.Fire("NAME_PLATE_UNIT_ADDED", token)
end

local function Skull(ns, token)
    local mark = ns.Nameplates.marks[token or "nameplate1"]
    return mark and mark:IsShown() and mark or nil
end

local function PinsByVictim(mapID)
    local out = {}
    for _, pin in ipairs(Mock.ShowMap(mapID or 1431)) do out[pin.kill.victim.key] = pin end
    return out
end

-- A real death of yours, 2 hours ago, with no position.
local function RealKill(ns, killer)
    return ns.Merge.SubmitKill({ victim = ns.Identity.Copy(ns.Identity.Self()),
                                 killers = { killer or { name = "Shazra Vex", key = "shazra vex" } },
                                 at = Mock.now - 7200, precision = "exact", sources = { self = true }, own = true })
end

local function NotHellos(messages)
    local out = {}
    for _, m in ipairs(messages) do
        if m.text:sub(1, 2) ~= "H\t" then out[#out + 1] = m end
    end
    return out
end

---------------------------------------------------------------------------
test("/revenge demo stages your target's tooltip: three kills, the details and a Wanted mark", function()
    LoadAddon()
    Demo()
    eq(table.concat(Lines(), " / "),
       "Demo staged on Gorvak Ashmane, for screenshots. Nothing is shared. /revenge demo clear removes it.")
    eq(Hover(), STAGED)
    Mock.keys.shift = true
    eq(Hover(), "(3) You, Mira, Tavish / [x] 1 dishonorable kill / [x] Mira Thornwood (29) · Duskwood · 1m ago / You (40) · Duskwood · 25m ago"
               .. " / Tavish Reed (40) · Duskwood · 3h ago / Wanted by Mira")
    eq(count(RevengeTrackerDB.kills), 3)
    eq(count(RevengeTrackerDB.wanted), 1)
    for _, kill in pairs(RevengeTrackerDB.kills) do ok(kill.demo and kill.test, "a demo kill, and a test kill") end
    local _, mark = next(RevengeTrackerDB.wanted)
    ok(mark.demo, "a demo mark")
    eq(mark.by.name, "Mira Thornwood")
end)

test("the demo's map skulls sit near you, not under you, one in each colour", function()
    LoadAddon()
    Demo()
    local pins = PinsByVictim()
    eq(count(pins), 3)
    eq(pins["anna bright"].Icon.color[1], 1, "you: coral")
    eq(pins["mira thornwood"].Icon.color[1], 0.910, "a guildmate: yellow")
    eq(pins["tavish reed"].Icon.color[3], 0.851, "a friend: blue")
    local list = {}
    for key, pin in pairs(pins) do
        local fromYou = math.sqrt((pin.x - 0.42) ^ 2 + (pin.y - 0.61) ^ 2)
        ok(fromYou >= 0.03 and fromYou <= 0.07, key .. " near you, clear of your arrow")
        list[#list + 1] = pin
    end
    for i = 1, #list do
        for j = i + 1, #list do
            ok(math.sqrt((list[i].x - list[j].x) ^ 2 + (list[i].y - list[j].y) ^ 2) >= 0.04, "apart from each other")
        end
    end
    pins["tavish reed"]:OnMouseEnter()
    eq(table.concat(GameTooltip.lines, " / "),
       "|cffabd473Tavish Reed|r (|cffffd10040|r) / Killed by |cfffff569Gorvak Ashmane|r (41) / Rogue · 3h ago / Right-click to dismiss",
       "a hunter one level below a level 41: yellow")
end)

test("near a map's edge, the demo's skulls stay on the map", function()
    LoadAddon()
    Mock.position = { 0.99, 0.01 }
    Demo()
    for key, pin in pairs(PinsByVictim()) do
        ok(pin.x >= 0.02 and pin.x <= 0.98 and pin.y >= 0.02 and pin.y <= 0.98, key .. " on the map")
    end
end)

local MARK = "|TInterface\\AddOns\\RevengeTracker\\Media\\Crossbones:0:0:0:0:64:64:0:64:0:64:255:69:69|t "

test("the demo's death alert shows once, as a real one would, without (test)", function()
    local ns = LoadAddon({ settings = { diagnosticLog = true } })
    Demo()
    Lines()
    Mock.Advance(1)
    eq(table.concat(Lines(), " / "), "|cffffffffMira Thornwood|r (|cff80808029|r) was killed by " .. MARK .. "|cfffff569Gorvak Ashmane|r (41) in Duskwood."
       .. " |cffff4545Dishonorable kill|r. |cffffff00|Hworldmap:1431:3750:6400|h[Show on map]|h|r", "with the link to her skull")
    local popups = ShownPopups(ns)
    eq(#popups, 1)
    eq(popups[1].title.text, "|cffffffffMira Thornwood|r (|cff80808029|r) was killed by " .. MARK .. "|cfffff569Gorvak Ashmane|r (41)",
       "a priest, in white; 12 levels below her killer is grey at a green range of 8")
    eq(popups[1].detail.text, "Duskwood · |cffff4545Dishonorable kill|r")
    Mock.Advance(30)
    local later = Lines()
    eq(#later, 1, "once; the other line is Tavish's revenge (test_avenge.lua)")
    ok(later[1]:find("got revenge", 1, true))
    local log = table.concat(RevengeTrackerDB.log, "\n")
    ok(log:find("demo staged on Gorvak Ashmane, in Duskwood (with map skulls)", 1, true), "the staging is logged")
    ok(log:find("killed: Mira Thornwood (29) by Gorvak Ashmane (41), dishonorable for Gorvak Ashmane in Duskwood, the demo (popup, chat with a map link)", 1, true),
       "the alert's line says it was the demo")
end)

test("the demo puts the skull on their nameplate, and re-targeting them alerts", function()
    local ns = LoadAddon()
    ShowPlate(GORVAK_UNIT)
    eq(Skull(ns), nil, "nothing before")
    Demo()
    ok(Skull(ns), "the skull, at once")
    Lines()
    Mock.Fire("PLAYER_TARGET_CHANGED")
    eq(Plain(table.concat(Lines(), " / ")), "Gorvak Ashmane (41) is nearby: (3) You, Mira, Tavish · 1 dishonorable · Wanted by Mira.")
    eq(Plain(ns.List.Describe(ns.List.Rows()[1]).what), "(3) You, Mira, Tavish · 1 dishonorable · Wanted by Mira", "the settings list too")
end)

test("nothing of the demo is shared, live or in a catch-up answer", function()
    local ns = LoadAddon()
    ok(ns.Store.Setting("shareGuild") and Mock.inGuild, "in a guild, with sharing on")
    RealKill(ns)
    Demo()
    Mock.Advance(30)  -- the alert, and your hello to the guild
    eq(#NotHellos(Mock.sent), 0, "nothing sent with the demo")
    Mock.sent = {}
    for _, kill in pairs(RevengeTrackerDB.kills) do
        if kill.demo then eq(ns.Share.OwnKill(kill), 0, "a demo kill can't be sent on its own either") end
    end
    Mock.Advance(1)
    eq(#Mock.sent, 0)
    Mock.Deliver(table.concat({ "H", "Pell Oakes", "1-0000PELL", tostring(Mock.now - 86400), "v0.5.1" }, "\t"), "Pell")
    Mock.Advance(10)
    eq(#Mock.sent, 1, "the answer: your real death, and nothing else")
    ok(Mock.sent[1].text:find("Shazra Vex", 1, true), "the real death")
    ok(not Mock.sent[1].text:find("Gorvak", 1, true), "not the demo's")
end)

test("running the demo again replaces it, also on another target", function()
    LoadAddon()
    Demo()
    Demo()
    eq(count(RevengeTrackerDB.kills), 3)
    eq(count(RevengeTrackerDB.wanted), 1)
    Demo(DARROK_UNIT)
    eq(count(RevengeTrackerDB.kills), 3)
    eq(count(RevengeTrackerDB.wanted), 1)
    eq(Hover(GORVAK_UNIT), "", "the first target has nothing left")
    eq(Hover(DARROK_UNIT), STAGED)
end)

test("the demo and real data never merge, so clearing the demo leaves real data as it was", function()
    local ns = LoadAddon()
    local function Gorvak() return { name = "Gorvak Ashmane", key = "gorvak ashmane", guid = "Player-1-0000GORV" } end
    local function Me() return ns.Identity.Copy(ns.Identity.Self()) end
    local function Real(victim, ago)
        return ns.Merge.SubmitKill({ victim = victim, killers = { Gorvak() }, at = Mock.now - ago, precision = "exact",
                                     mapID = 1431, sources = { revenge = true }, own = true })
    end
    -- A real death to them a minute after the demo's own, with no position.
    local real = Real(Me(), 24 * 60)
    Demo()
    eq(count(RevengeTrackerDB.kills), 4, "the demo's death on you is a kill of its own")
    eq(real.x, nil, "the real one doesn't take the demo's position")
    eq(real.sources.demo, nil, "or its source")
    -- Its dismissed kill's tombstone doesn't refuse a real report of a death near it.
    for _, kill in pairs(RevengeTrackerDB.kills) do
        if kill.demo and ns.Identity.IsSelf(kill.victim) then ns.MapPins.Dismiss(kill.id) end
    end
    local late, new = Real(Me(), 26 * 60 + 30)
    ok(late and new and not late.demo, "a real death near the dismissed demo one is recorded")
    -- A real guildmate called Mira, killed by them just now, and her real mark on them.
    local mira = { name = "Mira Thornwood", key = "mira thornwood", guid = "Player-1-0000MIRA" }
    local miraKill, miraNew = Real(mira, 90)
    ok(miraNew and not miraKill.demo, "not merged into the demo's death of Mira")
    local mark, markNew = ns.Merge.SubmitWanted({ target = Gorvak(), by = mira, at = Mock.now - 600,
                                                  sources = { revenge = true }, own = true })
    ok(markNew and not mark.demo, "not merged into the demo's mark")
    SlashCmdList.REVENGETRACKER("demo clear")
    eq(count(RevengeTrackerDB.kills), 3, "the three real deaths stay")
    eq(count(RevengeTrackerDB.wanted), 1, "and the real mark")
    eq(real.x, nil)
end)

test("/revenge demo clear removes all of it, even after a reload, and leaves the rest", function()
    local ns = LoadAddon()
    RealKill(ns)
    local dismissed = RealKill(ns, { name = "Orin Hale", key = "orin hale" })
    ns.Store.Dismiss(dismissed.id)                       -- a real tombstone
    Mock.units.target = DARROK_UNIT
    SlashCmdList.REVENGETRACKER("test")                  -- a test kill
    ns.List.AddByName("Brakka Stonefist")                -- your own Wanted mark
    Demo()
    local pins = PinsByVictim()
    ns.MapPins.Dismiss(pins["tavish reed"].kill.id)      -- a demo kill dismissed: a tombstone
    eq(count(RevengeTrackerDB.tombstones), 2)

    ns = LoadAddon(RevengeTrackerDB)
    ShowPlate(GORVAK_UNIT)
    ok(Skull(ns), "still staged after a reload")
    eq(#Mock.ShowMap(1431), 3, "the test kill and two of the demo's")
    Lines()
    SlashCmdList.REVENGETRACKER("demo clear")
    eq(table.concat(Lines(), " / "), "Removed the demo.")
    eq(Skull(ns), nil, "the nameplate skull went at once")
    eq(count(Mock.pins), 1, "the map redrew with the test kill alone")
    eq(Hover(), "", "the tooltip is empty")
    eq(count(RevengeTrackerDB.kills), 2, "your real death and the test kill stay")
    eq(count(RevengeTrackerDB.wanted), 1, "your own mark stays")
    local _, stone = next(RevengeTrackerDB.tombstones)
    eq(count(RevengeTrackerDB.tombstones), 1, "only the real tombstone stays")
    eq(stone.killers[1].key, "orin hale")
    SlashCmdList.REVENGETRACKER("demo clear")
    eq(table.concat(Lines(), " / "), "There's no demo to remove.")
end)

test("/revenge test clear removes the demo too, with the test kills", function()
    local ns = LoadAddon()
    RealKill(ns)
    Demo()
    Mock.units.target = DARROK_UNIT
    SlashCmdList.REVENGETRACKER("test")
    ShowPlate(GORVAK_UNIT)
    ok(Skull(ns))
    Lines()
    SlashCmdList.REVENGETRACKER("test clear")
    eq(table.concat(Lines(), " / "), "Removed 4 test kills.")
    eq(count(RevengeTrackerDB.kills), 1, "only your real death")
    eq(count(RevengeTrackerDB.wanted), 0, "the demo's Wanted mark too")
    eq(Skull(ns), nil, "the nameplate skull went at once")
end)

test("the demo needs another player as your target, and says when your map can't have skulls", function()
    LoadAddon()
    Mock.units.target = nil
    SlashCmdList.REVENGETRACKER("demo")
    eq(table.concat(Lines(), " / "), "Target another player first.")
    Mock.units.target = Mock.units.player
    SlashCmdList.REVENGETRACKER("demo")
    eq(table.concat(Lines(), " / "), "Target another player first.", "not yourself")
    eq(count(RevengeTrackerDB.kills), 0)
    Mock.position = nil
    Demo()
    eq(Lines()[2], "Your position can't be read here, so the map has no demo skulls.")
    eq(count(RevengeTrackerDB.kills), 3, "the rest is staged")
    eq(#Mock.ShowMap(1431), 0)
    eq(Hover(), STAGED)
end)

test("the help lists the demo, and only a demo player's own group hint counts", function()
    local ns = LoadAddon()
    SlashCmdList.REVENGETRACKER("help")
    local help = table.concat(Mock.chat, "\n")
    ok(help:find("/revenge demo - ", 1, true) and help:find("/revenge demo clear - ", 1, true), "both in the help")
    eq(ns.Identity.Group({ name = "Mira Thornwood", key = "mira thornwood", demoGroup = "guild" }), "guild")
    eq(ns.Identity.Group({ name = "Tavish Reed", key = "tavish reed", demoGroup = "friend" }), "friend")
    eq(ns.Identity.Group({ name = "Orin Hale", key = "orin hale", demoGroup = "you" }), nil, "not one it can't play")
    eq(ns.Identity.Group({ name = "Orin Hale", key = "orin hale" }), nil, "anyone else, as before")
end)
