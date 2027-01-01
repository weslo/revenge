-- Demo: /revenge demo stages every CurseForge gallery screenshot on your target, so one
-- player alone can take them all; /revenge demo clear removes it, and so does
-- /revenge test clear. On the target (a player), it adds:
--   - kills by them on you and on two made-up players, Mira Thornwood (a guildmate) and
--     Tavish Reed (a friend): their tooltip reads "(3) You, Mira, Tavish", with the
--     nameplate skull, a row in the list and, on re-targeting, the "is nearby" alert;
--   - a Wanted mark on them by Mira: "Wanted by Mira";
--   - a skull near you on the map for each death, in all three colours;
--   - the alert for Mira's death, once, without " (test)". She's 12 levels below the target,
--     so it's a dishonorable kill (#51), and the target gets that mark everywhere;
--   - a few seconds later, once that popup has faded, the alert that Tavish got revenge on
--     them (#49).
--
-- The made-up players have no GUID, so the game can't say whose they are. Each carries a
-- demoGroup instead ("guild" or "friend"), which Identity.Group reads. That way it needs
-- no guild or friends, and no real player's name ends up in a screenshot.
--
-- It's all local. Everything it adds is marked demo, and its kills test too, so nothing
-- goes to Share and catch-up answers leave it out. Running it again replaces it.
local _, ns = ...

local Demo = ns.RegisterModule("Demo", {})
local L = ns.L
local Identity, Store, Merge, Dishonor = ns.Identity, ns.Store, ns.Merge, ns.Dishonor

-- Each death: whose, how long ago, and where its skull goes from yours (map units, 0..1).
-- The tooltip lists You first, then the others newest first: Mira, then Tavish.
-- The made-up players have a class, for the class colours (#44), and a level from the
-- target's (#45): Mira 12 below, which the game colours grey or green, and Tavish one
-- below, in yellow.
local MIRA = { name = "Mira Thornwood", group = "guild", class = "PRIEST", below = 12 }
local TAVISH = { name = "Tavish Reed", group = "friend", class = "HUNTER", below = 1 }
local DEATHS = {
    { who = "you", ago = 25 * 60, dx = 0, dy = -0.05 },
    { who = MIRA, ago = 60, dx = -0.045, dy = 0.03, alert = true },
    { who = TAVISH, ago = 3 * 3600, dx = 0.045, dy = 0.03 },
}
local MARK_AGO = 2 * 86400
local REVENGE_AFTER = 5         -- seconds; the alert itself waits one more (Alerts.lua)
local EDGE = 0.02               -- skulls stay this far inside the map

local stagings = 0              -- counts them, so only the newest one's revenge shows

local function MadeUp(who, targetLevel)
    local identity = Identity.Make(who.name, nil)
    identity.demoGroup = who.group
    identity.class = who.class
    if targetLevel then identity.level = math.max(1, targetLevel - who.below) end
    return identity
end

local function Near(value, offset)
    if not value then return nil end
    return math.min(1 - EDGE, math.max(EDGE, value + offset))
end

-- Tavish got revenge on the target, unless the demo is gone or staged again by then.
local function StageRevenge(target, level)
    stagings = stagings + 1
    local staging = stagings
    ns.After(REVENGE_AFTER, function()
        if staging ~= stagings then return end
        local kills = {}
        for _, kill in ipairs(ns.Tooltip.RecentKillsBy(target, ns.Now())) do
            if kill.demo then kills[#kills + 1] = kill end
        end
        if #kills > 0 and ns.Alerts then ns.Alerts.Revenge(MadeUp(TAVISH, level), target, kills) end
    end)
end

-- Stages the demo on `target` (an identity). Returns true if it did, and whether the
-- map got its skulls (not when your position can't be read).
function Demo.Stage(target)
    local me = Identity.SelfNow()
    if not (me and target) then return false end
    local mapID, x, y, zone = ns.Deaths.WherePlayerIs()
    local mapped = mapID ~= nil and x ~= nil and y ~= nil
    local now = ns.Now()
    -- A "??" target is at least this far above you, which is enough to place the others.
    local level = target.level or (target.levelHidden and me.level and me.level + Dishonor.GAP) or nil
    local alertFor
    ns.Batch(function()
        Store.RemoveDemo()
        for _, death in ipairs(DEATHS) do
            local victim = death.who == "you" and Identity.Copy(me) or MadeUp(death.who, level)
            local killer = Identity.Copy(target)
            killer.dishonorable = Dishonor.Judge(level, victim.level)
            local kill = Merge.SubmitKill({
                victim = victim,
                killers = { killer },
                at = now - death.ago,
                precision = "exact",
                mapID = mapID, x = mapped and Near(x, death.dx) or nil, y = mapped and Near(y, death.dy) or nil,
                zone = zone,
                sources = { demo = true },
                own = true,
                test = true,
                demo = true,
            })
            if death.alert then alertFor = kill end
        end
        Merge.SubmitWanted({ target = Identity.Copy(target), by = MadeUp(MIRA, level), at = now - MARK_AGO,
                             sources = { demo = true }, own = true, demo = true })
    end)
    ns.Log("demo", "staged on %s, in %s (%s)", target.name, zone or "?", mapped and "with map skulls" or "no position")
    if alertFor then ns.Try(ns.Alerts and ns.Alerts.FriendKilled, alertFor) end
    StageRevenge(target, level)
    return true, mapped
end

-- Removes the demo. Returns true if there was one.
function Demo.Clear()
    if Store.RemoveDemo() == 0 then return false end
    ns.Log("demo", "removed")
    ns.Changed()
    return true
end

-- /revenge demo [clear]
function Demo.Command(rest)
    if rest == "clear" then
        ns.Print(Demo.Clear() and L.DEMO_CLEARED or L.DEMO_NONE)
        return
    end
    local target = Identity.FromUnit("target")
    if not target or Identity.IsSelf(target) then
        ns.Print(L.DEMO_NEED_PLAYER)
        return
    end
    local staged, mapped = Demo.Stage(target)
    if not staged then
        ns.Print(L.DEMO_FAILED)
        return
    end
    ns.Print(L.DEMO_STAGED, target.name or "?")
    if not mapped then ns.Print(L.DEMO_NO_POSITION) end
end
