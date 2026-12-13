-- The preparation view: what a raid should have before the pull, in titled groups laid out two
-- across. Each line is the guide's own text, with the client's icon of an item or a spell before it.
local _, ns = ...
local Player = ns.lib("tactics-feature-player")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")

local GROUP_WIDTH = 390
-- a heading and the six two-line rows a group of the guide format may hold; a longer line is cut
local GROUP_HEIGHT = 250
local GAP = 16
local LINE_HEIGHT = 34

-- The icon the client has for a line's item or spell; nil for a line without one. What the client
-- does not have or refuses to give is written to the journal and the line stays without an icon.
local function Icon(line)
    if line.spell then
        local spell = Player._ReadSpell(line.spell)
        if not spell then Log.Write("! клиент не знает заклинания %s", line.spell) end
        return spell and spell.icon
    elseif line.item then
        local icon, refusal = Player._ReadItemIcon(line.item)
        if not icon then
            Log.Write(
                "! иконки предмета %s клиент не дал: %s",
                line.item,
                refusal or "такого предмета нет"
            )
        end
        return icon
    end
end

-- Builds the view for the `prep` of a loaded guide and returns its frame; the caller places it.
function Player._BuildPrep(parent, groups)
    local view = CreateFrame("Frame", nil, parent)
    for groupIndex, group in ipairs(groups) do
        local column, row = (groupIndex - 1) % 2, math.floor((groupIndex - 1) / 2)
        local heading = Kit.Label(view, group.title, 14)
        heading:SetPoint("TOPLEFT", view, "TOPLEFT", column * (GROUP_WIDTH + GAP), -row * GROUP_HEIGHT)
        heading:SetTextColor(1, 0.82, 0)
        for lineIndex, line in ipairs(group.lines) do
            local icon = view:CreateTexture(nil, "ARTWORK")
            icon:SetSize(24, 24)
            icon:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8 - (lineIndex - 1) * LINE_HEIGHT)
            icon:SetTexture(Icon(line))
            local text = Kit.Label(view, line.text, 13)
            text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
            text:SetWidth(GROUP_WIDTH - 32)
            text:SetJustifyH("LEFT")
            text:SetMaxLines(2)
        end
    end
    return view
end
