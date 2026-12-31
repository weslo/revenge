-- Recording your own deaths from the death recap.

local HOSTILE_PLAYER = 0x0548   -- player type, hostile, player-controlled, outsider
local HOSTILE_NPC = 0x0A48

local function Hit(guid, name, flags, stamp, overkill)
    return { sourceGUID = guid, sourceName = name, sourceFlags = flags, timestamp = stamp, overkill = overkill or -1 }
end

local function Die()
    Mock.Fire("PLAYER_DEAD")
end

test("an open-world death records each hostile player, with full names from the cache", function()
    local ns = LoadAddon()
    -- Seen before the fight, so the cache knows Gorvak's surname.
    Mock.units.target = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE",
                          level = 41, faction = "Horde" }
    Mock.Fire("PLAYER_TARGET_CHANGED")
    Mock.units.target = nil
    Mock.byGuid["Player-1-0000SHAZ"] = { name = "Shazra", class = "HUNTER", level = 39 }
    Mock.recap = {
        Hit("Creature-0-1-2-3-4", "Defias Bandit", HOSTILE_NPC, Mock.now - 9),
        Hit("Player-1-0000SHAZ", "Shazra", HOSTILE_PLAYER, Mock.now - 5),
        Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - 1, 120),
    }
    Die()
    eq(count(RevengeTrackerDB.kills), 1)
    local _, kill = next(RevengeTrackerDB.kills)
    eq(#kill.killers, 2, "two players, the NPC ignored")
    local names = { kill.killers[1].name, kill.killers[2].name }
    table.sort(names)
    eq(names[1], "Gorvak Ashmane", "surname from the cache")
    eq(names[2], "Shazra", "first name only until seen")
    eq(kill.victim.name, "Anna Bright")
    eq(kill.at, Mock.now - 1)
    eq(kill.precision, "exact")
    eq(kill.mapID, 1431)
    eq(kill.x, 0.42)
    eq(kill.zone, "Duskwood")
    ok(kill.own, "own")
end)

test("a recap that's late is read on a retry, once", function()
    local ns = LoadAddon()
    Die()
    eq(count(RevengeTrackerDB.kills), 0, "nothing yet")
    Mock.Advance(0.5)
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now) }
    Mock.Advance(1)
    eq(count(RevengeTrackerDB.kills), 1, "read on the 1 s retry")
    Mock.Advance(5)
    eq(count(RevengeTrackerDB.kills), 1, "later retries don't add more")
end)

test("deaths inside instances are ignored", function()
    local ns = LoadAddon()
    Mock.inInstance = true
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now) }
    Die()
    Mock.Advance(5)
    eq(count(RevengeTrackerDB.kills), 0)
end)

test("deaths to NPCs only record nothing", function()
    local ns = LoadAddon()
    Mock.recap = { Hit("Creature-0-1-2-3-4", "Defias Bandit", HOSTILE_NPC, Mock.now) }
    Die()
    Mock.Advance(5)
    eq(count(RevengeTrackerDB.kills), 0)
end)

test("same-faction players (free-for-all) are skipped", function()
    local ns = LoadAddon()
    Mock.units.target = { name = "Pell", surname = "Oakes", guid = "Player-1-0000PELL", class = "WARRIOR",
                          level = 40, faction = "Alliance" }
    Mock.Fire("PLAYER_TARGET_CHANGED")
    Mock.recap = { Hit("Player-1-0000PELL", "Pell", HOSTILE_PLAYER, Mock.now) }
    Die()
    eq(count(RevengeTrackerDB.kills), 0)
end)

test("an old recap from an earlier death is ignored", function()
    local ns = LoadAddon()
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - 600) }
    Die()
    Mock.Advance(5)
    eq(count(RevengeTrackerDB.kills), 0)
end)

test("a recap with an unexpected time unit still records the death at the death time", function()
    local ns = LoadAddon()
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, 12345.6) }
    Die()
    local _, kill = next(RevengeTrackerDB.kills)
    ok(kill, "recorded")
    eq(kill.at, Mock.now)
end)

test("hidden recap values are skipped without errors", function()
    local ns = LoadAddon()
    Mock.recap = {
        Hit(Mock.SECRET, Mock.SECRET, Mock.SECRET, Mock.SECRET),
        Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now),
    }
    Die()
    eq(count(RevengeTrackerDB.kills), 1)
end)

test("/revenge test records a test kill, and test clear removes it", function()
    local ns = LoadAddon()
    Mock.units.target = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41 }
    SlashCmdList.REVENGETRACKER("test")
    local _, kill = next(RevengeTrackerDB.kills)
    ok(kill and kill.test, "test kill")
    eq(kill.killers[1].name, "Gorvak Ashmane")
    SlashCmdList.REVENGETRACKER("test clear")
    eq(count(RevengeTrackerDB.kills), 0)
end)

-- #33: resurrected, then killed again by the same player.
test("dying again soon after, to the same player, is a second death", function()
    LoadAddon()
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - 1) }
    Die()
    Mock.Advance(48)
    Mock.recap = { Hit("Player-1-0000SKEI", "Skeiron", HOSTILE_PLAYER, Mock.now - 4),
                   Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - 1) }
    Die()
    eq(count(RevengeTrackerDB.kills), 2, "two deaths, 48 seconds apart")
    local sizes = {}
    for _, kill in pairs(RevengeTrackerDB.kills) do sizes[#sizes + 1] = #kill.killers end
    table.sort(sizes)
    eq(sizes[1], 1, "the first by Gorvak alone")
    eq(sizes[2], 2, "the second by Gorvak and Skeiron")
end)

test("the same death recap read twice is still one death", function()
    LoadAddon()
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - 1) }
    Die()
    Mock.Advance(5)
    Die()
    eq(count(RevengeTrackerDB.kills), 1)
end)

test("/revenge test twice on the same player stays one test kill", function()
    LoadAddon()
    Mock.units.target = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41 }
    SlashCmdList.REVENGETRACKER("test")
    Mock.Advance(30)
    SlashCmdList.REVENGETRACKER("test")
    eq(count(RevengeTrackerDB.kills), 1)
end)

test("a real death soon after /revenge test on the same player is a death of its own", function()
    LoadAddon()
    Mock.units.target = { name = "Gorvak", surname = "Ashmane", guid = "Player-1-0000GORV", class = "ROGUE", level = 41 }
    SlashCmdList.REVENGETRACKER("test")
    Mock.units.target = nil
    Mock.Advance(30)
    Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - 1) }
    Die()
    eq(count(RevengeTrackerDB.kills), 2)
    SlashCmdList.REVENGETRACKER("test clear")
    eq(count(RevengeTrackerDB.kills), 1, "test clear leaves the real death")
end)

-- #50: the recap can still list a fight that's long over. A hit from before you last left
-- combat isn't part of this death.
local function LeaveCombat()
    Mock.Fire("PLAYER_REGEN_ENABLED")
end

local function Fall()
    return { event = "ENVIRONMENTAL_DAMAGE", environmentalType = "FALLING", timestamp = Mock.now, overkill = 10 }
end

local function GorvakHit(ago) return Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, Mock.now - ago) end
local function SkeironHit(ago) return Hit("Player-1-0000SKEI", "Skeiron", HOSTILE_PLAYER, Mock.now - ago) end

-- The killers of the only death stored, sorted: "Gorvak, Skeiron"; "nobody" without one.
local function KilledBy()
    ok(count(RevengeTrackerDB.kills) <= 1, "one death at most")
    local _, kill = next(RevengeTrackerDB.kills)
    if not kill then return "nobody" end
    local names = {}
    for i, killer in ipairs(kill.killers) do names[i] = killer.name end
    table.sort(names)
    return table.concat(names, ", ")
end

test("a fall long after a fight isn't the enemy player's kill", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(1800)
    Mock.recap = { Fall(), GorvakHit(1804) }
    Die()
    Mock.Advance(5)
    eq(KilledBy(), "nobody")
    Mock.Advance(60)
    for _, message in ipairs(Mock.sent) do ok(message.text:sub(1, 1) == "H", "only hellos are sent: " .. message.text) end
end)

test("a fall long after a fight isn't the enemy player's kill when the recap is late", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(1800)
    Die()
    Mock.Advance(1)
    Mock.recap = { Fall(), GorvakHit(1805) }
    Mock.Advance(5)
    eq(KilledBy(), "nobody")
end)

test("an NPC's kill long after a fight isn't the enemy player's", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(1800)
    Mock.recap = { Hit("Creature-0-1-2-3-4", "Defias Bandit", HOSTILE_NPC, Mock.now), GorvakHit(1804) }
    Die()
    eq(KilledBy(), "nobody")
end)

test("a later killer doesn't bring in the players of a fight before it", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(600)
    Mock.recap = { SkeironHit(0), GorvakHit(604) }
    Die()
    eq(KilledBy(), "Skeiron")
end)

test("a player from the earlier fight who hits you again is a killer", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(600)
    Mock.recap = { GorvakHit(604), GorvakHit(1), Fall() }
    Die()
    eq(KilledBy(), "Gorvak", "whichever order the recap lists the hits in")
end)

test("falling to your death in a fight is the enemy player's kill", function()
    LoadAddon()
    LeaveCombat()  -- from the fight before this one
    Mock.Advance(600)
    Mock.recap = { Fall(), GorvakHit(3) }
    Die()
    eq(KilledBy(), "Gorvak")
end)

test("while you stay in combat, a hit counts however old it is", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(1800)
    Mock.recap = { Hit("Creature-0-1-2-3-4", "Defias Bandit", HOSTILE_NPC, Mock.now), GorvakHit(600) }
    Die()
    eq(KilledBy(), "Gorvak")
end)

-- Dying ends combat too. Which of the two the game says first isn't known, so both work.
test("combat ending as you die keeps every killer, whichever event comes first", function()
    for _, exitFirst in ipairs({ true, false }) do
        LoadAddon()
        Mock.recap = { GorvakHit(0), SkeironHit(6) }
        if exitFirst then LeaveCombat() end
        Die()
        if not exitFirst then LeaveCombat() end
        Mock.Advance(10)
        eq(KilledBy(), "Gorvak, Skeiron", exitFirst and "combat ends first" or "death comes first")
    end
end)

test("combat ending as you die keeps every killer when the recap is late", function()
    LoadAddon()
    LeaveCombat()
    Die()
    Mock.Advance(2)
    Mock.recap = { GorvakHit(2), SkeironHit(8) }
    Mock.Advance(3)
    eq(KilledBy(), "Gorvak, Skeiron")
end)

test("vanishing just before a bleed kills you keeps every killer", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(3)
    Mock.recap = { GorvakHit(0), SkeironHit(5) }
    Die()
    eq(KilledBy(), "Gorvak, Skeiron")
end)

test("a combat exit too close to the death leaves the one before it in force", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(600)
    LeaveCombat()  -- as you die
    Mock.recap = { SkeironHit(0), GorvakHit(604) }
    Die()
    eq(KilledBy(), "Skeiron")
end)

test("after leaving combat, hits with unusable times still count", function()
    for _, stamp in ipairs({ 12.5, Mock.SECRET }) do
        LoadAddon()
        LeaveCombat()
        Mock.Advance(1800)
        Mock.recap = { Hit("Player-1-0000GORV", "Gorvak", HOSTILE_PLAYER, stamp),
                       Hit("Player-1-0000SKEI", "Skeiron", HOSTILE_PLAYER, stamp == 12.5 and 9000 or Mock.now) }
        Die()
        eq(KilledBy(), "Gorvak, Skeiron")
    end
end)

-- #54: the game can send PLAYER_DEAD again for the same death, after you've changed maps.
local function MoveToDurotar()
    Mock.mapID, Mock.zone = 1411, "Durotar"
end

local function DeathsSent()
    local n = 0
    for _, message in ipairs(Mock.sent) do
        if message.text:sub(1, 1) ~= "H" then n = n + 1 end
    end
    return n
end

test("the same death recap read again on another map is one death, where you died, shared once", function()
    LoadAddon()
    Mock.recap = { GorvakHit(1) }
    Die()
    Mock.Advance(36)
    eq(DeathsSent(), 1, "shared")
    MoveToDurotar()
    Die()
    Mock.Advance(60)
    eq(count(RevengeTrackerDB.kills), 1)
    local _, kill = next(RevengeTrackerDB.kills)
    eq(kill.mapID, 1431)
    eq(kill.zone, "Duskwood")
    eq(kill.x, 0.42)
    eq(DeathsSent(), 1, "not shared again")
end)

test("the same death recap read again after a /reload is one death", function()
    LoadAddon()
    Mock.recap = { GorvakHit(1) }
    Die()
    local recap, now, saved = Mock.recap, Mock.now, RevengeTrackerDB
    LoadAddon(saved)
    Mock.recap, Mock.now = recap, now + 36
    MoveToDurotar()
    Die()
    Mock.Advance(60)
    eq(count(RevengeTrackerDB.kills), 1)
    eq(DeathsSent(), 0, "not shared again")
end)

-- Dying ends combat, so by the second read you left combat when you died, and hits from
-- the fight before would count again.
test("the same death recap read again brings in nobody the first read left out", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(17)
    Mock.recap = { SkeironHit(0), GorvakHit(25) }
    LeaveCombat()  -- as you die
    Die()
    Mock.Advance(36)
    eq(KilledBy(), "Skeiron")
    for _, move in ipairs({ function() end, MoveToDurotar }) do
        move()
        Die()
        Mock.Advance(10)
        eq(KilledBy(), "Skeiron", "in " .. Mock.zone)
    end
    eq(DeathsSent(), 1, "shared once")
end)

test("a death that wasn't an enemy player's stays that way when its recap is read again", function()
    LoadAddon()
    LeaveCombat()
    Mock.Advance(20)
    Mock.recap = { Fall(), GorvakHit(25) }
    Die()
    eq(KilledBy(), "nobody")
    Mock.Advance(36)
    MoveToDurotar()
    Die()
    Mock.Advance(10)
    eq(KilledBy(), "nobody")
end)

test("a second death whose recap is late, still showing the first, is recorded where it happened", function()
    LoadAddon()
    Mock.recap = { GorvakHit(1) }
    Die()
    Mock.Advance(48)
    MoveToDurotar()
    local late = { GorvakHit(1) }
    Die()
    eq(count(RevengeTrackerDB.kills), 1, "the recap is still the first death's")
    Mock.recap = late
    Mock.Advance(5)
    eq(count(RevengeTrackerDB.kills), 2)
    local maps = {}
    for _, kill in pairs(RevengeTrackerDB.kills) do maps[#maps + 1] = kill.mapID end
    table.sort(maps)
    eq(maps[1], 1411, "the second")
    eq(maps[2], 1431, "the first")
end)

test("/revenge test without a player target says so", function()
    local ns = LoadAddon()
    SlashCmdList.REVENGETRACKER("test")
    eq(count(RevengeTrackerDB.kills), 0)
    ok(Mock.chat[#Mock.chat]:find("Target a player first", 1, true), "message")
end)
