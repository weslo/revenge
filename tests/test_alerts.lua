-- Alerts and the popup: killer nearby, friend or guildmate killed.

local function Gorvak() return { name = "Gorvak Ashmane", key = "gorvak ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41 } end
local GORVAK_UNIT = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41, faction = "Horde" }

local function KillOnMe(ns, ago)
    return ns.Merge.SubmitKill({ victim = ns.Identity.Self(), killers = { Gorvak() }, at = Mock.now - (ago or 600),
                                 precision = "exact", zone = "Duskwood", sources = { self = true }, own = true })
end

local function Target(unit)
    Mock.units.target = unit
    Mock.Fire("PLAYER_TARGET_CHANGED")
    Mock.units.target = nil
end

local function Lines()
    local out = {}
    for i, line in ipairs(Mock.chat) do out[i] = line:gsub("^.-: ", "", 1) end
    Mock.chat = {}
    return out
end

local function ShownPopups(ns)
    local out = {}
    for _, frame in ipairs(ns.Popup.frames) do
        if frame:IsShown() then out[#out + 1] = frame end
    end
    return out
end

test("a recent killer coming into view alerts once, then not again for 5 minutes", function()
    local ns = LoadAddon()
    KillOnMe(ns)
    Target(GORVAK_UNIT)
    eq(table.concat(Lines(), " / "), "|cfffff569Gorvak Ashmane|r (41) is nearby: (1) You.", "in class colour, with the level now")
    local popups = ShownPopups(ns)
    eq(#popups, 1)
    eq(popups[1].title.text, "|cfffff569Gorvak Ashmane|r (41) is nearby")
    eq(popups[1].detail.text, "(1) You")
    Target(GORVAK_UNIT)
    Mock.units.mouseover = GORVAK_UNIT
    Mock.Fire("UPDATE_MOUSEOVER_UNIT")
    Mock.Fire("NAME_PLATE_UNIT_ADDED", "mouseover")
    eq(#Lines(), 0, "not again within 5 minutes")
    Mock.Advance(301)
    Mock.Fire("NAME_PLATE_UNIT_ADDED", "mouseover")
    eq(#Lines(), 1, "again later, from a nameplate")
end)

test("a Wanted player alerts too, with who wants them; anyone else doesn't", function()
    local ns = LoadAddon()
    ns.List.AddByName("Darrok Vane")
    Mock.chat = {}
    Target({ name = "Darrok", surname = "Vane", guid = "Player-1-0000DARR", class = "MAGE", level = 30 })
    eq(table.concat(Lines(), " / "), "|cff40c7ebDarrok Vane|r (30) is nearby: Wanted by you.")
    Target({ name = "Brakka", surname = "Stonefist", guid = "Player-1-0000BRAK" })
    eq(#Lines(), 0)
end)

test("no nearby alerts in instances, for hidden players, or when switched off", function()
    local ns = LoadAddon()
    KillOnMe(ns)
    Mock.inInstance = true
    Target(GORVAK_UNIT)
    eq(#Lines(), 0, "instance")
    Mock.inInstance = false
    Target({ name = Mock.SECRET, guid = Mock.SECRET })
    eq(#Lines(), 0, "identity hidden by the game")
    RevengeTrackerDB.settings.alertNearby = false
    Target(GORVAK_UNIT)
    eq(#Lines(), 0, "switched off")
    eq(#ShownPopups(ns), 0)
end)

test("popup only, chat only, and the sound only with the chat line", function()
    local ns = LoadAddon()
    KillOnMe(ns)
    RevengeTrackerDB.settings.alertChat = false
    Target(GORVAK_UNIT)
    eq(#Lines(), 0, "no chat line")
    eq(#ShownPopups(ns), 1, "the popup still")
    eq(#Mock.sounds, 0, "no sound without the chat line")
    RevengeTrackerDB.settings.alertChat = true
    RevengeTrackerDB.settings.alertPopup = false
    Mock.Advance(301)
    ns.Popup.frames[1]:Hide()
    Target(GORVAK_UNIT)
    eq(#Lines(), 1)
    eq(#ShownPopups(ns), 0, "no popup")
end)

test("the popup fades after about 4 seconds, and at once when clicked", function()
    local ns = LoadAddon()
    local frame = ns.Popup.Show("Gorvak Ashmane is nearby", "(1) You")
    local OnUpdate = frame.scripts.OnUpdate
    OnUpdate(frame, 3.9)
    ok(frame:IsShown() and frame:GetAlpha() == 1, "full strength for 4 seconds")
    OnUpdate(frame, 0.5)
    ok(frame:IsShown() and frame:GetAlpha() < 1 and frame:GetAlpha() > 0, "fading")
    OnUpdate(frame, 1)
    eq(frame:IsShown(), false, "gone")
    eq(frame.icon.texture, "Interface\\AddOns\\RevengeTracker\\Media\\Skull", "Revenge's own skull")

    frame = ns.Popup.Show("Mira Thornwood was killed by Gorvak Ashmane", "Duskwood")
    OnUpdate(frame, 1)
    frame:Click()
    OnUpdate(frame, 0.2)
    eq(frame:IsShown(), false, "a click fades it at once")
end)

test("popups stack, three at most", function()
    local ns = LoadAddon()
    for i = 1, 3 do ns.Popup.Show("Alert " .. i) end
    eq(#ShownPopups(ns), 3)
    ns.Popup.frames[1].scripts.OnUpdate(ns.Popup.frames[1], 2)
    ns.Popup.Show("Alert 4")
    eq(#ShownPopups(ns), 3)
    eq(ns.Popup.frames[1].title.text, "Alert 4", "the oldest was reused")
end)

-- How a popup looks (#63), as "background / border / title / icon", each colour in hex.
local function Look(frame)
    local function Hex(color)
        return ("#%02x%02x%02x"):format(math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
                                        math.floor(color[3] * 255 + 0.5))
    end
    local border
    eq(#frame.border, 4, "a strip along each side")
    for i, side in ipairs(frame.border) do
        local now = side:IsShown() and Hex(side.fill) or "none"
        ok(i == 1 or now == border, "all four sides the same")
        border = now
    end
    return ("%s %d%% / %s / %s / %s %s"):format(Hex(frame.background.fill), frame.background.fill[4] * 100 + 0.5,
        border, Hex(frame.title.color), frame.icon.texture:match("[^\\]+$"), Hex(frame.icon.color))
end

local NEARBY = "#0d0d0f 78% / none / #ff8c6e / Skull #ff8c6e"
local KILLED = "#3a100c 90% / #ff8c6e / #ffc4b3 / Skull #ff8c6e"
local REVENGE = "#261b08 90% / #d6a23e / #ffe9b8 / Swords #ffc84a"

test("a kill is red, revenge is gold, and a killer nearby keeps the dark popup", function()
    local ns = LoadAddon()
    local kill = KillOnMe(ns)
    Target(GORVAK_UNIT)
    ns.Alerts.FriendKilled(ns.Merge.SubmitKill({
        victim = { name = "Mira Thornwood", key = "mira thornwood", level = 34 }, killers = { Gorvak() },
        at = Mock.now - 30, precision = "exact", zone = "Duskwood", sources = { guild = true } }))
    Mock.Advance(1)
    ns.Alerts.Revenge(ns.Identity.Self(), Gorvak(), { kill })
    local popups = ShownPopups(ns)
    eq(#popups, 3)
    eq(Look(popups[1]), NEARBY)
    eq(Look(popups[2]), KILLED)
    eq(Look(popups[3]), REVENGE)
end)

test("a dishonorable kill keeps its red crossbones, on the popup of its kind", function()
    local ns = LoadAddon()
    eq(Look(ns.Popup.Show("Nearby", nil, "nearby", "crossbones")), "#0d0d0f 78% / none / #ff8c6e / Crossbones #ff4545")
    eq(Look(ns.Popup.Show("Killed", nil, "killed", "crossbones")), "#3a100c 90% / #ff8c6e / #ffc4b3 / Crossbones #ff4545")
end)

test("a reused popup takes the new alert's look, whichever it had", function()
    local ns = LoadAddon()
    eq(Look(ns.Popup.Show("No look given")), NEARBY)
    ns.Popup.frames[1]:Hide()
    local looks = { nearby = NEARBY, killed = KILLED, revenge = REVENGE }
    for before in pairs(looks) do
        for after, expected in pairs(looks) do
            ns.Popup.Show("Before", nil, before)
            ns.Popup.frames[1]:Hide()
            local frame = ns.Popup.Show("After", nil, after)
            eq(frame, ns.Popup.frames[1], "the same frame")
            eq(Look(frame), expected, before .. ", then " .. after)
            frame:Hide()
        end
    end
end)

---------------------------------------------------------------------------
-- The map link after a killed line: the game's own map pin link to 1431 (0.42, 0.61).
local LINK = " |cffffff00|Hworldmap:1431:4200:6100|h[Show on map]|h|r"

local function GuildKill(id, killers, kind, extra)
    local fields = { kind or "K", "Anna Bright", "1-AAAA0001", id, tostring(Mock.now - 30), "1431", "420", "610",
                     extra or "" }
    for _, k in ipairs(killers) do
        for _, f in ipairs({ k, "", "", "" }) do fields[#fields + 1] = f end
    end
    return table.concat(fields, "\t")
end

test("a guildmate's death just now alerts once; answers and repeats don't", function()
    local ns = LoadAddon(nil, true)
    Mock.units.player = { name = "Mira", surname = "Thornwood", guid = "Player-1-0000MIRA", faction = "Alliance" }
    Mock.Fire("PLAYER_LOGIN")
    Mock.guild["Player-1-AAAA0001"] = true
    Mock.Deliver(GuildKill("k1", { "Gorvak Ashmane" }), "Anna")
    eq(#Lines(), 0, "waits a moment for the rest of the death")
    Mock.Advance(1)
    eq(table.concat(Lines(), " / "), "Anna Bright was killed by Gorvak Ashmane in Duskwood." .. LINK, "no guild tag (#46)")
    eq(ShownPopups(ns)[1].title.text, "Anna Bright was killed by Gorvak Ashmane")
    eq(ShownPopups(ns)[1].detail.text, "Duskwood")
    Mock.Deliver(GuildKill("k1", { "Gorvak Ashmane" }), "Anna")
    Mock.Deliver(GuildKill("k2", { "Shazra Vex" }, "R"), "Anna")
    Mock.Advance(2)
    eq(#Lines(), 0, "a repeat and a catch-up answer don't alert")
    eq(count(RevengeTrackerDB.kills), 2)
end)

test("a death in several messages alerts once, naming its killers", function()
    LoadAddon(nil, true)
    Mock.units.player = { name = "Mira", surname = "Thornwood", guid = "Player-1-0000MIRA", faction = "Alliance" }
    Mock.Fire("PLAYER_LOGIN")
    Mock.Deliver(GuildKill("k5", { "Gorvak Ashmane", "Shazra Vex" }), "Anna")
    Mock.Deliver(GuildKill("k5", { "Velka Duskmantle", "Ruskar Redtusk" }), "Anna")
    Mock.Advance(1)
    eq(table.concat(Lines(), " / "),
       "Anna Bright was killed by Gorvak Ashmane, Shazra Vex, Velka Duskmantle, +1 more in Duskwood." .. LINK)
end)

test("a shared test kill alerts as a test; the alert can be switched off", function()
    LoadAddon(nil, true)
    Mock.units.player = { name = "Mira", surname = "Thornwood", guid = "Player-1-0000MIRA", faction = "Alliance" }
    Mock.Fire("PLAYER_LOGIN")
    Mock.Deliver(GuildKill("k9", { "Gorvak Ashmane" }, "K", "t"), "Anna")
    Mock.Advance(1)
    eq(table.concat(Lines(), " / "), "Anna Bright was killed by Gorvak Ashmane in Duskwood. (test)" .. LINK)
    RevengeTrackerDB.settings.alertFriendKilled = false
    Mock.Deliver(GuildKill("k10", { "Shazra Vex" }), "Anna")
    Mock.Advance(1)
    eq(#Lines(), 0)
end)

---------------------------------------------------------------------------
-- Your own death (#53): one chat line naming every killer, who are quiet as "nearby" until
-- you're alive again. The game says PLAYER_ALIVE when you release too, as a ghost.
---------------------------------------------------------------------------
local HOSTILE_PLAYER = 0x0548
local DARROK_UNIT = { name = "Darrok", surname = "Vane", guid = "Player-1-0000DARR", class = "MAGE", level = 45, faction = "Horde" }

local function Hit(unit, ago)
    return { sourceGUID = unit.guid, sourceName = unit.name, sourceFlags = HOSTILE_PLAYER, timestamp = Mock.now - ago, overkill = -1 }
end

-- The game knows both killers' names, as it does once you've seen them.
local function KnowThem()
    for _, unit in ipairs({ GORVAK_UNIT, DARROK_UNIT }) do Target(unit) end
end

local function DieTo(...)
    Mock.recap = {}
    for i, unit in ipairs({ ... }) do Mock.recap[i] = Hit(unit, i - 1) end
    Mock.dead = true
    Mock.Fire("PLAYER_DEAD")
end

local function Resurrect(event)
    Mock.dead = false
    Mock.Fire(event or "PLAYER_UNGHOST")
end

local function MouseOver(unit)
    Mock.units.mouseover = unit
    Mock.Fire("UPDATE_MOUSEOVER_UNIT")
    Mock.units.mouseover = nil
end

local function ShowPlate(unit, token)
    Mock.units[token] = unit
    Mock.plates[token] = CreateFrame("Frame")
    Mock.Fire("NAME_PLATE_UNIT_ADDED", token)
end

local function PlainLines() return Plain(table.concat(Lines(), " / ")) end

local YOU_DIED = "You were killed by Gorvak Ashmane (41), Darrok Vane (45) in Duskwood." .. Plain(LINK)

test("a death by two players is one chat line naming both, and they're quiet while you're dead", function()
    local ns = LoadAddon()
    KnowThem()
    DieTo(GORVAK_UNIT, DARROK_UNIT)
    eq(PlainLines(), YOU_DIED, "one line, with one map link")
    -- Seen every way there is, as a body, as a ghost, and long past the usual 5 minutes.
    for _, wait in ipairs({ 1, 1, 60, 301 }) do
        Mock.Advance(wait)
        for i, unit in ipairs({ DARROK_UNIT, GORVAK_UNIT }) do
            MouseOver(unit)
            Target(unit)
            ShowPlate(unit, "nameplate" .. i)
        end
        Mock.Fire("PLAYER_ALIVE")  -- released: a ghost, not alive
    end
    eq(#Lines(), 0, "no alert each")
    eq(#ns.Popup.frames, 0, "no popup")
    eq(#Mock.sounds, 0, "no sound")

    eq(count(RevengeTrackerDB.kills), 1, "stored once")
    local _, kill = next(RevengeTrackerDB.kills)
    eq(#kill.killers, 2, "with both killers")
    eq(#Mock.ShowMap(1431), 1, "one skull on the map")
    for _, unit in ipairs({ GORVAK_UNIT, DARROK_UNIT }) do
        Mock.units.target = unit
        local lines = Mock.Hover("target")
        eq(#lines, 1)
        ok(lines[1]:find("(1) You", 1, true), "on each killer's tooltip")
    end
end)

test("a guildmate gets one alert for a death by two players, naming both", function()
    LoadAddon()
    KnowThem()
    Mock.Advance(1)
    Mock.sent = {}
    DieTo(GORVAK_UNIT, DARROK_UNIT)
    Mock.Advance(5)
    local sent = Mock.sent
    eq(#sent, 1, "shared once")

    local ns = LoadAddon(nil, true)
    Mock.units.player = { name = "Mira", surname = "Thornwood", guid = "Player-1-0000MIRA", faction = "Alliance" }
    Mock.Fire("PLAYER_LOGIN")
    Mock.guild["Player-1-AAAA0001"] = true
    Mock.Deliver(sent[1].text, "Anna", sent[1].channel)
    Mock.Advance(5)
    eq(PlainLines(), "Anna Bright was killed by Gorvak Ashmane (41), Darrok Vane (45) in Duskwood." .. Plain(LINK))
    local popups = ShownPopups(ns)
    eq(#popups, 1, "one popup")
    eq(Plain(popups[1].title.text), "Anna Bright was killed by Gorvak Ashmane (41), Darrok Vane (45)")
    for _, unit in ipairs({ GORVAK_UNIT, DARROK_UNIT }) do
        Mock.units.target = unit
        ok(Plain(Mock.Hover("target")[1]):find("(1) Anna", 1, true), "on each killer's tooltip")
    end
end)

test("alive again, each killer alerts when they come into view, then not for 5 minutes", function()
    for _, event in ipairs({ "PLAYER_UNGHOST", "PLAYER_ALIVE" }) do  -- as a ghost, or where you fell
        LoadAddon()
        KnowThem()
        DieTo(GORVAK_UNIT, DARROK_UNIT)
        Mock.Advance(60)
        Lines()
        Resurrect(event)
        Mock.Advance(1)
        eq(#Lines(), 0, "nobody in view")
        MouseOver(DARROK_UNIT)
        eq(PlainLines(), "Darrok Vane (45) is nearby: (1) You.", event)
        Target(GORVAK_UNIT)
        eq(PlainLines(), "Gorvak Ashmane (41) is nearby: (1) You.", event)
        Mock.Advance(299)
        MouseOver(DARROK_UNIT)
        eq(#Lines(), 0, "not again within 5 minutes")
        Mock.Advance(2)
        MouseOver(DARROK_UNIT)
        eq(#Lines(), 1, "again later")
    end
end)

test("a killer whose nameplate was already up when you resurrect alerts then, once", function()
    LoadAddon()
    KnowThem()
    DieTo(GORVAK_UNIT)
    eq(PlainLines(), "You were killed by Gorvak Ashmane (41) in Duskwood." .. Plain(LINK), "a single killer too")
    ShowPlate(GORVAK_UNIT, "nameplate1")
    ShowPlate({ name = "Brakka", surname = "Stonefist", guid = "Player-1-0000BRAK" }, "nameplate2")
    Mock.Advance(30)
    eq(#Lines(), 0)
    Resurrect()
    Mock.Advance(1)
    eq(PlainLines(), "Gorvak Ashmane (41) is nearby: (1) You.")
    eq(#Mock.sounds, 1)
end)

test("while you're dead, a killer from an earlier fight and a Wanted player still alert", function()
    local ns = LoadAddon()
    KnowThem()
    KillOnMe(ns, 3600)
    ns.List.AddByName("Brakka Stonefist")
    Mock.chat = {}
    DieTo(DARROK_UNIT)
    Lines()
    Mock.Advance(1)
    MouseOver(GORVAK_UNIT)
    eq(PlainLines(), "Gorvak Ashmane (41) is nearby: (1) You.")
    MouseOver({ name = "Brakka", surname = "Stonefist", guid = "Player-1-0000BRAK" })
    eq(PlainLines(), "Brakka Stonefist is nearby: Wanted by you.")
    MouseOver(DARROK_UNIT)
    eq(#Lines(), 0, "the one who just killed you doesn't")
end)

test("killed again right after resurrecting, they stay quiet", function()
    LoadAddon()
    KnowThem()
    DieTo(GORVAK_UNIT)
    Mock.Advance(30)
    Resurrect()
    ShowPlate(GORVAK_UNIT, "nameplate1")
    Mock.Advance(0.5)
    Mock.now = Mock.now + 1
    Lines()
    DieTo(DARROK_UNIT, GORVAK_UNIT)
    eq(PlainLines(), "You were killed by Darrok Vane (45), Gorvak Ashmane (41) in Duskwood." .. Plain(LINK))
    Mock.Advance(10)
    MouseOver(GORVAK_UNIT)
    MouseOver(DARROK_UNIT)
    eq(#Lines(), 0)
end)

test("after a /reload while dead, your killers are still quiet until you're alive", function()
    local ns = LoadAddon()
    KnowThem()
    KillOnMe(ns, 7200)
    DieTo(DARROK_UNIT)
    Mock.now = Mock.now + 5
    ns.Deaths.RecordTestKill(Gorvak())  -- newer, but not a death
    LoadAddon(RevengeTrackerDB, true)
    Mock.dead = true
    Mock.Fire("PLAYER_LOGIN")
    Mock.Fire("PLAYER_ENTERING_WORLD", false, true)
    MouseOver(DARROK_UNIT)
    eq(#Lines(), 0, "the newest death's killer")
    MouseOver(GORVAK_UNIT)
    eq(#Lines(), 1, "not an earlier one's")
    Resurrect()
    Mock.Advance(1)
    MouseOver(DARROK_UNIT)
    eq(#Lines(), 1, "alive again")

    -- Logged in alive, nobody is quiet.
    LoadAddon(RevengeTrackerDB, true)
    Mock.Fire("PLAYER_LOGIN")
    Mock.Fire("PLAYER_ENTERING_WORLD", true, false)
    MouseOver(DARROK_UNIT)
    eq(#Lines(), 1)
end)

test("a death only recorded once you're back up doesn't keep its killers quiet", function()
    LoadAddon()
    KnowThem()
    DieTo()  -- the death recap isn't ready
    Mock.Advance(0.5)
    Resurrect("PLAYER_ALIVE")
    Mock.Advance(1.5)  -- past the look at whether you're alive
    Mock.recap = { Hit(GORVAK_UNIT, 0) }
    Mock.Advance(3)
    eq(PlainLines(), "You were killed by Gorvak Ashmane (41) in Duskwood." .. Plain(LINK))
    Mock.units.mouseover = GORVAK_UNIT
    Mock.Fire("UPDATE_MOUSEOVER_UNIT")
    Mock.Advance(1)
    eq(PlainLines(), "Gorvak Ashmane (41) is nearby: (1) You.")
end)

test("your death's line: every killer from another addon's report too, once, and not with chat off", function()
    local ns = LoadAddon()
    KnowThem()
    ns.Merge.SubmitKill({ victim = ns.Identity.Self(), at = Mock.now, precision = "received", zone = "Duskwood",
                          killers = { { name = "Shazra Vex", key = "shazra vex", level = 39 } , Gorvak() },
                          sources = { revengebook = true } })
    DieTo(GORVAK_UNIT, DARROK_UNIT)
    eq(PlainLines(), "You were killed by Shazra Vex (39), Gorvak Ashmane (41), Darrok Vane (45) in Duskwood." .. Plain(LINK))
    Mock.Fire("PLAYER_DEAD")
    eq(#Lines(), 0, "the same death recap read again")
    Mock.Advance(60)
    RevengeTrackerDB.settings.alertChat = false
    DieTo(DARROK_UNIT)
    eq(count(RevengeTrackerDB.kills), 2)
    eq(#Lines(), 0, "chat is off")
    eq(#ns.Popup.frames, 0, "and still no popup")
    Mock.Advance(60)
    RevengeTrackerDB.settings.alertChat = true
    Mock.zone, Mock.position = nil, nil
    DieTo(DARROK_UNIT)
    eq(PlainLines(), "You were killed by Darrok Vane (45).", "no zone or position known")
end)
