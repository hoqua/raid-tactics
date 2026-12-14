-- The widgets of the tactics player: its window, the home screen with a tile for each guide, and a
-- guide's page (lib/page.lua) with its preparation list (lib/prep.lua). They build what they are
-- given and report clicks: every text on them and everything they show comes from the caller.
local ADDON, ns = ...
local View = ns.lib("tactics-ui-player")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")

local MARGIN = 16
local GAP = 12
-- the window's portrait until a guide is open
local ICON = "Interface\\Icons\\INV_Misc_Book_09"
-- The page under everything the window holds, the addon's own (art/book-page.tga): a dark band
-- along its top, under the screens' top lines, and calm parchment below. 1024 square, the picture
-- in its top 804 rows (the client takes textures a power of two across). The client's pages read
-- as clutter here: the quest parchment stretched
-- blurred, a tiling one was mottled, and the spellbook's right page brought its binding and the
-- pages behind it (all seen in game).
local PAGE = "Interface\\AddOns\\" .. ADDON .. "\\art\\book-page"
local PAGE_ROWS = 804 / 1024
-- a screen starts this far under the window's top, clear of its title bar
local SCREEN_TOP = Kit.TITLE_BAR + 4
-- the line at the top of a screen: its name, or the way back and the boss's name, in the middle
-- of the page's dark band where it shows under the window's title (the band runs 14 to 82 from
-- the window's top and a screen starts at 28: the middle is 25 into it). What is under the line
-- starts View._UNDER_TOP lower (lib/page.lua). The line starts clear of the window's portrait.
View._TOP = 50
View._LEAD = Kit.PORTRAIT - MARGIN + 6
-- the divider under a heading on parchment: the quest log's flourish, 256 by 32
local BREAK = "Interface\\QuestFrame\\UI-HorizontalBreak"
-- a heading on parchment and the room under it before what it heads
View._SECTION_HEAD = 38
-- how far text keeps from the parchment's edge
View._INK_PAD = 16
local TILE_TEXT = 40
-- as many tiles as the home screen has room for
View.HOME_TILES = 3

-- Builds the window that the home screen and the guides' pages sit in, hidden, and returns it;
-- `title` is written on its bar.
function View.Window(title)
    local height = SCREEN_TOP + View._TOP + View._UNDER_TOP + View._PAGE_HEIGHT + MARGIN
    local window = Kit.Window(ADDON .. "Frame", 2 * MARGIN + View._PAGE_WIDTH, height, title, ICON)
    -- inside the window's frame, where the client's spellbook, a window of the same template, lays
    -- its page (Blizzard_PlayerSpellsFrame.xml): 4 above the bottom, 3 from the right and 14 under
    -- the top
    local page = window:CreateTexture(nil, "BACKGROUND", nil, 1)
    page:SetTexture(PAGE)
    page:SetTexCoord(0, 1, 0, PAGE_ROWS)
    page:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 0, 4)
    page:SetPoint("TOPRIGHT", window, "TOPRIGHT", -3, -14)
    return window
end

-- Puts a boss's face in the window's corner, or with nil the window's own icon back.
function View.SetPortrait(window, displayID)
    Kit.SetPortrait(window, displayID)
end

-- A frame over the whole content of the window: the home screen or one guide's page.
function View._Screen(window)
    local screen = CreateFrame("Frame", nil, window)
    screen:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -SCREEN_TOP)
    screen:SetSize(View._PAGE_WIDTH, View._TOP + View._UNDER_TOP + View._PAGE_HEIGHT)
    return screen
end

-- A part of a parchment page, `width` wide: a frame with its heading in the display font and a
-- flourish under it. What it heads starts View._SECTION_HEAD under the frame's top, View._INK_PAD
-- from its left. Returns the frame; the caller places it and gives it its height.
function View._Section(parent, title, width)
    local section = CreateFrame("Frame", nil, parent)
    section:SetSize(width, 1)
    local heading = Kit.Display(section, title, Kit.INK.heading)
    heading:SetPoint("TOPLEFT", section, "TOPLEFT", View._INK_PAD, -6)
    local flourish = section:CreateTexture(nil, "ARTWORK")
    flourish:SetTexture(BREAK)
    flourish:SetSize(width - 2 * View._INK_PAD, 16)
    flourish:SetPoint("TOPLEFT", section, "TOPLEFT", View._INK_PAD, -22)
    return section
end

-- Builds the home screen and returns its frame: `heading`, then a tile for each of `tiles`
-- (View.HOME_TILES at most), one under another, then `footer`.
-- tiles: { { name, place = text or nil, note, banner = art of the addon (a file of an art/ folder,
-- without its extension) or nil }, ... }; a banner is six times as wide as it is tall and stands
-- over the line of text. onOpen(index) is called on a click on tiles[index].
function View.Home(window, heading, tiles, footer, onOpen)
    local width, top = View._PAGE_WIDTH, View._TOP + View._UNDER_TOP
    local artHeight = math.floor((width - 2 * Kit.EDGE) / 6 + 0.5)
    local tileHeight = Kit.EDGE + artHeight + TILE_TEXT
    local home = View._Screen(window)
    local title = Kit.Display(home, heading, Kit.DISPLAY.name, Kit.COLOURS.gold)
    title:SetPoint("LEFT", home, "TOPLEFT", View._LEAD, -View._TOP / 2)
    for index, tile in ipairs(tiles) do
        local button = Kit.Surface(home, width, tileHeight, "плитка " .. tile.name, function()
            onOpen(index)
        end)
        button:SetPoint("TOPLEFT", home, "TOPLEFT", 0, -top - (index - 1) * (tileHeight + GAP))
        button:SetScript(
            "OnEnter",
            Log.Guard("плитка под курсором", function()
                Kit.Paint(button, Kit.SURFACES.selected)
            end)
        )
        button:SetScript(
            "OnLeave",
            Log.Guard("плитка под курсором", function()
                Kit.Paint(button, Kit.SURFACES.row)
            end)
        )
        if tile.banner then
            local art = button:CreateTexture(nil, "ARTWORK")
            art:SetPoint("TOPLEFT", button, "TOPLEFT", Kit.EDGE, -Kit.EDGE)
            art:SetSize(width - 2 * Kit.EDGE, artHeight)
            art:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\art\\" .. tile.banner)
        end
        local name = Kit.Label(button, tile.name, 16, Kit.COLOURS.gold)
        name:SetPoint("LEFT", button, "BOTTOMLEFT", Kit.PAD + 2, TILE_TEXT / 2)
        if tile.place then
            local place = Kit.Label(button, tile.place, 12, Kit.COLOURS.muted)
            place:SetPoint("LEFT", name, "RIGHT", 12, 0)
        end
        local note = Kit.Label(button, tile.note, 12, Kit.COLOURS.muted)
        note:SetPoint("RIGHT", button, "BOTTOMRIGHT", -Kit.PAD - 2, TILE_TEXT / 2)
    end
    local last = Kit.Display(home, footer, Kit.INK.small)
    last:SetPoint("TOP", home, "TOP", 0, -top - #tiles * (tileHeight + GAP) - 8)
    return home
end
