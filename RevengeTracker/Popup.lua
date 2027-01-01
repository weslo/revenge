-- Popup: the small alert near the top of the screen (REQ-019). Silent, with no
-- screen-wide effects. It fades after about 4 seconds, and at once when clicked.
-- Up to three stack downwards; a fourth reuses the oldest. Red for a kill, gold for
-- revenge, and dark with no border for a killer nearby (#63).
local _, ns = ...

local Popup = ns.RegisterModule("Popup", {})

local SHOW_FOR = 4          -- seconds at full strength
local FADE_FOR = 0.8        -- seconds to fade out by itself
local FADE_CLICKED = 0.15   -- seconds to fade out when clicked
local WIDTH, HEIGHT, GAP, TOP = 380, 46, 6, -150
local SLOTS = 3
local ICON = 24             -- the skull and the swords; the crossbones are larger around the same centre
local ICON_X = 22           -- its centre, from the left edge
local TEXT_LEFT, TEXT_TOP = 44, -9
local BORDER = 2

local frames = {}
Popup.frames = frames

local function OnUpdate(frame, elapsed)
    frame.age = frame.age + elapsed
    if not frame.fadeAt and frame.age >= SHOW_FOR then frame.fadeAt, frame.fadeFor = SHOW_FOR, FADE_FOR end
    if frame.fadeAt then
        local alpha = 1 - (frame.age - frame.fadeAt) / frame.fadeFor
        if alpha <= 0 then
            frame:SetAlpha(0)
            frame:Hide()
        else
            frame:SetAlpha(alpha)
        end
    end
end

local function Dismiss(frame)
    if not frame.fadeAt then frame.fadeAt, frame.fadeFor = frame.age, FADE_CLICKED end
end

-- The border: a strip along each side, inside the frame.
local function BuildBorder(frame)
    local sides = {}
    for i, ends in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local side = frame:CreateTexture(nil, "BORDER")
        side:SetPoint(ends[1])
        side:SetPoint(ends[2])
        if i <= 2 then side:SetHeight(BORDER) else side:SetWidth(BORDER) end
        sides[i] = side
    end
    return sides
end

local function Build(slot)
    local frame = CreateFrame("Button", nil, UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("TOP", UIParent, "TOP", 0, TOP - (slot - 1) * (HEIGHT + GAP))
    frame:SetFrameStrata("HIGH")
    frame:RegisterForClicks("AnyUp")

    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetAllPoints()
    frame.border = BuildBorder(frame)

    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetPoint("CENTER", frame, "LEFT", ICON_X, 0)

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", TEXT_LEFT, TEXT_TOP)
    frame.title:SetPoint("RIGHT", -10, 0)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)

    frame.detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.detail:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -3)
    frame.detail:SetPoint("RIGHT", -10, 0)
    frame.detail:SetJustifyH("LEFT")
    frame.detail:SetWordWrap(false)

    frame:SetScript("OnUpdate", OnUpdate)
    frame:SetScript("OnClick", Dismiss)
    frame:Hide()
    frame.age = 0
    return frame
end

-- The usual skull; the crossbones for a dishonorable kill (Dishonor.lua); the swords for
-- revenge (Avenge.lua).
local ICONS = {
    skull = { texture = ns.SKULL_TEXTURE, color = ns.Colors.you, size = ICON },
    crossbones = { texture = ns.Dishonor.TEXTURE, color = ns.Colors.dishonorable, size = ICON * ns.Dishonor.SCALE },
    swords = { texture = ns.SWORDS_TEXTURE, color = { 1, 0.784, 0.290 }, size = ICON },  -- #ffc84a
}

-- How a popup looks, by what it tells of. Names keep their class colours on all of them, so
-- revenge's title is cream: a gold one would blend with a rogue's yellow name.
local LOOKS = {
    nearby = { background = { 0.05, 0.05, 0.06, 0.78 }, title = ns.Colors.you, icon = "skull" },
    killed = {
        background = { 0.227, 0.063, 0.047, 0.9 },  -- #3a100c
        border = ns.Colors.you,
        title = { 1, 0.769, 0.702 },                -- #ffc4b3
        icon = "skull",
    },
    revenge = {
        background = { 0.149, 0.106, 0.031, 0.9 },  -- #261b08
        border = { 0.839, 0.635, 0.243 },           -- #d6a23e
        title = { 1, 0.914, 0.722 },                -- #ffe9b8
        icon = "swords",
    },
}

local function DrawIcon(texture, icon)
    texture:SetSize(icon.size, icon.size)
    texture:SetTexture(icon.texture)
    texture:SetVertexColor(icon.color[1], icon.color[2], icon.color[3])
end

-- Everything a look sets, every time: the frame may have shown another one before.
local function Dress(frame, look, icon)
    local background, border, title = look.background, look.border, look.title
    frame.background:SetColorTexture(background[1], background[2], background[3], background[4])
    for _, side in ipairs(frame.border) do
        if border then side:SetColorTexture(border[1], border[2], border[3]) end
        side:SetShown(border ~= nil)
    end
    frame.title:SetTextColor(title[1], title[2], title[3])
    DrawIcon(frame.icon, ICONS[icon or look.icon])
end

-- Shows a popup: a title line, an optional detail line, one of LOOKS by name ("nearby" when
-- nil), and one of ICONS by name (the look's own when nil).
function Popup.Show(title, detail, look, icon)
    if not (CreateFrame and UIParent) then return end
    local frame, oldest
    for slot = 1, SLOTS do
        frames[slot] = frames[slot] or Build(slot)
        if not frames[slot]:IsShown() then
            frame = frames[slot]
            break
        end
        if not oldest or frames[slot].age > oldest.age then oldest = frames[slot] end
    end
    frame = frame or oldest
    Dress(frame, LOOKS[look or "nearby"], icon)
    frame.title:SetText(title)
    frame.detail:SetText(detail or "")
    frame.age, frame.fadeAt = 0, nil
    frame:SetAlpha(1)
    frame:Show()
    return frame
end
