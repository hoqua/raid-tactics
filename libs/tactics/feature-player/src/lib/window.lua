-- The player's window and its two kinds of screen. The home screen is a tile for each guide. A
-- guide's page is, top to bottom: the way back and the boss's name; the arena with its caption and
-- step buttons under it, and beside it either the preparation list or what to do and the boss's
-- abilities; and along the bottom the strip of what can be opened (preparation, then the phases).
-- This file only builds widgets and reports clicks; what they show is set by index.lua.
local ADDON, ns = ...
local Player = ns.lib("tactics-feature-player")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")
local MapView = ns.use("shared-ui-map-view")
local Stage = ns.use("shared-ui-stage")
local Board = ns.use("tactics-ui-board")

local ARENA = 480
local SIDE = 300
local MARGIN = 16
local GAP = 12
-- a panel's border and the room its content keeps from it
local EDGE = 1
local PAD = 10
-- the line at the top: the screen's name, or the way back and the boss's name
local TOP = 36
local CAPTION = 54
-- the phases along the bottom
local STRIP = 48
-- as many as a step of the guide format may hold
local ABILITIES = 6
local ABILITY_ROW = 26
-- with it the column is as tall as the arena and its caption when a step holds all the format allows
local CARD_HEIGHT = 96
local GOLD = { 1, 0.82, 0 }
local TEXT = { 0.94, 0.94, 0.94 }
local MUTED = { 0.66, 0.63, 0.57 }
-- the step buttons: two of 32, the label of 44 between them and the gaps
local PAGER = 32 + 6 + 44 + 6 + 32
-- as many tiles as the home screen has room for
Player._HOME_TILES = 3
-- the width of everything under the top line, and the height of a guide's view between that line
-- and the phases
local WIDTH = ARENA + 2 * EDGE + GAP + SIDE
local VIEW_HEIGHT = ARENA + 2 * EDGE + 8 + CAPTION
-- a tile of the home screen: the guide's banner, six times as wide as it is tall, over a line of text
local TILE_ART = math.floor((WIDTH - 2 * EDGE) / 6 + 0.5)
local TILE_TEXT = 40
local TILE_HEIGHT = EDGE + TILE_ART + TILE_TEXT

local function Heading(panel, text)
    local heading = Kit.Label(panel, text, 13)
    heading:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD)
    heading:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    return heading
end

local function Line(panel)
    local line = Kit.Label(panel, "", 13)
    line:SetWidth(SIDE - 2 * PAD)
    line:SetJustifyH("LEFT")
    line:SetSpacing(3)
    line:SetMaxLines(6)
    line:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    return line
end

-- A button that is a surface: a plain row until Player._Select marks it as the one on show.
local function Surface(parent, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    Kit.Skin(button, Kit.SURFACES.row)
    button:SetScript("OnClick", onClick)
    return button
end

local function Paint(button, surface)
    local background, border = surface[1], surface[2]
    button:SetBackdropColor(background[1], background[2], background[3], background[4])
    button:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
end

-- A line of a strip row: as wide as the row has room for, cut where it ends.
local function RowLine(row, text, size, width)
    local line = Kit.Label(row, text, size)
    line:SetWidth(width - 2 * PAD)
    line:SetJustifyH("LEFT")
    line:SetWordWrap(false)
    return line
end

-- One entry of the strip along the bottom: a title, under it a note when there is one, and along
-- its top the line that marks the entry on show.
local function StripRow(parent, title, note, width, onClick)
    local row = Surface(parent, width, STRIP, onClick)
    row:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    row.title = RowLine(row, title, 15, width)
    if note then
        row.title:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -8)
        local label = RowLine(row, note, 11, width)
        label:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 8)
        label:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    else
        row.title:SetPoint("LEFT", row, "LEFT", PAD, 0)
    end
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row.mark:SetPoint("TOPLEFT", row, "TOPLEFT", EDGE, -EDGE)
    row.mark:SetSize(width - 2 * EDGE, 2)
    row.mark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    return row
end

-- Marks one row of a page's strip as the one on show; that row does not click, the rest do.
function Player._SelectRow(ui, selected)
    for _, row in ipairs(ui.rows) do
        local on = row == selected
        row:SetEnabled(not on)
        Paint(row, on and Kit.SURFACES.selected or Kit.SURFACES.row)
        row.mark:SetShown(on)
        if on then
            row.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        else
            row.title:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        end
    end
end

-- One ability of the step: its icon and name; `selected` lies under the one on show.
local function AbilityButton(panel, index, onAbility)
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(SIDE - 2 * PAD, ABILITY_ROW)
    button:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    button.selected = button:CreateTexture(nil, "BACKGROUND")
    button.selected:SetAllPoints(button)
    button.selected:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.22)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(ABILITY_ROW - 4, ABILITY_ROW - 4)
    button.icon:SetPoint("LEFT", button, "LEFT", 2, 0)
    button.name = Kit.Label(button, "", 13)
    button.name:SetPoint("LEFT", button.icon, "RIGHT", 8, 0)
    button:SetScript(
        "OnClick",
        Log.Guard("способность " .. index, function()
            onAbility(index)
        end)
    )
    -- the game's own tooltip of the spell, for all that the card has no room for; `spell` is set
    -- by whoever fills the row
    button:SetScript(
        "OnEnter",
        Log.Guard("подсказка способности", function()
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetSpellByID(button.spell)
            GameTooltip:Show()
        end)
    )
    button:SetScript(
        "OnLeave",
        Log.Guard("подсказка способности", function()
            GameTooltip:Hide()
        end)
    )
    return button
end

-- The card of the ability on show, in the order of the game's own spell tooltip: range and cast,
-- then the description. A description longer than the card is cut by the client.
local function Card(panel)
    local card = { frame = CreateFrame("Frame", nil, panel) }
    card.frame:SetSize(SIDE - 2 * PAD, CARD_HEIGHT)
    card.facts = Kit.Label(card.frame, "", 12)
    card.facts:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 0, 0)
    card.facts:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    card.description = Kit.Label(card.frame, "", 12)
    card.description:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 0, -18)
    card.description:SetSize(SIDE - 2 * PAD, CARD_HEIGHT - 18)
    card.description:SetJustifyH("LEFT")
    card.description:SetJustifyV("TOP")
    card.description:SetSpacing(3)
    card.description:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    return card
end

-- Where the client finds a texture of the addon's art folder.
local function Art(name)
    return "Interface\\AddOns\\" .. ADDON .. "\\art\\" .. name
end

local function Title(parent, text)
    local title = Kit.Label(parent, text, 20)
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    return title
end

-- Builds the window that the home screen and the guides' pages sit in, hidden, and returns it. Its
-- content is WIDTH wide and starts MARGIN in from the left and GAP down from the top.
function Player._BuildShell()
    local name = ADDON .. "Frame"
    local window = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    window:Hide()
    Kit.Skin(window, Kit.SURFACES.window)
    window:SetSize(2 * MARGIN + WIDTH, GAP + TOP + 10 + VIEW_HEIGHT + 8 + STRIP + MARGIN)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript(
        "OnDragStart",
        Log.Guard("перетаскивание окна", function()
            window:StartMoving()
        end)
    )
    window:SetScript(
        "OnDragStop",
        Log.Guard("перетаскивание окна", function()
            window:StopMovingOrSizing()
        end)
    )
    tinsert(UISpecialFrames, name) -- closes on Escape
    -- the client's own close button hides the frame it sits in
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -2, -2)
    return window
end

-- A frame over the whole content of the window: the home screen or one guide's page.
local function Screen(window)
    local screen = CreateFrame("Frame", nil, window)
    screen:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -GAP)
    screen:SetSize(WIDTH, TOP + 10 + VIEW_HEIGHT + 8 + STRIP)
    return screen
end

-- Builds the home screen: a tile for each guide (Player._HOME_TILES at most), one under another, with the guide's banner (which
-- carries the boss's name) and under it the name, where it is fought and how much there is to see.
-- Returns its frame. onOpen(index) is called on a click on the tile of guides[index].
function Player._BuildHome(window, guides, onOpen)
    local home = Screen(window)
    local heading = Title(home, "Raids")
    heading:SetPoint("LEFT", home, "TOPLEFT", 2, -TOP / 2)
    for index, guide in ipairs(guides) do
        local tile = Surface(
            home,
            WIDTH,
            TILE_HEIGHT,
            Log.Guard("плитка " .. guide.name, function()
                onOpen(index)
            end)
        )
        tile:SetPoint("TOPLEFT", home, "TOPLEFT", 0, -(TOP + 10) - (index - 1) * (TILE_HEIGHT + GAP))
        tile:SetScript(
            "OnEnter",
            Log.Guard("плитка под курсором", function()
                Paint(tile, Kit.SURFACES.selected)
            end)
        )
        tile:SetScript(
            "OnLeave",
            Log.Guard("плитка под курсором", function()
                Paint(tile, Kit.SURFACES.row)
            end)
        )
        if guide.banner then
            local art = tile:CreateTexture(nil, "ARTWORK")
            art:SetPoint("TOPLEFT", tile, "TOPLEFT", EDGE, -EDGE)
            art:SetSize(WIDTH - 2 * EDGE, TILE_ART)
            art:SetTexture(Art(guide.banner))
        end
        local name = Kit.Label(tile, guide.name, 16)
        name:SetPoint("LEFT", tile, "BOTTOMLEFT", PAD + 2, TILE_TEXT / 2)
        name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        if guide.place then
            local place = Kit.Label(tile, guide.place, 12)
            place:SetPoint("LEFT", name, "RIGHT", 12, 0)
            place:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
        end
        local phases = Kit.Label(tile, ("Phases: %d"):format(#guide.scenes), 12)
        phases:SetPoint("RIGHT", tile, "BOTTOMRIGHT", -PAD - 2, TILE_TEXT / 2)
        phases:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    end
    local more = Kit.Label(home, "More raids are on the way.", 12)
    more:SetPoint("TOP", home, "TOP", 0, -(TOP + 10) - #guides * (TILE_HEIGHT + GAP) - 8)
    more:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    return home
end

-- Builds the page of a guide, hidden, and returns its parts:
-- { frame, rows = { every row of the strip }, prepRow, prepView (both nil for a guide without
--   preparation), sceneRows = { per scene }, sceneView = the frame of the arena and what stands
--   beside it, arena, mapView, board, stage, pager = the frame of previous, following and
--   stepLabel, phase, title, stepView = the frame of doPanel and abilityPanel, which the caller
--   shows in prepView's place, dos, donts, abilityButtons = { { icon, name, selected, spell }, ... },
--   doPanel and abilityPanel are returned for Player._FitPanels,
--   card = { frame, facts, description } }: dos and donts are one label each, a line of text per DO
--   or DON'T; a button's `spell` is the spell its tooltip shows, set by the caller.
-- onBack(), onPrep(), onScene(index), onStep(delta) and onAbility(index) are called on clicks.
function Player._BuildPage(window, guide, onBack, onPrep, onScene, onStep, onAbility)
    local ui = { rows = {}, sceneRows = {}, abilityButtons = {} }
    local page = Screen(window)
    page:Hide()
    ui.frame = page

    local back = Kit.Button(page, "< Raids", 76, Log.Guard("назад к рейдам", onBack))
    back:SetPoint("LEFT", page, "TOPLEFT", 0, -TOP / 2)
    local name = Title(page, guide.name)
    name:SetPoint("LEFT", back, "RIGHT", 12, 0)
    if guide.place then
        local place = Kit.Label(page, guide.place, 12)
        place:SetPoint("BOTTOMLEFT", name, "BOTTOMRIGHT", 12, 2)
        place:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    end

    -- The strip along the bottom: preparation, then the phases in order, sharing the width.
    local count = #guide.scenes + (#guide.prep > 0 and 1 or 0)
    local rowWidth = math.floor((WIDTH - (count - 1) * 4) / count)
    local function AddRow(title, note, onClick)
        local row = StripRow(page, title, note, rowWidth, onClick)
        row:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", #ui.rows * (rowWidth + 4), 0)
        ui.rows[#ui.rows + 1] = row
        return row
    end
    if #guide.prep > 0 then
        ui.prepRow = AddRow("Prep", "What the raid needs", Log.Guard("строка Prep", onPrep))
    end
    for index, scene in ipairs(guide.scenes) do
        ui.sceneRows[index] = AddRow(
            scene.title,
            scene.health,
            Log.Guard("строка " .. scene.title, function()
                onScene(index)
            end)
        )
    end

    -- the arena and what stands beside it
    local view = CreateFrame("Frame", nil, page)
    view:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(TOP + 10))
    view:SetSize(WIDTH, VIEW_HEIGHT)
    ui.sceneView = view

    -- Bottom to top inside the frame: the map, the zones on the floor, the 3D boss, the tokens.
    local frame = Kit.Panel(view, "", ARENA + 2 * EDGE, ARENA + 2 * EDGE)
    frame:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    local arena = CreateFrame("Frame", nil, frame)
    arena:SetPoint("TOPLEFT", frame, "TOPLEFT", EDGE, -EDGE)
    arena:SetSize(ARENA, ARENA)
    local level = arena:GetFrameLevel()
    ui.mapView = MapView.Create(arena)
    -- Sizes are given as well as anchors: the camera and the map are laid out in the same tick, before
    -- the client has resolved anchors. Levels leave a gap: the map's tiles sit one above its clip frame.
    ui.mapView.clip:SetAllPoints(arena)
    ui.mapView.clip:SetSize(ARENA, ARENA)
    ui.mapView.clip:SetFrameLevel(level + 1)
    -- the map is where things are, not what is read: it is toned down under the zones and tokens
    ui.mapView.clip:SetAlpha(0.6)
    ui.board = Board.Create(arena)
    ui.board.floor:SetAllPoints(arena)
    ui.board.floor:SetFrameLevel(level + 3)
    ui.stage = Stage.Create(arena)
    ui.stage.frame:SetAllPoints(arena)
    ui.stage.frame:SetSize(ARENA, ARENA)
    ui.stage.frame:SetFrameLevel(level + 4)
    ui.board.top:SetAllPoints(arena)
    ui.board.top:SetFrameLevel(level + 5)
    ui.arena = arena

    -- The caption of the picture above it: where in the fight, what to do, and at its right the
    -- buttons that change the picture.
    local caption = Kit.Panel(view, "", ARENA + 2 * EDGE, CAPTION)
    caption:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -8)
    ui.pager = CreateFrame("Frame", nil, caption)
    ui.pager:SetSize(PAGER, CAPTION)
    ui.pager:SetPoint("RIGHT", caption, "RIGHT", -PAD, 0)
    ui.following = Kit.Button(
        ui.pager,
        ">",
        32,
        Log.Guard("шаг вперёд", function()
            onStep(1)
        end)
    )
    ui.following:SetPoint("RIGHT", ui.pager, "RIGHT", 0, 0)
    ui.stepLabel = Kit.Label(ui.pager, "", 13)
    ui.stepLabel:SetPoint("RIGHT", ui.following, "LEFT", -6, 0)
    ui.stepLabel:SetWidth(44)
    ui.previous = Kit.Button(
        ui.pager,
        "<",
        32,
        Log.Guard("шаг назад", function()
            onStep(-1)
        end)
    )
    ui.previous:SetPoint("RIGHT", ui.stepLabel, "LEFT", -6, 0)
    ui.phase = Kit.Label(caption, "", 12)
    ui.phase:SetPoint("TOPLEFT", caption, "TOPLEFT", PAD, -PAD)
    ui.phase:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    ui.title = Kit.Label(caption, "", 18)
    ui.title:SetPoint("TOPLEFT", ui.phase, "BOTTOMLEFT", 0, -4)
    -- up to the step buttons
    ui.title:SetWidth(ARENA + 2 * EDGE - 2 * PAD - PAGER - 8)
    ui.title:SetJustifyH("LEFT")
    ui.title:SetWordWrap(false)
    ui.title:SetTextColor(1, 1, 1)

    -- Beside the arena, one of two: the preparation list, or the step's column.
    if ui.prepRow then
        ui.prepView = Player._BuildPrep(view, guide.prep, SIDE)
        ui.prepView:SetPoint("TOPLEFT", frame, "TOPRIGHT", GAP, 0)
        ui.prepView:SetSize(SIDE, VIEW_HEIGHT)
    end
    ui.stepView = CreateFrame("Frame", nil, view)
    ui.stepView:SetPoint("TOPLEFT", frame, "TOPRIGHT", GAP, 0)
    ui.stepView:SetSize(SIDE, VIEW_HEIGHT)

    -- The step's column: what to do, and under it the abilities. The caller gives both panels the
    -- height of what they hold. An empty label takes no height, so DON'T follows the last DO.
    ui.doPanel = Kit.Panel(ui.stepView, "", SIDE, 1)
    ui.doPanel:SetPoint("TOPLEFT", ui.stepView, "TOPLEFT", 0, 0)
    local doHeading = Heading(ui.doPanel, "What to do")
    ui.dos = Line(ui.doPanel)
    ui.dos:SetPoint("TOPLEFT", doHeading, "BOTTOMLEFT", 0, -8)
    ui.donts = Line(ui.doPanel)
    ui.donts:SetPoint("TOPLEFT", ui.dos, "BOTTOMLEFT", 0, -6)

    ui.abilityPanel = Kit.Panel(ui.stepView, "", SIDE, 1)
    ui.abilityPanel:SetPoint("TOPLEFT", ui.doPanel, "BOTTOMLEFT", 0, -8)
    local abilityHeading = Heading(ui.abilityPanel, "Abilities")
    for index = 1, ABILITIES do
        local button = AbilityButton(ui.abilityPanel, index, onAbility)
        button:SetPoint("TOPLEFT", abilityHeading, "BOTTOMLEFT", 0, -8 - (index - 1) * ABILITY_ROW)
        ui.abilityButtons[index] = button
    end
    ui.card = Card(ui.abilityPanel)
    return ui
end

-- Gives the two panels beside the arena the height of what they hold now: the DO and DON'T lines
-- as the client laid them out, and `abilities` rows with, when `withCard`, the card under the last.
function Player._FitPanels(ui, abilities, withCard)
    ui.doPanel:SetHeight(PAD + 13 + 8 + ui.dos:GetStringHeight() + 6 + ui.donts:GetStringHeight() + PAD)
    ui.abilityPanel:SetShown(abilities > 0)
    if abilities == 0 then return end
    ui.card.frame:ClearAllPoints()
    ui.card.frame:SetPoint("TOPLEFT", ui.abilityButtons[abilities], "BOTTOMLEFT", 0, -8)
    ui.abilityPanel:SetHeight(PAD + 13 + 8 + abilities * ABILITY_ROW + (withCard and 8 + CARD_HEIGHT or 0) + PAD)
end
