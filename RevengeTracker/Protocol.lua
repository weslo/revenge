-- Protocol: Revenge's own addon messages (prefix RVNG1), encoded and decoded.
-- Pure functions with no game calls; Share.lua sends and receives them.
-- docs/plans/revenge/PROTOCOL.md describes the messages and the rules around them.
--
-- One message per addon message (at most 255 bytes), fields separated by TAB. Every
-- message starts with: type, the sender's full name, the sender's GUID without "Player-".
--   H  since version                                  hello: "send me what's newer than since"
--   K  id at map x y flags {name guid class level}... a death of the sender, just now
--   R  (as K)                                         the same, in an answer to a hello
--   M  at target targetGuid class level               the sender marked target Wanted
--   X  at target                                      the sender withdrew that mark
--   V  at target targetGuid class level flags         the sender just killed target (vengeance)
-- Empty fields mean "unknown". A message with any malformed field is dropped whole.
--
-- flags: letters, in any order. Old versions accept ones they don't know, so a new letter is
-- how a K, R or V can say more. On a K or R:
--   t  a test kill
--   d  each killer in this message was 10+ levels above the sender (Dishonor.lua)
--   h  none of them was, as far as the sender's Revenge can tell
-- An older Revenge sends neither d nor h: it didn't judge them.
-- On a V:
--   u  the game showed the sender the target's level as "??"
local _, ns = ...

local Protocol = ns.RegisterModule("Protocol", {})

Protocol.PREFIX = "RVNG1"
Protocol.MAX_BYTES = 255
Protocol.MAX_KILLERS = 5      -- per message

local SEP = "\t"
local MAX_NAME = 48
local MAX_FIELDS = 40

---------------------------------------------------------------------------
-- Field checks: each returns the value, or nil when malformed.
---------------------------------------------------------------------------
-- Player names: letters in any language, spaces, apostrophes and hyphens.
local function Name(s)
    if s == "" or #s > MAX_NAME or s:find("[^%a\128-\255 '%-]") then return nil end
    return s
end

-- "6930-008E2109" (a player GUID without "Player-"): digits, a hyphen, letters and digits.
local function Guid(s)
    if #s > 24 or not s:match("^%d+%-%w+$") then return nil end
    return "Player-" .. s
end

local function Class(s)
    if #s > 12 or not s:match("^%u+$") then return nil end
    return s
end

local function Int(low, high)
    return function(s)
        if #s > 10 or not s:match("^%d+$") then return nil end
        local n = tonumber(s)
        if n < low or n > high then return nil end
        return n
    end
end

local Time = Int(1, 4e9)
local Level = Int(1, 100)
local Map = Int(1, 999999)
local Coord = Int(0, 1000)

local function KillId(s)
    if #s > 12 or not s:match("^k%d+$") then return nil end
    return s
end

local function Flags(s)
    if #s > 4 or s:find("[^a-z]") then return nil end
    return s
end

local function Version(s)
    if #s > 24 or s:find("[%c|]") then return nil end
    return s
end

-- Reads field i with check; empty fields are allowed when optional.
-- Returns ok, value.
local function Read(fields, i, check, optional)
    local s = fields[i]
    if s == nil then return false end
    if s == "" then return optional == true, nil end
    local value = check(s)
    return value ~= nil, value
end

local function Split(text)
    local fields, start = {}, 1
    while true do
        local i = text:find(SEP, start, true)
        if not i then
            fields[#fields + 1] = text:sub(start)
            return fields
        end
        fields[#fields + 1] = text:sub(start, i - 1)
        if #fields >= MAX_FIELDS then return nil end
        start = i + 1
    end
end

---------------------------------------------------------------------------
-- Decoding
---------------------------------------------------------------------------
local decoders = {}

-- Reads a run of checks into a table: spec = { { key, check, optional }, ... }.
local function ReadAll(fields, first, spec, into)
    for offset, field in ipairs(spec) do
        local ok, value = Read(fields, first + offset - 1, field[2], field[3])
        if not ok then return nil end
        into[field[1]] = value
    end
    return into
end

local PLAYER = { { "name", Name }, { "guid", Guid, true }, { "class", Class, true }, { "level", Level, true } }

function decoders.H(fields, msg)
    if #fields ~= 5 then return nil end
    return ReadAll(fields, 4, { { "since", Time }, { "version", Version, true } }, msg)
end

local function DecodeKill(fields, msg)
    local killerFields = #fields - 9
    if killerFields < 4 or killerFields % 4 ~= 0 or killerFields / 4 > Protocol.MAX_KILLERS then return nil end
    if not ReadAll(fields, 4, { { "id", KillId }, { "at", Time }, { "mapID", Map, true },
                                { "x", Coord, true }, { "y", Coord, true }, { "flags", Flags, true } }, msg) then
        return nil
    end
    if (msg.x == nil) ~= (msg.y == nil) then return nil end
    if msg.x then msg.x, msg.y = msg.x / 1000, msg.y / 1000 end
    local flags = msg.flags or ""
    local function Has(letter) return flags:find(letter, 1, true) ~= nil end
    msg.flags = nil
    msg.test = Has("t") or nil
    if Has("d") then msg.dishonorable = true elseif Has("h") then msg.dishonorable = false end
    msg.killers = {}
    for first = 10, #fields, 4 do
        local killer = ReadAll(fields, first, PLAYER, {})
        if not killer then return nil end
        msg.killers[#msg.killers + 1] = killer
    end
    return msg
end
decoders.K = DecodeKill
decoders.R = DecodeKill

function decoders.M(fields, msg)
    if #fields ~= 8 then return nil end
    msg.target = {}
    if not ReadAll(fields, 4, { { "at", Time } }, msg) then return nil end
    if not ReadAll(fields, 5, PLAYER, msg.target) then return nil end
    return msg
end

function decoders.X(fields, msg)
    if #fields ~= 5 then return nil end
    msg.target = {}
    if not ReadAll(fields, 4, { { "at", Time } }, msg) then return nil end
    if not ReadAll(fields, 5, { PLAYER[1] }, msg.target) then return nil end
    return msg
end

function decoders.V(fields, msg)
    if #fields ~= 9 then return nil end
    msg.target = {}
    if not ReadAll(fields, 4, { { "at", Time } }, msg) then return nil end
    if not ReadAll(fields, 5, PLAYER, msg.target) then return nil end
    if not ReadAll(fields, 9, { { "flags", Flags, true } }, msg) then return nil end
    msg.target.levelHidden = (msg.flags or ""):find("u", 1, true) ~= nil or nil
    msg.flags = nil
    return msg
end

-- A message as a table ({ type, name, guid, ... }), or nil if it isn't one of ours.
function Protocol.Decode(text)
    if type(text) ~= "string" or text == "" or #text > Protocol.MAX_BYTES or text:find("[%z\1-\8\10-\31|]") then
        return nil
    end
    local fields = Split(text)
    if not fields then return nil end
    local decode = decoders[fields[1]]
    if not decode then return nil end
    local msg = ReadAll(fields, 2, { { "name", Name }, { "guid", Guid, true } }, { type = fields[1] })
    if not msg then return nil end
    return decode(fields, msg)
end

---------------------------------------------------------------------------
-- Encoding
---------------------------------------------------------------------------
-- "Player-6930-008E2109" -> "6930-008E2109", or "" when it isn't a player GUID.
local function GuidTail(guid)
    return type(guid) == "string" and guid:match("^Player%-(%d+%-%w+)$") or ""
end

local function Clean(check, value)
    if value == nil then return "" end
    value = tostring(value)
    return check(value) and value or ""
end

local function NameField(name)
    return type(name) == "string" and Name(name) and name or nil
end

local function Join(fields)
    return table.concat(fields, SEP)
end

local function Header(kind, sender)
    local name = sender and NameField(sender.name)
    if not name then return nil end
    return { kind, name, GuidTail(sender.guid) }
end

local function Thousandths(v)
    if type(v) ~= "number" or v < 0 or v > 1 then return nil end
    return math.floor(v * 1000 + 0.5)
end

local function PlayerFields(identity)
    local name = NameField(identity.name)
    if not name then return nil end
    return { name, GuidTail(identity.guid), Clean(Class, identity.class), Clean(Level, identity.level) }
end

function Protocol.Hello(sender, since, version)
    local fields = Header("H", sender)
    if not fields then return nil end
    fields[#fields + 1] = tostring(math.floor(since))
    fields[#fields + 1] = Clean(Version, version)
    return Join(fields)
end

-- A live kill message (K) as the same kill in a catch-up (R): it's taken in the same
-- way, without the alert for a death just now. Any other text is returned as it is.
function Protocol.AsCatchUp(text)
    if text:sub(1, 2) == "K" .. SEP then return "R" .. text:sub(2) end
    return text
end

-- A kill's killers as one or two groups, { flag = "d" or "h", killer, ... }, by whether it
-- was a dishonorable kill for them. The group of the kill's first killer comes first.
local function JudgedGroups(kill)
    local groups, byFlag = {}, {}
    for _, killer in ipairs(kill.killers or {}) do
        local flag = killer.dishonorable and "d" or "h"
        if not byFlag[flag] then
            byFlag[flag] = { flag = flag }
            groups[#groups + 1] = byFlag[flag]
        end
        table.insert(byFlag[flag], killer)
    end
    return groups
end

-- A kill as messages: kind "K" (live) or "R" (answer). More killers than fit in one
-- message go in further messages with the same id, and so do killers judged differently,
-- since flags are for the whole message. Returns a list (empty if the kill can't be sent:
-- no usable sender name, or no killer with a full name).
function Protocol.Kill(kind, sender, kill)
    local out = {}
    local header = Header(kind, sender)
    if not (header and type(kill.id) == "string" and KillId(kill.id) and type(kill.at) == "number") then
        return out
    end
    local x, y = Thousandths(kill.x), Thousandths(kill.y)
    if not (x and y) then x, y = nil, nil end
    for _, field in ipairs({ kill.id, math.floor(kill.at), Clean(Map, kill.mapID), x or "", y or "" }) do
        header[#header + 1] = tostring(field)
    end
    local start = Join(header) .. SEP .. (kill.test and "t" or "")
    for _, group in ipairs(JudgedGroups(kill)) do
        local base = start .. group.flag
        local current, count = base, 0
        for _, killer in ipairs(group) do
            local fields = PlayerFields(killer)
            if fields then
                local piece = SEP .. Join(fields)
                if count > 0 and (count >= Protocol.MAX_KILLERS or #current + #piece > Protocol.MAX_BYTES) then
                    out[#out + 1] = current
                    current, count = base, 0
                end
                if #current + #piece <= Protocol.MAX_BYTES then
                    current, count = current .. piece, count + 1
                end
            end
        end
        if count > 0 then out[#out + 1] = current end
    end
    return out
end

-- A message of `kind` about one player at one time, or nil when it can't be sent: no usable
-- name for either, or too long.
local function AboutPlayer(kind, sender, target, at, ...)
    local fields, player = Header(kind, sender), PlayerFields(target)
    if not (fields and player) then return nil end
    fields[#fields + 1] = tostring(math.floor(at))
    for _, field in ipairs(player) do fields[#fields + 1] = field end
    for _, field in ipairs({ ... }) do fields[#fields + 1] = field end
    local text = Join(fields)
    return #text <= Protocol.MAX_BYTES and text or nil
end

function Protocol.Wanted(sender, mark)
    return AboutPlayer("M", sender, mark.target, mark.at)
end

-- The sender killed target, who recently killed one of theirs (Avenge.lua).
function Protocol.Revenge(sender, target, at)
    return AboutPlayer("V", sender, target, at, target.levelHidden and "u" or "")
end

-- targetName: the target's name, or their name key when that's all that's left.
function Protocol.Withdrawal(sender, targetName, at)
    local fields = Header("X", sender)
    if not (fields and NameField(targetName)) then return nil end
    fields[#fields + 1] = tostring(math.floor(at))
    fields[#fields + 1] = targetName
    return Join(fields)
end
