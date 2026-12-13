-- A creature in a PlayerModel frame: the widget every other addon on WoW Forever uses for 3D.
-- It has no real camera, so the view is set by turning and moving the model itself.
-- Kept for the bench only: the tactics player is built on a ModelScene (see docs/FINDINGS.md).
local _, ns = ...
local ModelView = ns.lib("probe-ui-model-view")

local methods = {}

-- Applies `facing`, `pitch` (radians) and `zoom` from the view's fields.
function methods:Apply()
    local model = self.frame
    model:SetFacing(self.facing)
    model:SetPitch(self.pitch)
    -- zoom by moving the model: changing the camera distance while a model loads can crash the client
    model:SetPosition(self.zoom, 0, 0)
end

function methods:SetAnimation(id)
    if self.ready then self.frame:SetAnimation(id) end
end

function methods:SetPaused(paused)
    self.frame:SetPaused(paused)
end

-- IDs from 0 to maxID that the loaded model can play.
function methods:ListAnimations(maxID)
    local list = {}
    for id = 0, maxID do
        if self.frame:HasAnimation(id) == true then list[#list + 1] = id end
    end
    return list
end

-- Tries each { method, argument } in turn, e.g. { "SetDisplayInfo", 8570 } then { "SetCreature", 10184 },
-- because an NPC the client has not cached can load nothing or the wrong model.
-- callbacks.onAttempt(method, argument, ok, err) after each call,
-- callbacks.onTimeout(method) when nothing appeared in 4 s,
-- callbacks.onDone(result) once: { method, waited, fileID, displayID, loadedEvent }, or nil if every try failed.
function methods:Load(tries, callbacks, step)
    step = step or 1
    local model, try = self.frame, tries[step]
    if not try then return callbacks.onDone(nil) end
    self.ready, self.loadedEvent = false, false
    model:ClearModel()
    local before = model:GetModelFileID()
    -- whether the loading call itself works on this client is what is being found out
    local ok, err = pcall(model[try[1]], model, try[2])
    callbacks.onAttempt(try[1], try[2], ok, err)
    if not ok then return self:Load(tries, callbacks, step + 1) end
    local waited, ticker = 0, nil
    -- OnModelLoaded does not always fire, so the file ID is polled as well
    ticker = C_Timer.NewTicker(0.25, function()
        waited = waited + 0.25
        local fileID = model:GetModelFileID()
        local hasFile = type(fileID) == "number" and fileID > 0
        if hasFile and (self.loadedEvent or fileID ~= before or waited >= 1) then
            ticker:Cancel()
            self.ready = true
            model:SetPortraitZoom(0)
            self:Apply() -- loading resets the model's position and rotation
            callbacks.onDone({
                method = try[1],
                waited = waited,
                fileID = fileID,
                displayID = model:GetDisplayInfo(),
                loadedEvent = self.loadedEvent,
            })
        elseif waited >= 4 then
            ticker:Cancel()
            callbacks.onTimeout(try[1])
            self:Load(tries, callbacks, step + 1)
        end
    end)
end

-- The caller places `view.frame`. `view.ready` turns true when a model has loaded.
function ModelView.Create(parent)
    local view = { facing = 0, pitch = 0, zoom = 0, ready = false, loadedEvent = false }
    view.frame = CreateFrame("PlayerModel", nil, parent)
    for name, method in pairs(methods) do
        view[name] = method
    end
    view.frame:SetScript("OnModelLoaded", function()
        view.loadedEvent = true
    end)
    return view
end
