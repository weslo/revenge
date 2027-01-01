-- Deaths: records your own open-world deaths to enemy players.
--
-- Forever has no combat log for addons. C_DeathRecap lists the last death's hits:
-- sourceGUID, sourceName (first name only), sourceFlags, overkill and timestamp
-- (server time). It may not be ready on the PLAYER_DEAD frame, so it's read again
-- after short delays. Every hostile player in it counts as a killer, unless you left
-- combat after their last hit: the recap can still list hits from a fight long over (#50).
--
-- The game can send PLAYER_DEAD again for the same death, by when you may be on another
-- map (#54). The recap is still that death's then, so each recap is handled only once.
local _, ns = ...

local Deaths = ns.RegisterModule("Deaths", {})
local Try, Accessible, AccessibleString, AccessibleNumber = ns.Try, ns.Accessible, ns.AccessibleString, ns.AccessibleNumber
local Identity = ns.Identity

local TYPE_PLAYER = 0x00000400
local REACTION_HOSTILE = 0x00000040
local RETRY_DELAYS = { 0.3, 1, 2.5 }
local RECAP_MAX_AGE = 90  -- seconds between the newest recap hit and the death
local EXIT_SETTLES = 5    -- seconds before leaving combat counts as the end of a fight

local deathSerial = 0
local leftCombatAt        -- GetTime() when you last left combat, once settled

-- Dying ends combat too, maybe just before PLAYER_DEAD, and so does vanishing with a bleed
-- on you. So leaving combat counts only once you've lived EXIT_SETTLES seconds past it.
local function OnLeftCombat()
    local at = GetTime()
    ns.After(EXIT_SETTLES, function() leftCombatAt = at end)
end

local function IsOpenWorld()
    local inInstance = Try(IsInInstance)
    return not inInstance
end

local function WherePlayerIs()
    local mapID = AccessibleNumber(Try(C_Map.GetBestMapForUnit, "player"))
    local x, y
    if mapID then
        local position = Accessible(Try(C_Map.GetPlayerMapPosition, mapID, "player"))
        if position then
            if position.GetXY then
                x, y = Try(position.GetXY, position)
            else
                x, y = position.x, position.y
            end
            x, y = AccessibleNumber(x), AccessibleNumber(y)
        end
    end
    return mapID, x, y, AccessibleString(Try(GetRealZoneText))
end
Deaths.WherePlayerIs = WherePlayerIs  -- for /revenge demo (Demo.lua)

local function HitTime(entry)
    return AccessibleNumber(Accessible(entry.timestamp))
end

-- The newest hit's time: the one that killed you. Timestamps are expected to be server
-- time; anything else is ignored rather than trusted, so an unexpected unit can't discard
-- real deaths.
local function NewestHit(events)
    local newest
    for _, entry in ipairs(events) do
        local at = HitTime(entry)
        if at and (not newest or at > newest) then newest = at end
    end
    return newest and newest >= 1e9 and newest or nil
end

-- The GUID of the hostile player who dealt a hit, or nil for anything else.
local function HostilePlayer(entry)
    local flags = AccessibleNumber(Accessible(entry.sourceFlags))
    local guid = AccessibleString(entry.sourceGUID)
    if flags and guid and guid:match("^Player%-")
        and bit.band(flags, TYPE_PLAYER) ~= 0 and bit.band(flags, REACTION_HOSTILE) ~= 0 then
        return guid
    end
end

-- Hostile players in the recap, as identities; and how many of their hits were left out as
-- older than outOfCombatFor, the seconds from last leaving combat to the death (nil: not
-- known). A hit with no usable time counts.
local function KillersFromRecap(events, newest, outOfCombatFor)
    local killers, seen, leftOut = {}, {}, 0
    local myFaction = Identity.Self() and Identity.Self().faction
    for _, entry in ipairs(events) do
        local guid, at = HostilePlayer(entry), HitTime(entry)
        if guid and newest and at and outOfCombatFor and newest - at > outOfCombatFor then
            leftOut = leftOut + 1
        elseif guid and not seen[guid] then
            seen[guid] = true
            local killer = Identity.Resolve(Identity.Make(AccessibleString(entry.sourceName), guid))
            -- Their level at the kill (#45): the game's now, ahead of the name cache's, which
            -- can be from long before. A level the game hides ("??") is left unknown, but
            -- says they were far above you (Dishonor.lua).
            local level, class, hidden = Identity.Lookup(guid)
            if killer then
                killer.level = level or (not hidden and killer.level) or nil
                killer.class = killer.class or class
                killer.dishonorable = hidden
            end
            -- Same-faction players (free-for-all areas) aren't grudges.
            if killer and not (myFaction and killer.faction == myFaction) then
                killers[#killers + 1] = killer
            end
        end
    end
    return killers, leftOut
end

local function NotRecorded(why, ...)
    ns.Log("death", "not recorded: " .. why, ...)
end

-- For the diagnostic log: how long before the death you left combat, then each hit with
-- its age, such as "FALLING 0s, Gorvak (enemy player) 1801s".
local function LogRecap(events, newest, outOfCombatFor)
    if not ns.Diagnostics.On() then return end
    local hits = {}
    for i, entry in ipairs(events) do
        local at = HitTime(entry)
        hits[i] = ("%s%s %s"):format(
            AccessibleString(entry.environmentalType) or AccessibleString(entry.sourceName) or "?",
            HostilePlayer(entry) and " (enemy player)" or "",
            newest and at and ("%ds"):format(math.floor(newest - at + 0.5)) or "?")
    end
    ns.Log("death", "recap: left combat %s; hits: %s",
        outOfCombatFor and ("%ds before"):format(math.floor(outOfCombatFor + 0.5)) or "at no known time",
        table.concat(hits, ", "))
end

local function TryRecord(serial, attempt, diedAt, where, outOfCombatFor)
    if serial ~= deathSerial then return end
    local events = C_DeathRecap and Try(C_DeathRecap.HasRecapEvents) and Try(C_DeathRecap.GetRecapEvents)
    local missing = type(events) ~= "table" or #events == 0
    local newest = not missing and NewestHit(events) or nil
    -- The killing hit's second tells one death's recap from another's.
    local recapAt = newest and math.floor(newest)
    local handled = recapAt ~= nil and recapAt == ns.db.lastRecap
    if missing or handled then
        -- A recap already handled is waited on too: this may be a new death, its recap late.
        local delay = RETRY_DELAYS[attempt + 1]
        if delay then
            ns.After(delay, function() TryRecord(serial, attempt + 1, diedAt, where, outOfCombatFor) end)
        else
            NotRecorded(handled and "the same death recap as last time, in %s" or "no death recap in %s", where.zone)
        end
        return
    end
    deathSerial = deathSerial + 1  -- handled: ignore later retries for this death
    ns.db.lastRecap = recapAt or ns.db.lastRecap
    Try(LogRecap, events, newest, outOfCombatFor)
    local killers, leftOut = KillersFromRecap(events, newest, outOfCombatFor)
    if #killers == 0 and leftOut > 0 then
        return NotRecorded("enemy players' hits were all from before you left combat, in %s", where.zone)
    end
    if #killers == 0 then return NotRecorded("no enemy player among the death recap's %d hits, in %s", #events, where.zone) end
    if newest and math.abs(diedAt - newest) > RECAP_MAX_AGE then  -- an old recap
        return NotRecorded("the death recap was %d seconds old", math.floor(math.abs(diedAt - newest)))
    end
    local me = Identity.SelfNow()  -- with the level you died at
    if not me then return NotRecorded("your own name wasn't readable") end
    local kill, new, grew = ns.Merge.SubmitKill({
        victim = me,
        killers = killers,
        at = recapAt or diedAt,
        precision = "exact",
        mapID = where.mapID, x = where.x, y = where.y, zone = where.zone,
        sources = { self = true },
        own = true,
    })
    if not kill then return NotRecorded("killed by %s, a death dismissed earlier", ns.Diagnostics.Names(killers)) end
    ns.Debug("recorded death to %d killer(s)", #killers)
    -- Shared when new, and again when it added to a record of this death from another
    -- addon: the guild and friends get every killer (they merge it by its id).
    local sent = (new or grew) and ns.Try(ns.Share and ns.Share.OwnKill, kill) or 0
    ns.Log("death", "recorded: at level %s, killed by %s%s in %s (map %s, %s), %s; %d messages queued to share",
        tostring(me.level or "?"), ns.Diagnostics.Names(killers), ns.Dishonor.LogText(kill.killers), where.zone, where.mapID, where.x and "with position" or "no position",
        new and "new" or grew and "added to one already known" or "merged with one already known", sent)
    ns.Try(ns.Alerts and ns.Alerts.OwnDeath, kill, new or grew)
end

local function OnPlayerDead()
    if not IsOpenWorld() then
        local _, kind = Try(IsInInstance)
        return NotRecorded("in an instance (%s)", kind)
    end
    deathSerial = deathSerial + 1
    local mapID, x, y, zone = WherePlayerIs()
    TryRecord(deathSerial, 0, ns.Now(), { mapID = mapID, x = x, y = y, zone = zone },
        leftCombatAt and GetTime() - leftCombatAt)
end

-- /revenge test: a kill on you by `killer`, marked as a test. With share, it's also
-- sent to guildmates (/revenge test share); returns how many messages were queued.
function Deaths.RecordTestKill(killer, share)
    local me = Identity.SelfNow()
    if not me then return 0 end
    local mapID, x, y, zone = WherePlayerIs()
    local judged = Identity.Copy(killer)
    judged.dishonorable = killer.levelHidden
    local kill = ns.Merge.SubmitKill({
        victim = me,
        killers = { judged },
        at = ns.Now(),
        precision = "exact",
        mapID = mapID, x = x, y = y, zone = zone,
        sources = { self = true },
        own = true,
        test = true,
    })
    if not (share and kill) then return 0 end
    return ns.Try(ns.Share and ns.Share.OwnKill, kill) or 0
end

function Deaths:OnLogin()
    ns.On("PLAYER_DEAD", OnPlayerDead)
    ns.On("PLAYER_REGEN_ENABLED", OnLeftCombat)
end
