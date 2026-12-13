-- The player's window: the step's caption and step buttons over the arena, beside it the DO / DON'T
-- lines and the boss's abilities, and under the window its tabs (preparation, then the phases). It only builds widgets and reports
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
-- under the window's title bar
local TOP = 30
-- the phase and the step's title above the arena, with the step buttons at their right
local HEADER = 48
-- as many as a step of the guide format may hold
local ABILITIES = 6
local ICON = 32
local CARD_HEIGHT = 160
-- The column beside the arena is as tall as the arena, 480, and reads top to bottom: DO and DON'T,
-- six lines each at most (three of the format's 80 bytes wrap to that at this width, wider ones are
-- cut), 192; the abilities' heading and icons, 76; the card of the one picked, 160.

local function Line(view)
    local line = Kit.Label(view, "", 13)
    line:SetWidth(SIDE)
    line:SetJustifyH("LEFT")
    line:SetSpacing(3)
    line:SetMaxLines(6)
    line:SetTextColor(0.94, 0.94, 0.94)
    return line
end

-- One ability of the step: its icon; `selected` is the frame around the one on show.
local function AbilityButton(view, index, onAbility)
    local button = CreateFrame("Button", nil, view)
    button:SetSize(ICON, ICON)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.selected = button:CreateTexture(nil, "BACKGROUND")
    button.selected:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
    button.selected:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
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

-- The card of the ability on show, in the order of the game's own spell tooltip: name, range and
-- cast, description. A description longer than the card is cut by the client.
local function Card(view)
    local card = { frame = CreateFrame("Frame", nil, view) }
    card.frame:SetSize(SIDE, CARD_HEIGHT)
    card.name = Kit.Label(card.frame, "", 15)
    card.name:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 0, 0)
    card.name:SetTextColor(1, 1, 1)
    card.name:SetWidth(SIDE)
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    card.facts = Kit.Label(card.frame, "", 12)
    card.facts:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
    card.description = Kit.Label(card.frame, "", 12)
    card.description:SetPoint("TOPLEFT", card.facts, "BOTTOMLEFT", 0, -6)
    card.description:SetSize(SIDE, CARD_HEIGHT - 46)
    card.description:SetJustifyH("LEFT")
    card.description:SetJustifyV("TOP")
    card.description:SetSpacing(3)
    card.description:SetTextColor(1, 0.82, 0)
    return card
end

-- A tab under the window's bottom edge, the client's own: `id` counts them from the left, and the
-- client's PanelTemplates functions find a tab by the window's name and that number.
local function Tab(window, id, text, onClick)
    local name = window:GetName() .. "Tab"
    local tab = CreateFrame("Button", name .. id, window, "PanelTabButtonTemplate")
    tab:SetID(id)
    tab:SetText(text)
    tab:SetScript("OnClick", onClick)
    if id == 1 then
        tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 11, 2)
    else
        tab:SetPoint("TOPLEFT", _G[name .. (id - 1)], "TOPRIGHT", 3, 0)
    end
    return id
end

-- Builds the window for a guide and returns its parts:
-- { window, prepTab, prepView (both nil for a guide without preparation), tabs = { per scene },
--   sceneView = the frame of all that follows, arena, mapView, board, stage, previous, following,
--   stepLabel, phase, title, dos, donts, abilityHeading, abilityButtons = { { icon, selected }, ... },
--   card = { frame, name, facts, description } }: prepTab and tabs hold what PanelTemplates_SetTab
-- takes to select that tab; dos and donts are one label each, a line of text per DO or DON'T.
-- onPrep(), onScene(index), onStep(delta) and onAbility(index) are called on clicks.
function Player._BuildWindow(guide, onPrep, onScene, onStep, onAbility)
    local ui = { tabs = {}, abilityButtons = {} }
    local name = ADDON .. "Frame"
    local window = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    ui.window = window
    -- shown by the player once everything in it is in place
    window:Hide()
    window:SetSize(ARENA + SIDE + 3 * MARGIN, TOP + HEADER + 4 + ARENA + MARGIN)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    -- the tabs hang under the window and must stay on screen with it
    window:SetClampRectInsets(0, 0, 0, -30)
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

    local tabCount = 0
    if #guide.prep > 0 then
        tabCount = tabCount + 1
        ui.prepTab = Tab(window, tabCount, "Prep", Log.Guard("вкладка Prep", onPrep))
        ui.prepView = Player._BuildPrep(window, guide.prep)
        ui.prepView:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -TOP)
        ui.prepView:SetSize(ARENA + SIDE + MARGIN, HEADER + 4 + ARENA)
    end
    for index, scene in ipairs(guide.scenes) do
        tabCount = tabCount + 1
        ui.tabs[index] = Tab(
            window,
            tabCount,
            scene.title,
            Log.Guard("вкладка " .. scene.title, function()
                onScene(index)
            end)
        )
    end
    PanelTemplates_SetNumTabs(window, tabCount)

    -- everything about the scene on show sits in one frame, so that the preparation view can take its place
    local view = CreateFrame("Frame", nil, window)
    view:SetPoint("TOPLEFT", window, "TOPLEFT", MARGIN, -TOP)
    view:SetSize(ARENA + SIDE + MARGIN, HEADER + 4 + ARENA)
    ui.sceneView = view

    -- The header reads as the caption of the picture under it: where in the fight, what to do, and
    -- at its right the buttons that change the picture.
    ui.phase = Kit.Label(view, "", 12)
    ui.phase:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -2)
    ui.phase:SetTextColor(1, 0.82, 0)
    ui.phase:SetWidth(ARENA - 130)
    ui.phase:SetJustifyH("LEFT")
    ui.phase:SetWordWrap(false)
    ui.title = Kit.Label(view, "", 20)
    ui.title:SetPoint("TOPLEFT", ui.phase, "BOTTOMLEFT", 0, -4)
    ui.title:SetWidth(ARENA - 130)
    ui.title:SetJustifyH("LEFT")
    ui.title:SetWordWrap(false)
    ui.title:SetTextColor(1, 1, 1)
    ui.following = Kit.Button(
        view,
        ">",
        32,
        Log.Guard("шаг вперёд", function()
            onStep(1)
        end)
    )
    ui.following:SetPoint("RIGHT", view, "TOPLEFT", ARENA, -HEADER / 2)
    ui.stepLabel = Kit.Label(view, "", 14)
    ui.stepLabel:SetPoint("RIGHT", ui.following, "LEFT", -6, 0)
    ui.stepLabel:SetWidth(44)
    ui.previous = Kit.Button(
        view,
        "<",
        32,
        Log.Guard("шаг назад", function()
            onStep(-1)
        end)
    )
    ui.previous:SetPoint("RIGHT", ui.stepLabel, "LEFT", -6, 0)

    -- Bottom to top: the map, the zones on the floor, the 3D boss, the tokens.
    local arena = Kit.Panel(view, "", ARENA, ARENA)
    arena:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(HEADER + 4))
    local level = arena:GetFrameLevel()
    ui.mapView = MapView.Create(arena)
    -- Sizes are given as well as anchors: the camera and the map are laid out in the same tick, before
    -- the client has resolved anchors. Levels leave a gap: the map's tiles sit one above its clip frame.
    ui.mapView.clip:SetAllPoints(arena)
    ui.mapView.clip:SetSize(ARENA, ARENA)
    ui.mapView.clip:SetFrameLevel(level + 1)
    -- the map is where things are, not what is read: it is toned down under the zones and tokens
    ui.mapView.clip:SetAlpha(0.55)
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

    -- an empty label takes no height, so each part follows the last line above it whatever their number
    ui.dos = Line(view)
    ui.dos:SetPoint("TOPLEFT", arena, "TOPRIGHT", MARGIN, 0)
    ui.donts = Line(view)
    ui.donts:SetPoint("TOPLEFT", ui.dos, "BOTTOMLEFT", 0, -6)
    ui.abilityHeading = Kit.Label(view, "", 12)
    ui.abilityHeading:SetPoint("TOPLEFT", ui.donts, "BOTTOMLEFT", 0, -14)
    ui.abilityHeading:SetTextColor(1, 0.82, 0)
    for index = 1, ABILITIES do
        local button = AbilityButton(view, index, onAbility)
        button:SetPoint("TOPLEFT", ui.abilityHeading, "BOTTOMLEFT", (index - 1) * (ICON + 6) + 2, -8)
        ui.abilityButtons[index] = button
    end
    ui.card = Card(view)
    ui.card.frame:SetPoint("TOPLEFT", ui.abilityHeading, "BOTTOMLEFT", 0, -(8 + ICON + 10))
    return ui
end
