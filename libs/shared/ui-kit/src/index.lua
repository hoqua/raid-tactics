-- Small widgets shared by every window: labels, buttons, titled panels.
local ADDON, ns = ...
local Kit = ns.lib("shared-ui-kit")

-- Shows Cyrillic on an enUS client, as its stock fonts do (docs/FINDINGS.md).
Kit.FONT = "Fonts\\ARIALN.TTF"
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

-- A dark rectangle with a caption above it.
function Kit.Panel(parent, title, width, height)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(width, height)
    local background = panel:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(panel)
    background:SetColorTexture(0.05, 0.05, 0.07, 0.9)
    local caption = Kit.Label(parent, title, 12)
    caption:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 3)
    caption:SetTextColor(1, 0.82, 0)
    return panel
end
