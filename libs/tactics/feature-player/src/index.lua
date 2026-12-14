-- The tactics player: shows a guide step by step. A step is a complete picture; moving to another
-- step glides from what is on screen to that step's picture. Within a step the boss's abilities are
-- shown one at a time, the one the viewer picked: its zone alone is on the floor, its card is filled
-- from the client's spell data and the boss plays its animation once (the client reports the end once).
-- The window opens on a home screen with a tile for each guide; a guide's page opens from its tile
-- and is left by its way back, and is found as it was left. A guide with a preparation list opens
-- on it: the list stands beside the arena, which shows the room before the pull.
local _, ns = ...
local Player = ns.lib("tactics-feature-player")

local Log = ns.use("shared-utils-log")
local Guide = ns.use("tactics-domain-guide")
local MapArt = ns.use("shared-data-access-map-art")

local MOVE_SECONDS = 0.9
local PICK_SECONDS = 0.3
-- how often the card asks again for a description that has not loaded; a spell that has none is
-- asked about for as long as it is on show
local RETRY_SECONDS = 0.5
local STAND = 0
-- shown for a spell the client does not know
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local UNKNOWN_NAME = "Unknown ability"
-- the client's tick and cross, drawn inside the text (the atlases were seen in game); made on opening
local doMark, dontMark

local guides = {} -- the loaded guides, in the order of the home screen
local window, home -- the window and its home screen, once built
local pages = {} -- by guide id: the pages built so far, each { guide, ui, actor, pixelsPerYard, state }
-- The page on show, taken apart; all nil on the home screen.
local guide -- its guide
local ui -- its parts
local actor -- the boss in its scene
local pixelsPerYard -- its arena's scale
-- sceneIndex, stepIndex: the step on show; abilityIndex: its ability on show, nil when it has none;
-- from, to: the pictures of the move; shown: the picture last drawn; elapsed, duration: seconds into
-- the move and its length, elapsed nil at rest; announce: the arrival is the first on this step;
-- cardWait: seconds since the card last asked for a description, nil when it has one
local state

local function Step()
    return guide.scenes[state.sceneIndex].steps[state.stepIndex]
end

local function Idle()
    return Step().boss.idle or STAND
end

local function Draw(picture)
    state.shown = picture
    ui.board:Draw(picture, pixelsPerYard)
    local sceneX, sceneY, yaw =
        Guide.ToStage(picture.boss.x, picture.boss.y, picture.boss.facing, guide.boss.yardsPerUnit)
    actor:SetPosition(sceneX, sceneY, 0)
    actor:SetYaw(yaw)
end

-- 2 and 1.5, not 2.0: the client's numbers are whole more often than not
local function Short(number)
    return (("%.1f"):format(number):gsub("%.0$", ""))
end

local function Facts(spell)
    local facts = {}
    if spell.range then facts[#facts + 1] = Short(spell.range) .. " yd range" end
    if spell.castSeconds == 0 then
        facts[#facts + 1] = "Instant"
    elseif spell.castSeconds then
        facts[#facts + 1] = Short(spell.castSeconds) .. " sec cast"
    end
    return table.concat(facts, ", ")
end

-- Fills the card with the ability on show. A description still loading leaves the card waiting.
local function FillCard()
    local ability = Step().abilities[state.abilityIndex]
    local spell = ability and Player._ReadSpell(ability.spell)
    state.cardWait = nil
    ui.card.frame:SetShown(spell ~= nil)
    Player._FitPanels(ui, #Step().abilities, spell ~= nil)
    if not spell then return end
    ui.card.facts:SetText(Facts(spell))
    ui.card.description:SetText(spell.description or "")
    if not spell.description then state.cardWait = 0 end
end

local function Arrive()
    state.elapsed = nil
    Draw(state.to)
    local idle = Idle()
    local ability = Step().abilities[state.abilityIndex]
    local animation = ability and ability.animation or idle
    -- she is in the idle animation already: the move put her in it
    if animation ~= idle then
        -- the end may be reported after another page has become the one on show
        local stage, playing = ui.stage, actor
        playing:SetAnimation(animation, 0, 1, 0)
        stage:OnAnimationEnd(
            playing,
            Log.Guard("конец анимации босса", function()
                stage:OnAnimationEnd(playing, nil)
                playing:SetAnimation(idle, 0, 1, 0)
            end)
        )
    end
    if state.announce then
        state.announce = false
        Log.Write("шаг %s из сцены %s показан", state.stepIndex, state.sceneIndex)
    end
end

-- Starts the move from whatever is on screen to a picture of the step on show. A move already
-- under way is not cut short.
local function Glide(picture, seconds)
    local left = state.elapsed and state.duration - state.elapsed or 0
    state.to = picture
    state.from = state.shown or picture
    state.elapsed, state.duration = 0, math.max(seconds, left)
    ui.stage:OnAnimationEnd(actor, nil)
    actor:SetAnimation(Idle(), 0, 1, 0)
end

-- Starts the move to the step on show with one of its abilities picked out (nil for none).
local function Move(abilityIndex, seconds)
    state.abilityIndex = abilityIndex
    Glide(Guide.Picture(guide, state.sceneIndex, state.stepIndex, abilityIndex), seconds)
    for index, button in ipairs(ui.abilityButtons) do
        button.selected:SetShown(index == abilityIndex)
    end
    FillCard()
end

-- The card's clock runs whether or not things are still moving.
local function Tick(elapsed)
    if state.elapsed then
        state.elapsed = state.elapsed + elapsed
        if state.elapsed >= state.duration then
            Arrive()
        else
            Draw(Guide.Blend(state.from, state.to, state.elapsed / state.duration))
        end
    end
    if state.cardWait then
        state.cardWait = state.cardWait + elapsed
        if state.cardWait >= RETRY_SECONDS then FillCard() end
    end
end

local function SetLines(label, texts, prefix)
    local lines = {}
    for index, text in ipairs(texts) do
        lines[index] = prefix .. text
    end
    label:SetText(table.concat(lines, "\n"))
end

-- Shows a row for each of the step's abilities, with the icon and name the client has for it.
local function ListAbilities(abilities)
    for index, button in ipairs(ui.abilityButtons) do
        local ability = abilities[index]
        button:SetShown(ability ~= nil)
        if ability then
            local spell = Player._ReadSpell(ability.spell)
            button.spell = ability.spell
            button.icon:SetTexture(spell and spell.icon or UNKNOWN_ICON)
            button.name:SetText(spell and spell.name or UNKNOWN_NAME)
        end
    end
end

-- Starts the move to a step of the guide from whatever is on screen now.
local function GoTo(sceneIndex, stepIndex)
    local scene = guide.scenes[sceneIndex]
    local step = scene.steps[stepIndex]
    state.sceneIndex, state.stepIndex = sceneIndex, stepIndex
    state.announce = true

    Player._SelectRow(ui, ui.sceneRows[sceneIndex])
    ui.stepLabel:SetText(("%d / %d"):format(stepIndex, #scene.steps))
    ui.previous:SetEnabled(stepIndex > 1)
    ui.following:SetEnabled(stepIndex < #scene.steps)
    ui.phase:SetText(scene.health and (scene.title .. ": " .. scene.health) or scene.title)
    ui.title:SetText(step.title)
    SetLines(ui.dos, step.dos, doMark)
    SetLines(ui.donts, step.donts, dontMark)
    ListAbilities(step.abilities)
    Move(step.abilities[1] and 1 or nil, MOVE_SECONDS)
end

-- Puts the preparation list beside the arena, or the step's column back.
local function ShowPrep(shown)
    ui.prepView:SetShown(shown)
    ui.stepView:SetShown(not shown)
    ui.pager:SetShown(not shown)
end

-- Shows the preparation list beside the room before the pull. The step on show is the guide's
-- first, with no ability picked: the boss idles as she does in it.
local function OpenPrep()
    state.sceneIndex, state.stepIndex, state.abilityIndex = 1, 1, nil
    state.announce = false
    ShowPrep(true)
    Player._SelectRow(ui, ui.prepRow)
    ui.phase:SetText("Before the pull")
    ui.title:SetText("Preparation")
    Glide(Guide.Room(guide), MOVE_SECONDS)
    Log.Write("подготовка показана")
end

-- Makes a page the one on show, or none of them.
local function Enter(page)
    page = page or {}
    guide, ui, actor, pixelsPerYard, state = page.guide, page.ui, page.actor, page.pixelsPerYard, page.state
end

local function Back()
    ui.frame:Hide()
    Enter(nil)
    home:Show()
end

-- Builds the page of a guide and leaves it as the one on show, on its preparation list or, without
-- one, on its first step. The page is kept only if all of it was built.
local function BuildPage(loaded)
    local page = { guide = loaded, state = {} }
    page.ui = Player._BuildPage(window, loaded, Back, OpenPrep, function(sceneIndex)
        if ui.prepView then ShowPrep(false) end
        GoTo(sceneIndex, 1)
    end, function(delta)
        GoTo(state.sceneIndex, state.stepIndex + delta)
    end, function(abilityIndex)
        Move(abilityIndex, PICK_SECONDS)
    end)

    local arena = loaded.arena
    local mapZoom
    page.pixelsPerYard, mapZoom = Guide.Scale(arena, page.ui.arena:GetSize())
    local source, found = MapArt.FromLegacyFolder(arena.art)
    if not source then
        Log.Write(
            "! карты %s в клиенте нет (тайлов %s), арена без пола",
            arena.art,
            found
        )
    end
    page.ui.mapView:SetSource(source)
    page.ui.mapView:Layout(mapZoom, arena.x, arena.y)

    -- straight down, north up, the whole arena in view
    local stage = page.ui.stage
    stage.size = 2 * arena.radius / loaded.boss.yardsPerUnit
    stage.camera.pitch, stage.camera.yaw = math.pi / 2, 0
    stage:Fit(1)
    stage:ApplyCamera()
    local accepted
    page.actor, accepted = stage:AddActor(loaded.boss.displayID)
    if not accepted then
        Log.Write("! клиент не принял модель босса %s", loaded.boss.displayID)
    end

    -- descriptions load on request, so every spell of the guide is asked for before it is shown
    -- (a spell may be in several steps: it is asked for once)
    local asked = {}
    for _, scene in ipairs(loaded.scenes) do
        for _, step in ipairs(scene.steps) do
            for _, ability in ipairs(step.abilities) do
                if not asked[ability.spell] then
                    asked[ability.spell] = true
                    Player._RequestSpell(ability.spell)
                    if not Player._ReadSpell(ability.spell) then
                        Log.Write("! клиент не знает заклинания %s", ability.spell)
                    end
                end
            end
        end
    end

    -- the scene's frame carries the page's clock: it ticks only while that page is on show
    page.ui.sceneView:SetScript(
        "OnUpdate",
        Log.Guard("кадр плеера", function(_, elapsed)
            Tick(elapsed)
        end)
    )
    Enter(page)
    if ui.prepView then
        OpenPrep()
    else
        GoTo(1, 1)
    end
    pages[loaded.id] = page
end

-- Shows the page of guides[index] in the home screen's place, as the viewer left it.
local function OpenGuide(index)
    local loaded = guides[index]
    if pages[loaded.id] then
        Enter(pages[loaded.id])
    else
        -- a page that fails half way is not kept: it stays hidden and the next click starts afresh
        BuildPage(loaded)
    end
    Log.Write("гайд открыт: %s", loaded.name)
    home:Hide()
    ui.frame:Show()
end

local function Open()
    doMark = CreateAtlasMarkup("common-icon-checkmark", 14, 14) .. " "
    dontMark = CreateAtlasMarkup("common-icon-redx", 14, 14) .. " "
    local shell = Player._BuildShell()
    home = Player._BuildHome(shell, guides, OpenGuide)
    shell:Show()
    window = shell
    Log.Write("плеер открыт: гайдов %s", #guides)
end

-- loadedGuides: the guides that Guide.Load accepted, in the order of the home screen, as many as it
-- has room for. The home screen is built for them, so there are no others once the window is open.
function Player.Setup(loadedGuides)
    if window then error("the player's window is built for the guides it has") end
    if #loadedGuides > Player._HOME_TILES then
        error(("the home screen has room for %d guides, got %d"):format(Player._HOME_TILES, #loadedGuides))
    end
    guides = loadedGuides
end

-- Opens the window on its home screen, or shows and hides it once it exists.
function Player.Toggle()
    if #guides == 0 then
        Log.Write("! плееру нечего показать: гайды не загружены")
        return
    end
    if window then
        window:SetShown(not window:IsShown())
    else
        Open()
    end
end
