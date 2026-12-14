-- The preparation list: what a raid should have before the pull, a parchment page of titled parts
-- one under another, each line with an icon before it.
local _, ns = ...
local View = ns.lib("tactics-ui-player")

local Kit = ns.use("shared-ui-kit")

local GAP = 6
-- an icon with two lines of text beside it
local LINE_HEIGHT = 34
local ICON = 24

-- Builds the list `width` wide and returns its frame; the caller places it.
-- groups: { { title, lines = { { text, icon = a texture or nil }, ... } }, ... }. A group is a part
-- of the page as tall as its lines; a line longer than two lines of text is cut. Eleven lines in
-- four groups, the most the guide format allows, are 550 high.
function View._Prep(parent, groups, width)
    local view = CreateFrame("Frame", nil, parent)
    local above
    for _, group in ipairs(groups) do
        local section = View._Section(view, group.title, width)
        section:SetHeight(View._SECTION_HEAD + #group.lines * LINE_HEIGHT)
        if above then
            section:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
        else
            section:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -GAP)
        end
        above = section
        for lineIndex, line in ipairs(group.lines) do
            local icon = section:CreateTexture(nil, "ARTWORK")
            icon:SetSize(ICON, ICON)
            icon:SetPoint(
                "TOPLEFT",
                section,
                "TOPLEFT",
                View._INK_PAD,
                -View._SECTION_HEAD - (lineIndex - 1) * LINE_HEIGHT
            )
            icon:SetTexture(line.icon)
            local text = Kit.Display(section, line.text, Kit.INK.text)
            text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
            text:SetWidth(width - 2 * View._INK_PAD - ICON - 8)
            text:SetJustifyH("LEFT")
            text:SetMaxLines(2)
        end
    end
    return view
end
