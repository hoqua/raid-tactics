-- The player's window: a row of tabs (preparation, then the phases), the arena with the step buttons under it, and beside it
-- the step's title, DO / DON'T lines and the boss's abilities. It only builds widgets and reports
-- clicks; what they show is set by index.lua.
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
-- as many as a step of the guide format may hold
local ABILITIES = 6
local ICON = 36
local CARD_HEIGHT = 160
-- as many tabs as a guide of the format may need: preparation and six scenes
local TAB_WIDTH = 110

-- The column beside the arena is as tall as the arena and the step buttons under it: 510. The
-- abilities hang from its bottom and take 227 (heading 12, gap 9, icons 36, gap 10, card 160). That
-- leaves 283 at the top: the phase line 18, a title of two lines 56, and 198 for the twelve lines
-- that three DO and three DON'T of the format's 80 bytes wrap to at this width.
local function Line(view, colour)
    local line = Kit.Label(view, "", 13)
    line:SetWidth(SIDE)
    line:SetJustifyH("LEFT")
    line:SetSpacing(3)
    line:SetTextColor(colour[1], colour[2], colour[3])
    return line
end

-- One ability of the step: its icon; `selected` is the frame around the one on show.
local function AbilityButton(view, index, onAbility)
    local button = CreateFrame("Button", nil, view)
    button:SetSize(ICON, ICON)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.selected = button:CreateTexture(nil, "BACKGROUND")
    button.selected:SetPoint("TOPLEFT", button, "TOPLEFT", -3, 3)
    button.selected:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 3, -3)
    button.selected:SetColorTexture(1, 0.82, 0, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints(button)
    button:SetScript(
        "OnClick",
        Log.Guard("способность " .. index, function()
            onAbility(index)
        end)
    )
    return button
end

-- The card of the ability on show, laid out as the game's own spell tooltip. A description longer
-- than the card is cut by the client.
local function Card(view)
    local card = { frame = Kit.Panel(view, "", SIDE, CARD_HEIGHT) }
    card.name = Kit.Label(card.frame, "", 15)
    card.name:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 10, -10)
    card.name:SetTextColor(1, 1, 1)
    card.name:SetWidth(SIDE - 20)
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    card.facts = Kit.Label(card.frame, "", 12)
    card.facts:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -5)
    card.description = Kit.Label(card.frame, "", 12)
    card.description:SetPoint("TOPLEFT", card.facts, "BOTTOMLEFT", 0, -7)
    card.description:SetSize(SIDE - 20, CARD_HEIGHT - 64)
    card.description:SetJustifyH("LEFT")
    card.description:SetJustifyV("TOP")
    card.description:SetSpacing(3)
    card.description:SetTextColor(1, 0.82, 0)
    return card
end

-- Builds the window for a guide and returns its parts:
-- { window, prepTab, prepView (both nil for a guide without preparation), tabs = { button per scene },
--   sceneView = the frame of all that follows, arena, mapView, board, stage, previous, following, stepLabel,
--   phase, title, dos, donts, abilityHeading, abilityButtons = { { icon, selected }, ... }, card =
--   { frame, name, facts, description } }: dos and donts are one label each, a line of text per DO or
-- DON'T. The arena is on the left; the step's words and the boss's abilities are in a column beside it.
-- onPrep(), onScene(index), onStep(delta) and onAbility(index) are called on clicks.
function Player._BuildWindow(guide, onPrep, onScene, onStep, onAbility)
    local ui = { tabs = {}, abilityButtons = {} }
    local name = ADDON .. "Frame"
    local window = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    ui.window = window
    window:SetSize(ARENA + SIDE + 3 * MARGIN, ARENA + 60 + 8 + 22 + MARGIN)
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
    local title = window.TitleText or (window.TitleContainer and window.TitleContainer.TitleText)
    if title then title:SetText(guide.name) end
    tinsert(UISpecialFrames, name) -- closes on Escape

    local last
    if #guide.prep > 0 then
        ui.prepTab = Kit.Button(window, "PREP", TAB_WIDTH, Log.Guard("вкладка PREP", onPrep))
        ui.prepTab:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -30)
        last = ui.prepTab
        ui.prepView = Player._BuildPrep(window, guide.prep)
        ui.prepView:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -60)
        ui.prepView:SetSize(ARENA + SIDE + MARGIN, ARENA)
    end
    for index, scene in ipairs(guide.scenes) do
        local tab = Kit.Button(
            window,
            scene.title,
            TAB_WIDTH,
            Log.Guard("вкладка " .. scene.title, function()
                onScene(index)
            end)
        )
        if last then
            tab:SetPoint("LEFT", last, "RIGHT", 4, 0)
        else
            tab:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -30)
        end
        ui.tabs[index], last = tab, tab
    end

    -- everything about the scene on show sits in one frame, so that the preparation view can take its place
    local view = CreateFrame("Frame", nil, window)
    view:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -60)
    view:SetSize(ARENA + SIDE + MARGIN, ARENA + 8 + 22)
    ui.sceneView = view

    -- Bottom to top: the map, the zones on the floor, the 3D boss, the tokens.
    local arena = Kit.Panel(view, "", ARENA, ARENA)
    arena:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    local level = arena:GetFrameLevel()
    ui.mapView = MapView.Create(arena)
    -- Sizes are given as well as anchors: the camera and the map are laid out in the same tick, before
    -- the client has resolved anchors. Levels leave a gap: the map's tiles sit one above its clip frame.
    ui.mapView.clip:SetAllPoints(arena)
    ui.mapView.clip:SetSize(ARENA, ARENA)
    ui.mapView.clip:SetFrameLevel(level + 1)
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

    ui.previous = Kit.Button(
        view,
        "<",
        40,
        Log.Guard("шаг назад", function()
            onStep(-1)
        end)
    )
    ui.previous:SetPoint("TOPLEFT", arena, "BOTTOMLEFT", 0, -8)
    ui.stepLabel = Kit.Label(view, "", 14)
    ui.stepLabel:SetPoint("LEFT", ui.previous, "RIGHT", 10, 0)
    ui.stepLabel:SetWidth(90)
    ui.following = Kit.Button(
        view,
        ">",
        40,
        Log.Guard("шаг вперёд", function()
            onStep(1)
        end)
    )
    ui.following:SetPoint("LEFT", ui.stepLabel, "RIGHT", 10, 0)

    ui.phase = Kit.Label(view, "", 12)
    ui.phase:SetPoint("TOPLEFT", arena, "TOPRIGHT", MARGIN, 0)
    ui.phase:SetTextColor(1, 0.82, 0)
    ui.title = Kit.Label(view, "", 20)
    ui.title:SetPoint("TOPLEFT", ui.phase, "BOTTOMLEFT", 0, -6)
    ui.title:SetWidth(SIDE)
    ui.title:SetJustifyH("LEFT")
    ui.title:SetTextColor(1, 1, 1)
    -- an empty label takes no height, so DON'T follows the last DO line whatever their number
    ui.dos = Line(view, { 0.45, 0.95, 0.5 })
    ui.dos:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -12)
    ui.donts = Line(view, { 1, 0.45, 0.4 })
    ui.donts:SetPoint("TOPLEFT", ui.dos, "BOTTOMLEFT", 0, -6)

    ui.card = Card(view)
    ui.card.frame:SetPoint("BOTTOMLEFT", arena, "BOTTOMRIGHT", MARGIN, -30)
    for index = 1, ABILITIES do
        local button = AbilityButton(view, index, onAbility)
        button:SetPoint("BOTTOMLEFT", ui.card.frame, "TOPLEFT", (index - 1) * (ICON + 8) + 3, 10)
        ui.abilityButtons[index] = button
    end
    ui.abilityHeading = Kit.Label(view, "", 12)
    ui.abilityHeading:SetPoint("BOTTOMLEFT", ui.card.frame, "TOPLEFT", 0, 10 + ICON + 9)
    ui.abilityHeading:SetTextColor(1, 0.82, 0)
    return ui
end
