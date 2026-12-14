-- What the client holds about spells and items, as plain data.
local _, ns = ...
local GameData = ns.lib("tactics-data-access-game-data")

-- a range above this is the client's way of writing "unlimited" (50000 was seen in game)
local UNLIMITED_RANGE = 1000

-- { name, icon = file ID, range = yards or nil }, or nil when the client knows no such spell. Name
-- and icon were seen in game; the range is read only if the client gives a number that is a
-- range, nil for none or no limit. The client's cast time and description are left alone: they
-- are worked out for the viewer's character (seen in game: 2.6 s for a 3 s cast, and damage that
-- is not a level 60 raid's).
function GameData.ReadSpell(spellID)
    local info = C_Spell.GetSpellInfo(spellID)
    if type(info) ~= "table" then return nil end
    local range = info.maxRange
    return {
        name = info.name,
        icon = info.iconID,
        range = type(range) == "number" and range > 0 and range <= UNLIMITED_RANGE and range or nil,
    }
end

-- The file ID of an item's icon, nil when the client has no such item (the call was seen in game
-- answering, docs/FINDINGS.md).
function GameData.ReadItemIcon(itemID)
    local icon = C_Item.GetItemIconByID(itemID)
    return type(icon) == "number" and icon or nil
end
