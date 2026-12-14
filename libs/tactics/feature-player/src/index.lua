-- The tactics player: shows a guide step by step. A step is a complete picture; moving to another
-- step glides from what is on screen to that step's picture. Within a step the boss's abilities are
-- shown one at a time, the one the viewer picked: its zone alone is on the floor, its card says what
-- the guide says of it and the boss plays its animation once (the client reports the end once), or
-- for as long as it is shown when the ability is a flight.
-- The window opens on a home screen with a tile for each guide; a guide's page opens from its tile
-- and is left by its way back, and is found as it was left. A guide with a preparation list opens
-- on it: the list stands beside the arena, which shows the room before the pull.
-- The widgets are tactics-ui-player's; this library decides what they show.
local _, ns = ...
local Player = ns.lib("tactics-feature-player")

local Log = ns.use("shared-utils-log")
local Guide = ns.use("tactics-domain-guide")
local MapArt = ns.use("shared-data-access-map-art")
local GameData = ns.use("tactics-data-access-game-data")
local View = ns.use("tactics-ui-player")

local MOVE_SECONDS = 0.9
local PICK_SECONDS = 0.3
-- the first model of each kind says what became of it this long after it is made
local REPORT_SECONDS = 3
-- How long after Player.Show its stop has arrived, its ability's cast just begun; and how long
-- until it is at rest and the journal has all it will say of it.
Player.ARRIVE_SECONDS = MOVE_SECONDS
Player.SETTLE_SECONDS = math.max(MOVE_SECONDS, REPORT_SECONDS) + 0.5
-- shown for a spell the client does not know
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local UNKNOWN_NAME = "Unknown ability"
local PAGE_TEXTS =
    { back = "Raids", todo = "What to do", abilities = "Abilities", role = "My role", prep = "Preparation" }
local ROLE_NAMES = { tank = "Tank", healer = "Healer", melee = "Melee", ranged = "Ranged" }

local guides = {} -- the loaded guides, in the order of the home screen
-- the viewer's role, one of Guide.ROLES or nil for none, and who is told when it changes
local role, onRoleChange
local window, home -- the window and its home screen, once built
-- By guide id, the pages built so far. A page is { guide, ui = the parts View.Page returned,
-- actor = the boss in its scene, kinds = the guide's creatures by id, creatures = { by kind and
-- id, the { actor, animation } made so far for a creature of a picture }, pixelsPerYard = its
-- arena's scale, prepRow = the row of the bar that is the preparation list's (the scenes' rows
-- follow it) or nil } and what is on show:
-- sceneIndex, stepIndex: the step; abilityIndex: its ability, nil when it has none; from, to: the
-- pictures of the move; shown: the picture last drawn; elapsed, duration: seconds into the move and
-- its length, elapsed nil at rest; announce: the arrival is the first on this step; effect: the spell
-- visual kit on the boss, nil when she has none; sweep: seconds into the flight of the ability on
-- show, nil when it has none or things are moving; flown: where that flight has taken her.
local pages = {}

local function Step(page)
    return page.guide.scenes[page.sceneIndex].steps[page.stepIndex]
end

local function Idle(page)
    return Step(page).boss.idle or Guide.STAND
end

-- Shows the picture's creatures as models in the boss's scene: one actor per creature, made on
-- first use and hidden while its creature is not in the picture. A model the client refuses is
-- written to the journal once per kind.
local function DrawCreatures(page, creatures)
    local seen = {}
    for _, creature in ipairs(creatures) do
        local key = creature.creature .. ":" .. creature.id
        local model = page.creatures[key]
        if not model then
            local kind = page.kinds[creature.creature]
            local actor, accepted
            if kind.fileID then
                actor, accepted = page.ui.stage:AddModel(kind.fileID)
            else
                actor, accepted = page.ui.stage:AddActor(kind.displayID)
            end
            if not accepted and not kind.refused then
                kind.refused = true
                Log.Write(
                    "! клиент не принял модель %s (%s)",
                    kind.fileID or kind.displayID,
                    kind.id
                )
            end
            actor:SetScale(kind.scale)
            -- A model the client takes may still show nothing. Until every model of the guide
            -- has been seen in game, the first of each kind says what became of it.
            if not kind.reported then
                kind.reported = true
                C_Timer.After(
                    REPORT_SECONDS,
                    Log.Guard("проверка модели", function()
                        Log.Write(
                            "модель %s (%s): загружена %s, файл %s, габариты %s",
                            kind.fileID or kind.displayID,
                            kind.id,
                            actor:IsLoaded(),
                            actor:GetModelFileID(),
                            table.concat({ actor:GetActiveBoundingBox() }, " ")
                        )
                    end)
                )
            end
            model = { actor = actor }
            page.creatures[key] = model
        end
        seen[key] = true
        local sceneX, sceneY, yaw = Guide.ToStage(creature.x, creature.y, creature.facing, page.guide.boss.yardsPerUnit)
        local animation = creature.animation or Guide.STAND
        -- an actor's scale stretches its place with it (seen in game: at scale 2 the whelps stood
        -- twice as far from the middle as told), so the place is given in the actor's own measure
        local scale = page.kinds[creature.creature].scale
        model.actor:SetPosition(sceneX / scale, sceneY / scale, 0)
        model.actor:SetYaw(yaw)
        model.actor:SetAlpha(creature.alpha)
        if model.animation ~= animation then
            model.animation = animation
            model.actor:SetAnimation(animation, 0, 1, 0)
        end
        model.actor:Show()
    end
    for key, model in pairs(page.creatures) do
        if not seen[key] then model.actor:Hide() end
    end
end

local function Draw(page, picture)
    page.shown = picture
    page.ui.board:Draw(picture, page.pixelsPerYard, role)
    local sceneX, sceneY, yaw =
        Guide.ToStage(picture.boss.x, picture.boss.y, picture.boss.facing, page.guide.boss.yardsPerUnit)
    page.actor:SetPosition(sceneX, sceneY, 0)
    page.actor:SetYaw(yaw)
    DrawCreatures(page, picture.creatures)
end

-- 2 and 1.5, not 2.0: the client's numbers are whole more often than not
local function Short(number)
    return (("%.1f"):format(number):gsub("%.0$", ""))
end

-- The line over an ability's note: the client's range and the cast time the guide gives.
local function Facts(spell, ability)
    local facts = {}
    if spell.range then facts[#facts + 1] = Short(spell.range) .. " yd range" end
    if ability.cast == 0 then
        facts[#facts + 1] = "Instant"
    elseif ability.cast then
        facts[#facts + 1] = Short(ability.cast) .. " sec cast"
    end
    return table.concat(facts, ", ")
end

-- Picks out the ability on show with its card: the facts and the guide's note on it. For a spell
-- the client does not know the note is still the guide's, and the range is not known.
local function ShowAbility(page)
    local ability = Step(page).abilities[page.abilityIndex]
    local card = ability and { facts = Facts(GameData.ReadSpell(ability.spell) or {}, ability), note = ability.note }
    View.SelectAbility(page.ui, page.abilityIndex, card)
end

-- Shows a spell visual kit on the boss, or with nil takes away the one she has. A refusal of the
-- client is written to the journal.
local function SetEffect(page, kitID)
    local ok, refusal = page.ui.stage:SetEffect(page.actor, kitID)
    if not ok then
        Log.Write("! эффект %s клиент не показал: %s", kitID or "(снятие)", refusal)
    end
    -- refused, the kit she had is still hers, and the next change tries again to take it away
    if ok then page.effect = kitID end
end

local function Arrive(page)
    page.elapsed = nil
    Draw(page, page.to)
    local idle = Idle(page)
    local ability = Step(page).abilities[page.abilityIndex]
    local animation = ability and ability.animation or idle
    local sweeps = ability and ability.sweep ~= nil
    -- she is in the idle animation already: the move put her in it
    if animation ~= idle then
        local stage, actor = page.ui.stage, page.actor
        actor:SetAnimation(animation, 0, 1, 0)
        -- on a sweep she casts for as long as it is shown: the animation is left to repeat
        if not sweeps then
            stage:OnAnimationEnd(
                actor,
                Log.Guard("конец анимации босса", function()
                    stage:OnAnimationEnd(actor, nil)
                    actor:SetAnimation(idle, 0, 1, 0)
                    -- the cast is over: its effect goes with it
                    if page.effect then SetEffect(page, nil) end
                end)
            )
        end
    end
    if ability and ability.effect then SetEffect(page, ability.effect) end
    page.sweep, page.flown = sweeps and 0 or nil, nil
    if page.announce then
        page.announce = false
        Log.Write("шаг %s из сцены %s показан", page.stepIndex, page.sceneIndex)
    end
end

-- Starts the move from whatever is on screen to a picture of the step on show. A move already
-- under way is not cut short.
local function Glide(page, picture, seconds)
    local left = page.elapsed and page.duration - page.elapsed or 0
    page.to = picture
    page.from = page.shown or picture
    if page.flown then
        -- she leaves her flight from where she is on it
        local shown, flown = page.shown, page.flown
        page.from = {
            boss = { x = flown.x, y = flown.y, facing = shown.boss.facing },
            tokens = shown.tokens,
            zones = shown.zones,
            labels = shown.labels,
            creatures = shown.creatures,
        }
    end
    page.sweep, page.flown = nil, nil
    page.elapsed, page.duration = 0, math.max(seconds, left)
    page.ui.stage:OnAnimationEnd(page.actor, nil)
    page.actor:SetAnimation(Idle(page), 0, 1, 0)
    if page.effect then SetEffect(page, nil) end
end

-- Starts the move to the step on show with one of its abilities picked out (nil for none).
local function Move(page, abilityIndex, seconds)
    page.abilityIndex = abilityIndex
    Glide(page, Guide.Picture(page.guide, page.sceneIndex, page.stepIndex, abilityIndex), seconds)
    ShowAbility(page)
end

-- Carries the boss along the sweep of the ability on show; the rest of the picture stands.
local function Fly(page, elapsed)
    local step = Step(page)
    page.sweep = page.sweep + elapsed
    local x, y = Guide.Sweep(step.boss, step.abilities[page.abilityIndex].sweep, page.sweep)
    local sceneX, sceneY = Guide.ToStage(x, y, step.boss.facing, page.guide.boss.yardsPerUnit)
    page.actor:SetPosition(sceneX, sceneY, 0)
    page.flown = { x = x, y = y }
end

local function Tick(page, elapsed)
    if page.elapsed then
        page.elapsed = page.elapsed + elapsed
        if page.elapsed >= page.duration then
            Arrive(page)
        else
            Draw(page, Guide.Blend(page.from, page.to, page.elapsed / page.duration))
        end
    elseif page.sweep then
        Fly(page, elapsed)
    end
end

-- The step's abilities with the icon and name the client has for each.
local function Abilities(step)
    local abilities = {}
    for index, ability in ipairs(step.abilities) do
        local spell = GameData.ReadSpell(ability.spell)
        abilities[index] = {
            icon = spell and spell.icon or UNKNOWN_ICON,
            name = spell and spell.name or UNKNOWN_NAME,
            spell = ability.spell,
        }
    end
    return abilities
end

-- Starts the move to a step of the guide from whatever is on screen now.
local function GoTo(page, sceneIndex, stepIndex)
    local ui = page.ui
    local scene = page.guide.scenes[sceneIndex]
    local step = scene.steps[stepIndex]
    page.sceneIndex, page.stepIndex = sceneIndex, stepIndex
    page.announce = true

    View.SelectRow(ui, sceneIndex + (page.prepRow or 0))
    View.ShowStep(ui, {
        title = step.title,
        counter = ("%d / %d"):format(stepIndex, #scene.steps),
        canBack = sceneIndex > 1 or stepIndex > 1,
        canForward = sceneIndex < #page.guide.scenes or stepIndex < #scene.steps,
        abilities = Abilities(step),
    })
    View.SetAdvice(ui, Guide.Advice(step.dos, role), Guide.Advice(step.donts, role))
    Move(page, step.abilities[1] and 1 or nil, MOVE_SECONDS)
end

-- Shows the preparation list beside the room before the pull. The step on show is the guide's
-- first, with no ability picked: the boss idles as she does in it.
local function OpenPrep(page)
    local ui = page.ui
    page.sceneIndex, page.stepIndex, page.abilityIndex = 1, 1, nil
    page.announce = false
    View.ShowPrep(ui)
    View.SelectRow(ui, page.prepRow)
    Glide(page, Guide.Room(page.guide), MOVE_SECONDS)
    Log.Write("подготовка показана")
end

-- The icon the client has for a preparation line's item or spell; nil for a line without one. An
-- item the client does not have is written to the journal (an unknown spell by CheckSpells) and
-- the line has no icon.
local function PrepIcon(line)
    if line.spell then
        local spell = GameData.ReadSpell(line.spell)
        return spell and spell.icon
    elseif line.item then
        local icon = GameData.ReadItemIcon(line.item)
        if not icon then Log.Write("! у клиента нет предмета %s", line.item) end
        return icon
    end
end

-- What View.Page shows of a guide that does not change: its name and place, the rows of the bar
-- (the preparation list, when the guide has one, then the phases) and the list itself. Also
-- returns which row is the list's, nil without one.
local function PageContent(loaded)
    local content = { name = loaded.name, place = loaded.place, rows = {}, roles = {} }
    for index, id in ipairs(Guide.ROLES) do
        content.roles[index] = { id = id, name = ROLE_NAMES[id] }
    end
    local prepRow
    if #loaded.prep > 0 then
        content.prep = {}
        for groupIndex, group in ipairs(loaded.prep) do
            local lines = {}
            for lineIndex, line in ipairs(group.lines) do
                lines[lineIndex] = { text = line.text, icon = PrepIcon(line) }
            end
            content.prep[groupIndex] = { title = group.title, lines = lines }
        end
        content.rows[1] = { title = "Prep" }
        prepRow = 1
    end
    -- the guide gives the boss's health for every phase or for none (Guide.Load)
    content.health = loaded.scenes[1].health and {}
    for index, scene in ipairs(loaded.scenes) do
        content.rows[#content.rows + 1] = { title = scene.title }
        if content.health then content.health[index] = scene.health end
    end
    return content, prepRow
end

-- Shows the viewer's role on a page: in its picker, on its board and in the step's lines.
local function ShowRole(page)
    local ui, step = page.ui, Step(page)
    View.SelectRole(ui, role)
    if page.shown then ui.board:Draw(page.shown, page.pixelsPerYard, role) end
    View.SetAdvice(ui, Guide.Advice(step.dos, role), Guide.Advice(step.donts, role))
end

-- A role picked in the picker; the one already picked is put down again.
local function PickRole(picked)
    role = picked ~= role and picked or nil
    Log.Write("роль: %s", role or "нет")
    onRoleChange(role)
    for _, page in pairs(pages) do
        ShowRole(page)
    end
end

-- Lays the guide's arena out on a page just built: the map under it, the camera straight down
-- with north up and the whole arena in view, and the boss.
local function SetArena(page)
    local ui, arena, boss = page.ui, page.guide.arena, page.guide.boss
    local mapZoom
    page.pixelsPerYard, mapZoom = Guide.Scale(arena, ui.arena:GetSize())
    local source, found = MapArt.FromLegacyFolder(arena.art)
    if not source then
        Log.Write(
            "! карты %s в клиенте нет (тайлов %s), арена без пола",
            arena.art,
            found
        )
    end
    ui.mapView:SetSource(source)
    ui.mapView:Layout(mapZoom, arena.x, arena.y)

    local stage = ui.stage
    stage.size = 2 * arena.radius / boss.yardsPerUnit
    stage.camera.pitch, stage.camera.yaw = math.pi / 2, 0
    stage:Fit(1)
    stage:ApplyCamera()
    local accepted
    page.actor, accepted = stage:AddActor(boss.displayID)
    if not accepted then Log.Write("! клиент не принял модель босса %s", boss.displayID) end
end

-- Says in the journal which of the guide's spells the client does not know, those of its
-- preparation list and of its steps (a spell may be in several places: it is said once).
local function CheckSpells(loaded)
    local asked = {}
    local function Ask(spellID)
        if asked[spellID] then return end
        asked[spellID] = true
        if not GameData.ReadSpell(spellID) then
            Log.Write("! клиент не знает заклинания %s", spellID)
        end
    end
    for _, group in ipairs(loaded.prep) do
        for _, line in ipairs(group.lines) do
            if line.spell then Ask(line.spell) end
        end
    end
    for _, scene in ipairs(loaded.scenes) do
        for _, step in ipairs(scene.steps) do
            for _, ability in ipairs(step.abilities) do
                Ask(ability.spell)
            end
        end
    end
end

-- Builds the page of a guide, on its preparation list or, without one, on its first step. The
-- page is kept only if all of it was built: one that fails half way is not, and the next click
-- builds another. What the failed one had made stays, hidden: the client frees no frames.
local function BuildPage(loaded)
    local page = { guide = loaded, kinds = {}, creatures = {} }
    for _, creature in ipairs(loaded.creatures or {}) do
        page.kinds[creature.id] =
            { id = creature.id, displayID = creature.displayID, fileID = creature.fileID, scale = creature.scale or 1 }
    end
    local content
    content, page.prepRow = PageContent(loaded)
    page.ui = View.Page(window, content, PAGE_TEXTS, {
        back = function()
            page.ui.frame:Hide()
            View.SetPortrait(window, nil)
            home:Show()
        end,
        row = function(row)
            if row == page.prepRow then
                OpenPrep(page)
            else
                GoTo(page, row - (page.prepRow or 0), 1)
            end
        end,
        -- past a phase's last step is the next phase's first, before its first the one before's last
        step = function(delta)
            local scenes = page.guide.scenes
            local sceneIndex, stepIndex = page.sceneIndex, page.stepIndex + delta
            if stepIndex > #scenes[sceneIndex].steps then
                sceneIndex, stepIndex = sceneIndex + 1, 1
            elseif stepIndex < 1 then
                sceneIndex = sceneIndex - 1
                stepIndex = #scenes[sceneIndex].steps
            end
            GoTo(page, sceneIndex, stepIndex)
        end,
        ability = function(abilityIndex)
            Move(page, abilityIndex, PICK_SECONDS)
        end,
        role = PickRole,
    })
    View.SelectRole(page.ui, role)
    SetArena(page)
    CheckSpells(loaded)
    -- the scene's frame carries the page's clock: it ticks only while that page is on show
    page.ui.sceneView:SetScript(
        "OnUpdate",
        Log.Guard("кадр плеера", function(_, elapsed)
            Tick(page, elapsed)
        end)
    )
    if page.prepRow then
        OpenPrep(page)
    else
        GoTo(page, 1, 1)
    end
    pages[loaded.id] = page
end

-- Shows the page of guides[index] in the home screen's place, as the viewer left it.
local function OpenGuide(index)
    local loaded = guides[index]
    if not pages[loaded.id] then BuildPage(loaded) end
    Log.Write("гайд открыт: %s", loaded.name)
    home:Hide()
    View.SetPortrait(window, loaded.boss.displayID)
    pages[loaded.id].ui.frame:Show()
end

local function Open()
    local tiles = {}
    for index, loaded in ipairs(guides) do
        tiles[index] = {
            name = loaded.name,
            place = loaded.place,
            note = ("Phases: %d"):format(#loaded.scenes),
            banner = loaded.banner,
        }
    end
    local shell = View.Window("DontWipe")
    home = View.Home(shell, "Raids", tiles, "More raids are on the way.", OpenGuide)
    shell:Show()
    window = shell
    Log.Write("плеер открыт: гайдов %s", #guides)
end

-- loadedGuides: the guides that Guide.Load accepted, in the order of the home screen, as many as it
-- has room for. The home screen is built for them, so there are no others once the window is open.
-- savedRole: the role the viewer picked last time, one of Guide.ROLES or nil for none; onRole(role)
-- is called with each role picked, nil when put down.
function Player.Setup(loadedGuides, savedRole, onRole)
    if window then error("the player's window is built for the guides it has") end
    if #loadedGuides > View.HOME_TILES then
        error(("the home screen has room for %d guides, got %d"):format(View.HOME_TILES, #loadedGuides))
    end
    if type(onRole) ~= "function" then error("the player needs onRole, to keep the role picked") end
    if savedRole ~= nil and not Guide.IsRole(savedRole) then error("no such role: " .. tostring(savedRole)) end
    guides = loadedGuides
    role = savedRole
    onRoleChange = onRole
end

-- Every picture the player can show, in order: for each guide its preparation list, when it has
-- one, then each step once for each of its abilities (once for a step without any).
-- A stop is { guide, scene, step, ability, name }: indexes, scene nil for the list and ability nil
-- for a step without abilities; the name says what it is.
function Player.Stops()
    local stops = {}
    for guideIndex, loaded in ipairs(guides) do
        if #loaded.prep > 0 then stops[#stops + 1] = { guide = guideIndex, name = loaded.name .. ": Prep" } end
        for sceneIndex, scene in ipairs(loaded.scenes) do
            for stepIndex, step in ipairs(scene.steps) do
                local name = ("%s: %s, %s"):format(loaded.name, scene.title, step.title)
                for abilityIndex = 1, math.max(1, #step.abilities) do
                    local ability = step.abilities[abilityIndex]
                    stops[#stops + 1] = {
                        guide = guideIndex,
                        scene = sceneIndex,
                        step = stepIndex,
                        ability = ability and abilityIndex,
                        name = ability and ("%s, spell %s"):format(name, ability.spell) or name,
                    }
                end
            end
        end
    end
    return stops
end

-- Shows a stop of Player.Stops as a viewer's clicks would: the window, the guide's page, the
-- step, the ability.
function Player.Show(stop)
    if not window then Open() end
    window:Show()
    for _, page in pairs(pages) do
        page.ui.frame:Hide()
    end
    local built = pages[guides[stop.guide].id] ~= nil
    OpenGuide(stop.guide)
    local page = pages[guides[stop.guide].id]
    if not stop.scene then
        -- a page built just now opens on its list
        if built then OpenPrep(page) end
        return
    end
    -- the step is opened for every stop: a click between stops may have moved the page
    GoTo(page, stop.scene, stop.step)
    if stop.ability and stop.ability > 1 then Move(page, stop.ability, PICK_SECONDS) end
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
