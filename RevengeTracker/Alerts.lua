-- Alerts (REQ-008, REQ-009, REQ-019, REQ-038, REQ-040): three optional alerts, all on by
-- default.
--   - Killer nearby: a recent killer or a Wanted player shows up on a nameplate, as your
--     target or under the mouse. At most once every 5 minutes per player, open world only.
--     The players who just killed you wait until you're alive again (#53).
--   - Friend or guildmate killed: their death was just shared (not a catch-up answer).
--     Once per death.
--   - Revenge: you, a friend or a guildmate killed a recent killer (Avenge.lua), with who
--     that enemy had killed. Never with a sound.
-- Each shows as the small popup (Popup.lua) and/or a chat line. The sound is for the
-- killer-nearby chat line and can be switched off. Your own death to enemy players is a
-- chat line only, naming them all. A death's chat line ends with a [Show on map] link to
-- where it happened, when it has a position (MapLink.lua). A dishonorable kill says so and
-- marks who did it; a killer with any shows up with the mark and how many (Dishonor.lua).
local _, ns = ...

local Alerts = ns.RegisterModule("Alerts", {})
local L = ns.L
local Identity, Store, Dishonor = ns.Identity, ns.Store, ns.Dishonor
local Try = ns.Try

local NEARBY_COOLDOWN = 300
local KILLED_DELAY = 1          -- lets the other parts of a death split over messages arrive
local ALIVE_SETTLES = 1         -- seconds after the game says you're alive, or a ghost, to look which
local MAX_KILLER_NAMES = 3
-- A short map ping (SoundKitConstants, loaded on Forever): quieter than a raid warning.
local NEARBY_SOUND = SOUNDKIT and SOUNDKIT.MAP_PING

local lastNearby = {}           -- player GUID or key -> time of their last alert
local yourDeath                 -- the kill you're dead from, until you're alive again

local function Setting(key) return Store.Setting(key) == true end

-- Shows an alert, with the popup's look, and its icon when it isn't the look's own
-- (Popup.lua). Returns how it showed ("popup, chat, sound"), for the diagnostic log.
local function Show(title, detail, chat, sound, look, icon)
    local how = {}
    if Setting("alertPopup") and ns.Popup then
        how[#how + 1] = ns.Try(ns.Popup.Show, title, detail, look, icon) and "popup" or "popup failed"
    end
    if Setting("alertChat") then
        ns.Print(chat)
        how[#how + 1] = "chat"
        if sound and NEARBY_SOUND and Setting("alertSound") then
            Try(PlaySound, NEARBY_SOUND, "SFX")
            how[#how + 1] = "sound"
        end
    end
    return #how > 0 and table.concat(how, ", ") or "not shown: popup and chat are both off"
end

local function IsKiller(kill, identity)
    for _, killer in ipairs(kill.killers) do
        if Identity.Same(killer, identity) then return true end
    end
    return false
end

-- Once you're alive again, your killers can alert. The ones already in view do now: a
-- nameplate that showed up while you were dead doesn't show up again.
local function OnAlive()
    ns.After(ALIVE_SETTLES, function()
        local death = yourDeath
        if not death or Try(UnitIsDeadOrGhost, "player") then return end
        yourDeath = nil
        local units = { "target", "mouseover" }
        for unit in pairs(ns.Nameplates.units) do units[#units + 1] = unit end
        for _, unit in ipairs(units) do
            local identity = Identity.FromUnit(unit)
            if identity and IsKiller(death, identity) then Alerts.Seen(identity) end
        end
    end)
end

-- A player came into view. Returns true if it alerted. Their name is in class colour, with
-- their level now; so are the names in what they have against them (#44, #45).
function Alerts.Seen(identity)
    if not (identity and Setting("alertNearby")) or Try(IsInInstance) then return false end
    if Identity.IsSelf(identity) then return false end
    -- They're still standing over you: an alert each would read as a kill each (#53).
    if yourDeath and IsKiller(yourDeath, identity) then
        -- Alive, and no event has said so (a death recorded only after you got up).
        if not Try(UnitIsDeadOrGhost, "player") then OnAlive() end
        return false
    end
    local id = identity.guid or identity.key
    local now = ns.Now()
    if not id or (lastNearby[id] and now - lastNearby[id] < NEARBY_COOLDOWN) then return false end
    -- What they have against them: "(5) You, Mira, +1 more · 2 dishonorable · Wanted by Mira".
    local summary, dishonorable = ns.Tooltip.Summary(identity, now, true)
    if not summary then return false end
    lastNearby[id] = now
    local name = Identity.NameText(identity)
    local how = Show(L.ALERT_NEARBY:format(name), summary, L.ALERT_NEARBY_CHAT:format(name, summary), true,
        "nearby", dishonorable > 0 and "crossbones")
    ns.Log("alert", "nearby: %s: %s (%s)", Identity.LogName(identity), (ns.Tooltip.Summary(identity, now)), how)
    return true
end

-- A death's chat line with the game's own map pin link to where it happened (MapLink.lua),
-- when there's a position. Returns the line, and whether it has the link.
local function WithMapLink(chat, kill)
    local link = ns.MapLink and Try(ns.MapLink.For, kill)
    if link then return chat .. " " .. link, true end
    return chat, false
end

-- "You were killed by Gorvak Ashmane (55)." and, when it was, " Dishonorable kill."
local function WithVerdict(chat, kill)
    if not Dishonor.Any(kill) then return chat end
    return chat .. " " .. Dishonor.InColor(L.DISHONORABLE_KILL) .. "."
end

-- You just died to enemy players (Deaths.lua): one chat line naming them all, and no popup
-- or sound, since you know. `news` is false when this death was already recorded.
function Alerts.OwnDeath(kill, news)
    yourDeath = kill
    if not news then return end
    local killers, zone = Identity.KillersText(kill.killers, MAX_KILLER_NAMES), kill.zone
    local chat, linked = WithMapLink(WithVerdict(zone and L.ALERT_YOU_KILLED_CHAT_ZONE:format(killers, zone)
        or L.ALERT_YOU_KILLED_CHAT:format(killers), kill), kill)
    local how = "not shown: chat is off"
    if Setting("alertChat") then
        ns.Print(chat)
        how = linked and "chat with a map link" or "chat"
    end
    ns.Log("alert", "your death: by %s%s in %s (%s)",
        Identity.KillersText(kill.killers, MAX_KILLER_NAMES, true), Dishonor.LogText(kill.killers), zone or "?", how)
end

-- A friend's or guildmate's death just arrived (Share.lua), as stored after the merge.
-- The victim shows with the level they had then, coloured by the level gap to their
-- killer; the killers with theirs (#45).
function Alerts.FriendKilled(kill)
    if not (kill and Setting("alertFriendKilled")) or Identity.IsSelf(kill.victim) then return end
    ns.After(KILLED_DELAY, function()
        local victim = Identity.VictimText(kill)
        local killers = Identity.KillersText(kill.killers, MAX_KILLER_NAMES)
        local zone, dishonorable = kill.zone, Dishonor.Any(kill)
        -- A test kill says so; the demo's (Demo.lua) is staged for a screenshot, so it doesn't.
        local test = kill.test and not kill.demo and L.ALERT_TEST or ""
        local title = L.ALERT_KILLED:format(victim, killers) .. test
        local chat, linked = WithMapLink(WithVerdict(zone and L.ALERT_KILLED_CHAT_ZONE:format(victim, killers, zone)
            or L.ALERT_KILLED_CHAT:format(victim, killers), kill) .. test, kill)
        -- Below the title: "Duskwood · Dishonorable kill", or what there is of it.
        local detail = zone
        if dishonorable then
            detail = (zone and zone .. " · " or "") .. Dishonor.InColor(L.DISHONORABLE_KILL)
        end
        local how = Show(title, detail, chat, false, "killed", dishonorable and "crossbones")
        if linked then how = how:gsub("chat", "chat with a map link", 1) end
        ns.Log("alert", "killed: %s by %s%s in %s%s (%s)", Identity.LogName(kill.victim),
            Identity.KillersText(kill.killers, MAX_KILLER_NAMES, true), Dishonor.LogText(kill.killers), zone or "?",
            kill.demo and ", the demo" or kill.test and ", a test" or "", how)
    end)
end

-- `avenger` (you, or someone whose Revenge just said so) killed `enemy`, who recently killed
-- the victims of `kills`, newest first (Avenge.lua). The enemy's level is coloured as the
-- avenger saw it. Yours shows at once. Anyone else's waits as a death does, so a death just
-- before it is told first.
function Alerts.Revenge(avenger, enemy, kills)
    if not Setting("alertRevenge") then return end
    local yours = Identity.IsSelf(avenger)
    local function Tell()
        local who = yours and L.YOU or Identity.NameText(avenger)
        local whom = Identity.SeenText(enemy, avenger.level)
        local killed = L.ALERT_REVENGE_DETAIL:format(Identity.ShortText(enemy), ns.Tooltip.VictimsText(kills, true))
        -- On test kills alone it says so, as their own alert does.
        local test, demo = true, false
        for _, kill in ipairs(kills) do
            test, demo = test and kill.test, demo or kill.demo
        end
        local suffix = test and not demo and L.ALERT_TEST or ""
        local how = Show(L.ALERT_REVENGE:format(who, whom) .. suffix, killed,
            L.ALERT_REVENGE_CHAT:format(who, whom, killed) .. suffix, false, "revenge")
        ns.Log("alert", "revenge: %s on %s, who killed %s%s (%s)", Identity.LogName(avenger), Identity.LogName(enemy),
            ns.Tooltip.VictimsText(kills), demo and ", the demo" or test and ", a test" or "", how)
    end
    if yours then Tell() else ns.After(KILLED_DELAY, Tell) end
end

local function Check(unit)
    if not Setting("alertNearby") then return end
    Alerts.Seen(Identity.FromUnit(unit))
end

-- Your newest recorded death, for a login or /reload while dead. If something else has killed
-- you since, that death's killers only wait until you're alive too.
local function NewestOwnDeath()
    local me, newest = Identity.Self(), nil
    for _, kill in ipairs(me and Store.KillsByVictim(me.key) or {}) do
        if kill.sources.self and not kill.test and (not newest or kill.at > newest.at) then newest = kill end
    end
    return newest
end

function Alerts:OnLogin()
    ns.On("NAME_PLATE_UNIT_ADDED", Check)
    ns.On("PLAYER_TARGET_CHANGED", function() Check("target") end)
    ns.On("UPDATE_MOUSEOVER_UNIT", function() Check("mouseover") end)
    -- PLAYER_ALIVE: resurrected where you fell, but also released, and so a ghost.
    ns.On("PLAYER_ALIVE", OnAlive)
    ns.On("PLAYER_UNGHOST", OnAlive)
    ns.On("PLAYER_ENTERING_WORLD", function(login, reload)
        if (login or reload) and Try(UnitIsDeadOrGhost, "player") then yourDeath = NewestOwnDeath() end
    end)
end
