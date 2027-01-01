-- Tooltip: one line under a recorded enemy's tooltip, e.g.
--   [skull] (5) You, Mira, Tavish, +1 more
-- with a second line when some of those kills were dishonorable (Dishonor.lua):
--   [crossbones] 2 dishonorable kills
-- and, while the details key is held, one line per recent kill, with the victim's level
-- then (in the game's level colour, as their killer would have seen it):
--   You (40) · Hillsbrad Foothills · 2h ago
-- The dishonorable ones start with the mark. Names are in class colour.
-- A player marked Wanted gets one more line after those:
--   [skull] Wanted by you, Mira
local _, ns = ...

local Tooltip = ns.RegisterModule("Tooltip", {})
local L = ns.L
local Try, AccessibleString = ns.Try, ns.AccessibleString
local Identity, Store, Dishonor = ns.Identity, ns.Store, ns.Dishonor

local SKULL = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0|t "
local LINE_R, LINE_G, LINE_B = 1, 0.55, 0.43
local DETAIL_R, DETAIL_G, DETAIL_B = 0.79, 0.81, 0.84
local VIA_COLOR = "  |cff888888"
local MAX_NAMES = 3
local MAX_DETAILS = 5

Tooltip.SKULL = SKULL

local MODIFIERS = {
    SHIFT = IsShiftKeyDown,
    CTRL = IsControlKeyDown,
    ALT = IsAltKeyDown,
}

local function DetailsWanted()
    local check = MODIFIERS[Store.Setting("detailsModifier")]
    return check and check() or false
end

-- Recent kills by this player, newest first.
function Tooltip.RecentKillsBy(identity, now)
    local recent = {}
    for _, kill in ipairs(Store.KillsByKiller(identity.guid, identity.key)) do
        if Store.IsRecent(kill, now) then
            for _, killer in ipairs(kill.killers) do
                if Identity.Same(killer, identity) then
                    recent[#recent + 1] = kill
                    break
                end
            end
        end
    end
    return recent
end

-- Wanted marks on this player that you haven't hidden, newest first.
function Tooltip.WantedMarksOn(identity)
    local marks = {}
    for _, mark in ipairs(Store.WantedFor(identity.guid, identity.key)) do
        if Store.MarkShown(mark) and Identity.Same(mark.target, identity) then marks[#marks + 1] = mark end
    end
    return marks
end

-- "You, Mira, Tavish, +1 more": `first` (if any) leads, then the others in order.
local function NameList(first, others)
    local names = {}
    if first then names[1] = first end
    for _, name in ipairs(others) do names[#names + 1] = name end
    local shown = {}
    for i = 1, math.min(#names, MAX_NAMES) do shown[i] = names[i] end
    local text = table.concat(shown, L.LIST_AND)
    if #names > MAX_NAMES then text = text .. L.LIST_AND .. L.MORE:format(#names - MAX_NAMES) end
    return text
end

-- A first name, in class colour when `colored` (#44); the diagnostic log takes it plain.
local function First(identity, colored)
    return colored and Identity.ShortText(identity) or Identity.ShortName(identity)
end

-- Who these kills were on, each once: you first, as `yourName`, then the others newest first.
local function VictimNames(kills, yourName, colored)
    local seen, others, you = {}, {}, nil
    for _, kill in ipairs(kills) do
        local victim = kill.victim
        local key = victim.guid or victim.key
        if key and not seen[key] then
            seen[key] = true
            if Identity.IsSelf(victim) then
                you = yourName
            else
                others[#others + 1] = First(victim, colored)
            end
        end
    end
    return NameList(you, others)
end

-- "(5) You, Mira, Tavish, +1 more"
function Tooltip.SummaryText(kills, colored)
    return ("(%d) %s"):format(#kills, VictimNames(kills, L.YOU, colored))
end

-- "you, Mira, Tavish, +1 more", to end a sentence with (Alerts.Revenge).
function Tooltip.VictimsText(kills, colored)
    return VictimNames(kills, L.YOU_LOWER, colored)
end

-- "Wanted by you, Mira": you first, then the other adders newest first.
function Tooltip.WantedText(marks, colored)
    local seen, others, you = {}, {}, nil
    for _, mark in ipairs(marks) do
        local by = mark.by
        local key = by.guid or by.key
        if key and not seen[key] then
            seen[key] = true
            if Identity.IsSelf(by) then
                you = L.YOU_LOWER
            else
                others[#others + 1] = First(by, colored)
            end
        end
    end
    return L.WANTED_BY:format(NameList(you, others))
end

-- These kills by and marks on a player as one text: "(5) You, Mira, +1 more",
-- "2 dishonorable", "Wanted by Mira", or what there is of them, joined by " · ". "" when
-- there's nothing. Names are in class colour, and the count in red, when `colored`. Also
-- returns how many of the kills were dishonorable.
function Tooltip.Against(identity, kills, marks, colored)
    local parts, dishonorable = {}, Dishonor.Count(kills, identity)
    if #kills > 0 then parts[#parts + 1] = Tooltip.SummaryText(kills, colored) end
    if dishonorable > 0 then
        local text = L.DISHONORABLE_COUNT:format(dishonorable)
        parts[#parts + 1] = colored and Dishonor.InColor(text) or text
    end
    if #marks > 0 then parts[#parts + 1] = Tooltip.WantedText(marks, colored) end
    return table.concat(parts, " · "), dishonorable
end

-- What a player has against them right now (Tooltip.Against), or nil when nothing recent.
function Tooltip.Summary(identity, now, colored)
    local text, dishonorable = Tooltip.Against(identity, Tooltip.RecentKillsBy(identity, now),
        Tooltip.WantedMarksOn(identity), colored)
    if text == "" then return nil end
    return text, dishonorable
end

-- The diagnostic log notes the first time each player's tooltip showed Revenge's lines.
local logged = {}

local function LogShown(identity, now)
    local id = identity.guid or identity.key
    if not id or logged[id] or not ns.Diagnostics.On() then return end
    logged[id] = true
    ns.Log("tooltip", "%s: %s", identity.name, (Tooltip.Summary(identity, now)))
end

local function AddLines(tooltip, unit)
    local identity = Identity.FromUnit(unit)
    if not identity then return end
    local now = ns.Now()
    local kills = Tooltip.RecentKillsBy(identity, now)
    if #kills > 0 then
        tooltip:AddLine(SKULL .. Tooltip.SummaryText(kills, true), LINE_R, LINE_G, LINE_B)
        local dishonorable = Dishonor.Count(kills, identity)
        if dishonorable > 0 then
            local color = ns.Colors.dishonorable
            tooltip:AddLine(Dishonor.ICON .. (dishonorable == 1 and L.DISHONORABLE_KILLS_ONE
                or L.DISHONORABLE_KILLS_MANY:format(dishonorable)), color[1], color[2], color[3])
        end
        if DetailsWanted() then
            for i = 1, math.min(#kills, MAX_DETAILS) do
                local kill = kills[i]
                local text = ("%s · %s · %s"):format(Identity.VictimText(kill), kill.zone or L.UNKNOWN_ZONE, ns.Ago(now - kill.at))
                -- Known only from another addon: say which, in grey (Q-013).
                local via = ns.Foreign and ns.Foreign.Via(kill)
                if via then text = text .. VIA_COLOR .. L.VIA:format(via) .. "|r" end
                -- The mark on the dishonorable ones; the others line up with them.
                if dishonorable > 0 then
                    text = (Dishonor.By(kill, identity) and Dishonor.ICON or Dishonor.BLANK) .. text
                end
                tooltip:AddLine(text, DETAIL_R, DETAIL_G, DETAIL_B)
            end
            if #kills > MAX_DETAILS then
                tooltip:AddLine(L.MORE:format(#kills - MAX_DETAILS), DETAIL_R, DETAIL_G, DETAIL_B)
            end
        end
    end
    local marks = Tooltip.WantedMarksOn(identity)
    if #marks > 0 then
        tooltip:AddLine(SKULL .. Tooltip.WantedText(marks, true), LINE_R, LINE_G, LINE_B)
    end
    if #kills > 0 or #marks > 0 then LogShown(identity, now) end
end

local function OnUnitTooltip(tooltip)
    if tooltip ~= GameTooltip or not ns.db then return end
    local _, unit = Try(tooltip.GetUnit, tooltip)
    unit = AccessibleString(unit)
    if not unit then return end
    AddLines(tooltip, unit)
end

-- Holding or releasing the details key redraws a shown unit tooltip.
local function OnModifierChanged()
    if Store.Setting("detailsModifier") == "OFF" then return end
    if not (GameTooltip and GameTooltip:IsShown()) then return end
    local _, unit = Try(GameTooltip.GetUnit, GameTooltip)
    if not AccessibleString(unit) then return end
    if GameTooltip.RefreshData then Try(GameTooltip.RefreshData, GameTooltip) end
end

function Tooltip:OnLogin()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
            local ok, err = pcall(OnUnitTooltip, tooltip)
            if not ok then ns.Fail("tooltip error: %s", tostring(err)) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip) pcall(OnUnitTooltip, tooltip) end)
    end
    ns.On("MODIFIER_STATE_CHANGED", OnModifierChanged)
end
