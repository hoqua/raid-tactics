-- A ModelScene with an orbit camera that can look straight down, and actors that report the end of
-- an animation.
-- Every client call here was seen working on WoW Forever build 71346, so none is wrapped: a call
-- that fails raises, and the caller's entry point reports it.
local ADDON, ns = ...
local Stage = ns.lib("shared-ui-stage")

-- declared in src/lib/actor.xml; the build puts the addon's name into it
local ACTOR_TEMPLATE = ADDON .. "StageActorTemplate"

local methods = {}

-- Puts the camera `dist` away from the point at height tz above the origin, looking at it along yaw and
-- pitch (radians).
-- Pitch +pi/2 looks straight down. With yaw pi, scene +x runs down the screen and +y to the right.
function methods:ApplyCamera()
    local scene, camera = self.frame, self.camera
    -- the client's own convention for yaw and pitch (Blizzard's Vector3D.lua)
    local forwardX = math.cos(-camera.pitch) * math.cos(camera.yaw)
    local forwardY = math.cos(-camera.pitch) * math.sin(camera.yaw)
    local forwardZ = math.sin(-camera.pitch)
    scene:SetCameraFieldOfView(camera.fov)
    scene:SetCameraOrientationByYawPitchRoll(camera.yaw, camera.pitch, 0)
    scene:SetCameraPosition(-forwardX * camera.dist, -forwardY * camera.dist, camera.tz - forwardZ * camera.dist)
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
-- The model loads later: `actor:IsLoaded()` tells when. The actor is made from our XML template,
-- which is what lets it report the end of an animation (see OnAnimationEnd).
function methods:AddActor(displayID)
    local actor = self.frame:CreateActor(nil, ACTOR_TEMPLATE)
    actor.OnAnimFinished = Ignore
    local accepted = actor:SetModelByCreatureDisplayID(displayID, false)
    return actor, accepted
end

-- Adds a model by the file ID of its .m2: what is no creature, such as an egg. Returns the actor
-- and whether the client took the file (seen in game for the egg 200964).
function methods:AddModel(fileID)
    local actor = self.frame:CreateActor(nil, ACTOR_TEMPLATE)
    actor.OnAnimFinished = Ignore
    local accepted = actor:SetModelByFileID(fileID)
    return actor, accepted ~= false
end

-- Sets what runs when an animation of the actor ends: handler(actor), or nil for nothing. The client
-- reports the end of the first play only; the animation itself goes on repeating.
function methods:OnAnimationEnd(actor, handler)
    actor.OnAnimFinished = handler or Ignore
end

-- Shows one of the client's spell visual kits on the actor, or with nil takes away the one it has.
-- The call has not been seen in the game yet, so a refusal comes back as data: false and the
-- client's error.
function methods:SetEffect(actor, kitID)
    local ok, refusal = pcall(actor.SetSpellVisualKit, actor, kitID)
    if not ok then return false, tostring(refusal) end
    return true
end

-- The caller places and sizes `stage.frame`. `stage.camera` holds yaw, pitch, dist, fov (radians,
-- along the diagonal) and tz, the height it looks at; change them and call ApplyCamera.
-- `stage.size` is the extent the camera should cover.
function Stage.Create(parent)
    local scene = CreateFrame("ModelScene", nil, parent)
    local stage = {
        frame = scene,
        size = 10,
        camera = { yaw = math.pi, pitch = 0, dist = 30, fov = 0.5, tz = 0 },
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
