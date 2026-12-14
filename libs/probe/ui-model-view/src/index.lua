-- A creature in a PlayerModel frame: the widget every other addon on WoW Forever uses for 3D.
-- Kept for the bench only, to list a model's animations: the tactics player is built on a ModelScene
-- (see docs/FINDINGS.md).
local _, ns = ...
local ModelView = ns.lib("probe-ui-model-view")

local Log = ns.use("shared-utils-log")

local methods = {}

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

-- Loads a creature by display ID; call once per view. onDone(result) runs once:
-- { waited, fileID, displayID, loadedEvent } when the model has a file, or nil if none appeared in 4 s.
function methods:Load(displayID, onDone)
    local model = self.frame
    model:SetDisplayInfo(displayID)
    local waited, ticker = 0, nil
    -- OnModelLoaded does not always fire, so the file ID is polled
    ticker = C_Timer.NewTicker(
        0.25,
        Log.Guard("загрузка PlayerModel", function()
            waited = waited + 0.25
            -- first, so that the ticker stops at its deadline whatever happens below
            if waited >= 4 then ticker:Cancel() end
            local fileID = model:GetModelFileID()
            if type(fileID) == "number" and fileID > 0 then
                ticker:Cancel()
                self.ready = true
                model:SetPortraitZoom(0)
                onDone({
                    waited = waited,
                    fileID = fileID,
                    displayID = model:GetDisplayInfo(),
                    loadedEvent = self.loadedEvent,
                })
            elseif waited >= 4 then
                onDone(nil)
            end
        end)
    )
end

-- The caller places `view.frame`. `view.ready` turns true when a model has loaded.
function ModelView.Create(parent)
    local view = { ready = false, loadedEvent = false }
    view.frame = CreateFrame("PlayerModel", nil, parent)
    for name, method in pairs(methods) do
        view[name] = method
    end
    view.frame:SetScript(
        "OnModelLoaded",
        Log.Guard("PlayerModel загружен", function()
            view.loadedEvent = true
        end)
    )
    return view
end
