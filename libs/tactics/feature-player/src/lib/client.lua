-- What the client holds about spells and items, as plain data for the ability card and the
-- preparation list.
local _, ns = ...
local Player = ns.lib("tactics-feature-player")

-- Asks the client to load the spell's description: it arrives some time later (seen in game).
function Player._RequestSpell(spellID)
    C_Spell.RequestLoadSpellData(spellID)
end

-- { name, icon = file ID, range = yards or nil, castSeconds = number or nil (0 is instant),
--   description = text or nil while it has not loaded }, or nil when the client knows no such spell.
-- Name and icon were seen in game; range and cast time are read only if the client gives numbers.
function Player._ReadSpell(spellID)
    local info = C_Spell.GetSpellInfo(spellID)
    if type(info) ~= "table" then return nil end
    local description = C_Spell.GetSpellDescription(spellID)
    return {
        name = info.name,
        icon = info.iconID,
        range = type(info.maxRange) == "number" and info.maxRange > 0 and info.maxRange or nil,
        castSeconds = type(info.castTime) == "number" and info.castTime / 1000 or nil,
        description = type(description) == "string" and description ~= "" and description or nil,
    }
end

-- The file ID of an item's icon. The call has not been seen working in the game yet, so a refusal
-- comes back as data: nil and the client's error. Nil alone means the client has no such item.
function Player._ReadItemIcon(itemID)
    local ok, icon = pcall(C_Item.GetItemIconByID, itemID)
    if not ok then return nil, tostring(icon) end
    return type(icon) == "number" and icon or nil
end
