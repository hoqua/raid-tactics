-- Text and the client's own push button.
local ADDON, ns = ...
local Kit = ns.lib("shared-ui-kit")

local Log = ns.use("shared-utils-log")

local buttonFont, buttonFontHover

-- A label in the kit's font. colour: one of Kit.COLOURS, or nil for the client's white.
function Kit.Label(parent, text, size, colour)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetFont(Kit.FONT, size, "")
    label:SetText(text)
    if colour then label:SetTextColor(colour[1], colour[2], colour[3]) end
    return label
end

-- A label in one of the client's own fonts, as the client draws it (Kit.DISPLAY, Kit.INK).
-- colour: one of Kit.COLOURS, or nil for the font's own.
function Kit.Display(parent, text, font, colour)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetText(text)
    if colour then label:SetTextColor(colour[1], colour[2], colour[3]) end
    return label
end

-- The client's push button. An error under onClick() is written to the journal under `label`.
function Kit.Button(parent, text, width, label, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    -- The font goes in as font objects: a font set on the text alone is replaced by the template's on hover.
    if not buttonFont then
        local gold, white = Kit.COLOURS.gold, Kit.COLOURS.white
        buttonFont = CreateFont(ADDON .. "ButtonFont")
        buttonFont:SetFont(Kit.FONT, 12, "")
        buttonFont:SetTextColor(gold[1], gold[2], gold[3])
        buttonFontHover = CreateFont(ADDON .. "ButtonFontHover")
        buttonFontHover:SetFont(Kit.FONT, 12, "")
        buttonFontHover:SetTextColor(white[1], white[2], white[3])
    end
    button:SetNormalFontObject(buttonFont)
    button:SetHighlightFontObject(buttonFontHover)
    button:SetDisabledFontObject(buttonFont)
    button:SetText(text)
    button:SetScript("OnClick", Log.Guard(label, onClick))
    return button
end
