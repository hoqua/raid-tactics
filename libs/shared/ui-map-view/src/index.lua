-- Draws a tiled map (a source from shared-data-access-map-art) inside a clipping frame.
local _, ns = ...
local MapView = ns.lib("shared-ui-map-view")

local methods = {}

local DIMENSIONS = { "layerW", "layerH", "tileW", "tileH" }

-- source: nil to show nothing, or { tex = { file, ... }, layerW, layerH, tileW, tileH } with the tiles
-- left to right, top to bottom, and sizes in pixels. A malformed source is refused here, where it
-- enters, and not later inside Layout.
function methods:SetSource(source)
    if source ~= nil then
        if type(source) ~= "table" or type(source.tex) ~= "table" or #source.tex == 0 then
            error("MapView:SetSource: source.tex must be a non-empty list of textures", 2)
        end
        for _, key in ipairs(DIMENSIONS) do
            if type(source[key]) ~= "number" or source[key] <= 0 then
                error(("MapView:SetSource: source.%s must be a positive number"):format(key), 2)
            end
        end
    end
    self.source = source
end

-- Scales the map `zoom` times and centres the point (cx, cy), given as fractions of the map.
function methods:Layout(zoom, cx, cy)
    local source = self.source
    local width, height = self.clip:GetSize()
    if not source or width <= 0 then
        for _, tile in ipairs(self.tiles) do
            tile:Hide()
        end
        return
    end
    local innerWidth = width * zoom
    local innerHeight = innerWidth * source.layerH / source.layerW
    self.inner:SetSize(innerWidth, innerHeight)
    self.inner:ClearAllPoints()
    self.inner:SetPoint("TOPLEFT", self.clip, "TOPLEFT", width / 2 - cx * innerWidth, -(height / 2 - cy * innerHeight))
    local scaleX, scaleY = innerWidth / source.layerW, innerHeight / source.layerH
    local columns = math.ceil(source.layerW / source.tileW)
    for k = 1, #source.tex do
        local tile = self.tiles[k]
        if not tile then
            tile = self.inner:CreateTexture(nil, "BACKGROUND")
            self.tiles[k] = tile
        end
        local column, row = (k - 1) % columns, math.floor((k - 1) / columns)
        tile:ClearAllPoints()
        tile:SetSize(source.tileW * scaleX, source.tileH * scaleY)
        tile:SetPoint("TOPLEFT", self.inner, "TOPLEFT", column * source.tileW * scaleX, -row * source.tileH * scaleY)
        tile:SetTexture(source.tex[k])
        tile:Show()
    end
    for k = #source.tex + 1, #self.tiles do
        self.tiles[k]:Hide()
    end
end

-- The caller places and sizes `view.clip`, gives the map with `view:SetSource(source)` and draws it with
-- `view:Layout(zoom, cx, cy)`.
function MapView.Create(parent)
    local view = { tiles = {} }
    view.clip = CreateFrame("Frame", nil, parent)
    view.clip:SetClipsChildren(true)
    view.inner = CreateFrame("Frame", nil, view.clip)
    for name, method in pairs(methods) do
        view[name] = method
    end
    return view
end
