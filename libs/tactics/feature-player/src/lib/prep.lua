-- The preparation view: what a raid should have before the pull, in titled panels one under
-- another. Each line is the guide's own text, with the client's icon of an item or a spell before it.
local _, ns = ...
local Player = ns.lib("tactics-feature-player")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")

local GAP = 8
local PAD = 10
-- an icon with two lines of text beside it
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

-- Builds the view for the `prep` of a loaded guide, `width` wide, and returns its frame; the caller
-- places it. Groups are panels each as tall as its lines; a line longer than two lines of text is
-- cut. As many lines as the guide format allows, in four groups, are 536 high.
function Player._BuildPrep(parent, groups, width)
    local view = CreateFrame("Frame", nil, parent)
    local above
    for _, group in ipairs(groups) do
        local panel = Kit.Panel(view, "", width, PAD + 14 + 8 + #group.lines * LINE_HEIGHT + PAD - 6)
        if above then
            panel:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
        else
            panel:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
        end
        above = panel
        local heading = Kit.Label(panel, group.title, 14)
        heading:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD)
        heading:SetWidth(width - 2 * PAD)
        heading:SetJustifyH("LEFT")
        heading:SetWordWrap(false)
        heading:SetTextColor(1, 0.82, 0)
        for lineIndex, line in ipairs(group.lines) do
            local icon = panel:CreateTexture(nil, "ARTWORK")
            icon:SetSize(24, 24)
            icon:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8 - (lineIndex - 1) * LINE_HEIGHT)
            icon:SetTexture(Icon(line))
            local text = Kit.Label(panel, line.text, 13)
            text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
            text:SetWidth(width - 2 * PAD - 32)
            text:SetJustifyH("LEFT")
            text:SetMaxLines(2)
        end
    end
    return view
end
