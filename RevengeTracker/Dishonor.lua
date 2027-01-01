-- Dishonor (#51): kills by someone far above their victim's level, and how they're marked.
--
-- A kill is dishonorable for a killer who was GAP or more levels above the victim then.
-- Each killer is judged by their own level, so a helper near the victim's level isn't
-- marked. The game shows an enemy that far above you as "??" and hides the number, so a
-- "??" killer counts. An unknown level marks nobody.
--
-- Each killer is judged once, when the death is recorded (Merge.lua), and keeps the answer
-- in `dishonorable`: true, false, or nil when it can't be told. Never later from the levels
-- stored with the kill: those can be filled in by another addon's saved list, which has an
-- enemy's latest level. The victim's own client judges, since only it sees the "??", and
-- shares the answer (Protocol.lua). A death shared just now by an older Revenge or another
-- addon comes without one, so there its levels decide.
local addonName, ns = ...

local Dishonor = ns.RegisterModule("Dishonor", {})
local Identity, Store = ns.Identity, ns.Store

local GAP = 10
Dishonor.GAP = GAP

-- The mark: a red skull and crossbones (drawn by tools/make_skull.py). White, tinted per
-- use. Its skull is as big as the usual one's when it's drawn SCALE times the size.
Dishonor.TEXTURE = "Interface\\AddOns\\" .. addonName .. "\\Media\\Crossbones"
Dishonor.SCALE = 20 / 16

-- The colour's bytes, for escape codes: 255, 69, 69.
local function Bytes()
    local color = ns.Colors.dishonorable
    return math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5)
end

-- Part of the texture (in its own pixels) inside a line of text, as tall as the text.
local function Inline(left, right, top, bottom)
    return ("|T%s:0:0:0:0:64:64:%d:%d:%d:%d:%d:%d:%d|t "):format(Dishonor.TEXTURE, left, right, top, bottom, Bytes())
end

Dishonor.ICON = Inline(0, 64, 0, 64)
-- As wide as the mark but empty, to line text up: nothing is drawn between the bones' tops.
Dishonor.BLANK = Inline(30, 34, 0, 4)

---------------------------------------------------------------------------
-- Judging
---------------------------------------------------------------------------
-- Whether a killer was far enough above their victim: true, false, or nil when a level
-- isn't known. Both levels must be the ones they had at the kill.
function Dishonor.Judge(killerLevel, victimLevel)
    if not (killerLevel and victimLevel) then return nil end
    return killerLevel - victimLevel >= GAP
end

---------------------------------------------------------------------------
-- What shows: nothing while "Mark dishonorable kills" is off. Judging and sharing go on.
---------------------------------------------------------------------------
-- Whether this killer, one of a kill's `killers`, gets the mark for it.
function Dishonor.Marked(killer)
    return Store.Setting("markDishonorable") == true and killer.dishonorable == true
end

-- Whether any of its killers does.
function Dishonor.Any(kill)
    for _, killer in ipairs(kill.killers) do
        if Dishonor.Marked(killer) then return true end
    end
    return false
end

-- Whether the kill is marked for this player.
function Dishonor.By(kill, identity)
    for _, killer in ipairs(kill.killers) do
        if Identity.Same(killer, identity) and Dishonor.Marked(killer) then return true end
    end
    return false
end

-- How many of these kills are marked for this player.
function Dishonor.Count(kills, identity)
    local n = 0
    for _, kill in ipairs(kills) do
        if Dishonor.By(kill, identity) then n = n + 1 end
    end
    return n
end

-- For the diagnostic log: ", dishonorable for Gorvak Ashmane", or "". Switched off or not.
function Dishonor.LogText(killers)
    local names = {}
    for _, killer in ipairs(killers) do
        if killer.dishonorable then names[#names + 1] = killer.name or "?" end
    end
    return #names > 0 and ", dishonorable for " .. table.concat(names, " and ") or ""
end

-- `text` in the mark's red.
function Dishonor.InColor(text)
    local r, g, b = Bytes()
    return ("|cff%02x%02x%02x%s|r"):format(r, g, b, text)
end
