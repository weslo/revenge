-- "Got revenge" (#49): a killing blow on a recent killer, yours or one a guildmate's or
-- friend's Revenge tells you about, and who that enemy had killed.

local function Player(name, surname, guid, class, level)
    return { name = name, surname = surname, guid = guid, class = class, level = level or 40,
             guild = "Dawn Watch", faction = "Alliance" }
end
local ANNA = Player("Anna", "Bright", "Player-1-AAAA0001", "PRIEST")
local MIRA = Player("Mira", "Thornwood", "Player-1-0000MIRA", "MAGE", 34)
local TAVISH = Player("Tavish", "Brightforge", "Player-1-0000TAVI", "WARRIOR", 47)
local ORIN = Player("Orin", "Hale", "Player-1-0000ORIN", "HUNTER", 38)
local SELA = Player("Sela", "Dawn", "Player-1-0000SELA", "ROGUE", 42)
local GORVAK = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41, faction = "Horde" }
local SHAZRA = { name = "Shazra", surname = "Vex", guid = "Player-1-0000SHAZ", class = "HUNTER", level = 39, faction = "Horde" }

local SWORDS = "Interface\\AddOns\\RevengeTracker\\Media\\Swords"

local function Identity(unit)
    local name = unit.name .. " " .. unit.surname
    return { name = name, key = name:lower(), guid = unit.guid, class = unit.class, level = unit.level }
end

-- Revenge logged in as `player`, with everyone else on the guild roster.
local function LoadAs(player, saved)
    local ns = LoadAddon(saved, true)
    Mock.units.player = player
    for _, other in ipairs({ ANNA, MIRA, TAVISH, ORIN, SELA }) do
        if other ~= player then
            Mock.guild[other.guid] = true
            table.insert(Mock.roster, { name = other.name, level = other.level, class = other.class, guid = other.guid })
        end
    end
    Mock.Fire("PLAYER_LOGIN")
    return ns
end

local function See(unit)
    Mock.units.target = unit
    Mock.Fire("PLAYER_TARGET_CHANGED")
    Mock.units.target = nil
end

-- A death `ago` seconds back: `killer` killed `victim`, as this client knows it.
local function Killed(ns, killer, victim, ago, extra)
    local report = { victim = Identity(victim), killers = { Identity(killer) }, at = Mock.now - (ago or 600),
                     precision = "exact", zone = "Duskwood", own = true,
                     sources = victim == Mock.units.player and { self = true } or { revenge = true },
                     origin = victim ~= Mock.units.player and victim.guid .. "#" .. (ago or 600) .. Mock.now or nil }
    for k, v in pairs(extra or {}) do report[k] = v end
    return ns.Merge.SubmitKill(report)
end

-- The player lands the killing blow on `unit`, as their target (or `as`, whoever did it).
local function Kill(unit, as)
    Mock.units.target = unit
    Mock.Fire("PARTY_KILL", as or Mock.units.player.guid, unit.guid)
    Mock.units.target = nil
end

local function Lines()
    local out = {}
    for i, line in ipairs(Mock.chat) do out[i] = line:gsub("^.-: ", "", 1) end
    Mock.chat = {}
    return out
end
local function Chat() return Plain(table.concat(Lines(), " / ")) end

local function ShownPopups(ns)
    local out = {}
    for _, frame in ipairs(ns.Popup.frames) do
        if frame:IsShown() then out[#out + 1] = frame end
    end
    return out
end

-- The V messages sent within `seconds` (default 0), then forgets everything sent.
local function Told(seconds)
    Mock.Advance(seconds or 0)
    local out = {}
    for _, m in ipairs(Mock.sent) do
        if m.text:sub(1, 2) == "V\t" then out[#out + 1] = m end
    end
    Mock.sent = {}
    return out
end

-- `avenger` tells the guild they killed `target`, `ago` seconds back.
local function Message(avenger, target, ago, flags)
    return table.concat({ "V", avenger.name .. " " .. avenger.surname, avenger.guid:sub(8), tostring(Mock.now - (ago or 1)),
                          target.name .. " " .. target.surname, target.guid:sub(8), target.class, target.level or "",
                          flags or "" }, "\t")
end
local function Tells(avenger, target, ago, flags)
    Mock.Deliver(Message(avenger, target, ago, flags), avenger.name)
    Mock.Advance(1)
end

---------------------------------------------------------------------------
-- Your own revenge
---------------------------------------------------------------------------
test("killing a recent killer shows who they had killed, at once, with the swords and no sound", function()
    local ns = LoadAs(ANNA)
    See(GORVAK)
    Killed(ns, GORVAK, ANNA, 7200)
    Killed(ns, GORVAK, MIRA, 600)
    Killed(ns, GORVAK, TAVISH, 60)
    Lines()
    Kill(GORVAK)
    eq(table.concat(Lines(), " / "),
       "You got revenge on |cfffff569Gorvak Ashmane|r (|cffffd10041|r)! |cfffff569Gorvak|r has killed you, "
       .. "|cffc79c6eTavish|r, |cff40c7ebMira|r.", "you first, then the newest; the enemy's level as you saw it")
    local popups = ShownPopups(ns)
    eq(#popups, 1)
    eq(Plain(popups[1].title.text), "You got revenge on Gorvak Ashmane (41)!")
    eq(Plain(popups[1].detail.text), "Gorvak has killed you, Tavish, Mira")
    eq(popups[1].icon.texture, SWORDS)
    eq(popups[1].icon.width, 24)
    eq(table.concat(popups[1].icon.color, " "), "1 0.549 0.431", "in coral")
    eq(#Mock.sounds, 0, "no sound")
    eq(#ns.Tooltip.RecentKillsBy(Identity(GORVAK), Mock.now), 3, "their kills stay")
    ns.Popup.Show("Gorvak Ashmane is nearby", "(1) You")
    eq(ShownPopups(ns)[2].icon.texture, "Interface\\AddOns\\RevengeTracker\\Media\\Skull", "other alerts keep the skull")
end)

test("more than three victims end in how many more; a victim of two kills is named once", function()
    local ns = LoadAs(ANNA)
    for i, victim in ipairs({ MIRA, TAVISH, ORIN, SELA, MIRA }) do Killed(ns, GORVAK, victim, i * 3600) end
    Kill(GORVAK)
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed Mira, Tavish, Orin, +1 more.")
end)

test("an enemy you never saw is named from the kill", function()
    local ns = LoadAs(ANNA)
    Mock.byGuid[GORVAK.guid] = { name = "Gorvak", class = "ROGUE", level = 41 }   -- a first name only
    Killed(ns, GORVAK, MIRA)
    Mock.Fire("PARTY_KILL", ANNA.guid, GORVAK.guid)
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed Mira.")
    ok(Told()[1].text:find("\tGorvak Ashmane\t", 1, true), "for the others too")
end)

test("your pet's killing blow is yours; anyone else's isn't", function()
    local ns = LoadAs(ANNA)
    Mock.units.pet = { name = "Fang", guid = "Pet-0-1-0-1-1-0000000001" }
    Killed(ns, GORVAK, MIRA)
    Kill(GORVAK, TAVISH.guid)
    Kill(GORVAK, "Pet-0-1-0-1-1-0000000002")
    Kill(GORVAK, Mock.SECRET)
    eq(#Told(3), 0, "a group member's kill is theirs to tell")
    eq(#Lines(), 0)
    Kill(GORVAK, Mock.units.pet.guid)
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed Mira.")
    eq(#Told(), 1)
end)

test("killing anyone without a recent kill on one of you is nothing", function()
    local ns = LoadAs(ANNA)
    ns.List.AddByName("Shazra Vex")
    Killed(ns, GORVAK, MIRA, 8 * 86400)
    Lines()
    Told()
    local function Nothing(why)
        eq(#Told(3), 0, why .. ": nothing sent")
        eq(#Lines(), 0, why .. ": no chat line")
        eq(#ShownPopups(ns), 0, why .. ": no popup")
    end
    Kill(SHAZRA)
    Nothing("only Wanted")
    Kill(GORVAK)
    Nothing("their kill has expired")
    Killed(ns, SHAZRA, MIRA)
    Mock.Fire("PARTY_KILL", ANNA.guid, "Creature-0-1-0-1-1-0000000001")
    Nothing("a creature")
    Mock.Fire("PARTY_KILL", ANNA.guid, Mock.SECRET)
    Nothing("hidden by the game")
    Mock.inInstance = true
    Kill(SHAZRA)
    Nothing("in an instance")
    Mock.inInstance = false
    Kill(SHAZRA)
    eq(#Told(30), 1, "and then it counts")
end)

test("a player whose level the game hides shows as ??, to you and to those you tell", function()
    local ns = LoadAs(ANNA)
    Killed(ns, GORVAK, MIRA)
    local boss = { name = "Gorvak", surname = "Ashmane", guid = GORVAK.guid, class = "ROGUE", level = -1 }
    Kill(boss)
    ok(Chat():find("You got revenge on Gorvak Ashmane (??)!", 1, true))
    local told = Told()
    ns = LoadAs(MIRA)
    Killed(ns, GORVAK, MIRA)
    Lines()
    Mock.Deliver(told[1].text, "Anna", "GUILD")
    Mock.Advance(1)
    eq(Chat(), "Anna Bright (40) got revenge on Gorvak Ashmane (??)! Gorvak has killed you.")
end)

---------------------------------------------------------------------------
-- Telling the others
---------------------------------------------------------------------------
test("your message reaches a guildmate, whose own Revenge says who was killed", function()
    local ns = LoadAs(TAVISH)
    Killed(ns, GORVAK, ORIN)
    Kill(GORVAK)
    local told = Told()
    eq(#told, 1)
    eq(told[1].channel, "GUILD")
    eq(told[1].text, table.concat({ "V", "Tavish Brightforge", "1-0000TAVI", tostring(Mock.now), "Gorvak Ashmane",
                                    "1-0000GORV", "ROGUE", "41", "" }, "\t"), "the enemy, and nothing about who they killed")

    -- Mira knows of her own death and Orin's, and Sela's from long ago.
    ns = LoadAs(MIRA)
    Killed(ns, GORVAK, MIRA, 7200)
    Killed(ns, GORVAK, ORIN, 600)
    Killed(ns, GORVAK, SELA, 8 * 86400)
    Lines()
    Mock.Deliver(told[1].text, "Tavish", "GUILD")
    eq(#Lines(), 0, "waits a moment, so a death just before it is told first")
    Mock.Advance(1)
    eq(table.concat(Lines(), " / "),
       "|cffc79c6eTavish Brightforge|r (47) got revenge on |cfffff569Gorvak Ashmane|r (|cff40bf4041|r)! "
       .. "|cfffff569Gorvak|r has killed you, |cffabd473Orin|r.",
       "the avenger's level from the roster; the enemy's in the colour the avenger saw")
    eq(ShownPopups(ns)[1].icon.texture, SWORDS)
    eq(#Mock.sounds, 0)
    eq(#Told(60), 0, "never passed on")
end)

test("if you know of no recent kill by that enemy, you see nothing", function()
    local ns = LoadAs(MIRA)
    Killed(ns, SHAZRA, MIRA)
    Lines()
    Tells(TAVISH, GORVAK)
    eq(#Lines(), 0)
    eq(#ShownPopups(ns), 0)
    eq(count(RevengeTrackerDB.revenges), 0)
    -- A kill that came after: they hadn't killed anyone when Tavish got them.
    Mock.Deliver(Message(TAVISH, GORVAK, 60), "Tavish")
    Killed(ns, GORVAK, ORIN, 30)
    Tells(TAVISH, GORVAK, 60)
    eq(#Lines(), 0, "a kill from after it isn't what was avenged")
end)

test("a message about someone else's kill is dropped, and so is one about you or a broken one", function()
    local ns = LoadAs(MIRA)
    Killed(ns, GORVAK, MIRA)
    Lines()
    Mock.Deliver(Message(TAVISH, GORVAK), "Orin")
    Mock.Deliver(Message(TAVISH, MIRA), "Tavish")
    local good = Message(TAVISH, GORVAK)
    Mock.Deliver(good .. "\textra", "Tavish")
    Mock.Deliver((good:gsub("\t[^\t]*$", "")), "Tavish")
    Mock.Deliver((good:gsub("\tROGUE\t", "\trogue\t")), "Tavish")
    Mock.Deliver(good .. "U!", "Tavish")
    Mock.Advance(1)
    eq(#Lines(), 0)
    Mock.Deliver(good .. "xz", "Tavish")
    Mock.Advance(1)
    eq(#Lines(), 1, "a flag from a newer version is fine")
end)

test("it goes only where you share: each channel's switch counts", function()
    local function Setup(guild, friends, bnet)
        local ns = LoadAddon({ settings = { shareGuild = guild, shareFriends = friends, shareBattleNet = bnet } }, true)
        Mock.units.player = ANNA
        Mock.friendList = { { name = "Mira Thornwood", connected = true, guid = MIRA.guid } }
        Mock.bnFriends = { { gameAccountID = 7, isOnline = true, clientProgram = "WoW", wowProjectID = 18,
                             characterName = "Tavish", factionName = "Alliance", playerGuid = TAVISH.guid } }
        Mock.Fire("PLAYER_LOGIN")
        Mock.Advance(40)
        -- Both friends say hello, so Revenge knows they run it.
        local function Hello(who) return table.concat({ "H", who.name .. " " .. who.surname, who.guid:sub(8), tostring(Mock.now - 60), "v" }, "\t") end
        Mock.Deliver(Hello(MIRA), "Mira Thornwood", "WHISPER")
        Mock.DeliverBN(Hello(TAVISH), 7)
        Killed(ns, GORVAK, MIRA)
        Told(60)
        Lines()
        Kill(GORVAK)
        eq(#Lines(), 1, "you see your own either way")
        local channels = {}
        for _, m in ipairs(Told(5)) do channels[#channels + 1] = m.channel end
        table.sort(channels)
        return table.concat(channels, " ")
    end
    eq(Setup(true, true, true), "BN GUILD WHISPER")
    eq(Setup(false, true, true), "BN WHISPER")
    eq(Setup(true, false, true), "BN GUILD")
    eq(Setup(true, true, false), "GUILD WHISPER")
    eq(Setup(false, false, false), "")
end)

---------------------------------------------------------------------------
-- How often
---------------------------------------------------------------------------
test("once for each avenger and enemy, until that enemy kills one of you again", function()
    local ns = LoadAs(ANNA)
    Killed(ns, GORVAK, MIRA)
    Kill(GORVAK)
    eq(#Told(), 1)
    Lines()
    Mock.Advance(300)
    Kill(GORVAK)
    eq(#Told(3), 0, "again: not sent")
    eq(#Lines(), 0, "and not shown")
    Tells(TAVISH, GORVAK)
    eq(Chat(), "Tavish Brightforge (47) got revenge on Gorvak Ashmane (41)! Gorvak has killed Mira.", "someone else's revenge is another")
    Tells(TAVISH, GORVAK)
    eq(#Lines(), 0, "theirs is told once too")

    local saved = RevengeTrackerDB
    local later = Mock.now
    ns = LoadAs(ANNA, saved)
    Mock.now = later + 600
    Kill(GORVAK)
    eq(#Told(3), 0, "not after a /reload either")
    eq(#Lines(), 0)
    Mock.Advance(60)
    Killed(ns, GORVAK, ORIN, 5)
    Kill(GORVAK)
    eq(#Told(), 1, "they killed again")
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed Orin, Mira.")
end)

test("the same message by two routes, or an older one later, is told once", function()
    local ns = LoadAs(MIRA)
    Killed(ns, GORVAK, MIRA)
    Lines()
    local message = Message(TAVISH, GORVAK, 5)
    Mock.Deliver(message, "Tavish")
    Mock.Deliver(message, "Tavish")
    Mock.Deliver(Message(TAVISH, GORVAK, 60), "Tavish")
    Mock.Advance(1)
    eq(#Lines(), 1)
end)

test("saved times are checked and dropped once no recent kill can be older", function()
    LoadAddon({ revenges = { a = Mock.now and 1 or 1, b = "junk", c = 1795600000 - 29 * 86400 } })
    eq(RevengeTrackerDB.revenges.a, nil, "older than any kill that still shows")
    eq(RevengeTrackerDB.revenges.b, nil, "broken")
    ok(RevengeTrackerDB.revenges.c, "still needed")
    LoadAddon({ revenges = "junk" })
    eq(type(RevengeTrackerDB.revenges), "table")
end)

---------------------------------------------------------------------------
-- Timing
---------------------------------------------------------------------------
test("a death in the same fight that arrives just after you kill its killer still counts", function()
    local ns = LoadAs(ANNA)
    Kill(GORVAK)
    Mock.Advance(1)
    eq(#Lines(), 0)
    Killed(ns, GORVAK, MIRA, 1)
    Mock.Advance(1)
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed Mira.")
    eq(#Told(), 1)
    Mock.Advance(10)
    eq(#Lines(), 0, "once")
end)

test("a kill from after you killed them isn't avenged by it", function()
    local ns = LoadAs(ANNA)
    Kill(GORVAK)
    Mock.Advance(1)
    Killed(ns, GORVAK, MIRA, 0)     -- their poison, a second later
    Mock.Advance(5)
    eq(#Lines(), 0)
    eq(#Told(), 0)
end)

test("it goes out as soon as combat ends, and a long hold in an instance keeps one try going", function()
    local ns = LoadAs(ANNA)
    Killed(ns, GORVAK, MIRA)
    Told(60)
    Mock.inCombat = true
    Kill(GORVAK)
    eq(#Told(5), 0, "not in combat")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(#Told(), 1, "at once, not at the next try up to 30 seconds later")

    Killed(ns, GORVAK, MIRA, 0)
    Mock.Advance(1)
    Kill(GORVAK)
    Mock.inInstance = true
    Mock.sent = {}
    for _ = 1, 20 do Mock.Fire("PLAYER_REGEN_ENABLED") Mock.Advance(1) end
    Mock.Advance(40)
    ok(#Mock.timers <= 3, "fights in there don't pile up tries: " .. #Mock.timers .. " timers")
end)

test("old news isn't sent, and isn't shown if it arrives", function()
    local ns = LoadAs(ANNA)
    Killed(ns, GORVAK, MIRA)
    Told(60)
    Mock.inCombat = true
    Kill(GORVAK)
    Mock.Advance(700)
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(#Told(60), 0, "held for over 10 minutes: dropped")

    ns = LoadAs(MIRA)
    Killed(ns, GORVAK, MIRA, 7200)
    Lines()
    Tells(TAVISH, GORVAK, 3600)
    Tells(TAVISH, GORVAK, -3600)
    eq(#Lines(), 0, "an hour old, or from the future")
    Tells(TAVISH, GORVAK, 300)
    eq(#Lines(), 1, "a few minutes old is fine")
end)

test("a catch-up answer never has it", function()
    local ns = LoadAs(ANNA)
    Killed(ns, GORVAK, ANNA)
    Kill(GORVAK)
    eq(#Told(60), 1)
    Mock.Deliver(table.concat({ "H", "Mira Thornwood", "1-0000MIRA", tostring(Mock.now - 86400), "v" }, "\t"), "Mira")
    Mock.Advance(30)
    local kinds = {}
    for _, m in ipairs(Mock.sent) do kinds[m.text:sub(1, 1)] = true end
    ok(kinds.R, "the answer has your death")
    eq(kinds.V, nil)
end)

---------------------------------------------------------------------------
-- The option, tests, the demo and the log
---------------------------------------------------------------------------
test("with the option off you see none, but yours are still shared", function()
    local ns = LoadAs(ANNA, { settings = { alertRevenge = false } })
    Killed(ns, GORVAK, MIRA)
    Kill(GORVAK)
    Tells(TAVISH, GORVAK)
    eq(#Lines(), 0)
    eq(#ShownPopups(ns), 0)
    eq(#Told(), 1)
end)

test("the popup and chat switches count for it too", function()
    local ns = LoadAs(ANNA, { settings = { alertPopup = false } })
    Killed(ns, GORVAK, MIRA)
    Kill(GORVAK)
    eq(#Lines(), 1)
    eq(#ShownPopups(ns), 0)
    RevengeTrackerDB.settings.alertPopup, RevengeTrackerDB.settings.alertChat = true, false
    Tells(TAVISH, GORVAK)
    eq(#Lines(), 0)
    eq(#ShownPopups(ns), 1)
end)

test("revenge for a test kill alone says so; with a real one too it doesn't", function()
    local ns = LoadAs(ANNA)
    Mock.units.target = GORVAK
    SlashCmdList.REVENGETRACKER("test")
    Lines()
    Kill(GORVAK)
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed you. (test)")
    eq(Plain(ShownPopups(ns)[1].title.text), "You got revenge on Gorvak Ashmane (41)! (test)")
    Mock.Advance(10)
    Killed(ns, GORVAK, MIRA, 1)
    Kill(GORVAK)
    eq(Chat(), "You got revenge on Gorvak Ashmane (41)! Gorvak has killed you, Mira.")
end)

local function Demo(rest)
    Mock.units.target = GORVAK
    SlashCmdList.REVENGETRACKER("demo" .. (rest or ""))
end

test("the demo shows Tavish's revenge once Mira's alert has gone, and never shares or keeps it", function()
    local ns = LoadAs(ANNA)
    Demo()
    Mock.Frames(290)            -- 5.8 seconds: Mira's popup has faded
    Lines()
    eq(#ShownPopups(ns), 0, "the first popup is gone, so each can be a screenshot")
    Mock.Frames(15)
    eq(Chat(), "Tavish Reed (40) got revenge on Gorvak Ashmane (41)! Gorvak has killed you, Mira, Tavish.")
    eq(#ShownPopups(ns), 1)
    eq(ShownPopups(ns)[1].icon.texture, SWORDS)
    eq(#Told(60), 0, "not shared")
    eq(count(RevengeTrackerDB.revenges), 0, "nothing kept")
    eq(#Lines(), 0, "once")
    Kill(GORVAK)
    eq(#Told(5), 0, "killing your target isn't revenge for what the demo staged")
    eq(#Lines(), 0)
end)

test("the demo's revenge doesn't show once it's cleared, and only once when staged twice", function()
    for _, clear in ipairs({ "demo clear", "test clear" }) do
        LoadAs(ANNA)
        Demo()
        Mock.Advance(3)
        SlashCmdList.REVENGETRACKER(clear)
        Lines()
        Mock.Advance(30)
        eq(#Lines(), 0, clear)
    end
    LoadAs(ANNA)
    Demo()
    Mock.Advance(3)
    Demo()
    Lines()
    Mock.Advance(30)
    local _, revenges = table.concat(Lines(), "\n"):gsub("got revenge", "")
    eq(revenges, 1)
end)

test("the log says whose killing blow it was and what came of it", function()
    local ns = LoadAs(ANNA, { settings = { diagnosticLog = true } })
    local function Log(part)
        for _, line in ipairs(RevengeTrackerDB.log) do
            if line:find(part, 1, true) then return line:gsub("^%d+ ", "") end
        end
    end
    See(SHAZRA)
    Kill(SHAZRA)
    Mock.Advance(3)
    eq((Log("kill Shazra")), "kill Shazra Vex (39), killing blow by you: no recent kill by them is known here")
    Killed(ns, GORVAK, MIRA)
    See(GORVAK)
    Kill(GORVAK, TAVISH.guid)
    eq((Log("someone else")), "kill Gorvak Ashmane (41), killing blow by someone else: theirs to tell")
    Mock.Fire("UNIT_DIED", GORVAK.guid)
    eq((Log("died in view")), "kill Gorvak Ashmane (41), a recent killer, died in view")
    Kill(GORVAK)
    eq((Log("revenge for")), "kill Gorvak Ashmane (41), killing blow by you: revenge for 1 kills")
    eq((Log("alert revenge")), "alert revenge: Anna Bright (40) on Gorvak Ashmane (41), who killed Mira (popup, chat)")
    eq((Log("your revenge")), "out your revenge on Gorvak Ashmane: 1 messages queued to guild")
    Tells(TAVISH, GORVAK)
    eq((Log("Tavish Brightforge killed")), "in Tavish Brightforge killed Gorvak Ashmane, by guild: revenge for 1 kills")
    Tells(TAVISH, SHAZRA)
    eq((Log("killed Shazra")), "in Tavish Brightforge killed Shazra Vex, by guild: no recent kill by them is known here")
    local before = #RevengeTrackerDB.log
    Mock.Fire("UNIT_DIED", SHAZRA.guid)
    Mock.Fire("UNIT_DIED", "Creature-0-1-0-1-1-0000000001")
    Mock.Fire("UNIT_DIED", Mock.SECRET)
    eq(#RevengeTrackerDB.log, before, "no line for anyone else's death")
    ok(Log("alerts nearby on, killed on, revenge on"), "the switch is in the session's setup")
end)
