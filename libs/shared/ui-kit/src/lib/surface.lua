-- Flat bordered rectangles: what a window, a panel and a row are made of.
local _, ns = ...
local Kit = ns.lib("shared-ui-kit")

local Log = ns.use("shared-utils-log")

local WHITE = "Interface\\Buttons\\WHITE8x8"

-- Gives a skinned frame the colours of another of Kit.SURFACES.
function Kit.Paint(frame, surface)
    local background, border = surface[1], surface[2]
    frame:SetBackdropColor(background[1], background[2], background[3], background[4])
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
end

-- Gives a frame made from BackdropTemplate one of Kit.SURFACES.
local function Skin(frame, surface)
    -- a flat fill with a line around it, both from the client's plain white texture
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = Kit.EDGE })
    Kit.Paint(frame, surface)
end

-- A button that is a surface: a row, until the caller paints it otherwise. An error under
-- onClick() is written to the journal under `label`.
function Kit.Surface(parent, width, height, label, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    Skin(button, Kit.SURFACES.row)
    button:SetScript("OnClick", Log.Guard(label, onClick))
    return button
end

-- A bordered dark rectangle.
function Kit.Panel(parent, width, height)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetSize(width, height)
    Skin(panel, Kit.SURFACES.panel)
    return panel
end
