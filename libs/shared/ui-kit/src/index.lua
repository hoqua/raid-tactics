-- Small widgets shared by every window: labels, buttons, titled panels, mouse dragging.
local ADDON, ns = ...
local Kit = ns.lib("shared-ui-kit")

-- Has Cyrillic glyphs on every client locale, unlike the default UI fonts of an English client.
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

-- Left-button drag calls onDrag(dx, dy) in screen pixels; the wheel calls onWheel(delta).
function Kit.Draggable(frame, onDrag, onWheel)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseDown", function(self)
        self.dragX, self.dragY = GetCursorPosition()
    end)
    frame:SetScript("OnMouseUp", function(self)
        self.dragX = nil
    end)
    frame:HookScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x, y = GetCursorPosition()
        local dx, dy = x - self.dragX, y - self.dragY
        if dx ~= 0 or dy ~= 0 then
            self.dragX, self.dragY = x, y
            onDrag(dx, dy)
        end
    end)
    frame:SetScript("OnMouseWheel", function(_, delta)
        onWheel(delta)
    end)
end
