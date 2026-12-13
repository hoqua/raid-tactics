-- The ModelScene panel: the camera, the map under the scene,
-- and the yellow mark that shows whether 2D can be tied to a 3D position.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")

-- Moves the yellow mark to where the scene draws the first actor's position.
-- If the mark stays under the model as it moves, tokens and zones can follow models.
function Bench._UpdateMarker()
    local ui = Bench._ui
    local actor = ui.stage.actors[1]
    if not actor then return end
    local offsetX, offsetY = ui.stage:Project(actor:GetPosition())
    if not offsetX then
        ui.marker:Hide()
        return
    end
    ui.marker:ClearAllPoints()
    ui.marker:SetPoint("CENTER", ui.stage.frame, "BOTTOMLEFT", offsetX, offsetY)
    ui.marker:Show()
end

-- Called every frame: carries the first actor around a circle while movement is on.
function Bench._Tick(elapsed)
    local state, stage = Bench._state, Bench._ui.stage
    local actor = stage.actors[1]
    if state.moving and actor then
        state.moveAngle = state.moveAngle + elapsed * 0.6
        local radius, angle = stage.size * 0.5, state.moveAngle
        actor:SetPosition(math.cos(angle) * radius, math.sin(angle) * radius, 0)
        actor:SetYaw(angle + math.pi / 2)
    end
    Bench._UpdateMarker()
end

-- The bench's resting view: the whole model from the side. Returns its bounding box, or nil if the
-- client gave none and a remembered size was used instead.
function Bench._FrameModel()
    local stage = Bench._ui.stage
    local box = stage:Bounds(stage.actors[1])
    if box then
        stage:Frame(box)
    else
        -- Onyxia measured about 30 long and 15 tall
        stage.size, stage.camera.tz = 30, 6
    end
    local camera = stage.camera
    camera.yaw, camera.pitch, camera.tx, camera.ty = math.pi, 0, 0, 0
    stage:Fit(1.4)
    stage:ApplyCamera()
    return box
end

function Bench._LoadScene()
    local config, state, stage = Bench._config, Bench._state, Bench._ui.stage
    Log.Write("== ModelScene ==")
    local actor, accepted = stage:AddActor(config.displayID)
    Log.Write("  актёр создан, SetModelByCreatureDisplayID(%s) вернул %s", config.displayID, accepted)
    stage:ApplyCamera()
    stage:WhenLoaded(
        actor,
        6,
        Log.Guard("загрузка ModelScene", function(loaded, waited)
            if not loaded then
                Log.Write("  ИТОГ ModelScene: за %s с модель не загрузилась", waited)
                return
            end
            state.sceneReady = true
            Log.Write(
                "  ИТОГ ModelScene: модель загружена за %.2f с, файл %s",
                waited,
                actor:GetModelFileID()
            )
            Log.Write(
                "  скрипты шаблона актёра клиент %s",
                actor.templateScripts and "выполняет"
                    or "НЕ выполняет (конец анимации не придёт)"
            )
            local box = Bench._FrameModel()
            if box then
                Log.Write("  габариты модели: от (%s, %s, %s) до (%s, %s, %s)", unpack(box, 1, 6))
            else
                Log.Write(
                    "  ! габаритов нет, камера ставится по запасному размеру %s",
                    stage.size
                )
            end
            actor:SetAnimation(state.animation, 0, 1, 0)
            C_Timer.After(
                3,
                Log.Guard("замер FPS", function()
                    Log.Write("  FPS с открытым окном: %.0f", GetFramerate())
                end)
            )
        end)
    )
end

-- True once both models have actually loaded.
function Bench.IsReady()
    return Bench._ui.modelView.ready and Bench._state.sceneReady
end

-- Tilts both 3D panels: the PlayerModel itself and the scene's camera.
function Bench.SetPitch(degrees)
    local ui = Bench._ui
    local pitch = math.rad(degrees)
    ui.modelView.pitch = pitch
    ui.modelView:Apply()
    ui.stage.camera.pitch = pitch
    ui.stage:ApplyCamera()
    Bench._UpdateMarker()
    Log.Write(
        "наклон %s° выставлен обеим панелям (PlayerModel:SetPitch и камера сцены)",
        degrees
    )
end

-- Sets the scene camera's distance so that `factor` model sizes fit; applied by the next SetPitch.
function Bench.FitDistance(factor)
    Bench._ui.stage:Fit(factor)
end

-- Shows or hides the lair map (zoomed to the boss room) and the red zone under the scene.
function Bench.SetFloor(shown)
    local floor, room = Bench._ui.floorView, Bench._config.room
    floor.clip:SetShown(shown)
    if shown then floor:Layout(room.zoom, room.x, room.y) end
end

function Bench.IsFloorShown()
    return Bench._ui.floorView.clip:IsShown()
end

-- Freezes or releases both models.
function Bench.SetPaused(paused)
    local ui = Bench._ui
    Bench._state.paused = paused
    ui.modelView:SetPaused(paused)
    for _, actor in ipairs(ui.stage.actors) do
        actor:SetPaused(paused)
    end
end

-- Starts or stops carrying the first actor around a circle; stopping puts it back at the origin.
function Bench.SetMoving(moving)
    Bench._state.moving = moving
    local actor = Bench._ui.stage.actors[1]
    if not moving and actor then
        actor:SetPosition(0, 0, 0)
        actor:SetYaw(0)
    end
end

-- Writes the current view to the journal and to the store: the numbers the player will be set up with.
function Bench.LogView()
    local state, ui = Bench._state, Bench._ui
    local view, stage = ui.modelView, ui.stage
    local scene, camera = stage.frame, stage.camera
    Log.Write("== Записан вид ==")
    Log.Write(
        "  PlayerModel: поворот %.3f, наклон %.3f рад, сдвиг-зум %.2f; анимация %s",
        view.facing,
        view.pitch,
        view.zoom,
        state.animation
    )
    Log.Write(
        "  ModelScene: рыскание %.3f, наклон %.3f рад, дистанция %.2f, угол обзора %.3f рад; камера в (%s, %s, %s)",
        camera.yaw,
        camera.pitch,
        camera.dist,
        camera.fov,
        scene:GetCameraPosition()
    )
    Log.Write(
        "  ModelScene рамка: %sx%s, левый низ (%s, %s), масштаб %s, размер сцены %s",
        scene:GetWidth(),
        scene:GetHeight(),
        scene:GetLeft(),
        scene:GetBottom(),
        scene:GetEffectiveScale(),
        stage.size
    )
    -- how many frame units one scene unit takes along each axis
    local half = stage.size / 2
    for _, point in ipairs({ { 0, 0, 0 }, { half, 0, 0 }, { 0, half, 0 }, { 0, 0, half } }) do
        local offsetX, offsetY, depth = stage:Project(point[1], point[2], point[3])
        Log.Write(
            "  проекция (%.1f, %.1f, %.1f) -> %s, %s, глубина %s",
            point[1],
            point[2],
            point[3],
            offsetX or "нет",
            offsetY or "нет",
            depth or "-"
        )
    end
    local store = Bench._store
    store.views = store.views or {}
    table.insert(store.views, {
        pmFacing = view.facing,
        pmPitch = view.pitch,
        pmZoom = view.zoom,
        anim = state.animation,
        yaw = camera.yaw,
        pitch = camera.pitch,
        dist = camera.dist,
        fov = camera.fov,
        size = stage.size,
    })
end
