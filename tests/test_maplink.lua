-- The [Show on map] link on death alerts (#36): the game's own map pin link, and what a
-- click does. The game's code sets the waypoint and opens the map; Revenge's code only
-- follows it, adds TomTom's, and moves OpenMap's map, and never in combat touches what
-- the game's code does.

local MIRA = { name = "Mira", surname = "Thornwood", guid = "Player-1-0000MIRA", faction = "Alliance" }
local LINE = "Anna Bright was killed by Gorvak Ashmane in Duskwood."
local LINK = "|cffffff00|Hworldmap:1431:4200:6100|h[Show on map]|h|r"

local function GuildKill(id, map, x, y)
    return table.concat({ "K", "Anna Bright", "1-AAAA0001", id, tostring(Mock.now - 30), map or "1431", x or "420",
                          y or "610", "", "Gorvak Ashmane", "", "", "" }, "\t")
end

-- Revenge started as Mira, with the diagnostic log on.
local function Start()
    local ns = LoadAddon({ settings = { diagnosticLog = true } }, true)
    Mock.units.player = MIRA
    Mock.Fire("PLAYER_LOGIN")
    return ns
end

-- Anna's death arrives and alerts. Returns the chat line without "Revenge: ".
local function Alert(id, map, x, y)
    Mock.chat = {}
    Mock.Deliver(GuildKill(id, map, x, y), "Anna")
    Mock.Advance(1)
    local line = Mock.chat[#Mock.chat]
    Mock.chat = {}
    return line and (line:gsub("^.-: ", "", 1))
end

-- The diagnostic log's lines of a kind.
local function Logged(kind)
    local out = {}
    for _, line in ipairs(RevengeTrackerDB.log or {}) do
        local k, text = line:match("^%d+ (%S+) (.*)$")
        if k == kind then out[#out + 1] = text end
    end
    return out
end

local function MapLinkLines()
    local out = {}
    for _, text in ipairs(Logged("alert")) do
        if text:find("^map link") then out[#out + 1] = text end
    end
    return table.concat(out, " / ")
end

local function FakeTomTom()
    TomTom = { points = {} }
    function TomTom:AddWaypoint(mapID, x, y, opts)
        table.insert(self.points, { mapID = mapID, x = x, y = y, title = opts and opts.title, from = opts and opts.from })
        return {}
    end
    return TomTom.points
end

local function FakeOpenMap()
    local fake = { stitched = true, glides = {} }
    OpenMapAPI = {
        major = 1, version = 5,
        IsStitched = function() return fake.stitched end,
        WorldFromMap = function(mapID, x, y) if mapID == 1431 then return 0.3 + x / 10, 0.5 + y / 10 end end,
        ShowWorld = function(u, v, zoom)
            table.insert(fake.glides, { u = u, v = v, zoom = zoom })
            return true
        end,
    }
    return fake
end

test("a death with a position ends its chat line with the game's map pin link to the spot", function()
    Start()
    eq(Alert("k1"), LINE .. " " .. LINK)
    eq(Alert("k2", "1433", "500", "250"),
       "Anna Bright was killed by Gorvak Ashmane in Redridge Mountains. |cffffff00|Hworldmap:1433:5000:2500|h[Show on map]|h|r",
       "each death its own spot")
end)

test("no link without a position, where the game takes no waypoint, or that it doesn't read back", function()
    Start()
    eq(Alert("k1", "1431", "", ""), LINE, "no position")
    Mock.noWaypoint[1431] = true
    eq(Alert("k2"), LINE, "no waypoint on that map")
    Mock.noWaypoint[1431] = nil
    local read = C_Map.GetUserWaypointFromHyperlink
    C_Map.GetUserWaypointFromHyperlink = function() return nil end
    local line = Alert("k3")
    C_Map.GetUserWaypointFromHyperlink = read
    eq(line, LINE, "the game doesn't read it back")
    eq(#Logged("error"), 0, "and nothing errored")
end)

test("a click: the game's own code puts the waypoint there and opens the map on it; Revenge follows it", function()
    Start()
    local points = FakeTomTom()
    eq(Mock.ClickLink(Alert("k1")), "worldmap:1431:4200:6100")
    eq(Mock.shownMap, 1431, "the map opened on Duskwood")
    eq(#Mock.pins, 1, "with Anna's skull")
    ok(Mock.pinged, "and the waypoint's ping")
    eq(Mock.waypoint.uiMapID, 1431)
    eq(Mock.waypoint.position.x, 0.42)
    eq(Mock.waypoint.position.y, 0.61)
    eq(Mock.Whose("SetUserWaypoint"), "game", "the waypoint is the game's doing")
    eq(Mock.Whose("OpenWorldMap"), "game", "and so is the map")
    eq(Mock.superTracked, true, "followed: the arrow")
    eq(#points, 1, "TomTom's waypoint")
    eq(points[1].mapID, 1431)
    eq(points[1].x, 0.42)
    eq(points[1].y, 0.61)
    eq(points[1].title, "Where Anna Bright died")
    eq(points[1].from, "Revenge")
    eq(MapLinkLines(), "map link: Anna Bright's death, map 1431 (42.0, 61.0), followed, TomTom")
    eq(#Mock.blocked, 0)
end)

test("in combat the map still opens, by the game's code; following it and TomTom wait until combat ends", function()
    Start()
    local points = FakeTomTom()
    local line = Alert("k1")
    Mock.inCombat = true
    Mock.ClickLink(line)
    eq(Mock.Whose("OpenWorldMap"), "game in combat", "the game's code opens it in combat")
    eq(Mock.Whose("SetUserWaypoint"), "game in combat")
    eq(#Mock.pins, 1, "the skull shows")
    eq(Mock.Whose("SetSuperTrackedUserWaypoint"), "", "nothing of Revenge's in combat")
    eq(#points, 0, "TomTom waits too")
    Mock.Advance(1)
    eq(#Mock.blocked, 0, "nothing blocked")
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(Mock.Whose("SetSuperTrackedUserWaypoint"), "addon", "followed as combat ends")
    eq(#points, 1)
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(#points, 1, "once")
    eq(MapLinkLines(), "map link: Anna Bright's death, map 1431 (42.0, 61.0), in combat: the arrow and TomTom when it ends"
       .. " / map link: after combat, Anna Bright's death, map 1431 (42.0, 61.0), followed, TomTom")
end)

test("a waypoint you set during the fight isn't taken over as it ends", function()
    Start()
    local points = FakeTomTom()
    local line = Alert("k1")
    Mock.inCombat = true
    Mock.ClickLink(line)
    Mock.waypoint = { uiMapID = 1433, position = { x = 0.5, y = 0.5 } }
    Mock.inCombat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    eq(Mock.superTracked, false, "not followed")
    eq(#points, 1, "TomTom's is its own, so it's added")
    ok(MapLinkLines():find("after combat, Anna Bright's death, map 1431 (42.0, 61.0), not followed, TomTom", 1, true))
end)

test("OpenMap's stitched map glides to the spot once the map has shown; not otherwise", function()
    Start()
    local openmap = FakeOpenMap()
    local line = Alert("k1")
    Mock.ClickLink(line)
    eq(#openmap.glides, 0, "not before the map has shown")
    Mock.Advance(0)
    eq(#openmap.glides, 1)
    eq(openmap.glides[1].u, 0.3 + 0.42 / 10)
    eq(openmap.glides[1].v, 0.5 + 0.61 / 10)
    eq(openmap.glides[1].zoom, nil, "at the zoom it opened at")
    ok(MapLinkLines():find("OpenMap's map moved to the spot", 1, true))

    openmap.stitched = false
    Mock.ClickLink(line)
    Mock.Advance(0)
    eq(#openmap.glides, 1, "not on Blizzard's map")
    openmap.stitched = true
    OpenMapAPI.major = 2
    Mock.ClickLink(line)
    Mock.Advance(0)
    eq(#openmap.glides, 1, "not with an OpenMap API this wasn't written for")
    OpenMapAPI = nil
    Mock.ClickLink(line)
    Mock.Advance(0)
    eq(#Logged("error"), 0, "no OpenMap, no error")
end)

test("in combat OpenMap's map moves too: OpenMap minds its own fights", function()
    Start()
    local openmap = FakeOpenMap()
    local line = Alert("k1")
    Mock.inCombat = true
    Mock.ClickLink(line)
    Mock.Advance(0)
    eq(#openmap.glides, 1)
end)

test("without TomTom or the game's super-tracking, the click still does the game's part", function()
    Start()
    local track = C_SuperTrack
    C_SuperTrack = nil
    local line = Alert("k1")
    local ok1, err = pcall(Mock.ClickLink, line)
    C_SuperTrack = track
    ok(ok1, err)
    eq(Mock.shownMap, 1431)
    eq(#Logged("error"), 0)
    eq(MapLinkLines(), "map link: Anna Bright's death, map 1431 (42.0, 61.0), not followed")
end)

test("someone's map pin, another link, or a link from before a reload does only what the game does", function()
    Start()
    local points = FakeTomTom()
    local line = Alert("k1")                      -- Revenge has a link of its own
    SetItemRef("worldmap:1433:5000:5000", "|Hworldmap:1433:5000:5000|h[Map Pin Location]|h", "LeftButton", DEFAULT_CHAT_FRAME)
    eq(Mock.shownMap, 1433, "the game opened the map on it")
    eq(Mock.superTracked, false, "Revenge doesn't follow it")
    eq(#points, 0)
    SetItemRef("item:2589", "|Hitem:2589|h[Linen Cloth]|h", "LeftButton", DEFAULT_CHAT_FRAME)
    eq(Mock.itemRefs[1], "item:2589")
    eq(MapLinkLines(), "")

    LoadAddon(RevengeTrackerDB, true)
    Mock.units.player = MIRA
    Mock.Fire("PLAYER_LOGIN")
    local after = FakeTomTom()
    Mock.ClickLink(line)
    eq(Mock.shownMap, 1431, "an old line's link still opens the map")
    eq(Mock.superTracked, false, "but Revenge has forgotten it")
    eq(#after, 0)
    eq(MapLinkLines(), "")
end)

test("only the last 50 links are kept", function()
    Start()
    local first = Alert("k0", "1431", "100", "100")
    local last
    for i = 1, 50 do last = Alert("k" .. i, "1431", tostring(100 + i), "100") end
    Mock.ClickLink(first)
    eq(Mock.superTracked, false, "the oldest is forgotten")
    Mock.ClickLink(last)
    eq(Mock.superTracked, true)
end)

test("no chat line, no link: with chat alerts off, the popup alone shows", function()
    Start()
    RevengeTrackerDB.settings.alertChat = false
    eq(Alert("k1"), nil)
    ok(Logged("alert")[1]:find("(popup)", 1, true), Logged("alert")[1])
end)
