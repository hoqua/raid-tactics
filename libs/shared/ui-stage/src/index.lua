-- A ModelScene with an orbit camera: several 3D actors, a camera that can look straight down,
-- and projection of scene points to the screen so that 2D marks can follow the models.
-- Every client call here was seen working on WoW Forever build 71346, so none is wrapped: a call
-- that fails raises, and the caller's entry point reports it.
local ADDON, ns = ...
local Stage = ns.lib("shared-ui-stage")

-- declared in src/lib/actor.xml; the build puts the addon's name into it
local ACTOR_TEMPLATE = ADDON .. "StageActorTemplate"

local methods = {}

-- Puts the camera `dist` away from the target (tx, ty, tz), looking at it along yaw and pitch (radians).
-- Pitch +pi/2 looks straight down. With yaw pi, scene +x runs down the screen and +y to the right.
function methods:ApplyCamera()
    local scene, camera = self.frame, self.camera
    -- the client's own convention for yaw and pitch (Blizzard's Vector3D.lua)
    local forwardX = math.cos(-camera.pitch) * math.cos(camera.yaw)
    local forwardY = math.cos(-camera.pitch) * math.sin(camera.yaw)
    local forwardZ = math.sin(-camera.pitch)
    scene:SetCameraFieldOfView(camera.fov)
    scene:SetCameraOrientationByYawPitchRoll(camera.yaw, camera.pitch, 0)
    scene:SetCameraPosition(
        camera.tx - forwardX * camera.dist,
        camera.ty - forwardY * camera.dist,
        camera.tz - forwardZ * camera.dist
    )
    scene:SetCameraNearClip(math.max(0.05, camera.dist * 0.02))
    scene:SetCameraFarClip(camera.dist * 4 + self.size * 4)
end

-- Sets the distance at which `factor` scene sizes fit the frame's shorter side.
-- The client measures the field of view along the frame's diagonal (measured in game, within 1%).
function methods:Fit(factor)
    local camera = self.camera
    local width, height = self.frame:GetSize()
    local shorterShare = math.min(width, height) / math.sqrt(width * width + height * height)
    camera.dist = self.size * factor / (2 * math.tan(camera.fov / 2) * shorterShare)
end

local function Ignore() end

-- Adds a creature by display ID. Returns the actor and whether the client accepted the ID.
-- The model loads later: see WhenLoaded. The actor is made from our XML template, which is what lets
-- it report the end of an animation (see OnAnimationEnd).
function methods:AddActor(displayID)
    local actor = self.frame:CreateActor(nil, ACTOR_TEMPLATE)
    actor.OnAnimFinished = Ignore
    local accepted = actor:SetModelByCreatureDisplayID(displayID, false)
    self.actors[#self.actors + 1] = actor
    return actor, accepted
end

-- Sets what runs when an animation of the actor ends: handler(actor), or nil for nothing. The client
-- reports the end of the first play only; the animation itself goes on repeating.
function methods:OnAnimationEnd(actor, handler)
    actor.OnAnimFinished = handler or Ignore
end

-- Calls onDone(loaded, seconds) once: when the actor's model is ready, or after `timeout` seconds.
function methods:WhenLoaded(actor, timeout, onDone)
    local waited, ticker = 0, nil
    ticker = C_Timer.NewTicker(0.25, function()
        waited = waited + 0.25
        local loaded = actor:IsLoaded() == true
        if loaded or waited >= timeout then
            ticker:Cancel()
            onDone(loaded, waited)
        end
    end)
end

-- The loaded actor's bounding box as { x1, y1, z1, x2, y2, z2 } in scene units, or nil when the
-- client does not answer with six numbers. It does on build 71346; the API documents two vectors.
function methods:Bounds(actor)
    local box = { actor:GetActiveBoundingBox() }
    for i = 1, 6 do
        if type(box[i]) ~= "number" then return nil end
    end
    return box
end

-- Takes the scene's size and the height the camera looks at from a bounding box (see Bounds).
function methods:Frame(box)
    self.size = math.max(box[4] - box[1], box[5] - box[2], box[6] - box[3], 1)
    self.camera.tz = (box[3] + box[6]) / 2
end

-- Where a scene point is drawn: offsets from the frame's bottom-left corner in the frame's own units,
-- ready for SetPoint, and the depth. Nil when the client gives no projection for the point.
function methods:Project(x, y, z)
    local scene = self.frame
    local screenX, screenY, depth = scene:Project3DPointTo2D(x, y, z)
    if type(screenX) ~= "number" or type(screenY) ~= "number" then return nil end
    local scale = 1 / scene:GetEffectiveScale()
    return screenX * scale, screenY * scale, depth
end

-- The caller places and sizes `stage.frame`. `stage.camera` holds yaw, pitch, dist, fov (radians,
-- along the diagonal) and the target tx, ty, tz; change them and call ApplyCamera.
-- `stage.size` is the extent the camera should cover; `stage.actors` lists actors in the order added.
function Stage.Create(parent)
    local scene = CreateFrame("ModelScene", nil, parent)
    local stage = {
        frame = scene,
        actors = {},
        size = 10,
        camera = { yaw = math.pi, pitch = 0, dist = 30, fov = 0.5, tx = 0, ty = 0, tz = 0 },
    }
    for name, method in pairs(methods) do
        stage[name] = method
    end
    scene:SetLightVisible(true)
    scene:SetLightType(Enum.ModelLightType.Directional)
    scene:SetLightDirection(-0.6, 0.3, -0.74)
    scene:SetLightAmbientColor(0.7, 0.7, 0.7)
    scene:SetLightDiffuseColor(0.9, 0.9, 0.9)
    return stage
end
