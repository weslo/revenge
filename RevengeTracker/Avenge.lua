-- Avenge (REQ-040, #49): "Tavish got revenge on Gorvak!" Someone running Revenge killed an
-- enemy who recently killed you, a friend or a guildmate.
--
-- Who it's for: whoever landed the killing blow. Your own come from PARTY_KILL, which gives
-- the GUIDs of the killer and the dead; your pet's killing blow is yours too. Only you tell
-- the others (Share.lua), and theirs come in the same way, so nobody reports anyone else's.
--
-- What counts: each client decides from the kills it knows itself. The enemy must have a
-- recent one (the "Show kills for" setting), from before they were killed. A player who is
-- only Wanted doesn't count. With no such kill known, nothing shows.
--
-- How often: once for each avenger and enemy, until that enemy kills one of you again, so
-- killing them over and over isn't news. The times are saved (RevengeTrackerDB.revenges),
-- so that holds after a /reload.
--
-- Nothing else changes: the enemy keeps their skull, count and map pins until those kills
-- expire.
local _, ns = ...

local Avenge = ns.RegisterModule("Avenge", {})
local Identity, Store = ns.Identity, ns.Store
local Try, AccessibleString = ns.Try, ns.AccessibleString

-- A death in the same fight may still be on its way when its killer dies: yours waits for
-- the death recap, a friend's for their message. So a kill with nothing to avenge gets a
-- second look this many seconds later.
local SECOND_LOOK = 2

-- What a kill of `enemy` at `at` avenges: their recent kills up to then, newest first. What
-- /revenge demo staged is never part of it.
local function Avenged(enemy, at)
    local kills = {}
    for _, kill in ipairs(ns.Tooltip.RecentKillsBy(enemy, ns.Now())) do
        if kill.at <= at and not kill.demo then kills[#kills + 1] = kill end
    end
    return kills
end

-- Fills in what the game and the name cache don't know of `enemy` from those kills.
local function LearnFrom(kills, enemy)
    for _, kill in ipairs(kills) do
        for _, killer in ipairs(kill.killers) do
            if Identity.Same(killer, enemy) and killer.name then
                if not enemy.name or (enemy.partial and not killer.partial) then
                    enemy.name, enemy.key, enemy.partial = killer.name, killer.key, killer.partial
                end
                enemy.class = enemy.class or killer.class
            end
        end
    end
end

local function Id(identity) return identity.guid or identity.key end

-- `avenger` killed `enemy` at `at`: alerts if that's revenge. Returns whether it was, and
-- what came of it, for the diagnostic log.
function Avenge.Submit(avenger, enemy, at)
    if not (Id(avenger) and Id(enemy)) or Identity.IsSelf(enemy) then return false, "not an enemy player" end
    local kills = Avenged(enemy, at)
    if #kills == 0 then return false, "no recent kill by them is known here" end
    local pair = Id(avenger) .. "|" .. Id(enemy)
    local last = Store.LastRevenge(pair)
    if last and kills[1].at <= last then return false, "already avenged, and no kill by them since" end
    Store.SetRevenge(pair, at)
    LearnFrom(kills, enemy)
    ns.Try(ns.Alerts and ns.Alerts.Revenge, avenger, enemy, kills)
    return true, ("revenge for %d kills"):format(#kills)
end

---------------------------------------------------------------------------
-- Your own kills
---------------------------------------------------------------------------
local function PlayerGuid(guid)
    guid = AccessibleString(guid)
    return guid and guid:match("^Player%-") and guid or nil
end

-- "you", "your pet", or nil when the killing blow was someone else's.
local function WhoseBlow(attacker)
    local me = Identity.Self()
    if not (attacker and me) then return nil end
    if attacker == me.guid then return "you" end
    if attacker == AccessibleString(Try(UnitGUID, "pet")) then return "your pet" end
    return nil
end

local function LogKill(enemy, blow, outcome)
    ns.Log("kill", "%s, killing blow by %s: %s", Identity.LogName(enemy), blow, outcome)
end

local function OnPartyKill(attackerGUID, targetGUID)
    local guid = PlayerGuid(targetGUID)
    if not guid then return end    -- a creature
    local me, enemy = Identity.SelfNow(), Identity.FromGuid(nil, guid)
    if not (me and enemy) then return end
    local blow = WhoseBlow(AccessibleString(attackerGUID))
    if not blow then return LogKill(enemy, "someone else", "theirs to tell") end
    -- Only the open world counts, as for deaths.
    if Try(IsInInstance) then return LogKill(enemy, blow, "in an instance, so it doesn't count") end
    local at = ns.Now()
    -- Returns true when there's nothing left to find out.
    local function Look()
        local revenge, outcome = Avenge.Submit(me, enemy, at)
        if revenge then
            LogKill(enemy, blow, outcome)
            ns.Try(ns.Share and ns.Share.OwnRevenge, enemy, at)
        end
        return revenge, outcome
    end
    if Look() then return end
    ns.After(SECOND_LOOK, function()
        local revenge, outcome = Look()
        if not revenge then LogKill(enemy, blow, outcome) end
    end)
end

-- For the diagnostic log only: a recent killer who died in view, so a review can tell whether
-- PARTY_KILL came with it, and whose killing blow it said it was.
local function OnUnitDied(unitGUID)
    if not ns.Diagnostics.On() then return end
    local guid = PlayerGuid(unitGUID)
    local enemy = guid and Identity.FromGuid(nil, guid)
    if enemy and #ns.Tooltip.RecentKillsBy(enemy, ns.Now()) > 0 then
        ns.Log("kill", "%s, a recent killer, died in view", Identity.LogName(enemy))
    end
end

function Avenge:OnLogin()
    ns.On("PARTY_KILL", OnPartyKill)
    ns.On("UNIT_DIED", OnUnitDied)
end
