-- The kit every window is built from. Here: what it is drawn with (the font, the colours, the spacing
-- and the surfaces); in lib/: text and buttons, surfaces and panels, and the window itself.
local _, ns = ...
local Kit = ns.lib("shared-ui-kit")

-- The game's own text font; on this enUS client it is the file with Cyrillic in it (docs/FINDINGS.md).
Kit.FONT = "Fonts\\FRIZQT___CYR.TTF"
-- A filled circle: role tokens, danger zones, markers.
Kit.CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

-- Text colours as r, g, b: gold for names and headings, white for what is lit, muted for what
-- stands beside it.
Kit.COLOURS = {
    gold = { 1, 0.82, 0 },
    white = { 1, 1, 1 },
    muted = { 0.66, 0.63, 0.57 },
    -- a heading on the book's page, in the client's display font that has no shadow
    ink = { 0.2, 0.12, 0.04 },
}

-- The client's display fonts (Morpheus), the larger first: a window's name and a title.
Kit.DISPLAY = { name = "QuestFont_Enormous", title = "QuestFont_Super_Huge" }
-- The client's fonts for parchment, in their own ink and without the shadow that its other fonts
-- carry (a shadowed font coloured dark reads as blurred, seen in game): a heading, what is read
-- and what stands beside it.
Kit.INK = { heading = "QuestTitleFont", text = "QuestFont", small = "QuestFontNormalSmall" }
-- A window's own frame takes this much above what it holds, and its corner portrait reaches this
-- far right and down from the frame's corner.
Kit.TITLE_BAR = 24
Kit.PORTRAIT = 60

-- a surface's border, and the room its content keeps from it
Kit.EDGE = 1
Kit.PAD = 10

-- The surfaces inside a window, darkest first: a panel, a row in a panel and the row that is
-- selected. Each is { background, border }, colours as r, g, b, a. All are opaque.
Kit.SURFACES = {
    panel = { { 0.09, 0.085, 0.08, 1 }, { 0.35, 0.3, 0.2, 1 } },
    row = { { 0.13, 0.12, 0.11, 1 }, { 0.3, 0.27, 0.2, 1 } },
    selected = { { 0.3, 0.21, 0.06, 1 }, { 1, 0.82, 0, 1 } },
}
-- What is picked out on parchment: a wash of brown ink, r, g, b, a.
Kit.WASH = { 0.35, 0.2, 0.05, 0.28 }
