-- The ModelScene panel: its actor, the camera and the map under the scene.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")

-- Calls onDone(loaded, seconds) once: when the actor's model is ready, or after `timeout` seconds.
-- An error under it is written to the journal under `label`.
local function WhenLoaded(actor, timeout, label, onDone)
    local waited, ticker = 0, nil
    ticker = C_Timer.NewTicker(
        0.25,
        Log.Guard(label, function()
            waited = waited + 0.25
            -- first, so that the ticker stops at its deadline whatever happens below
            if waited >= timeout then ticker:Cancel() end
            local loaded = actor:IsLoaded() == true
            if loaded or waited >= timeout then
                ticker:Cancel()
                onDone(loaded, waited)
            end
        end)
    )
end

-- Sets the bench's resting view, the whole model from the side, and returns the loaded actor's bounding
-- box { x1, y1, z1, x2, y2, z2 } in scene units. The client answers with six numbers on build 71346;
-- the API documents two vectors.
local function FrameModel(stage, actor)
    local box = { actor:GetActiveBoundingBox() }
    stage.size = math.max(box[4] - box[1], box[5] - box[2], box[6] - box[3], 1)
    local camera = stage.camera
    camera.yaw, camera.pitch, camera.tz = math.pi, 0, (box[3] + box[6]) / 2
    stage:Fit(1.4)
    stage:ApplyCamera()
    return box
end

function Bench._LoadScene()
    local config, state, ui = Bench._config, Bench._state, Bench._ui
    local stage = ui.stage
    Log.Write("== ModelScene ==")
    local actor, accepted = stage:AddActor(config.displayID)
    ui.actor = actor
    Log.Write("  актёр создан, SetModelByCreatureDisplayID(%s) вернул %s", config.displayID, accepted)
    stage:ApplyCamera()
    WhenLoaded(actor, 6, "загрузка ModelScene", function(loaded, waited)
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
            "  габариты модели: от (%s, %s, %s) до (%s, %s, %s)",
            unpack(FrameModel(stage, actor), 1, 6)
        )
        actor:SetAnimation(state.animation, 0, 1, 0)
        C_Timer.After(
            3,
            Log.Guard("замер FPS", function()
                Log.Write("  FPS с открытым окном: %.0f", GetFramerate())
            end)
        )
    end)
end

-- True once both models have actually loaded.
function Bench.IsReady()
    return Bench._ui.modelView.ready and Bench._state.sceneReady
end

-- Tilts the scene's camera.
function Bench.SetPitch(degrees)
    local stage = Bench._ui.stage
    stage.camera.pitch = math.rad(degrees)
    stage:ApplyCamera()
    Log.Write("наклон камеры сцены: %s°", degrees)
end

-- Sets the scene camera's distance so that `factor` model sizes fit; applied by the next SetPitch.
function Bench.FitDistance(factor)
    Bench._ui.stage:Fit(factor)
end

-- Shows or hides the lair map (zoomed to the boss room) under the scene.
function Bench.SetFloor(shown)
    local floor, room = Bench._ui.floorView, Bench._config.room
    floor.clip:SetShown(shown)
    if shown then floor:Layout(room.zoom, room.x, room.y) end
end

-- Freezes or releases both models.
function Bench._SetPaused(paused)
    local ui = Bench._ui
    Bench._state.paused = paused
    ui.modelView:SetPaused(paused)
    ui.actor:SetPaused(paused)
end

-- Writes the current view to the journal and to the store: the numbers the player will be set up with.
function Bench.LogView()
    local animation, stage = Bench._state.animation, Bench._ui.stage
    local scene, camera = stage.frame, stage.camera
    Log.Write("== Записан вид ==")
    Log.Write(
        "  ModelScene: анимация %s, рыскание %.3f, наклон %.3f рад, дистанция %.2f, угол обзора %.3f рад; камера в (%s, %s, %s)",
        animation,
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
    table.insert(Bench._store.views, {
        anim = animation,
        yaw = camera.yaw,
        pitch = camera.pitch,
        dist = camera.dist,
        fov = camera.fov,
        size = stage.size,
    })
end
