-- How players show: names in class colours (#44), levels as they were at the kill (#45),
-- and no friend or guild tags (#46).

local GORVAK = "|cfffff569Gorvak Ashmane|r"
local GORVAK_UNIT = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41, faction = "Horde" }
-- The game's level colours (QuestDifficultyColors) as colour codes.
local GREY, GREEN, YELLOW, ORANGE, RED = "ff808080", "ff40bf40", "ffffd100", "ffff8040", "ffff1a1a"
local HOSTILE_PLAYER = 0x0548

local function LevelIn(code, level) return ("|c%s%d|r"):format(code, level) end

local function OnlyKill()
    eq(count(RevengeTrackerDB.kills), 1, "one kill")
    local _, kill = next(RevengeTrackerDB.kills)
    return kill
end

-- Forgets every stored kill, indexes too, so the next report is a new one.
local function ClearKills(ns)
    RevengeTrackerDB.kills = {}
    ns.Store.RebuildIndexes()
end

local function KillerNamed(kill, name)
    for _, killer in ipairs(kill.killers) do
        if killer.name == name then return killer end
    end
end

-- Runs fn with a global taken away, and puts it back even if fn fails.
local function Without(name, fn)
    local saved = _G[name]
    _G[name] = nil
    local ok, err = pcall(fn)
    _G[name] = saved
    if not ok then error(err, 0) end
end

---------------------------------------------------------------------------
-- Class colours (#44)
---------------------------------------------------------------------------
test("a name is in its class colour, an addon's CUSTOM_CLASS_COLORS first; with no class known it stays plain", function()
    local ns = LoadAddon()
    local I = ns.Identity
    eq(I.InClassColor({ class = "ROGUE" }, "Gorvak"), "|cfffff569Gorvak|r")
    eq(I.InClassColor({ name = "Nobody" }, "Nobody"), "Nobody", "no class known")
    eq(I.InClassColor({ class = "DRUID" }, "Elra"), "Elra", "a class the game has no colour for")
    CUSTOM_CLASS_COLORS = { ROGUE = { r = 0, g = 0, b = 1 } }
    eq(I.InClassColor({ class = "ROGUE" }, "Gorvak"), "|cff0000ffGorvak|r", "the addon's colour")
    CUSTOM_CLASS_COLORS = nil
    Without("C_ClassColor", function()
        eq(I.InClassColor({ class = "MAGE" }, "Velka"), "|cff40c7ebVelka|r", "RAID_CLASS_COLORS without C_ClassColor")
    end)
end)

test("a class not stored with a player comes from the name cache, then the game", function()
    local ns = LoadAddon()
    ns.db.names["Player-1-0000GORV"] = { n = "Gorvak Ashmane", c = "ROGUE", t = Mock.now }
    Mock.byGuid["Player-1-0000VELK"] = { name = "Velka", class = "MAGE", level = 40 }
    eq(ns.Identity.ClassOf({ guid = "Player-1-0000GORV" }), "ROGUE", "the name cache")
    eq(ns.Identity.ClassOf({ guid = "Player-1-0000VELK" }), "MAGE", "the game's player cache")
    eq(ns.Identity.ClassOf({ guid = "Player-1-0000NONE" }), nil)
    eq(ns.Identity.ClassOf({ class = "HUNTER", guid = "Player-1-0000GORV" }), "HUNTER", "what's stored first")
    -- A shared death's victim comes with no class; it shows in the cache's.
    eq(ns.Identity.VictimText({ victim = { name = "Gorvak Ashmane", guid = "Player-1-0000GORV" }, killers = {} }), GORVAK)
end)

test("the tooltip colours each name in its summary and Wanted lines; You stays plain", function()
    local ns = LoadAddon()
    Mock.units.target = GORVAK_UNIT
    ns.Demo.Stage(ns.Identity.FromUnit("target"))
    local lines = Mock.Hover("target")
    eq(lines[1]:gsub("^|T[^|]*|t ", ""), "(3) You, |cffffffffMira|r, |cffabd473Tavish|r")
    eq(lines[3]:gsub("^|T[^|]*|t ", ""), "Wanted by |cffffffffMira|r")
end)

---------------------------------------------------------------------------
-- Levels and their colours (#45)
---------------------------------------------------------------------------
local function Victim(ns, victim, killerLevels)
    local killers = {}
    for i, level in ipairs(killerLevels) do killers[i] = { name = "Killer " .. i, key = "killer " .. i, level = level } end
    return ns.Identity.VictimText({ victim = victim, killers = killers })
end

test("a victim's level is coloured as the highest-level killer saw it, by the game's own rule", function()
    local ns = LoadAddon()
    local function Shown(level, killerLevels) return Victim(ns, { name = "Mira Thornwood", level = level }, killerLevels) end
    -- The mock's green range is 8, as UnitQuestTrivialLevelRange("player") would give.
    eq(Shown(30, { 60 }), "Mira Thornwood (" .. LevelIn(GREY, 30) .. ")", "30 below: grey")
    eq(Shown(51, { 60 }), "Mira Thornwood (" .. LevelIn(GREY, 51) .. ")", "9 below: grey")
    eq(Shown(52, { 60 }), "Mira Thornwood (" .. LevelIn(GREEN, 52) .. ")", "8 below: green")
    eq(Shown(56, { 60 }), "Mira Thornwood (" .. LevelIn(YELLOW, 56) .. ")", "4 below: yellow")
    eq(Shown(63, { 60 }), "Mira Thornwood (" .. LevelIn(ORANGE, 63) .. ")", "3 above: orange")
    eq(Shown(65, { 60 }), "Mira Thornwood (" .. LevelIn(RED, 65) .. ")", "5 above: red")
    Mock.levelColorCalls = {}
    eq(Shown(30, { 32, 60, 45 }), "Mira Thornwood (" .. LevelIn(GREY, 30) .. ")", "the highest of three killers")
    eq(Mock.levelColorCalls[1][1], 60, "asked from the killer's level")
    eq(Mock.levelColorCalls[1][2], 30, "about the victim's")
end)

test("a level shows plain with no killer's level known, and not at all when the victim's isn't", function()
    local ns = LoadAddon()
    eq(Victim(ns, { name = "Mira Thornwood", level = 30 }, {}), "Mira Thornwood (30)")
    eq(ns.Identity.VictimText({ victim = { name = "Mira Thornwood", level = 30 }, killers = { { name = "Gorvak Ashmane" } } }),
       "Mira Thornwood (30)", "a killer with no level known")
    eq(Victim(ns, { name = "Mira Thornwood" }, { 60 }), "Mira Thornwood")
    local me = ns.Identity.SelfNow()
    eq(Victim(ns, me, { 41 }), "You (" .. LevelIn(YELLOW, 40) .. ")", "you, with your level")
    Without("GetRelativeDifficultyColor", function()
        eq(Victim(ns, { name = "Mira Thornwood", level = 30 }, { 60 }), "Mira Thornwood (30)",
           "plain on a client without the game's level colours")
    end)
end)

test("your death records the level you died at, and each killer's level at the kill", function()
    local ns = LoadAddon()               -- you logged in at 40
    Mock.units.player.level = 41         -- and levelled up since
    -- Gorvak, seen at 35 yesterday, is your target now at 38; Shazra is in the game's player cache.
    ns.db.names["Player-1-0000GORV"] = { n = "Gorvak Ashmane", c = "ROGUE", l = 35, t = Mock.now - 86400 }
    Mock.units.target = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 38, faction = "Horde" }
    Mock.byGuid["Player-1-0000SHAZ"] = { name = "Shazra", class = "HUNTER", level = 39 }
    Mock.recap = {
        { sourceGUID = "Player-1-0000GORV", sourceName = "Gorvak", sourceFlags = HOSTILE_PLAYER, timestamp = Mock.now - 2 },
        { sourceGUID = "Player-1-0000SHAZ", sourceName = "Shazra", sourceFlags = HOSTILE_PLAYER, timestamp = Mock.now - 1 },
    }
    Mock.Fire("PLAYER_DEAD")
    local kill = OnlyKill()
    eq(kill.victim.level, 41, "not the level you logged in with")
    eq(KillerNamed(kill, "Gorvak Ashmane").level, 38, "the target's level now, not the cache's from yesterday")
    eq(KillerNamed(kill, "Shazra").level, 39, "from the game's player cache")
    eq(KillerNamed(kill, "Shazra").class, "HUNTER")
end)

test("a killer whose level the game hides (??) is recorded with none, not an old one", function()
    local ns = LoadAddon()
    ns.db.names["Player-1-0000GORV"] = { n = "Gorvak Ashmane", c = "ROGUE", l = 35, t = Mock.now - 86400 }
    Mock.units.target = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = -1, faction = "Horde" }
    Mock.recap = { { sourceGUID = "Player-1-0000GORV", sourceName = "Gorvak", sourceFlags = HOSTILE_PLAYER, timestamp = Mock.now - 1 } }
    Mock.Fire("PLAYER_DEAD")
    local killer = OnlyKill().killers[1]
    eq(killer.level, nil)
    eq(killer.class, "ROGUE")
end)

test("the game's level for a player now: a unit first, then the roster, friends, Battle.net, its player cache", function()
    local ns = LoadAddon()
    local guid = "Player-1-0000MIRA"
    local Lookup = ns.Identity.Lookup
    eq(Lookup(guid), nil, "nothing knows them")
    Mock.byGuid[guid] = { name = "Mira", class = "PRIEST", level = 30 }
    eq(Lookup(guid), 30, "the game's player cache")
    Mock.bnFriends = { { gameAccountID = 7, playerGuid = guid, characterLevel = 31 } }
    eq(Lookup(guid), 31, "Battle.net")
    Mock.friendList = { { name = "Orin Hale", connected = true, guid = "Player-1-0000ORIN", level = 60 },
                        { name = "Mira Thornwood", connected = true, guid = guid, level = 32 } }
    eq(Lookup(guid), 32, "the friends list")
    Mock.roster = { { name = "Mira Thornwood", level = 33, class = "PRIEST", guid = guid } }
    eq(Lookup(guid), 33, "the guild roster")
    Mock.units.target = { name = "Mira", surname = "Thornwood", guid = guid, class = "PRIEST", level = 34 }
    local level, class = Lookup(guid)
    eq(level, 34, "a unit that is them")
    eq(class, "PRIEST")
    eq(Lookup(nil), nil)
end)

-- Anna Bright's death, from Anna: "K" (just now) or "R" (a catch-up answer), by a rogue of `level`.
local function AnnaKilled(kind, level)
    return table.concat({ kind, "Anna Bright", "1-AAAA0001", "k1", tostring(Mock.now - 30), "1431", "420", "610", "",
                          "Gorvak Ashmane", "1-0000GORV", "ROGUE", tostring(level) }, "\t")
end

-- You're Mira, in Anna's guild; the roster has Anna as a level 38 mage.
local function AsMira()
    local ns = LoadAddon(nil, true)
    Mock.units.player = { name = "Mira", surname = "Thornwood", guid = "Player-1-0000MIRA", faction = "Alliance", level = 30 }
    Mock.Fire("PLAYER_LOGIN")
    Mock.guild["Player-1-AAAA0001"] = true
    Mock.roster = { { name = "Anna Bright", level = 38, class = "MAGE", guid = "Player-1-AAAA0001" } }
    return ns
end

test("a guildmate's death just now takes the level and class the game has for them then", function()
    AsMira()
    Mock.Deliver(AnnaKilled("K", 50), "Anna")
    local kill = OnlyKill()
    eq(kill.victim.level, 38)
    eq(kill.victim.class, "MAGE")
    Mock.Advance(1)
    local line = Mock.chat[1]:gsub("^.-: ", "", 1)
    ok(NoMark(line):find("|cff40c7ebAnna Bright|r (" .. LevelIn(GREY, 38) .. ") was killed by " .. GORVAK .. " (50) in Duskwood.", 1, true),
       line)
end)

test("a catch-up answer gets no level for the victim: it can be days old", function()
    local ns = AsMira()
    Mock.byGuid["Player-1-AAAA0001"] = { name = "Anna", class = "MAGE", level = 38 }
    Mock.Deliver(AnnaKilled("R", 50), "Anna")
    eq(OnlyKill().victim.level, nil, "not the roster's or the game's level now")
    eq(OnlyKill().victim.class, "MAGE", "the class, from the game")
    -- Nor the name cache's, for another catch-up death.
    ClearKills(ns)
    Mock.byGuid["Player-1-AAAA0001"] = nil
    ns.db.names["Player-1-AAAA0001"] = { n = "Anna Bright", c = "MAGE", l = 37, t = Mock.now - 86400 }
    Mock.Deliver(AnnaKilled("R", 50):gsub("\tk1\t", "\tk2\t"), "Anna")
    eq(OnlyKill().victim.level, nil, "not the name cache's")
end)

test("a killer stored without a level gets none later, when the cache learns their full name", function()
    local ns = LoadAddon()
    ns.Merge.SubmitKill({ victim = ns.Identity.SelfNow(), at = Mock.now - 60, precision = "exact", zone = "Duskwood",
                          killers = { { name = "Gorvak", key = "gorvak", guid = "Player-1-0000GORV", partial = true } },
                          sources = { self = true }, own = true })
    Mock.units.target = GORVAK_UNIT       -- seen now, at 41, after the kill
    Mock.Fire("PLAYER_TARGET_CHANGED")
    local killer = OnlyKill().killers[1]
    eq(killer.name, "Gorvak Ashmane", "the full name, learned")
    eq(killer.level, nil, "not the level seen after the kill")
end)

test("another addon's live report gets the victim's level from the game, unless it has one", function()
    local ns = LoadAddon()
    Mock.roster = { { name = "Mira Thornwood", level = 33, class = "PRIEST", guid = "Player-1-0000MIRA" } }
    local function Report(victim)
        return { type = "kill", at = Mock.now - 60, precision = "client", live = true, victim = victim,
                 killers = { { name = "Gorvak Ashmane", class = "ROGUE", level = 41 } }, zone = "Duskwood" }
    end
    RevengeTracker.SubmitForeign({ Report({ name = "Mira Thornwood", guid = "Player-1-0000MIRA" }) }, "revengebook", "Mira", "GUILD")
    eq(OnlyKill().victim.level, 33)
    eq(OnlyKill().victim.class, "PRIEST")
    ClearKills(ns)
    RevengeTracker.SubmitForeign({ Report({ name = "Mira Thornwood", guid = "Player-1-0000MIRA", level = 31 }) },
                                 "revengebook", "Mira", "GUILD")
    eq(OnlyKill().victim.level, 31, "the report's own")
    ClearKills(ns)
    local old = Report({ name = "Mira Thornwood", guid = "Player-1-0000MIRA" })
    old.live = nil
    RevengeTracker.SubmitForeign({ old }, "revengebook", "Mira", "GUILD")
    eq(OnlyKill().victim.level, nil, "none for a report that isn't live")
end)

---------------------------------------------------------------------------
-- The diagnostic log
---------------------------------------------------------------------------
test("the diagnostic log gets names with levels and no colour codes", function()
    local ns = LoadAddon({ settings = { diagnosticLog = true } })
    Mock.units.target = GORVAK_UNIT
    ns.Demo.Stage(ns.Identity.FromUnit("target"))
    Mock.Advance(1)
    Mock.Fire("PLAYER_TARGET_CHANGED")
    Mock.Hover("target")
    local log = table.concat(RevengeTrackerDB.log, "\n")
    ok(log:find("killed: Mira Thornwood (29) by Gorvak Ashmane (41), dishonorable for Gorvak Ashmane in Duskwood", 1, true), "the death alert")
    ok(log:find("nearby: Gorvak Ashmane (41): (3) You, Mira, Tavish · 1 dishonorable · Wanted by Mira", 1, true), "the nearby alert")
    ok(log:find("tooltip Gorvak Ashmane: (3) You, Mira, Tavish · 1 dishonorable · Wanted by Mira", 1, true), "the tooltip")
    -- The log turns "|" into a space, so a colour code would show as " cffabd473".
    ok(not log:find("cff%x%x%x%x%x%x"), "no colour codes")
end)
