-- Identity: who a player is, as a stable key, and a cache that learns full names.
--
-- An identity is { name = "First Last", key = "first last", guid = "Player-...",
--   class = "ROGUE", level = 41, guild = "Bloodfang Raiders", faction = "Horde",
--   partial = true when only the first name is known,
--   levelHidden = true on a unit right now whose level the game shows you as "??" }.
--
-- Forever's death recap gives only an enemy's first name, so full names come from
-- the cache, filled from nameplates, the target and the mouseover.
local _, ns = ...

local Identity = ns.RegisterModule("Identity", {})
local Try, AccessibleString, AccessibleNumber = ns.Try, ns.AccessibleString, ns.AccessibleNumber

-- "  Gorvak-Ashmane " / "gorvak  ashmane" -> "gorvak ashmane"
function Identity.Key(name)
    if type(name) ~= "string" then return nil end
    local key = name:gsub("%-", " "):gsub("%s+", " "):match("^%s*(.-)%s*$"):lower()
    if key == "" then return nil end
    return key
end

local function FirstWord(key)
    return key and key:match("^(%S+)")
end

local function IsFullName(name)
    return type(name) == "string" and name:find("%s") ~= nil
end

-- Full name of a unit ("First Last" on Forever), or nil.
local function UnitFullNameText(unit)
    local first, second = Try(UnitFullName, unit)
    first, second = AccessibleString(first), AccessibleString(second)
    if first and second and Try(RegionalUniqueNamesEnabled) then
        return first .. " " .. second
    end
    local full = AccessibleString(Try(GetUnitName, unit, true))
    if full then return (full:gsub("%-", " ")) end
    return first
end

function Identity.Make(name, guid)
    local key = Identity.Key(name)
    if not key and not guid then return nil end
    return { name = name, key = key, guid = guid, partial = not IsFullName(name) or nil }
end

-- A level as the game gave it (1 to 100), or nil: unknown, hidden ("??" is -1) or secret.
local function ValidLevel(level)
    level = AccessibleNumber(level)
    if not level or level < 1 or level > 100 or level ~= math.floor(level) then return nil end
    return level
end

-- Identity of a player unit right now, or nil (not a player, or hidden).
function Identity.FromUnit(unit)
    if not Try(UnitIsPlayer, unit) then return nil end
    local name = UnitFullNameText(unit)
    local guid = AccessibleString(Try(UnitGUID, unit))
    local identity = Identity.Make(name, guid)
    if not identity then return nil end
    local _, classFile = Try(UnitClass, unit)
    identity.class = AccessibleString(classFile)
    local level = AccessibleNumber(Try(UnitLevel, unit))
    identity.level, identity.levelHidden = ValidLevel(level), level == -1 or nil
    identity.guild = AccessibleString(Try(GetGuildInfo, unit))
    identity.faction = AccessibleString(Try(UnitFactionGroup, unit))
    return identity
end

function Identity.Self()
    if not Identity.self then Identity.self = Identity.FromUnit("player") end
    return Identity.self
end

-- A copy of you with your level right now. Self() is read once, at login, so its level
-- is the one you logged in with; a death records the level you died at (#45).
function Identity.SelfNow()
    local me = Identity.Self()
    if not me then return nil end
    local copy = Identity.Copy(me)
    copy.level = ValidLevel(Try(UnitLevel, "player")) or copy.level
    return copy
end

function Identity.IsSelf(identity)
    local me = Identity.Self()
    if not (me and identity) then return false end
    if me.guid and identity.guid then return me.guid == identity.guid end
    return me.key ~= nil and me.key == identity.key
end

---------------------------------------------------------------------------
-- Name cache
---------------------------------------------------------------------------
-- Remembers what a seen player looks like; upgrades stored partial identities.
-- Nameplates appear often in busy places, so a player seen in the last 30 seconds
-- is skipped, and entries are updated in place.
local OBSERVE_INTERVAL = 30

local function Observe(unit)
    if not Try(UnitIsPlayer, unit) then return end
    local guid = AccessibleString(Try(UnitGUID, unit))
    if not guid then return end
    local names, now = ns.db.names, ns.Now()
    local entry = names[guid]
    if entry and now - entry.t < OBSERVE_INTERVAL and IsFullName(entry.n) then return end
    local identity = Identity.FromUnit(unit)
    if not (identity and identity.name) then return end
    local learnedFullName = IsFullName(identity.name) and not (entry and IsFullName(entry.n))
    if not entry then
        entry = {}
        names[guid] = entry
    end
    entry.n = identity.name
    entry.c = identity.class or entry.c
    entry.l = identity.level or entry.l
    entry.g = identity.guild or entry.g
    entry.f = identity.faction or entry.f
    entry.t = now
    if learnedFullName then ns.Merge.UpgradeIdentity(guid, Identity.Key(identity.name)) end
end

-- A cached player by name key: their GUID and cache entry, or nil. Scans the whole
-- cache, so it's for user actions like Add by name, not for every frame.
function Identity.FindByName(key)
    if not key then return nil end
    for guid, entry in pairs(ns.db.names) do
        if type(entry) == "table" and Identity.Key(entry.n) == key then return guid, entry end
    end
end

-- Leaves out levelHidden: it's about you and them right now, not for keeping.
function Identity.Copy(identity)
    local copy = {}
    for field, value in pairs(identity) do copy[field] = value end
    copy.levelHidden = nil
    return copy
end

-- Fills in an identity from the cache and GetPlayerInfoByGUID. With keepLevel, its level
-- is left as it is: a death's players keep the level they had then, or none (#45), not
-- one the cache or the game has from another time.
function Identity.Resolve(identity, keepLevel)
    if not identity then return nil end
    local guid = identity.guid
    if guid then
        local cached = ns.db.names[guid]
        if cached then
            if identity.partial and IsFullName(cached.n) then
                identity.name, identity.key, identity.partial = cached.n, Identity.Key(cached.n), nil
            end
            identity.class = identity.class or cached.c
            if not keepLevel then identity.level = identity.level or cached.l end
            identity.guild = identity.guild or cached.g
            identity.faction = identity.faction or cached.f
        end
        if not identity.class or not identity.name or (not identity.level and not keepLevel) then
            local _, classFile, _, _, _, name, _, level = Try(GetPlayerInfoByGUID, guid)
            identity.class = identity.class or AccessibleString(classFile)
            if not keepLevel then identity.level = identity.level or ValidLevel(level) end
            if not identity.name then
                identity.name = AccessibleString(name)
                identity.key = Identity.Key(identity.name)
                identity.partial = not IsFullName(identity.name) or nil
            end
        end
    end
    return identity
end

-- Whether two identities are the same player. A first name alone matches a full
-- name only when they share it and no GUIDs disagree.
function Identity.Same(a, b)
    if not (a and b) then return false end
    if a.guid and b.guid then return a.guid == b.guid end
    if not (a.key and b.key) then return false end
    if a.key == b.key then return true end
    if a.partial or b.partial then return FirstWord(a.key) == FirstWord(b.key) end
    return false
end

-- Whether the name the game gives a message's sender fits a player's name key. The game
-- gives "Name", "Name-Realm", "Name-Surname" or "Name Surname": the first name must
-- match, and a surname too when the game gives one after a space.
function Identity.SenderIs(sender, key)
    if type(sender) ~= "string" or type(key) ~= "string" then return false end
    local name = AccessibleString(Try(Ambiguate, sender, "none")) or sender
    local first, rest = name:match("^(%S+)%s+(.+)$")
    if first then
        return Identity.Key(first .. " " .. (rest:match("^([^%-]+)") or rest)) == key
    end
    return Identity.Key(name:match("^([^%-]+)") or name) == key:match("^(%S+)")
end

-- Short display name: the first name, or "You".
function Identity.ShortName(identity)
    if Identity.IsSelf(identity) then return ns.L.YOU end
    local name = identity.name or "?"
    return name:match("^(%S+)") or name
end

-- Whose this is: "you", "guild", "friend" (in-game or Battle.net), or nil.
function Identity.Group(identity)
    if not identity then return nil end
    if Identity.IsSelf(identity) then return "you" end
    -- A made-up player from /revenge demo (Demo.lua) says whose it plays.
    local demo = identity.demoGroup
    if demo == "guild" or demo == "friend" then return demo end
    local guid = identity.guid
    if not guid then return nil end
    if Try(IsGuildMember, guid) then return "guild" end
    if C_FriendList and Try(C_FriendList.IsFriend, guid) then return "friend" end
    if C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID
        and type(ns.Accessible(Try(C_BattleNet.GetGameAccountInfoByGUID, guid))) == "table" then
        return "friend"
    end
    return nil
end

---------------------------------------------------------------------------
-- A player's level and class right now (#45), from whatever the game has on them
---------------------------------------------------------------------------
local ROSTER_LEVEL, ROSTER_CLASS, ROSTER_GUID = 4, 11, 17   -- GetGuildRosterInfo's returns

local function FromRoster(guid)
    if type(GetGuildRosterInfo) ~= "function" then return nil end
    for i = 1, AccessibleNumber(Try(GetNumGuildMembers)) or 0 do
        local info = { Try(GetGuildRosterInfo, i) }
        if AccessibleString(info[ROSTER_GUID]) == guid then
            return ValidLevel(info[ROSTER_LEVEL]), AccessibleString(info[ROSTER_CLASS])
        end
    end
end

local function FromFriends(guid)
    if not (C_FriendList and C_FriendList.GetFriendInfoByIndex) then return nil end
    for i = 1, AccessibleNumber(Try(C_FriendList.GetNumFriends)) or 0 do
        local info = ns.Accessible(Try(C_FriendList.GetFriendInfoByIndex, i))
        if type(info) == "table" and AccessibleString(info.guid) == guid then return ValidLevel(info.level) end
    end
end

local function FromBattleNet(guid)
    if not (C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID) then return nil end
    local game = ns.Accessible(Try(C_BattleNet.GetGameAccountInfoByGUID, guid))
    return type(game) == "table" and ValidLevel(game.characterLevel) or nil
end

-- Level and class file name of a player by GUID, from the first of: a unit that is them
-- (target, mouseover, a nameplate, your group), the guild roster, the friends list,
-- Battle.net, the game's player cache. Either can be nil. A third result, true, says the
-- game hides their level from you ("??": 10 or more above you), so no older one should
-- stand in for it.
function Identity.Lookup(guid)
    if type(guid) ~= "string" then return nil end
    local level, class
    local unit = AccessibleString(Try(UnitTokenFromGUID, guid))
    if unit then
        local shown = AccessibleNumber(Try(UnitLevel, unit))
        class = AccessibleString(select(2, Try(UnitClass, unit)))
        if shown == -1 then return nil, class, true end
        level = ValidLevel(shown)
    end
    if not level or not class then
        local rosterLevel, rosterClass = FromRoster(guid)
        level, class = level or rosterLevel, class or rosterClass
    end
    level = level or FromFriends(guid) or FromBattleNet(guid)
    if not level or not class then
        local _, classFile, _, _, _, _, _, cachedLevel = Try(GetPlayerInfoByGUID, guid)
        level, class = level or ValidLevel(cachedLevel), class or AccessibleString(classFile)
    end
    return level, class
end

-- A player by GUID, with the level they have right now: the game's, ahead of the name
-- cache's, which can be from long before (#45). A level the game hides ("??") is left
-- unknown, and says so in levelHidden. `name` is what the caller has, if anything.
function Identity.FromGuid(name, guid)
    local identity = Identity.Resolve(Identity.Make(name, guid))
    if not identity then return nil end
    local level, class, hidden = Identity.Lookup(guid)
    identity.level = level or (not hidden and identity.level) or nil
    identity.class = identity.class or class
    identity.levelHidden = hidden
    return identity
end

---------------------------------------------------------------------------
-- How a player shows (#44, #45, #46): the name in class colour, then the level
---------------------------------------------------------------------------
-- "ffc79c6e" from a colour table ({ r, g, b } from 0 to 1), or nil.
local function ColorCode(color)
    if type(color) ~= "table" then return nil end
    local r, g, b = AccessibleNumber(color.r), AccessibleNumber(color.g), AccessibleNumber(color.b)
    if not (r and g and b) then return nil end
    local function Byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
    return ("ff%02x%02x%02x"):format(Byte(r), Byte(g), Byte(b))
end

-- Colour code of a class file name ("ROGUE"), or nil. An addon's CUSTOM_CLASS_COLORS
-- comes first, as many addons honour it; then the game's.
function Identity.ClassColorCode(classFile)
    if type(classFile) ~= "string" then return nil end
    local custom = type(CUSTOM_CLASS_COLORS) == "table" and ColorCode(CUSTOM_CLASS_COLORS[classFile])
    if custom then return custom end
    local game = C_ClassColor and C_ClassColor.GetClassColor and ColorCode(Try(C_ClassColor.GetClassColor, classFile))
    if game then return game end
    return type(RAID_CLASS_COLORS) == "table" and ColorCode(RAID_CLASS_COLORS[classFile]) or nil
end

-- A player's class file name: stored with them, or from the name cache or the game.
-- Classes don't change, so any of these will do.
function Identity.ClassOf(identity)
    if not identity then return nil end
    if identity.class then return identity.class end
    local guid = identity.guid
    if not guid then return nil end
    local cached = ns.db and ns.db.names[guid]
    if type(cached) == "table" and cached.c then return cached.c end
    local _, classFile = Try(GetPlayerInfoByGUID, guid)
    return AccessibleString(classFile)
end

local function Wrap(code, text)
    return code and ("|c%s%s|r"):format(code, text) or text
end

-- `text` in the player's class colour, when their class is known.
function Identity.InClassColor(identity, text)
    return Wrap(Identity.ClassColorCode(Identity.ClassOf(identity)), text)
end

-- The game's colour for `level` as seen from `fromLevel` (its GetRelativeDifficultyColor,
-- as on a target's level: grey far below, then green, yellow, orange and red above), as
-- a colour code; nil when either level is unknown or the game has no such colour.
function Identity.LevelColorCode(fromLevel, level)
    if not (fromLevel and level) then return nil end
    return ColorCode(Try(GetRelativeDifficultyColor, fromLevel, level))
end

local function WithLevel(text, level, levelCode)
    if not level then return text end
    return ns.L.NAME_LEVEL:format(text, Wrap(levelCode, level))
end

-- "60", "??" when the game hid it, or nil when it isn't known. A killer with no level who
-- was judged far above their victim (Dishonor.lua) was a "??" to them.
function Identity.LevelText(identity)
    if identity.level then return tostring(identity.level) end
    if identity.levelHidden or identity.dishonorable then return ns.L.LEVEL_HIDDEN end
    return nil
end

-- "Gorvak Ashmane (60)": the name in class colour and the level, when known, in the
-- line's own colour.
function Identity.NameText(identity)
    return WithLevel(Identity.InClassColor(identity, identity.name or "?"), Identity.LevelText(identity))
end

-- The same, with the level in the game's colour for it as a player of level `fromLevel`
-- sees it: an enemy's, as whoever killed them did.
function Identity.SeenText(identity, fromLevel)
    return WithLevel(Identity.InClassColor(identity, identity.name or "?"), Identity.LevelText(identity),
        Identity.LevelColorCode(fromLevel, identity.level))
end

-- The first name in class colour, as in "(5) You, Mira, Tavish".
function Identity.ShortText(identity)
    return Identity.InClassColor(identity, Identity.ShortName(identity))
end

-- The highest level among players, or nil when none is known.
function Identity.TopLevel(identities)
    local top
    for _, identity in ipairs(identities or {}) do
        if identity.level and (not top or identity.level > top) then top = identity.level end
    end
    return top
end

-- A death's victim: "Mira Thornwood (32)" or "You (40)", with the level they had then
-- coloured by how the highest-level killer would see it, so a grey level is a kill far
-- below the killer.
function Identity.VictimText(kill)
    local victim = kill.victim
    local levelCode = Identity.LevelColorCode(Identity.TopLevel(kill.killers), victim.level)
    local name = Identity.IsSelf(victim) and ns.L.YOU or Identity.InClassColor(victim, victim.name or "?")
    return WithLevel(name, victim.level and tostring(victim.level), levelCode)
end

-- For the diagnostic log: "Gorvak Ashmane (60)", or the name alone. No colour codes.
function Identity.LogName(identity)
    return WithLevel(identity.name or "?", Identity.LevelText(identity))
end

-- "Gorvak Ashmane (60), Brakka Stonefist, +2 more": a kill's first `max` killers, then how
-- many more, with the mark before each one it's a dishonorable kill for. `plain` leaves
-- out the mark and the colour codes, for the diagnostic log.
function Identity.KillersText(killers, max, plain)
    local names = {}
    for i = 1, math.min(#killers, max) do
        if plain then
            names[i] = Identity.LogName(killers[i])
        else
            local mark = ns.Dishonor.Marked(killers[i]) and ns.Dishonor.ICON or ""
            names[i] = mark .. Identity.NameText(killers[i])
        end
    end
    local text = table.concat(names, ns.L.LIST_AND)
    if #killers > max then text = text .. ns.L.LIST_AND .. ns.L.MORE:format(#killers - max) end
    return text
end

function Identity:OnLogin()
    Identity.self = nil
    Identity.Self()
    ns.On("PLAYER_TARGET_CHANGED", function() Observe("target") end)
    ns.On("UPDATE_MOUSEOVER_UNIT", function() Observe("mouseover") end)
    ns.On("NAME_PLATE_UNIT_ADDED", function(unit) Observe(unit) end)
end
