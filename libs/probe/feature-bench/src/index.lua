-- The test bench: one window that shows side by side what the tactics player will be built on,
-- and writes what it found to the journal.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")

-- anims: animation IDs the model has; animation: the one on show; sceneReady: the scene's model has loaded
Bench._state = { anims = {}, animation = 0, paused = false, moving = false, moveAngle = 0, sceneReady = false }
Bench._ui = {}
Bench._extraButtons = {}

-- config: { displayID, npcID, maxAnimID, legacyFolder, room = { x, y, zoom },
--   map = { north, west, widthYards, heightYards }, arena = { x, y, viewYards }, rest = { x, y },
--   landmarks = { wall = { x, y }, entrance = { x, y } } }
-- map: world X of the picture's top edge, world Y of its left edge, and its size; arena: world
-- coordinates of the view's centre and the yards the view spans; rest: where the boss stands before the pull;
-- landmarks: the middle of the north wall and the entrance ramp, to check the map's bounds by eye.
-- store: the app's SavedVariables table; results go to store.log, .anims, .views, .buildError.
function Bench.Setup(config, store)
    Bench._config, Bench._store = config, store
end

-- Adds a button to the window's action row. Call before the window is first opened.
function Bench.AddButton(text, width, onClick)
    table.insert(Bench._extraButtons, { text, width, onClick })
end

-- Replaces the line of text at the top of the window.
function Bench.SetHint(text)
    Bench._ui.hint:SetText(text)
end

local function Run()
    local ui, store = Bench._ui, Bench._store
    Log.Clear()
    store.log, store.views, store.anims = Log.Lines(), {}, nil
    store.when = date("%Y-%m-%d %H:%M:%S")
    Bench._ReportClient()
    local source = Bench._ReportMap()
    ui.mapView:SetSource(source)
    ui.floorView:SetSource(source)
    ui.mapView:Layout(1, 0.5, 0.5)
    ui.mapNote:SetText(
        source and "Источник: тайлы клиента"
            or "Карты логова в клиенте нет: арену рисуем сами."
    )
    Bench._LoadModel()
    Bench._LoadScene()
end

-- Opens the window and runs every check on the first call, then shows or hides the window.
function Bench.Toggle()
    local ui = Bench._ui
    if ui.window then
        ui.window:SetShown(not ui.window:IsShown())
        return
    end
    local ok, err = pcall(Bench._BuildWindow)
    if not ok then
        print("|cffff5050TacticsProbe:|r окно не собралось: " .. tostring(err))
        Bench._store.buildError = tostring(err)
        return
    end
    ui.window:Show()
    -- frames get their sizes on the next layout pass, and the map needs them
    C_Timer.After(0.2, Log.Guard("проверки стенда", Run))
end
