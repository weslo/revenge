-- Dishonorable kills (#51): who is judged, by which levels, and what shows for it.

local HOSTILE_PLAYER = 0x0548
local RED = 69 / 255
local GORVAK_GUID, MIRA_GUID = "Player-1-0000GORV", "Player-1-0000MIRA"

local function Unit(name, surname, guid, class, level)
    return { name = name, surname = surname, guid = guid, class = class, level = level, faction = "Horde" }
end
local function GorvakAt(level) return Unit("Gorvak", "Ashmane", GORVAK_GUID, "ROGUE", level) end

-- You die, at level 40 unless `myLevel` says otherwise, to players seen on nameplates just
-- before. Each has a GUID, and hit you in this order.
local function DieTo(units, myLevel)
    Mock.units.player.level = myLevel or 40
    Mock.recap = {}
    for i, unit in ipairs(units) do
        Mock.units["nameplate" .. i] = unit
        Mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i)
        Mock.recap[i] = { sourceGUID = unit.guid, sourceName = unit.name, sourceFlags = HOSTILE_PLAYER,
                          timestamp = Mock.now - 1 }
    end
    Mock.Fire("PLAYER_DEAD")
    Mock.recap = nil
end

local function OnlyKill()
    eq(count(RevengeTrackerDB.kills), 1, "one kill")
    local _, kill = next(RevengeTrackerDB.kills)
    return kill
end

local function Killer(kill, first)
    for _, killer in ipairs(kill.killers) do
        if killer.name:match("^%S+") == first then return killer end
    end
    error("no killer " .. first)
end

-- The tooltip's lines, without colours, "[x]" for the mark and no usual skull.
local function Hover(unit)
    Mock.units.target = unit
    local lines = {}
    for i, line in ipairs(Mock.Hover("target")) do
        lines[i] = Plain(NoMark(line, "[x] "):gsub("^|TInterface\\TargetingFrame[^|]*|t ", ""))
    end
    Mock.units.target = nil
    return table.concat(lines, " / ")
end

-- Chat lines since the last call, the same way, without "Revenge: " and links.
local function Chat()
    local out = {}
    for i, line in ipairs(Mock.chat) do
        out[i] = Plain(NoMark(line, "[x] ")):gsub("^.-: ", "", 1):gsub(" |Hworldmap.*$", "")
    end
    Mock.chat = {}
    return table.concat(out, " / ")
end

local function ShowPlate(unit, token)
    Mock.units[token] = unit
    Mock.plates[token] = Mock.plates[token] or CreateFrame("Frame")
    Mock.Fire("NAME_PLATE_UNIT_ADDED", token)
end

local function LoadAs(name, surname, guid, level)
    local ns = LoadAddon(nil, true)
    Mock.units.player = { name = name, surname = surname, guid = guid, class = "MAGE", level = level,
                          guild = "Dawn Watch", faction = "Alliance" }
    Mock.Fire("PLAYER_LOGIN")
    return ns
end
local function AsAnna() return LoadAs("Anna", "Bright", "Player-1-AAAA0001", 40) end
local function AsMira(annaLevel)
    local ns = LoadAs("Mira", "Thornwood", MIRA_GUID, 30)
    Mock.guild["Player-1-AAAA0001"] = true
    Mock.roster = { { name = "Anna Bright", level = annaLevel or 40, class = "MAGE", guid = "Player-1-AAAA0001" } }
    return ns
end

-- What went out since the last call, of these kinds ("K", "R").
local function Sent(seconds, kinds)
    Mock.Advance(seconds or 0)
    local out = {}
    for _, m in ipairs(Mock.sent) do
        if m.text:match("^([" .. (kinds or "K") .. "])\t") then out[#out + 1] = m.text end
    end
    Mock.sent = {}
    return out
end
local function Deliver(texts)
    for _, text in ipairs(texts) do Mock.Deliver(text, "Anna") end
end
local function FlagsOf(text)
    local fields = {}
    for field in (text .. "\t"):gmatch("([^\t]*)\t") do fields[#fields + 1] = field end
    return fields[9], #fields
end

---------------------------------------------------------------------------
-- Judging
---------------------------------------------------------------------------
test("dishonorable from 10 levels above the victim up, and not one level below that", function()
    for _, case in ipairs({ { 41, false }, { 49, false }, { 50, true }, { 60, true }, { 30, false } }) do
        LoadAddon()
        DieTo({ GorvakAt(case[1]) })
        eq(OnlyKill().killers[1].dishonorable, case[2], "a level " .. case[1] .. " killing a level 40")
    end
    LoadAddon()
    DieTo({ GorvakAt(50) }, 41)   -- you levelled up since you logged in at 40
    eq(OnlyKill().killers[1].dishonorable, false, "by the level you died at")
end)

test("a ?? killer is marked, and shows as (??)", function()
    LoadAddon()
    DieTo({ GorvakAt(-1) })
    local killer = OnlyKill().killers[1]
    eq(killer.dishonorable, true)
    eq(killer.level, nil)
    eq(Chat(), "You were killed by [x] Gorvak Ashmane (??) in Duskwood. Dishonorable kill.")
end)

test("each killer is judged by their own level, and only theirs are marked", function()
    local ns = LoadAddon()
    local kezra = Unit("Kezra", "Dunmire", "Player-1-0000KEZR", "HUNTER", 42)
    DieTo({ GorvakAt(55), kezra })
    eq(Killer(OnlyKill(), "Gorvak").dishonorable, true)
    eq(Killer(OnlyKill(), "Kezra").dishonorable, false)
    eq(Chat(), "You were killed by [x] Gorvak Ashmane (55), Kezra Dunmire (42) in Duskwood. Dishonorable kill.")
    eq(Hover(GorvakAt(55)), "(1) You / [x] 1 dishonorable kill")
    eq(Hover(kezra), "(1) You", "the same kill, without the mark")
    ShowPlate(GorvakAt(55), "nameplate1")
    ShowPlate(kezra, "nameplate2")
    ok(ns.Nameplates.marks.nameplate1.icon.texture:find("Crossbones", 1, true))
    ok(ns.Nameplates.marks.nameplate2.icon.texture:find("Skull", 1, true))
end)

test("an unknown level marks nobody", function()
    LoadAddon()
    DieTo({ Unit("Gorvak", "Ashmane", GORVAK_GUID, "ROGUE", 0) })
    eq(OnlyKill().killers[1].dishonorable, nil, "the killer's")
    eq(Hover(GorvakAt(60)), "(1) You", "not judged by the level they have when you meet them later")
    -- A catch-up answer from an older Revenge: the victim's level isn't in it.
    AsMira()
    Mock.Deliver(table.concat({ "R", "Anna Bright", "1-AAAA0001", "k1", tostring(Mock.now - 30), "", "", "", "",
                                "Gorvak Ashmane", "1-0000GORV", "ROGUE", "60" }, "\t"), "Anna")
    eq(OnlyKill().killers[1].dishonorable, nil, "the victim's")
    eq(Hover(GorvakAt(60)), "(1) Anna")
end)

test("another addon's report is judged only when it's live: a saved list has an enemy's latest level", function()
    local ns = LoadAddon()
    local function Report(live, channel)
        RevengeTrackerDB.kills = {}
        ns.Store.RebuildIndexes()
        RevengeTracker.SubmitForeign({ { type = "kill", at = Mock.now - 60, precision = "client", live = live, zone = "Duskwood",
                                         victim = { name = "Mira Thornwood", guid = MIRA_GUID, level = 30 },
                                         killers = { { name = "Gorvak Ashmane", class = "ROGUE", level = 41 } } } },
                                     "revengebook", "Mira", channel)
        return OnlyKill().killers[1].dishonorable
    end
    eq(Report(true, "GUILD"), true)
    eq(Report(nil, "GUILD"), nil, "a catch-up answer")
    eq(Report(true, "SAVED"), nil, "your own copy of its list")
end)

test("another addon's later level for a killer doesn't change how Revenge judged them", function()
    LoadAddon()
    DieTo({ Unit("Gorvak", "Ashmane", GORVAK_GUID, "ROGUE", 0) })   -- their level couldn't be read
    RevengeTracker.SubmitForeign({ { type = "kill", at = Mock.now, precision = "client", zone = "Duskwood",
                                     victim = { name = "Anna Bright", guid = "Player-1-AAAA0001" },
                                     killers = { { name = "Gorvak Ashmane", guid = GORVAK_GUID, level = 60 } } } },
                                 "revengebook", "Anna", "SAVED")
    eq(OnlyKill().killers[1].level, 60, "merged in")
    eq(OnlyKill().killers[1].dishonorable, nil)
end)

---------------------------------------------------------------------------
-- Sharing
---------------------------------------------------------------------------
test("a shared death has the same mark for a guildmate, live and in a catch-up answer", function()
    for _, killer in ipairs({ { 50, true }, { 49, false }, { -1, true } }) do
        local label = "a level " .. killer[1] .. " killer, "
        AsAnna()
        DieTo({ GorvakAt(killer[1]) })
        local live = Sent()
        Mock.Deliver(table.concat({ "H", "Mira Thornwood", "1-0000MIRA", tostring(Mock.now - 86400), "v" }, "\t"), "Mira")
        local answer = Sent(10, "R")
        eq(#live, 1, label .. "one message")
        eq(#answer, 1, label .. "one answer")
        for how, texts in pairs({ live = live, ["catch-up"] = answer }) do
            -- Mira's roster still has Anna a level lower, or higher: Anna's own word decides.
            for _, rosterLevel in ipairs({ 39, 41 }) do
                AsMira(rosterLevel)
                Deliver(texts)
                eq(OnlyKill().killers[1].dishonorable, killer[2], label .. how)
            end
        end
    end
end)

test("killers judged differently go in two messages, and make one death with each marked right", function()
    AsAnna()
    DieTo({ GorvakAt(55), Unit("Kezra", "Dunmire", "Player-1-0000KEZR", "HUNTER", 42),
            Unit("Shazra", "Vex", "Player-1-0000SHAZ", "MAGE", -1) })
    local sent = Sent()
    eq(#sent, 2)
    eq((FlagsOf(sent[1])), "d")
    eq((FlagsOf(sent[2])), "h")
    for _, order in ipairs({ { 1, 2 }, { 2, 1 } }) do
        AsMira()
        Deliver({ sent[order[1]], sent[order[2]] })
        local kill = OnlyKill()
        eq(#kill.killers, 3)
        eq(Killer(kill, "Gorvak").dishonorable, true)
        eq(Killer(kill, "Shazra").dishonorable, true)
        eq(Killer(kill, "Kezra").dishonorable, false)
        Mock.Advance(1)
        local line = Chat()
        ok(line:find("^Anna Bright %(40%) was killed by "), line)
        ok(line:find("[x] Gorvak Ashmane (55)", 1, true) and line:find("[x] Shazra Vex (??)", 1, true), line)
        ok(not line:find("[x] Kezra", 1, true), line)
        ok(line:find("in Duskwood. Dishonorable kill.", 1, true), line)
        ok(not line:find(" / ", 1, true), "one alert: " .. line)
    end
end)

test("the victim's own word replaces what another addon's report of the same death gave", function()
    for _, case in ipairs({ { 39, "h", false }, { 41, "d", true } }) do
        AsMira(case[1])   -- by Mira's roster, a level 50 killer is 11 above Anna, or 9
        RevengeTracker.SubmitForeign({ { type = "kill", at = Mock.now - 30, precision = "client", live = true, zone = "Duskwood",
                                         victim = { name = "Anna Bright", guid = "Player-1-AAAA0001" },
                                         killers = { { name = "Gorvak Ashmane", guid = GORVAK_GUID, level = 50 } } } },
                                     "revengebook", "Anna", "GUILD")
        eq(OnlyKill().killers[1].dishonorable, not case[3], "judged from the report")
        Mock.Deliver(table.concat({ "K", "Anna Bright", "1-AAAA0001", "k1", tostring(Mock.now - 30), "", "", "", case[2],
                                    "Gorvak Ashmane", "1-0000GORV", "ROGUE", "50" }, "\t"), "Anna")
        eq(OnlyKill().killers[1].dishonorable, case[3], "then told by Anna's Revenge")
    end
end)

-- What v0.2.0 to v0.7.0 accept (their Protocol.lua): no new fields, and flags of up to 4
-- letters, where only "t" (a test kill) means anything.
test("an older Revenge still accepts a judged death", function()
    for _, level in ipairs({ 42, 55, -1 }) do
        AsAnna()
        Mock.units.target = GorvakAt(level)
        SlashCmdList.REVENGETRACKER("test share")
        DieTo({ GorvakAt(level) })
        local sent = Sent()
        eq(#sent, 2)
        for i, text in ipairs(sent) do
            local flags, fields = FlagsOf(text)
            eq(fields, 13, "the header and one killer, as before")
            ok(#flags <= 4 and not flags:find("[^a-z]"), flags)
            eq(flags:find("t", 1, true) ~= nil, i == 1, "a test kill, and only that: " .. flags)
            ok(#text <= 255, "one addon message")
        end
    end
end)

test("an older Revenge's death just now is judged by the levels it came with", function()
    local function FromOld(annaLevel)
        AsMira(annaLevel)
        Mock.Deliver(table.concat({ "K", "Anna Bright", "1-AAAA0001", "k1", tostring(Mock.now - 2), "", "", "", "",
                                    "Gorvak Ashmane", "1-0000GORV", "ROGUE", "41" }, "\t"), "Anna")
        return OnlyKill().killers[1].dishonorable
    end
    eq(FromOld(31), true)
    eq(FromOld(32), false)
end)

---------------------------------------------------------------------------
-- What shows
---------------------------------------------------------------------------
-- Gorvak's kills: you (at 40) and Mira (28) when he was "??", and Tavish (47) at his 55.
local function ThreeKills()
    local ns = LoadAddon()
    Mock.guild[MIRA_GUID] = true
    local function Kill(name, guid, level, ago, killerLevel, dishonorable, x)
        ns.Merge.SubmitKill({ victim = { name = name, key = name:lower(), guid = guid, level = level },
                              killers = { { name = "Gorvak Ashmane", key = "gorvak ashmane", guid = GORVAK_GUID, class = "ROGUE",
                                            level = killerLevel, dishonorable = dishonorable } },
                              at = Mock.now - ago, precision = "exact", zone = "Duskwood", mapID = 1431, x = x, y = 0.5,
                              sources = { revenge = true }, own = true })
    end
    Kill("Anna Bright", "Player-1-AAAA0001", 40, 2 * 3600, nil, true, 0.2)
    Kill("Mira Thornwood", MIRA_GUID, 28, 86400, nil, true, 0.4)
    Kill("Tavish Reed", "Player-1-0000TAVI", 47, 3 * 86400, 55, nil, 0.6)
    return ns
end

test("the tooltip counts them on a line of its own, and Shift marks which", function()
    ThreeKills()
    eq(Hover(GorvakAt(-1)), "(3) You, Mira, Tavish / [x] 2 dishonorable kills")
    Mock.keys.shift = true
    eq(Hover(GorvakAt(-1)), "(3) You, Mira, Tavish / [x] 2 dishonorable kills / [x] You (40) · Duskwood · 2h ago"
                            .. " / [x] Mira Thornwood (28) · Duskwood · 1d ago / Tavish Reed (47) · Duskwood · 3d ago")
    Mock.units.target = GorvakAt(-1)
    local lines = Mock.Hover("target")
    ok(lines[5]:find("^|TInterface\\AddOns\\RevengeTracker\\Media\\Crossbones:0:0:0:0:64:64:30:34:0:4:"),
       "a blank as wide as the mark lines the other kill up")
end)

test("nearby: the popup has the mark, and it and chat say how many", function()
    local ns = ThreeKills()
    Mock.units.target = GorvakAt(-1)
    Mock.Fire("PLAYER_TARGET_CHANGED")
    eq(Chat(), "Gorvak Ashmane (??) is nearby: (3) You, Mira, Tavish · 2 dishonorable.")
    local popup = ns.Popup.frames[1]
    eq(Plain(popup.title.text), "Gorvak Ashmane (??) is nearby")
    eq(popup.detail.text, "(3) You, Mira, Tavish · |cffff4545" .. "2 dishonorable|r")
    ok(popup.icon.texture:find("Crossbones", 1, true))
    eq(popup.icon.width, 30, "its skull as big as the usual one's 24")
    -- The same popup frame, reused for someone without any.
    popup:Hide()
    ns.List.AddByName("Shazra Vex")
    Mock.units.target = Unit("Shazra", "Vex", "Player-1-0000SHAZ", "MAGE", 41)
    Mock.Fire("PLAYER_TARGET_CHANGED")
    eq(Plain(popup.title.text), "Shazra Vex (41) is nearby")
    ok(popup.icon.texture:find("Skull", 1, true))
    eq(popup.icon.width, 24)
    eq(popup.icon.color[2], ns.Colors.you[2], "coral again")
end)

test("the nameplate mark is red and larger, and turns back into the skull once those kills are gone", function()
    local ns = ThreeKills()
    ShowPlate(GorvakAt(-1), "nameplate1")
    local mark = ns.Nameplates.marks.nameplate1
    ok(mark.icon.texture:find("Crossbones", 1, true))
    eq(mark.width, 20, "its skull as big as the usual one's 16")
    ok(math.abs(mark.icon.color[2] - RED) < 0.01, "red")
    for _, kill in pairs(RevengeTrackerDB.kills) do
        if kill.killers[1].dishonorable then ns.MapPins.Dismiss(kill.id) end
    end
    eq(ns.Nameplates.marks.nameplate1, mark, "still there, for Tavish's death")
    ok(mark.icon.texture:find("Skull", 1, true))
    eq(mark.width, 16)
    eq(mark.icon.color[2], ns.Colors.you[2], "coral")
    eq(Hover(GorvakAt(-1)), "(1) Tavish", "and the count is gone")
end)

test("the mark goes when the dishonorable kills expire", function()
    local ns = ThreeKills()
    Mock.Advance(6.5 * 86400)         -- all but your own death are more than 7 days old
    eq(Hover(GorvakAt(-1)), "(1) You / [x] 1 dishonorable kill")
    Mock.Advance(86400)
    eq(Hover(GorvakAt(-1)), "")
    eq((ns.Nameplates.Marked(ns.Identity.FromUnit("target") or { key = "gorvak ashmane" }, Mock.now)), false)
end)

test("on the map, the mark takes the victim's colour and the tooltip says it", function()
    local ns = ThreeKills()
    local pins = {}
    for _, pin in ipairs(Mock.ShowMap(1431)) do pins[pin.kill.victim.name] = pin end
    local mira, tavish = pins["Mira Thornwood"], pins["Tavish Reed"]
    ok(mira.Icon.texture:find("Crossbones", 1, true))
    eq(mira.width, 25)
    eq(mira.Icon.color[1], ns.Colors.guild[1], "a guildmate's yellow, not red")
    ok(tavish.Icon.texture:find("Skull", 1, true))
    eq(tavish.width, 20)
    mira:OnMouseEnter()
    eq(Plain(NoMark(table.concat(GameTooltip.lines, " / "), "[x] ")),
       "Mira Thornwood (28) / Killed by [x] Gorvak Ashmane (??) / Rogue · 1d ago / Dishonorable kill / Right-click to dismiss")
end)

test("the list marks the name, counts them, and shows a level only ever hidden as ??", function()
    local ns = ThreeKills()
    local item = ns.List.Describe(ns.List.Rows()[1])
    eq(Plain(NoMark(item.name, "[x] ")), "[x] Gorvak Ashmane")
    eq(Plain(item.what), "(3) You, Mira, Tavish · 2 dishonorable")
    eq(item.who, "Level 55 Rogue", "Tavish saw their level")
    for _, kill in pairs(RevengeTrackerDB.kills) do
        if not kill.killers[1].dishonorable then ns.MapPins.Dismiss(kill.id) end
    end
    eq(ns.List.Describe(ns.List.Rows()[1]).who, "Level ?? Rogue")
end)

test("with the option off nothing is marked or counted, and turning it on brings all of it back", function()
    local ns = ThreeKills()
    ShowPlate(GorvakAt(-1), "nameplate1")
    RevengeTrackerDB.settings.markDishonorable = false
    ns.Changed()
    eq(Hover(GorvakAt(-1)), "(3) You, Mira, Tavish")
    ok(ns.Nameplates.marks.nameplate1.icon.texture:find("Skull", 1, true))
    local item = ns.List.Describe(ns.List.Rows()[1])
    eq(Plain(item.name), "Gorvak Ashmane")
    eq(Plain(item.what), "(3) You, Mira, Tavish")
    for _, pin in ipairs(Mock.ShowMap(1431)) do ok(pin.Icon.texture:find("Skull", 1, true)) end
    Chat()
    DieTo({ GorvakAt(-1) })
    eq(Chat(), "You were killed by Gorvak Ashmane (??) in Duskwood.")
    eq((FlagsOf(Sent()[1])), "d", "still judged and shared: that's the others' choice")
    RevengeTrackerDB.settings.markDishonorable = true
    ns.Changed()
    eq(Hover(GorvakAt(-1)), "(4) You, Mira, Tavish / [x] 3 dishonorable kills")
    ok(ns.Nameplates.marks.nameplate1.icon.texture:find("Crossbones", 1, true))
end)

test("a saved dishonorable kill keeps its mark after a reload", function()
    LoadAddon()
    DieTo({ GorvakAt(-1) })
    LoadAddon(RevengeTrackerDB)
    eq(Hover(GorvakAt(-1)), "(1) You / [x] 1 dishonorable kill")
end)

test("/revenge test and /revenge demo on a ?? player", function()
    LoadAddon()
    Mock.units.target = GorvakAt(-1)
    SlashCmdList.REVENGETRACKER("test")
    eq(Hover(GorvakAt(-1)), "(1) You / [x] 1 dishonorable kill")
    local killer = OnlyKill().killers[1]
    eq(killer.levelHidden, nil, "only the judgement is saved")
    LoadAddon()
    Mock.units.target = GorvakAt(-1)
    SlashCmdList.REVENGETRACKER("demo")
    Mock.keys.shift = true
    eq(Hover(GorvakAt(-1)), "(3) You, Mira, Tavish / [x] 2 dishonorable kills / [x] Mira Thornwood (38) · Duskwood · 1m ago"
       .. " / [x] You (40) · Duskwood · 25m ago / Tavish Reed (49) · Duskwood · 3h ago / Wanted by Mira",
       "the made-up players are placed below the least a ?? can be")
end)
