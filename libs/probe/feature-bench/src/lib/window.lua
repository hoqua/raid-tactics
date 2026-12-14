-- The bench window: three panels (map, PlayerModel, ModelScene), two rows of controls and the journal.
local ADDON, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")
local MapView = ns.use("shared-ui-map-view")
local ModelView = ns.use("probe-ui-model-view")
local Stage = ns.use("shared-ui-stage")

local PANEL = 310
local WIDTH, HEIGHT = 990, 700
local HINT = "Тяни модель в сцене левой кнопкой: вращение и наклон. Колесо: зум. Поставь вид сверху и нажми "
    .. "«Записать вид» или запусти автотест. В конце набери /reload, и результат сохранится."

-- A control whose errors are journalled under its own text.
local function Button(parent, text, width, onClick)
    return Kit.Button(parent, text, width, text, onClick)
end

-- A panel with its caption above it.
local function Panel(window, title)
    local panel = Kit.Panel(window, PANEL, PANEL)
    local caption = Kit.Label(window, title, 12, Kit.COLOURS.gold)
    caption:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 3)
    return panel
end

-- Left-button drag turns and tilts the scene's camera; the wheel moves it nearer or further.
local function AddCameraMouse(stage)
    local frame, camera = stage.frame, stage.camera
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript(
        "OnMouseDown",
        Log.Guard("ModelScene: нажатие", function(self)
            self.dragX, self.dragY = GetCursorPosition()
        end)
    )
    frame:SetScript(
        "OnMouseUp",
        Log.Guard("ModelScene: отпускание", function(self)
            self.dragX = nil
        end)
    )
    frame:HookScript(
        "OnUpdate",
        Log.Guard("ModelScene: вращение", function(self)
            if not self.dragX then return end
            local x, y = GetCursorPosition()
            local dx, dy = x - self.dragX, y - self.dragY
            if dx ~= 0 or dy ~= 0 then
                self.dragX, self.dragY = x, y
                camera.yaw = camera.yaw - dx * 0.01
                camera.pitch = math.max(-math.pi / 2, math.min(math.pi / 2, camera.pitch + dy * 0.01))
                stage:ApplyCamera()
            end
        end)
    )
    frame:SetScript(
        "OnMouseWheel",
        Log.Guard("ModelScene: колесо", function(_, delta)
            camera.dist = math.max(0.5, camera.dist * (delta > 0 and 0.9 or 1.1))
            stage:ApplyCamera()
        end)
    )
end

local function BuildMapPanel(window)
    local ui = Bench._ui
    local panel = Panel(window, "Карта логова из клиента")
    panel:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -78)
    ui.mapView = MapView.Create(panel)
    ui.mapView.clip:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    ui.mapView.clip:SetSize(PANEL, 207)
    ui.mapNote = Kit.Label(panel, "", 12)
    ui.mapNote:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -214)
    ui.mapNote:SetWidth(PANEL - 12)
    ui.mapNote:SetJustifyH("LEFT")
    return panel
end

local function BuildModelPanel(window, mapPanel)
    local ui = Bench._ui
    local panel = Panel(window, "PlayerModel (так делают все аддоны в Forever)")
    panel:SetPoint("TOPLEFT", mapPanel, "TOPRIGHT", 14, 0)
    ui.modelView = ModelView.Create(panel)
    ui.modelView.frame:SetAllPoints(panel)
    return panel
end

-- The map lies a few frame levels under the scene, so the model is drawn over it.
local function BuildScenePanel(window, modelPanel)
    local ui = Bench._ui
    local panel = Panel(window, "ModelScene (камера сверху + карта под моделью)")
    panel:SetPoint("TOPLEFT", modelPanel, "TOPRIGHT", 14, 0)
    local level = panel:GetFrameLevel()

    ui.floorView = MapView.Create(panel)
    ui.floorView.clip:SetAllPoints(panel)
    ui.floorView.clip:SetFrameLevel(level + 1)
    ui.floorView.clip:Hide()

    ui.stage = Stage.Create(panel)
    ui.stage.frame:SetAllPoints(panel)
    ui.stage.frame:SetFrameLevel(level + 3)
    AddCameraMouse(ui.stage)
end

-- Row 1: animations on the left, camera tilt on the right. Returns the row's first button.
local function BuildAnimationRow(window, mapPanel)
    local ui = Bench._ui
    local previous = Button(window, "< аним", 70, function()
        Bench._StepAnimation(-1)
    end)
    previous:SetPoint("TOPLEFT", mapPanel, "BOTTOMLEFT", 0, -10)
    local following = Button(window, "аним >", 70, function()
        Bench._StepAnimation(1)
    end)
    following:SetPoint("LEFT", previous, "RIGHT", 4, 0)

    local idBox = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
    idBox:SetSize(48, 22)
    idBox:SetAutoFocus(false)
    idBox:SetNumeric(true)
    idBox:SetMaxLetters(4)
    idBox:SetPoint("LEFT", following, "RIGHT", 12, 0)
    idBox:SetScript(
        "OnEnterPressed",
        Log.Guard("номер анимации", function(self)
            self:ClearFocus()
            Bench.PickAnimation(self:GetNumber())
        end)
    )
    idBox:SetScript(
        "OnEscapePressed",
        Log.Guard("номер анимации", function(self)
            self:ClearFocus()
        end)
    )
    ui.animLabel = Kit.Label(window, "анимация: -", 12)
    ui.animLabel:SetPoint("LEFT", idBox, "RIGHT", 8, 0)
    ui.animLabel:SetWidth(250)
    ui.animLabel:SetJustifyH("LEFT")

    local tilts = {
        { "Сбоку 0°", 80, 0 },
        { "3/4 55°", 80, 55 },
        { "Сверху +90°", 100, 90 },
    }
    local last
    for _, tilt in ipairs(tilts) do
        local button = Button(window, tilt[1], tilt[2], function()
            Bench.SetPitch(tilt[3])
        end)
        if last then
            button:SetPoint("LEFT", last, "RIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", mapPanel, "BOTTOMLEFT", 480, -10)
        end
        last = button
    end
    return previous
end

-- Row 2: one button per action, then the buttons other features asked for.
local function BuildActionRow(window, above)
    local state, ui = Bench._state, Bench._ui
    local actions = {
        {
            "Пауза",
            70,
            function()
                Bench._SetPaused(not state.paused)
            end,
        },
        {
            "Карта под сценой",
            130,
            function()
                Bench.SetFloor(not ui.floorView.clip:IsShown())
            end,
        },
        { "Записать вид", 110, Bench.LogView },
    }
    for _, extra in ipairs(Bench._extraButtons) do
        actions[#actions + 1] = extra
    end
    local first, last
    for _, action in ipairs(actions) do
        local button = Button(window, action[1], action[2], action[3])
        if last then
            button:SetPoint("LEFT", last, "RIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -6)
            first = button
        end
        last = button
    end
    return first
end

local function BuildJournal(window, above)
    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -10)
    scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -34, 12)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFont(Kit.FONT, 12, "")
    box:SetWidth(WIDTH - 70)
    box:SetScript(
        "OnEscapePressed",
        Log.Guard("журнал", function(self)
            self:ClearFocus()
        end)
    )
    scroll:SetScrollChild(box)
    Log.OnChange(function(lines)
        box:SetText(table.concat(lines, "\n"))
        -- the scroll range is known only on the next frame
        C_Timer.After(
            0,
            Log.Guard("прокрутка журнала", function()
                scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
            end)
        )
    end)
end

function Bench._BuildWindow()
    local ui = Bench._ui
    local window = Kit.Window(ADDON .. "Frame", WIDTH, HEIGHT, ADDON, "Interface\\Icons\\INV_Misc_QuestionMark")
    ui.window = window

    -- beside the window's portrait
    ui.hint = Kit.Label(window, HINT, 12, Kit.COLOURS.muted)
    ui.hint:SetPoint("TOPLEFT", window, "TOPLEFT", Kit.PORTRAIT + 6, -30)
    ui.hint:SetWidth(WIDTH - Kit.PORTRAIT - 22)
    ui.hint:SetJustifyH("LEFT")

    local mapPanel = BuildMapPanel(window)
    local modelPanel = BuildModelPanel(window, mapPanel)
    BuildScenePanel(window, modelPanel)
    local animationRow = BuildAnimationRow(window, mapPanel)
    local actionRow = BuildActionRow(window, animationRow)
    BuildJournal(window, actionRow)
end
