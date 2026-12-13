-- The test bench: one window that shows side by side what the tactics player will be built on,
-- and writes what it found to the journal.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")

-- anims: animation IDs the model has; animation: the one on show; sceneReady: the scene's model has loaded
Bench._state = { anims = {}, animation = 0, paused = false, sceneReady = false }
Bench._ui = {}
Bench._extraButtons = {}

-- config: { displayID, maxAnimID, legacyFolder, room = { x, y, zoom } }
-- room: the boss room on the map, as fractions of the map, and how many times to enlarge it.
-- store: the app's SavedVariables table; opening the window puts the journal in store.log and the
-- recorded views in store.views.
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
    local ui = Bench._ui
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
    -- before the window is built, so that an error in building it is in the saved journal
    Bench._store.log, Bench._store.views = Log.Lines(), {}
    Bench._BuildWindow()
    ui.window:Show()
    -- frames get their sizes on the next layout pass, and the map needs them
    C_Timer.After(0.2, Log.Guard("проверки стенда", Run))
end
