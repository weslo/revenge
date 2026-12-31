-- MapLink (#36): a [Show on map] link after a death's chat line, a friend's, a guildmate's or
-- your own (#53), to where it happened.
--
-- It's the game's own map pin link (|Hworldmap:map:x:y|h), so a click runs the game's
-- code, not Revenge's: that puts your map waypoint on the spot and opens the world map on
-- it, with a ping, in combat too. Revenge's own code may not open the map in combat (the
-- game's ShowUIPanel refuses addons then), and the map opened, or a waypoint set, from an
-- addon's code carries that addon's taint, which on Forever has blocked the game's own
-- actions later (OpenMap's #295 and #472). Clicking a link Revenge printed also, from
-- Revenge's code, after the game's:
--   - follows the waypoint (the arrow on the minimap and screen) and adds TomTom's, when
--     TomTom is loaded. In combat both wait until it ends, as OpenMap's do;
--   - glides OpenMap's stitched map to the spot, when that's the map showing.
-- The link says where, so it still works once the kill is dismissed or old.
local _, ns = ...

local MapLink = ns.RegisterModule("MapLink", {})
local L = ns.L
local Try = ns.Try

local SCALE = 10000             -- the link's x and y: 0 to 10000 across the map
local NEAR = 0.0005             -- a waypoint this close (0..1) is the link's
local MAX_LINKS = 50            -- links kept for clicks: one per alert this session
local OPENMAP_MAJOR = 1         -- OpenMapAPI's version this is written for

local links = {}                -- "worldmap:map:x:y" -> { mapID, x, y, name }
local order = {}                -- those links, oldest first
local afterCombat               -- the spot to follow once combat ends

local function Remember(data, spot)
    if not links[data] then
        order[#order + 1] = data
        if #order > MAX_LINKS then links[table.remove(order, 1)] = nil end
    end
    links[data] = spot
end

-- The chat link to where a kill happened, or nil when it has no position or the game
-- can't put a waypoint there (the game's link would do nothing).
function MapLink.For(kill)
    local mapID, x, y = kill and kill.mapID, kill and kill.x, kill and kill.y
    -- (x and y are 0..1 already: every way a death comes in checks that)
    if type(mapID) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return nil end
    if not (C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.GetUserWaypointFromHyperlink) then return nil end
    if Try(C_Map.CanSetUserWaypointOnMap, mapID) ~= true then return nil end
    local lx, ly = math.floor(x * SCALE + 0.5), math.floor(y * SCALE + 0.5)
    local data = ("worldmap:%d:%d:%d"):format(mapID, lx, ly)
    -- The game reads it back to the same map, or it isn't a link the game follows.
    local point = Try(C_Map.GetUserWaypointFromHyperlink, data)
    if type(point) ~= "table" or point.uiMapID ~= mapID then return nil end
    Remember(data, { mapID = mapID, x = lx / SCALE, y = ly / SCALE, name = kill.victim and kill.victim.name or "?" })
    return ("|cffffff00|H%s|h[%s]|h|r"):format(data, L.ALERT_MAP_LINK)
end

-- Whether your map waypoint is still on the spot (the game set it on the click).
local function WaypointOn(spot)
    local point = C_Map and C_Map.GetUserWaypoint and Try(C_Map.GetUserWaypoint)
    if type(point) ~= "table" or point.uiMapID ~= spot.mapID or type(point.position) ~= "table" then return false end
    local x, y = ns.AccessibleNumber(point.position.x), ns.AccessibleNumber(point.position.y)
    return x ~= nil and y ~= nil and math.abs(x - spot.x) < NEAR and math.abs(y - spot.y) < NEAR
end

-- The arrow to the spot, and TomTom's waypoint. Out of combat only.
local function Follow(spot)
    local followed = false
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint and WaypointOn(spot) then
        Try(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
        followed = true
    end
    local tomtom = _G.TomTom
    local added = false
    if type(tomtom) == "table" and type(tomtom.AddWaypoint) == "function" then
        added = Try(tomtom.AddWaypoint, tomtom, spot.mapID, spot.x, spot.y,
            { title = L.ALERT_MAP_TITLE:format(spot.name), from = "Revenge" }) ~= nil
    end
    return followed, added
end

-- OpenMap's stitched map, when showing, glides to the spot.
local function Glide(spot)
    local api = _G.OpenMapAPI
    if type(api) ~= "table" or api.major ~= OPENMAP_MAJOR or type(api.IsStitched) ~= "function"
        or type(api.WorldFromMap) ~= "function" or type(api.ShowWorld) ~= "function" then
        return false
    end
    if Try(api.IsStitched) ~= true then return false end
    local u, v = Try(api.WorldFromMap, spot.mapID, spot.x, spot.y)
    if type(u) ~= "number" or type(v) ~= "number" then return false end
    return Try(api.ShowWorld, u, v) == true
end

local function Where(spot)
    return ("%s's death, map %d (%.1f, %.1f)"):format(spot.name, spot.mapID, spot.x * 100, spot.y * 100)
end

-- After the game's own handling of a link click (SetItemRef). Only Revenge's links.
local function Clicked(link)
    local spot = type(link) == "string" and links[link]
    if not spot then return end
    if Try(InCombatLockdown) then
        afterCombat = spot
        ns.Log("alert", "map link: %s, in combat: the arrow and TomTom when it ends", Where(spot))
    else
        afterCombat = nil
        local followed, added = Follow(spot)
        ns.Log("alert", "map link: %s%s%s", Where(spot), followed and ", followed" or ", not followed",
            added and ", TomTom" or "")
    end
    -- The next frame: the map the game opened has shown by then, OpenMap's view with it.
    ns.After(0, function()
        if Glide(spot) then ns.Log("alert", "map link: OpenMap's map moved to the spot") end
    end)
end

function MapLink:OnLogin()
    if type(hooksecurefunc) == "function" and type(SetItemRef) == "function" then
        hooksecurefunc("SetItemRef", function(link)
            local ok, err = pcall(Clicked, link)
            if not ok then ns.Fail("map link error: %s", tostring(err)) end
        end)
    end
    ns.On("PLAYER_REGEN_ENABLED", function()
        local spot = afterCombat
        afterCombat = nil
        if not spot then return end
        local followed, added = Follow(spot)
        ns.Log("alert", "map link: after combat, %s%s%s", Where(spot), followed and ", followed" or ", not followed",
            added and ", TomTom" or "")
    end)
end
