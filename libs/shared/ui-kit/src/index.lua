-- Small widgets shared by every window: labels, buttons, titled panels.
local ADDON, ns = ...
local Kit = ns.lib("shared-ui-kit")

-- The game's own text font; on this enUS client it is the file with Cyrillic in it (docs/FINDINGS.md).
Kit.FONT = "Fonts\\FRIZQT___CYR.TTF"
-- A filled circle: role tokens, danger zones, markers.
Kit.CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local buttonFont, buttonFontHover

function Kit.Label(parent, text, size)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetFont(Kit.FONT, size, "")
    label:SetText(text)
    return label
end

function Kit.Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    -- The font goes in as font objects: a font set on the text alone is replaced by the template's on hover.
    if not buttonFont then
        buttonFont = CreateFont(ADDON .. "ButtonFont")
        buttonFont:SetFont(Kit.FONT, 12, "")
        buttonFont:SetTextColor(1, 0.82, 0)
        buttonFontHover = CreateFont(ADDON .. "ButtonFontHover")
        buttonFontHover:SetFont(Kit.FONT, 12, "")
        buttonFontHover:SetTextColor(1, 1, 1)
    end
    button:SetNormalFontObject(buttonFont)
    button:SetHighlightFontObject(buttonFontHover)
    button:SetDisabledFontObject(buttonFont)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- The surfaces of a window, darkest first: the window itself, a panel on it, a row in a panel and
-- the row that is selected. Each is { background, border }, colours as r, g, b, a.
Kit.SURFACES = {
    window = { { 0.04, 0.04, 0.045, 0.97 }, { 0.5, 0.42, 0.25, 1 } },
    panel = { { 0.09, 0.085, 0.08, 0.95 }, { 0.35, 0.3, 0.2, 1 } },
    row = { { 0.13, 0.12, 0.11, 1 }, { 0.3, 0.27, 0.2, 1 } },
    selected = { { 0.3, 0.21, 0.06, 1 }, { 1, 0.82, 0, 1 } },
}
-- a flat fill with a line one unit wide around it, both from the client's plain white texture
local BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Buttons\\WHITE8x8",
    edgeSize = 1,
}

-- Gives a frame made from BackdropTemplate one of Kit.SURFACES.
function Kit.Skin(frame, surface)
    local background, border = surface[1], surface[2]
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(background[1], background[2], background[3], background[4])
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
end

-- A bordered dark rectangle with a caption above it.
function Kit.Panel(parent, title, width, height)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetSize(width, height)
    Kit.Skin(panel, Kit.SURFACES.panel)
    local caption = Kit.Label(parent, title, 12)
    caption:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 3)
    caption:SetTextColor(1, 0.82, 0)
    return panel
end
