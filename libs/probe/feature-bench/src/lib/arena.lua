-- The room as the tactics player will show it: straight down, north up, the map under the model at
-- true scale. Run 2 of the bench uses it to settle the scale, the orientation and how an animation ends.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")

-- Yards around the boss shown as a pale disc: about her melee reach, the yard stick for her size.
local REACH = 20

local marks

local function Disc(parent, layer, size, red, green, blue, alpha)
    local disc = parent:CreateTexture(nil, layer)
    disc:SetTexture(Kit.CIRCLE)
    disc:SetVertexColor(red, green, blue, alpha)
    disc:SetSize(size, size)
    return disc
end

local function Landmark(parent, text)
    local dot = Disc(parent, "ARTWORK", 8, 1, 0.3, 1, 1)
    local label = Kit.Label(parent, text, 10)
    label:SetPoint("LEFT", dot, "RIGHT", 2, 0)
    label:SetTextColor(1, 0.6, 1)
    return dot
end

local function BuildMarks()
    local overlay = Bench._ui.overlay
    local frame = CreateFrame("Frame", nil, overlay)
    frame:SetAllPoints(overlay)
    -- under the overlay's own marks, so the yellow projection mark shows on top of the cyan ring
    frame:SetFrameLevel(overlay:GetFrameLevel() - 1)
    marks = {
        frame = frame,
        reach = Disc(frame, "BACKGROUND", 1, 1, 1, 1, 0.18),
        expected = Disc(frame, "BORDER", 22, 0.2, 1, 1, 0.6),
        wall = Landmark(frame, "стена"),
        entrance = Landmark(frame, "вход"),
    }
    -- north and south sit in corners: the wall and entrance dots are on the centreline
    for _, side in ipairs({
        { "С", "TOPLEFT", 4, -4 },
        { "Ю", "BOTTOMLEFT", 4, 4 },
        { "З", "LEFT", 4, 0 },
        { "В", "RIGHT", -4, 0 },
    }) do
        local letter = Kit.Label(frame, side[1], 14)
        letter:SetPoint(side[2], overlay, side[2], side[3], side[4])
        letter:SetTextColor(1, 1, 0.4)
    end
end

-- options: { yardsPerUnit = yards one scene unit stands for, yaw = the model's yaw in degrees }
-- World coordinates run X to the north and Y to the west; the scene is assumed to do the same once the
-- camera's yaw is 0. If that holds, the yellow mark (where the client draws the model's origin) sits on
-- the cyan ring (where our arithmetic puts it). The pink dots sit on the map's north wall and entrance
-- if the map's world bounds are right, and the pale disc is 20 yd around her whatever the model's scale.
function Bench.ShowArena(options)
    local config, ui = Bench._config, Bench._ui
    local arena, map, stage = config.arena, config.map, ui.stage
    local side = stage.frame:GetWidth()
    local pixelsPerYard = side / arena.viewYards
    -- where a world point lies on the panel, from its bottom-left corner
    local function OnPanel(point)
        return side / 2 - (point.y - arena.y) * pixelsPerYard, side / 2 + (point.x - arena.x) * pixelsPerYard
    end
    local function Put(texture, point)
        texture:ClearAllPoints()
        texture:SetPoint("CENTER", stage.frame, "BOTTOMLEFT", OnPanel(point))
    end

    ui.floorView.clip:Show()
    ui.floorView:Layout(
        map.widthYards * pixelsPerYard / side,
        (map.west - arena.y) / map.widthYards,
        (map.north - arena.x) / map.heightYards
    )

    local camera = stage.camera
    camera.pitch, camera.yaw = math.pi / 2, 0
    camera.tx, camera.ty, camera.tz = 0, 0, 0
    stage.size = arena.viewYards / options.yardsPerUnit
    stage:Fit(1)
    stage:ApplyCamera()

    local actor = stage.actors[1]
    Bench.SetMoving(false)
    Bench.SetPaused(false)
    Bench.PickAnimation(0) -- standing: a curled-up or flying model hides which way it faces
    actor:SetPosition(
        (config.rest.x - arena.x) / options.yardsPerUnit,
        (config.rest.y - arena.y) / options.yardsPerUnit,
        0
    )
    actor:SetYaw(math.rad(options.yaw))

    if not marks then BuildMarks() end
    marks.frame:Show()
    Put(marks.expected, config.rest)
    Put(marks.reach, config.rest)
    marks.reach:SetSize(2 * REACH * pixelsPerYard, 2 * REACH * pixelsPerYard)
    Put(marks.wall, config.landmarks.wall)
    Put(marks.entrance, config.landmarks.entrance)
    Bench._UpdateMarker()

    Log.Write(
        "== Арена: %s ярд. на единицу сцены, поворот модели %s° ==",
        options.yardsPerUnit,
        options.yaw
    )
    Log.Write(
        "  масштаб актёра по GetScale: %s; %.3f пикселя панели на ярд",
        actor:GetScale(),
        pixelsPerYard
    )
    for _, point in ipairs({ { 0, 0, 0 }, { 10, 0, 0 }, { 0, 10, 0 } }) do
        local offsetX, offsetY = stage:Project(point[1], point[2], point[3])
        Log.Write(
            "  проекция (%s, %s, %s) -> %s, %s",
            point[1],
            point[2],
            point[3],
            offsetX or "нет",
            offsetY or "нет"
        )
    end
    local expectedX, expectedY = OnPanel(config.rest)
    local drawnX, drawnY = stage:Project(actor:GetPosition())
    Log.Write(
        "  модель: по расчёту в (%.1f, %.1f) от левого низа, клиент рисует в (%s, %s)",
        expectedX,
        expectedY,
        drawnX or "нет",
        drawnY or "нет"
    )
end

-- Back to the bench's resting view, so that the auto test and the manual controls start from what they expect.
function Bench.HideArena()
    if marks then marks.frame:Hide() end
    Bench.SetFloor(false)
    Bench.SetMoving(false)
    Bench._FrameModel()
    Bench._UpdateMarker()
end

-- Plays an animation for `limit` seconds and writes to the journal how it ends: every time the actor's
-- OnAnimFinished came, and every change of what GetAnimation reports.
function Bench.TimeAnimation(id, limit)
    local stage = Bench._ui.stage
    local actor = stage.actors[1]
    local started, ends, reported, last = GetTime(), {}, {}, nil
    stage:OnAnimationEnd(actor, function()
        ends[#ends + 1] = ("%.2f"):format(GetTime() - started)
    end)
    Bench.PickAnimation(id)
    local ticker
    ticker = C_Timer.NewTicker(
        0.25,
        Log.Guard("конец анимации", function()
            local elapsed = GetTime() - started
            -- never seen working; it may also only echo the last SetAnimation
            local known, current = pcall(actor.GetAnimation, actor)
            if not known then current = "ошибка: " .. tostring(current) end
            if current ~= last then
                last = current
                reported[#reported + 1] = ("%.2f с: %s"):format(elapsed, tostring(current))
            end
            if elapsed < limit then return end
            ticker:Cancel()
            stage:OnAnimationEnd(actor, nil)
            Log.Write(
                "  анимация %s за %s с: OnAnimFinished пришёл %s раз (на секундах: %s)",
                id,
                limit,
                #ends,
                #ends > 0 and table.concat(ends, ", ") or "-"
            )
            Log.Write("  анимация %s, GetAnimation показывал: %s", id, table.concat(reported, "; "))
        end)
    )
end
