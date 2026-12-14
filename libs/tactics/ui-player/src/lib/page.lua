-- A guide's page, top to bottom: the way back and the boss's name; the arena with its caption and
-- page arrows under it, and beside it a parchment page with either the preparation list or what
-- to do and the boss's abilities. The bar of the fight in the caption opens the preparation list
-- and the phases.
local _, ns = ...
local View = ns.lib("tactics-ui-player")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")
local MapView = ns.use("shared-ui-map-view")
local Stage = ns.use("shared-ui-stage")
local Board = ns.use("tactics-ui-board")

local ARENA = 480
local SIDE = 300
local GAP = 12
local EDGE = Kit.EDGE
-- under the arena, CAPTION_GAP below it: where in the fight, the picture's title and which
-- picture of how many
local CAPTION = 80
local CAPTION_GAP = 8
-- the client's page arrows are 32 across; the caption's middle keeps ARROW_ROOM from either end
local ARROW = 32
local ARROW_ROOM = ARROW + 8
-- the bar of the fight in the caption, between the page arrows: a kit panel and inside it a part
-- for each row, in the client's own bar texture. The preparation list's part is PREP_PART wide,
-- the phases share the rest.
local BAR_WIDTH = (ARENA + 2 * EDGE) - 2 * ARROW_ROOM - 2 * EDGE
local BAR_HEIGHT = 16
local PREP_PART = 56
local BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
-- a part of the bar: the one on show, and the rest
local BAR_LIT = { 0.9, 0.1, 0.08 }
local BAR_DIM = { 0.33, 0.14, 0.12 }
-- the client's dialog frame round the arena (DialogBorderNoCenterTemplate, its metal with
-- diamonds): it reaches this far out of the arena's panel, its metal from 8 to 26 in from its
-- own edge, so the metal lies over the outer rim of the map
local FRAME_OUTSET = 14
-- as many as a step of the guide format may hold
local ABILITIES = 6
local ABILITY_ROW = 26
-- the facts and three lines of the guide's note
local CARD_HEIGHT = 96
-- as many DO and DON'T lines as a step of the guide format may hold, three of each
local ADVICE = 6
local ADVICE_GAP = 8
-- the client's tick and cross (the atlases were seen in game) and their size before a line
local DO_MARK, DONT_MARK = "common-icon-checkmark", "common-icon-redx"
local MARK = 14
-- the picker of the viewer's role: a button per role at the right of the top line
local ROLE_BUTTON = 24
-- the arena with its caption, and what stands beside it
local VIEW_HEIGHT = ARENA + 2 * EDGE + CAPTION_GAP + CAPTION
-- every screen of the window is as large as a page under its top line, and starts View._UNDER_TOP
-- under that line: the arena's frame, which reaches out of its panel, starts clear of it
View._PAGE_WIDTH = ARENA + 2 * EDGE + GAP + SIDE
View._PAGE_HEIGHT = VIEW_HEIGHT
View._UNDER_TOP = FRAME_OUTSET

-- One DO or DON'T line: a mark and beside it the text, which wraps under itself, not the mark.
local function AdviceRow(section, width)
    local row = { mark = section:CreateTexture(nil, "ARTWORK") }
    row.mark:SetSize(MARK, MARK)
    row.text = Kit.Display(section, "", Kit.INK.text)
    row.text:SetPoint("TOPLEFT", row.mark, "TOPRIGHT", 6, 0)
    row.text:SetWidth(width - MARK - 6)
    row.text:SetJustifyH("LEFT")
    row.text:SetSpacing(3)
    return row
end

-- Lights rows[index]'s part of the bar of the fight as the one on show; that part does not
-- click, the rest do.
function View.SelectRow(ui, index)
    for partIndex, part in ipairs(ui.rows) do
        local fill = partIndex == index and BAR_LIT or BAR_DIM
        part.surface:SetVertexColor(fill[1], fill[2], fill[3])
        part:SetEnabled(partIndex ~= index)
    end
end

-- One ability of the step: its icon and name; `selected` lies under the one on show, and `spell`
-- is the spell its tooltip shows (View.ShowStep).
local function AbilityButton(section, width, index, onAbility)
    local button = CreateFrame("Button", nil, section)
    button:SetSize(width, ABILITY_ROW)
    button:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    button.selected = button:CreateTexture(nil, "BACKGROUND")
    button.selected:SetAllPoints(button)
    local wash = Kit.WASH
    button.selected:SetColorTexture(wash[1], wash[2], wash[3], wash[4])
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(ABILITY_ROW - 4, ABILITY_ROW - 4)
    button.icon:SetPoint("LEFT", button, "LEFT", 2, 0)
    button.name = Kit.Display(button, "", Kit.INK.text)
    button.name:SetPoint("LEFT", button.icon, "RIGHT", 8, 0)
    button:SetScript(
        "OnClick",
        Log.Guard("способность " .. index, function()
            PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT)
            onAbility(index)
        end)
    )
    -- the game's own tooltip of the spell, for all that the card has no room for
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

-- The card of the ability on show: range and cast, then the guide's note on it. A note longer
-- than the card is cut by the client.
local function Card(section, width)
    local card = { frame = CreateFrame("Frame", nil, section) }
    card.frame:SetSize(width, CARD_HEIGHT)
    card.facts = Kit.Display(card.frame, "", Kit.INK.small)
    card.facts:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 0, 0)
    card.note = Kit.Display(card.frame, "", Kit.INK.text)
    card.note:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 0, -20)
    card.note:SetSize(width, CARD_HEIGHT - 20)
    card.note:SetJustifyH("LEFT")
    card.note:SetJustifyV("TOP")
    card.note:SetSpacing(3)
    return card
end

-- The arena: bottom to top inside its panel, the map, the zones on the floor, the 3D boss and the
-- tokens. Returns the panel.
local function BuildArena(view, ui)
    local panel = Kit.Panel(view, ARENA + 2 * EDGE, ARENA + 2 * EDGE)
    panel:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    local arena = CreateFrame("Frame", nil, panel)
    arena:SetPoint("TOPLEFT", panel, "TOPLEFT", EDGE, -EDGE)
    arena:SetSize(ARENA, ARENA)
    local level = arena:GetFrameLevel()
    ui.mapView = MapView.Create(arena)
    -- Sizes are given as well as anchors: the camera and the map are laid out in the same tick, before
    -- the client has resolved anchors. Levels leave a gap: the map's tiles sit one above its clip frame.
    ui.mapView.clip:SetAllPoints(arena)
    ui.mapView.clip:SetSize(ARENA, ARENA)
    ui.mapView.clip:SetFrameLevel(level + 1)
    -- the map is where things are, not what is read: it is toned down a little under the zones and tokens
    ui.mapView.clip:SetAlpha(0.85)
    ui.board = Board.Create(arena)
    ui.board.floor:SetAllPoints(arena)
    ui.board.floor:SetFrameLevel(level + 3)
    ui.stage = Stage.Create(arena)
    ui.stage.frame:SetAllPoints(arena)
    ui.stage.frame:SetSize(ARENA, ARENA)
    ui.stage.frame:SetFrameLevel(level + 4)
    ui.board.top:SetAllPoints(arena)
    ui.board.top:SetFrameLevel(level + 5)
    local frame = CreateFrame("Frame", nil, panel, "DialogBorderNoCenterTemplate")
    frame:SetPoint("TOPLEFT", panel, "TOPLEFT", -FRAME_OUTSET, FRAME_OUTSET)
    frame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", FRAME_OUTSET, -FRAME_OUTSET)
    -- The template keeps to its parent's level (useParentLevel in its XML), and the window's raise
    -- on each show and click would put it back there, under the map: it is let go of that and
    -- raised over the map, the boss and the tokens.
    frame:SetUsingParentLevel(false)
    frame:SetFrameLevel(level + 6)
    ui.arena = arena
    return panel
end

-- One of the client's page arrows (the spellbook's), at an end of the caption; it turns the page
-- with the spellbook's sound.
local function PageArrow(pager, template, point, label, onClick)
    local arrow = CreateFrame("Button", nil, pager, template)
    arrow:SetPoint(point, pager, point, 0, 0)
    arrow:SetScript(
        "OnClick",
        Log.Guard(label, function()
            PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
            onClick()
        end)
    )
    return arrow
end

-- The bar of the fight: a part for each of `rows` ({ { title }, ... }), left to right, each with
-- its title, the one on show lit (View.SelectRow); a click on another calls onRow(index). With
-- `prep` the first row is the preparation list's, a short part of its own. With `health`
-- ({ { from, to }, ... } in percent, one for each phase) the bar is her health, full at the left
-- and dead at the right, each phase's part as wide as the health it spans and the percents over the
-- cuts; without it the phases share the bar alike.
local function BuildBar(caption, ui, rows, prep, health, onRow)
    local bar = Kit.Panel(caption, BAR_WIDTH + 2 * EDGE, BAR_HEIGHT + 2 * EDGE)
    bar:SetPoint("TOP", caption, "TOP", 0, -12)
    local lead = prep and PREP_PART or 0
    local phases = #rows - (prep and 1 or 0)
    local width = BAR_WIDTH - lead
    -- where a phase's part starts and ends, from the bar's left edge
    local function Span(phase)
        if health then
            local span = health[phase]
            return lead + (100 - span.from) / 100 * width, lead + (100 - span.to) / 100 * width
        end
        return lead + (phase - 1) / phases * width, lead + phase / phases * width
    end
    local function Mark(x, percent)
        local mark = Kit.Display(bar, percent .. "%", Kit.INK.small)
        mark:SetPoint("BOTTOM", bar, "TOPLEFT", EDGE + x, 0)
    end
    for index, row in ipairs(rows) do
        local left, right = 0, lead
        if not prep or index > 1 then
            left, right = Span(index - (prep and 1 or 0))
        end
        -- a pixel of the panel shows either side of a part
        local part = CreateFrame("Button", nil, bar)
        part:SetPoint("TOPLEFT", bar, "TOPLEFT", EDGE + left + 1, -EDGE)
        part:SetSize(right - left - 2, BAR_HEIGHT)
        part.surface = part:CreateTexture(nil, "ARTWORK")
        part.surface:SetAllPoints(part)
        part.surface:SetTexture(BAR_TEXTURE)
        part:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
        -- the client's small fonts: grey for a part that clicks, gold under the pointer, white for
        -- the one on show, which does not click
        part:SetNormalFontObject("GameFontDisableSmall")
        part:SetHighlightFontObject("GameFontNormalSmall")
        part:SetDisabledFontObject("GameFontHighlightSmall")
        part:SetText(row.title)
        part:SetScript(
            "OnClick",
            Log.Guard("часть полосы " .. row.title, function()
                PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
                onRow(index)
            end)
        )
        if health and (not prep or index > 1) then
            local phase = index - (prep and 1 or 0)
            Mark(left, health[phase].from)
            if phase == phases then Mark(right, health[phase].to) end
        end
        ui.rows[index] = part
    end
end

-- The caption of the picture above it, between the page arrows that change the picture: the bar
-- of the fight, the picture's title in the display font, and which picture of the phase it is.
local function BuildCaption(view, ui, arenaPanel, content, on)
    local width = ARENA + 2 * EDGE
    local caption = CreateFrame("Frame", nil, view)
    caption:SetSize(width, CAPTION)
    caption:SetPoint("TOPLEFT", arenaPanel, "BOTTOMLEFT", 0, -CAPTION_GAP)
    ui.pager = CreateFrame("Frame", nil, caption)
    ui.pager:SetAllPoints(caption)
    ui.previous = PageArrow(ui.pager, "PagingControlsPrevPageButtonTemplate", "LEFT", "шаг назад", function()
        on.step(-1)
    end)
    ui.following = PageArrow(
        ui.pager,
        "PagingControlsNextPageButtonTemplate",
        "RIGHT",
        "шаг вперёд",
        function()
            on.step(1)
        end
    )
    BuildBar(caption, ui, content.rows, content.prep ~= nil, content.health, on.row)
    -- between the arrows
    ui.title = Kit.Display(caption, "", Kit.DISPLAY.title, Kit.COLOURS.ink)
    ui.title:SetPoint("TOP", caption, "TOP", 0, -40)
    ui.title:SetWidth(width - 2 * ARROW_ROOM)
    ui.title:SetWordWrap(false)
    ui.stepLabel = Kit.Display(ui.pager, "", Kit.INK.small)
    ui.stepLabel:SetPoint("BOTTOM", caption, "BOTTOM", 0, 2)
end

-- The step's parchment page: what to do, and under it the abilities and the card of the one on
-- show; Fit gives both parts the height of what they hold.
local function BuildStep(ui, texts, onAbility)
    local width = SIDE - 2 * View._INK_PAD
    ui.doPanel = View._Section(ui.stepView, texts.todo, SIDE)
    ui.doPanel:SetPoint("TOPLEFT", ui.stepView, "TOPLEFT", 0, -6)
    for index = 1, ADVICE do
        ui.advice[index] = AdviceRow(ui.doPanel, width)
    end

    ui.abilityPanel = View._Section(ui.stepView, texts.abilities, SIDE)
    ui.abilityPanel:SetPoint("TOPLEFT", ui.doPanel, "BOTTOMLEFT", 0, -6)
    for index = 1, ABILITIES do
        local button = AbilityButton(ui.abilityPanel, width, index, onAbility)
        button:SetPoint(
            "TOPLEFT",
            ui.abilityPanel,
            "TOPLEFT",
            View._INK_PAD,
            -View._SECTION_HEAD - (index - 1) * ABILITY_ROW
        )
        ui.abilityButtons[index] = button
    end
    ui.card = Card(ui.abilityPanel, width)
    ui.adviceHeight, ui.abilities = 0, 0
end

-- Gives the two parts of the step's page the height of what they hold now: the DO and DON'T
-- lines, and the ability rows with the card, when it is on show, under the last.
local function Fit(ui)
    ui.doPanel:SetHeight(View._SECTION_HEAD + ui.adviceHeight + 6)
    local abilities = ui.abilities
    ui.abilityPanel:SetShown(abilities > 0)
    if abilities == 0 then return end
    ui.card.frame:ClearAllPoints()
    ui.card.frame:SetPoint("TOPLEFT", ui.abilityButtons[abilities], "BOTTOMLEFT", 0, -8)
    local card = ui.card.frame:IsShown() and 8 + CARD_HEIGHT or 0
    ui.abilityPanel:SetHeight(View._SECTION_HEAD + abilities * ABILITY_ROW + card)
end

-- The picker of the viewer's role at the right of the top line: `label`, then a button for each
-- of `roles` ({ { id, name }, ... }, left to right) with its badge and its name as a tooltip.
-- onRole(id) is called on a click.
local function BuildRoles(page, ui, roles, label, onRole)
    local previous
    for index = #roles, 1, -1 do
        local role = roles[index]
        local button = CreateFrame("Button", nil, page)
        button:SetSize(ROLE_BUTTON, ROLE_BUTTON)
        if previous then
            button:SetPoint("RIGHT", previous, "LEFT", -4, 0)
        else
            button:SetPoint("RIGHT", page, "TOPRIGHT", -4, -View._TOP / 2)
        end
        button.badge = button:CreateTexture(nil, "ARTWORK")
        button.badge:SetAllPoints(button)
        button.badge:SetAtlas(Board.ROLE_ATLASES[role.id])
        -- under the pointer the sign itself brightens, in its own shape
        button:SetHighlightAtlas(Board.ROLE_ATLASES[role.id], "ADD")
        button.role = role.id
        button:SetScript(
            "OnClick",
            Log.Guard("роль " .. role.id, function()
                PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
                onRole(role.id)
            end)
        )
        button:SetScript(
            "OnEnter",
            Log.Guard("подсказка роли", function()
                GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
                GameTooltip:SetText(role.name)
                GameTooltip:Show()
            end)
        )
        button:SetScript(
            "OnLeave",
            Log.Guard("подсказка роли", function()
                GameTooltip:Hide()
            end)
        )
        ui.roles[index] = button
        previous = button
    end
    local caption = Kit.Label(page, label, 11, Kit.COLOURS.muted)
    caption:SetPoint("RIGHT", previous, "LEFT", -10, 0)
end

-- Shows which role the viewer picked: its sign as it is and the others faded grey; with nil
-- every sign as it is.
function View.SelectRole(ui, role)
    for _, button in ipairs(ui.roles) do
        local mine = button.role == role
        button.badge:SetDesaturated(role ~= nil and not mine)
        button:SetAlpha((role == nil or mine) and 1 or Board.OTHERS_ALPHA)
    end
end

-- Builds a page, hidden, and returns its parts.
-- content: { name, place = text or nil, rows = { { title }, ... } for the bar of the fight, the
--   preparation list first when there is one,
--   health = { { from, to }, ... }, the boss's health in percent through each phase, or nil for a
--   fight that does not go by it, prep = the groups of View._Prep or nil for a page without a
--   preparation list, roles = { { id, name }, ... } the roles the viewer may pick, ids of
--   Board.ROLE_ATLASES }.
-- texts: { back, todo, abilities, role, prep }, the words on the way back, over the two parts of
--   a step, before the role picker and over the preparation list.
-- on: { back(), row(index), step(delta), ability(index), role(id) }, called on clicks.
-- Returns the page's parts: { frame, sceneView = the frame of the arena and what stands beside it,
--   arena, and in it mapView, board and stage, for the caller to draw on }. What else it shows is
--   set with View.ShowPrep or View.ShowStep, View.SelectAbility, View.SetAdvice, View.SelectRow
--   and View.SelectRole (none picked at first).
function View.Page(window, content, texts, on)
    local ui = { rows = {}, abilityButtons = {}, advice = {}, roles = {}, prepTitle = texts.prep }
    local page = View._Screen(window)
    page:Hide()
    ui.frame = page

    local back = Kit.Button(page, texts.back, 76, "назад к рейдам", on.back)
    back:SetPoint("LEFT", page, "TOPLEFT", View._LEAD, -View._TOP / 2)
    local name = Kit.Display(page, content.name, Kit.DISPLAY.name, Kit.COLOURS.gold)
    name:SetPoint("LEFT", back, "RIGHT", 14, 0)
    if content.place then
        local place = Kit.Label(page, content.place, 12, Kit.COLOURS.muted)
        place:SetPoint("BOTTOMLEFT", name, "BOTTOMRIGHT", 12, 6)
    end
    BuildRoles(page, ui, content.roles, texts.role, on.role)

    local view = CreateFrame("Frame", nil, page)
    view:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(View._TOP + View._UNDER_TOP))
    view:SetSize(View._PAGE_WIDTH, VIEW_HEIGHT)
    ui.sceneView = view
    local arenaPanel = BuildArena(view, ui)
    BuildCaption(view, ui, arenaPanel, content, on)

    -- Beside the arena, one of two: the preparation list, or the step's page.
    if content.prep then
        ui.prepView = View._Prep(view, content.prep, SIDE)
        ui.prepView:SetPoint("TOPLEFT", arenaPanel, "TOPRIGHT", GAP, 0)
        ui.prepView:SetSize(SIDE, VIEW_HEIGHT)
    end
    ui.stepView = CreateFrame("Frame", nil, view)
    ui.stepView:SetPoint("TOPLEFT", arenaPanel, "TOPRIGHT", GAP, 0)
    ui.stepView:SetSize(SIDE, VIEW_HEIGHT)
    BuildStep(ui, texts, on.ability)
    return ui
end

-- Shows the step's DO lines and under them its DON'T lines, each with its mark, one under another
-- as tall as the client laid its text out; a line that is not the viewer's is faded.
-- dos, donts: { { text, mine }, ... }.
function View.SetAdvice(ui, dos, donts)
    local shown, height = 0, 0
    local function Add(lines, mark)
        for _, line in ipairs(lines) do
            shown = shown + 1
            local row = ui.advice[shown]
            local alpha = line.mine and 1 or Board.OTHERS_ALPHA
            row.mark:SetAtlas(mark)
            row.mark:SetAlpha(alpha)
            row.text:SetText(line.text)
            row.text:SetAlpha(alpha)
            row.mark:SetPoint("TOPLEFT", ui.doPanel, "TOPLEFT", View._INK_PAD, -View._SECTION_HEAD - height)
            height = height + row.text:GetStringHeight() + ADVICE_GAP
        end
    end
    Add(dos, DO_MARK)
    Add(donts, DONT_MARK)
    for index, row in ipairs(ui.advice) do
        row.mark:SetShown(index <= shown)
        row.text:SetShown(index <= shown)
    end
    ui.adviceHeight = math.max(height - ADVICE_GAP, 0)
    Fit(ui)
end

-- Puts the preparation list beside the arena, under its title; the page arrows have nothing to
-- turn on it.
function View.ShowPrep(ui)
    ui.prepView:Show()
    ui.stepView:Hide()
    ui.pager:Hide()
    ui.title:SetText(ui.prepTitle)
end

-- Puts a step's page beside the arena (View.SetAdvice gives its lines) and its caption under it.
-- step: { title, counter = which of how many, canBack, canForward = whether the arrows lead
-- anywhere, abilities = { { icon, name, spell = what its tooltip shows }, ... } }. No ability is
-- picked out until View.SelectAbility.
function View.ShowStep(ui, step)
    if ui.prepView then ui.prepView:Hide() end
    ui.stepView:Show()
    ui.pager:Show()
    ui.title:SetText(step.title)
    ui.stepLabel:SetText(step.counter)
    ui.previous:SetEnabled(step.canBack)
    ui.following:SetEnabled(step.canForward)
    for index, button in ipairs(ui.abilityButtons) do
        local ability = step.abilities[index]
        button:SetShown(ability ~= nil)
        button.selected:Hide()
        if ability then
            button.spell = ability.spell
            button.icon:SetTexture(ability.icon)
            button.name:SetText(ability.name)
        end
    end
    ui.abilities = #step.abilities
    ui.card.frame:Hide()
    Fit(ui)
end

-- Picks out the step's ability at `index` and shows its card ({ facts, note }) under the rows; nil
-- for none.
function View.SelectAbility(ui, index, card)
    for buttonIndex, button in ipairs(ui.abilityButtons) do
        button.selected:SetShown(buttonIndex == index)
    end
    ui.card.frame:SetShown(card ~= nil)
    if card then
        ui.card.facts:SetText(card.facts)
        ui.card.note:SetText(card.note)
    end
    Fit(ui)
end
