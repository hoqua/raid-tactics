-- Finds a zone's parchment map among the client's own classic map tiles, so that no image has to be shipped.
-- The map API has no art for Onyxia's Lair on WoW Forever (docs/FINDINGS.md), so it is not asked.
-- A source is { tex = { file, ... }, layerW, layerH, tileW, tileH }:
-- tiles go left to right, top to bottom, and the layer may be smaller than the tile grid.
local _, ns = ...
local MapArt = ns.lib("shared-data-access-map-art")

-- Classic-era maps: 12 tiles of 256 px in a 4x3 grid, of which 1002x668 px is the picture.
local LEGACY_TILES, LEGACY_WIDTH, LEGACY_HEIGHT, TILE = 12, 1002, 668, 256

local scratch

-- A source from the classic path Interface\WorldMap\<Folder>\<Folder>1_1..12, or nil unless all tiles exist.
-- Also returns how many tiles were found and their file IDs ("-" for a missing one).
function MapArt.FromLegacyFolder(folder)
    if not scratch then
        scratch = CreateFrame("Frame"):CreateTexture()
        scratch:SetAlpha(0)
    end
    local found, paths, fileIDs = 0, {}, {}
    for k = 1, LEGACY_TILES do
        local path = ("Interface\\WorldMap\\%s\\%s1_%d"):format(folder, folder, k)
        paths[k] = path
        -- a tile exists if the client takes the path and gives the texture a file ID
        local accepted = scratch:SetTexture(path)
        local fileID = scratch:GetTextureFileID()
        local exists = accepted ~= false and type(fileID) == "number" and fileID > 0
        if exists then found = found + 1 end
        fileIDs[k] = exists and tostring(fileID) or "-"
    end
    scratch:SetTexture(nil)
    if found < LEGACY_TILES then return nil, found, fileIDs end
    return {
        tex = paths,
        layerW = LEGACY_WIDTH,
        layerH = LEGACY_HEIGHT,
        tileW = TILE,
        tileH = TILE,
    },
        found,
        fileIDs
end
