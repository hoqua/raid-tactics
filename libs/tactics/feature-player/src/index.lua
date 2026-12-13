-- The tactics player: shows a guide step by step. A step is a complete picture; moving to another
-- step glides from what is on screen to that step's picture. Within a step the boss's abilities are
-- shown one at a time: the ability's zone is picked out on the floor, its card is filled from the
-- client's spell data and the boss plays its animation once (the client reports the end once).
-- A guide with a preparation list opens on it, in the scene's place.
local _, ns = ...
local Player = ns.lib("tactics-feature-player")

local Log = ns.use("shared-utils-log")
local Guide = ns.use("tactics-domain-guide")
local MapArt = ns.use("shared-data-access-map-art")

local MOVE_SECONDS = 0.9
local PICK_SECONDS = 0.3
-- how long an ability stays on show before the next one takes its place
local ABILITY_SECONDS = 4
-- how often the card asks again for a description that has not loaded; a spell that has none is
-- asked about for as long as it is on show
local RETRY_SECONDS = 0.5
local STAND = 0
-- shown for a spell the client does not know
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
-- the client's tick and cross, drawn inside the text (the atlases were seen in game); made on opening
local doMark, dontMark

local guide -- the loaded guide on show
local ui -- the window's parts, once built
local actor -- the boss in the scene
local pixelsPerYard -- the arena's scale, set on opening
-- sceneIndex, stepIndex: the step on show; abilityIndex: its ability on show, nil when it has none;
-- pinned: the viewer picked the ability, so it stays; from, to: the pictures of the move; shown: the
-- picture last drawn; elapsed, duration: seconds into the move and its length, elapsed nil at rest;
-- rested: seconds since this ability was picked out; announce: the arrival is the first on this step;
-- cardWait: seconds since the card last asked for a description, nil when it has one
local state = {}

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
    return table.concat(facts, "  ·  ")
end

-- Fills the card with the ability on show. A description still loading leaves the card waiting.
local function FillCard()
    local ability = Step().abilities[state.abilityIndex]
    local spell = ability and Player._ReadSpell(ability.spell)
    state.cardWait = nil
    ui.card.frame:SetShown(spell ~= nil)
    if not spell then return end
    ui.card.name:SetText(spell.name)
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
        actor:SetAnimation(animation, 0, 1, 0)
        ui.stage:OnAnimationEnd(
            actor,
            Log.Guard("конец анимации босса", function()
                ui.stage:OnAnimationEnd(actor, nil)
                actor:SetAnimation(idle, 0, 1, 0)
            end)
        )
    end
    if state.announce then
        state.announce = false
        Log.Write("шаг %s из сцены %s показан", state.stepIndex, state.sceneIndex)
    end
end

-- Starts the move from whatever is on screen to the step on show with one of its abilities picked
-- out (nil for none). A move already under way is not cut short.
local function Move(abilityIndex, seconds)
    local left = state.elapsed and state.duration - state.elapsed or 0
    state.abilityIndex = abilityIndex
    state.to = Guide.Picture(guide, state.sceneIndex, state.stepIndex, abilityIndex)
    state.from = state.shown or state.to
    state.elapsed, state.duration, state.rested = 0, math.max(seconds, left), 0
    ui.stage:OnAnimationEnd(actor, nil)
    actor:SetAnimation(Idle(), 0, 1, 0)
    for index, button in ipairs(ui.abilityButtons) do
        button.selected:SetShown(index == abilityIndex)
    end
    FillCard()
end

-- The clocks of the card and of the ability on show run from the moment it was picked out, whether
-- or not things are still moving.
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
    local abilities = Step().abilities
    if not state.pinned and #abilities > 1 then
        state.rested = state.rested + elapsed
        if state.rested >= ABILITY_SECONDS then Move(state.abilityIndex % #abilities + 1, PICK_SECONDS) end
    end
end

local function SetLines(label, texts, prefix)
    local lines = {}
    for index, text in ipairs(texts) do
        lines[index] = prefix .. text
    end
    label:SetText(table.concat(lines, "\n"))
end

-- Shows an icon for each of the step's abilities, as the client has them.
local function ListAbilities(abilities)
    ui.abilityHeading:SetText(#abilities > 0 and "ABILITIES" or "")
    for index, button in ipairs(ui.abilityButtons) do
        local ability = abilities[index]
        button:SetShown(ability ~= nil)
        if ability then
            local spell = Player._ReadSpell(ability.spell)
            button.icon:SetTexture(spell and spell.icon or UNKNOWN_ICON)
        end
    end
end

-- Starts the move to a step of the guide from whatever is on screen now.
local function GoTo(sceneIndex, stepIndex)
    local scene = guide.scenes[sceneIndex]
    local step = scene.steps[stepIndex]
    state.sceneIndex, state.stepIndex = sceneIndex, stepIndex
    state.pinned, state.announce = false, true

    for index, tab in ipairs(ui.tabs) do
        tab:SetEnabled(index ~= sceneIndex)
    end
    ui.stepLabel:SetText(("STEP %d/%d"):format(stepIndex, #scene.steps))
    ui.previous:SetEnabled(stepIndex > 1)
    ui.following:SetEnabled(stepIndex < #scene.steps)
    ui.phase:SetText(scene.health and (scene.title .. "  ·  " .. scene.health) or scene.title)
    ui.title:SetText(step.title)
    SetLines(ui.dos, step.dos, doMark)
    SetLines(ui.donts, step.donts, dontMark)
    ListAbilities(step.abilities)
    Move(step.abilities[1] and 1 or nil, MOVE_SECONDS)
end

-- Puts the preparation view in the place of the scene, or the scene back. The scene's frame carries
-- the player's clock, so nothing moves while it is hidden.
local function ShowPrep(shown)
    ui.prepView:SetShown(shown)
    ui.sceneView:SetShown(not shown)
    ui.prepTab:SetEnabled(not shown)
    for index, tab in ipairs(ui.tabs) do
        tab:SetEnabled(shown or index ~= state.sceneIndex)
    end
end

local function Open()
    doMark = CreateAtlasMarkup("common-icon-checkmark", 14, 14) .. " "
    dontMark = CreateAtlasMarkup("common-icon-redx", 14, 14) .. " "
    ui = Player._BuildWindow(guide, function()
        ShowPrep(true)
    end, function(sceneIndex)
        -- The tab of the phase on show can be clicked only from the preparation list: the viewer
        -- comes back to where they were.
        if ui.prepView then ShowPrep(false) end
        if sceneIndex ~= state.sceneIndex then GoTo(sceneIndex, 1) end
    end, function(delta)
        GoTo(state.sceneIndex, state.stepIndex + delta)
    end, function(abilityIndex)
        -- the viewer's pick stays until the step changes
        state.pinned = true
        Move(abilityIndex, PICK_SECONDS)
    end)

    local arena = guide.arena
    local source, found = MapArt.FromLegacyFolder(arena.art)
    if not source then
        Log.Write(
            "! карты %s в клиенте нет (тайлов %s), арена без пола",
            arena.art,
            found
        )
    end
    local mapZoom
    pixelsPerYard, mapZoom = Guide.Scale(arena, ui.arena:GetSize())
    ui.mapView:SetSource(source)
    ui.mapView:Layout(mapZoom, arena.x, arena.y)

    -- straight down, north up, the whole arena in view
    local stage = ui.stage
    stage.size = 2 * arena.radius / guide.boss.yardsPerUnit
    stage.camera.pitch, stage.camera.yaw = math.pi / 2, 0
    stage:Fit(1)
    stage:ApplyCamera()
    local accepted
    actor, accepted = stage:AddActor(guide.boss.displayID)
    if not accepted then
        Log.Write("! клиент не принял модель босса %s", guide.boss.displayID)
    end

    -- descriptions load on request, so every spell of the guide is asked for before it is shown
    for _, scene in ipairs(guide.scenes) do
        for _, step in ipairs(scene.steps) do
            for _, ability in ipairs(step.abilities) do
                Player._RequestSpell(ability.spell)
                if not Player._ReadSpell(ability.spell) then
                    Log.Write("! клиент не знает заклинания %s", ability.spell)
                end
            end
        end
    end

    ui.sceneView:SetScript(
        "OnUpdate",
        Log.Guard("кадр плеера", function(_, elapsed)
            Tick(elapsed)
        end)
    )
    Log.Write("плеер открыт: %s", guide.name)
    GoTo(1, 1)
    -- a guide that has a preparation list opens on it
    if ui.prepView then ShowPrep(true) end
end

-- loadedGuide: a guide that Guide.Load accepted.
function Player.Setup(loadedGuide)
    guide = loadedGuide
end

-- Opens the window (on the preparation list, or on the first step of a guide without one), or shows
-- and hides it once it exists.
function Player.Toggle()
    if not guide then
        Log.Write("! плееру нечего показать: гайд не загружен")
        return
    end
    if ui then
        ui.window:SetShown(not ui.window:IsShown())
    else
        Open()
    end
end
