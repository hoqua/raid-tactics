-- Draws the 2D part of a picture: danger zones on one frame, role tokens and labels on another, so
-- that the caller can put the 3D scene between them (zones lie on the floor, the rest is above the boss).
-- A picture is the plain table described in tactics-domain-guide (yards from the arena centre, x east,
-- y north, angles clockwise from north); this library knows only its shape, not where it comes from.
local _, ns = ...
local Board = ns.lib("tactics-ui-board")

local Kit = ns.use("shared-ui-kit")

local TOKEN_SIZE = 24
-- once the viewer has a role, what is for another role is faded to this: tokens here, and so
-- for the player's lines and role signs
Board.OTHERS_ALPHA = 0.4
-- The client's role signs, the group organizer's: one drawing of all four, ranged among them. The
-- looking-for-group badges are not: Forever redrew tank, healer and melee in a smaller ring and left
-- the ranged one as it was, larger and in another frame (seen in game).
Board.ROLE_ATLASES = {
    tank = "GO-icon-role-Header-Tank",
    melee = "GO-icon-role-Header-DPS",
    ranged = "GO-icon-role-Header-DPS-Ranged",
    healer = "GO-icon-role-Header-Healer",
}
-- strong enough to be the one thing read on a map of the same hue
local ZONE_COLOUR = { 1, 0.22, 0.25 }
local ZONE_ALPHA = 0.78
-- a box is a flat fill, heavier to the eye than the disc's texture and large: it is drawn lighter,
-- so that what stands and flies in it is still seen
local BOX_FILL = 0.55
local LABEL_COLOURS = { note = { 0.9, 0.9, 0.85 }, danger = { 1, 0.35, 0.3 } }

local methods = {}

-- Cuts a disc down to a wedge of `arc` degrees whose middle points at `facing`, with the client's
-- radial bar: offsets are fractions of a turn from the bottom, clockwise (seen in game).
local function CutWedge(texture, facing, arc)
    texture:SetRadialProgressBarStartOffset(((facing + 180 - arc / 2) / 360) % 1)
    texture:SetRadialProgressBarPercent(arc / 360)
end

-- One widget per id, made on first use and hidden while its id is not in the picture.
local function Sweep(pool, seen)
    for id, widget in pairs(pool) do
        if not seen[id] then widget:Hide() end
    end
end

local function DrawZones(board, zones, pixelsPerYard)
    local seen = {}
    for _, zone in ipairs(zones) do
        -- two shapes never share a texture: a radial bar once set stays on it, and a box is no disc
        local id = zone.shape .. ":" .. zone.id
        local shape = board.zones[id]
        if not shape then
            shape = board.floor:CreateTexture(nil, "ARTWORK")
            if zone.shape == "box" then
                shape:SetColorTexture(ZONE_COLOUR[1], ZONE_COLOUR[2], ZONE_COLOUR[3], BOX_FILL)
            else
                shape:SetTexture(Kit.CIRCLE)
                shape:SetVertexColor(ZONE_COLOUR[1], ZONE_COLOUR[2], ZONE_COLOUR[3])
            end
            board.zones[id] = shape
        end
        seen[id] = true
        if zone.shape == "box" then
            shape:SetSize(zone.width * pixelsPerYard, zone.depth * pixelsPerYard)
        else
            shape:SetSize(2 * zone.radius * pixelsPerYard, 2 * zone.radius * pixelsPerYard)
        end
        shape:ClearAllPoints()
        shape:SetPoint("CENTER", board.floor, "CENTER", zone.x * pixelsPerYard, zone.y * pixelsPerYard)
        shape:SetAlpha(ZONE_ALPHA * zone.alpha)
        if zone.shape == "cone" then CutWedge(shape, zone.facing, zone.arc) end
        shape:Show()
    end
    Sweep(board.zones, seen)
end

local function DrawTokens(board, tokens, pixelsPerYard, role)
    local seen = {}
    for _, token in ipairs(tokens) do
        local widget = board.tokens[token.id]
        if not widget then
            -- a frame of its own, so that badge and label fade together
            widget = CreateFrame("Frame", nil, board.top)
            widget:SetSize(TOKEN_SIZE, TOKEN_SIZE)
            widget.badge = widget:CreateTexture(nil, "ARTWORK")
            widget.badge:SetAllPoints(widget)
            widget.badge:SetAtlas(Board.ROLE_ATLASES[token.role])
            widget.label = Kit.Label(widget, token.label, 11)
            -- a tank stands at the boss, so its name goes beside the badge, clear of her
            if token.role == "tank" then
                widget.label:SetPoint("LEFT", widget, "RIGHT", 3, 0)
            else
                widget.label:SetPoint("TOP", widget, "BOTTOM", 0, -1)
            end
            board.tokens[token.id] = widget
        end
        seen[token.id] = true
        widget:ClearAllPoints()
        widget:SetPoint("CENTER", board.top, "CENTER", token.x * pixelsPerYard, token.y * pixelsPerYard)
        local others = role ~= nil and token.role ~= role
        widget:SetAlpha(token.alpha * (others and Board.OTHERS_ALPHA or 1))
        widget:Show()
    end
    Sweep(board.tokens, seen)
end

local function DrawLabels(board, labels, pixelsPerYard)
    local seen = {}
    for _, label in ipairs(labels) do
        local text = board.labels[label.id]
        if not text then
            text = Kit.Label(board.top, "", 11)
            text:SetFont(Kit.FONT, 11, "OUTLINE")
            board.labels[label.id] = text
        end
        seen[label.id] = true
        local colour = LABEL_COLOURS[label.tone]
        text:SetText(label.text)
        text:SetTextColor(colour[1], colour[2], colour[3])
        text:ClearAllPoints()
        text:SetPoint("CENTER", board.top, "CENTER", label.x * pixelsPerYard, label.y * pixelsPerYard)
        text:SetAlpha(label.alpha)
        text:Show()
    end
    Sweep(board.labels, seen)
end

-- Shows the picture's zones, tokens and labels at `pixelsPerYard`, with the arena centre at the centre of the
-- board's frames. Meant to be called every frame of a move: widgets are reused by id. With a `role`
-- (one of Board.ROLE_ATLASES' keys) the other roles' tokens are faded.
function methods:Draw(picture, pixelsPerYard, role)
    DrawZones(self, picture.zones, pixelsPerYard)
    DrawTokens(self, picture.tokens, pixelsPerYard, role)
    DrawLabels(self, picture.labels, pixelsPerYard)
end

-- The caller places `board.floor` and `board.top` over the same rectangle and orders them around
-- its scene; both clip what falls outside.
function Board.Create(parent)
    local board = { zones = {}, tokens = {}, labels = {} }
    board.floor = CreateFrame("Frame", nil, parent)
    board.floor:SetClipsChildren(true)
    board.top = CreateFrame("Frame", nil, parent)
    board.top:SetClipsChildren(true)
    for name, method in pairs(methods) do
        board[name] = method
    end
    return board
end
