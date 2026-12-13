-- Run 2 of the bench: the questions the tactics player must not guess (docs/PLAYER-STEP-1.md).
-- A canvas beside the bench window shows the 2D ones (wedges, client icons, fonts, spell data);
-- the bench's scene panel shows the arena ones. Each step is journalled and gets a screenshot.
-- Nobody has seen the client API used here work, so every cell and every section runs under its own
-- guard: a call that raises costs that cell, is written to the journal, and the rest still draws.
local _, ns = ...
local Checks = ns.lib("probe-feature-checks")

local Log = ns.use("shared-utils-log")
local Kit = ns.use("shared-ui-kit")
local Bench = ns.use("probe-feature-bench")
local AutoTest = ns.use("probe-feature-auto-test")

local WIDTH, HEIGHT = 500, 700
local SAMPLE = "Логово Ониксии: шаг 1 из 4"

local config
local canvas

-- A wedge of `angle` degrees whose middle points at `facing` (degrees clockwise from the top), if a
-- radial bar starts at StartOffset, runs clockwise, and Percent is a share of the whole circle.
-- Offsets are fractions of a turn; the docs say only that 0 is at the bottom.
local function Wedge(angle, facing)
    return { Percent = angle / 360, StartOffset = ((facing + 180 - angle / 2) / 360) % 1 }
end

-- { label, settings, facing meant (draws a white line), tinted, rotation }
-- Cells 1-8 show how the numbers combine; 9-12 are what we would use if the reading above is right.
local WEDGES = {
    { "p=.25 s=0", { Percent = 0.25, StartOffset = 0 } },
    { "p=.25 s=.25", { Percent = 0.25, StartOffset = 0.25 } },
    { "p=.25 s=.5", { Percent = 0.25, StartOffset = 0.5 } },
    { "p=.25 s=.25 reverse", { Percent = 0.25, StartOffset = 0.25, Reverse = true } },
    { "p=1 s=.25 e=.5", { Percent = 1, StartOffset = 0.25, EndOffset = 0.5 } },
    { "p=.5 s=.25 e=.75", { Percent = 0.5, StartOffset = 0.25, EndOffset = 0.75 } },
    { "p=.25 s=0 поворот 45°", { Percent = 0.25, StartOffset = 0 }, nil, false, math.pi / 4 },
    { "p=.25 s=0 цвет, альфа, край", { Percent = 0.25, StartOffset = 0, Feather = 0.05 }, nil, true },
    { "120° на север?", Wedge(120, 0), 0 },
    { "120° на восток?", Wedge(120, 90), 90 },
    { "60° на юг? (через ноль)", Wedge(60, 180), 180 },
    { "180° на запад?", Wedge(180, 270), 270 },
}

-- Runs a client call that may not work; a failure goes to the journal and comes back as text.
local function Try(what, call, ...)
    local results = { pcall(call, ...) }
    if results[1] then return nil, unpack(results, 2, 6) end
    Log.Write("  ! %s: %s", what, tostring(results[2]))
    return tostring(results[2])
end

local function Heading(text, y)
    local heading = Kit.Label(canvas, text, 12)
    heading:SetPoint("TOPLEFT", canvas, "TOPLEFT", 10, y)
    heading:SetTextColor(1, 0.82, 0)
end

local function DrawWedge(index, wedge, top)
    local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
    local whole = canvas:CreateTexture(nil, "BACKGROUND")
    whole:SetTexture(Kit.CIRCLE)
    whole:SetVertexColor(1, 1, 1, 0.12)
    whole:SetSize(70, 70)
    whole:SetPoint("CENTER", canvas, "TOPLEFT", 64 + column * 124, top - 58 - row * 104)
    local label = Kit.Label(canvas, wedge[1], 10)
    label:SetPoint("TOP", whole, "BOTTOM", 0, -2)
    label:SetWidth(122)

    local texture = canvas:CreateTexture(nil, "ARTWORK")
    texture:SetTexture(Kit.CIRCLE)
    texture:SetSize(70, 70)
    texture:SetPoint("CENTER", whole, "CENTER")
    local failure
    for _, setting in ipairs({ "Percent", "StartOffset", "EndOffset", "Reverse", "Feather" }) do
        local value = wedge[2][setting]
        if value ~= nil then
            local method = "SetRadialProgressBar" .. setting
            failure = Try(method, texture[method], texture, value) or failure
        end
    end
    if wedge[4] then texture:SetVertexColor(1, 0.2, 0.15, 0.5) end
    if wedge[5] then failure = Try("SetRotation", texture.SetRotation, texture, wedge[5]) or failure end
    if failure then label:SetText("ОШИБКА: " .. failure) end
    Log.Write(
        "  %s. %s: читается назад как percent %s, start %s, end %s",
        index,
        wedge[1],
        -- parentheses: a getter that returns nothing must still fill its place in the line
        (texture:GetRadialProgressBarPercent()),
        (texture:GetRadialProgressBarStartOffset()),
        (texture:GetRadialProgressBarEndOffset())
    )

    if wedge[3] then
        local facing = math.rad(wedge[3])
        local line = canvas:CreateLine(nil, "OVERLAY")
        line:SetColorTexture(1, 1, 1, 0.9)
        line:SetThickness(2)
        line:SetStartPoint("CENTER", whole, 0, 0)
        line:SetEndPoint("CENTER", whole, math.sin(facing) * 42, math.cos(facing) * 42)
    end
end

local function DrawWedges(top)
    Heading(
        "Конус встроенным «пирогом» текстуры (серый диск: вся текстура; белая черта: куда должен смотреть)",
        top
    )
    Log.Write("== Конусы: SetRadialProgressBar... ==")
    for index, wedge in ipairs(WEDGES) do
        Log.Guard("конус " .. index, DrawWedge)(index, wedge, top)
    end
end

local function DrawIcons(top)
    Heading("Иконки клиента (номера: см. журнал)", top)
    Log.Write("== Иконки клиента ==")
    for index, atlas in ipairs(config.atlases) do
        local texture = canvas:CreateTexture(nil, "ARTWORK")
        texture:SetSize(40, 40)
        texture:SetPoint("TOPLEFT", canvas, "TOPLEFT", 12 + (index - 1) * 52, top - 20)
        Try("SetAtlas " .. atlas, texture.SetAtlas, texture, atlas)
        local number = Kit.Label(canvas, tostring(index), 10)
        number:SetPoint("TOP", texture, "BOTTOM", 0, -1)
        local _, info = Try("GetAtlasInfo " .. atlas, C_Texture.GetAtlasInfo, atlas)
        Log.Write(
            "  %s. %s: %s",
            index,
            atlas,
            info and (info.width .. "x" .. info.height) or "в клиенте НЕТ"
        )
    end
    local marker = canvas:CreateTexture(nil, "ARTWORK")
    marker:SetSize(40, 40)
    marker:SetPoint("TOPLEFT", canvas, "TOPLEFT", 12 + #config.atlases * 52, top - 20)
    marker:SetTexture(config.markerFile)
    local number = Kit.Label(canvas, tostring(#config.atlases + 1), 10)
    number:SetPoint("TOP", marker, "BOTTOM", 0, -1)
    Log.Write("  %s. файл %s", #config.atlases + 1, config.markerFile)
end

local function DrawFonts(top)
    Heading("Кириллица: стандартный шрифт клиента и шрифт стенда", top)
    Log.Write("== Шрифты ==")
    local stock = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    stock:SetPoint("TOPLEFT", canvas, "TOPLEFT", 12, top - 18)
    stock:SetText("GameFontNormalLarge: " .. SAMPLE)
    local own = Kit.Label(canvas, "ARIALN: " .. SAMPLE, 16)
    own:SetPoint("TOPLEFT", stock, "BOTTOMLEFT", 0, -4)
    local file, size = stock:GetFont()
    Log.Write("  GameFontNormalLarge берёт файл %s, размер %s", file, size)
end

-- What the client holds about each spell right now. Descriptions load on request, so this is written
-- twice: when the canvas is drawn and again at the end of the run.
local function LogSpells(when)
    Log.Write("== Заклинания, %s ==", when)
    for _, spellID in ipairs(config.spells) do
        local _, info = Try("GetSpellInfo " .. spellID, C_Spell.GetSpellInfo, spellID)
        local _, cached = Try("IsSpellDataCached " .. spellID, C_Spell.IsSpellDataCached, spellID)
        local _, description = Try("GetSpellDescription " .. spellID, C_Spell.GetSpellDescription, spellID)
        Log.Write(
            "  %s: имя %s, иконка %s, данные загружены %s, описание %s символов",
            spellID,
            info and info.name or "нет",
            info and info.iconID or "нет",
            cached,
            type(description) == "string" and #description or "нет"
        )
    end
    Log.Write("  в подсказке игры строк: %s", (GameTooltip:NumLines()))
end

local function DrawSpells(top)
    Heading(
        "Способности по ID заклинания (под холстом: подсказка игры для первой)",
        top
    )
    for index, spellID in ipairs(config.spells) do
        Try("RequestLoadSpellData " .. spellID, C_Spell.RequestLoadSpellData, spellID)
        local _, info = Try("GetSpellInfo " .. spellID, C_Spell.GetSpellInfo, spellID)
        local icon = canvas:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22)
        icon:SetPoint("TOPLEFT", canvas, "TOPLEFT", 12, top - 18 - (index - 1) * 25)
        if info then icon:SetTexture(info.iconID) end
        local name =
            Kit.Label(canvas, ("%s: %s"):format(spellID, info and Log.Str(info.name) or "нет данных"), 12)
        name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    end
    -- the tooltip last: its calls are the least certain here
    GameTooltip:SetOwner(canvas, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", 0, -6)
    GameTooltip:SetSpellByID(config.spells[1])
    GameTooltip:Show()
end

local function LogMap()
    Log.Write("== Карта через API: uiMapID %s ==", config.mapID)
    local _, info = Try("GetMapInfo", C_Map.GetMapInfo, config.mapID)
    Log.Write(
        "  GetMapInfo: %s",
        info and ("имя " .. Log.Str(info.name) .. ", тип " .. Log.Str(info.mapType)) or "ничего"
    )
    local _, width, height = Try("GetMapWorldSize", C_Map.GetMapWorldSize, config.mapID)
    Log.Write(
        "  GetMapWorldSize: %s x %s (ждём 483.1 x 322.1 или ничего)",
        width or "ничего",
        height or "ничего"
    )
end

local function ShowCanvas()
    if canvas then return end
    canvas = Kit.Panel(UIParent, "Проверки 2", WIDTH, HEIGHT)
    canvas:SetPoint("RIGHT", UIParent, "CENTER", -505, 0)
    canvas:SetFrameStrata("HIGH")
    Log.Guard("конусы", DrawWedges)(-8)
    Log.Guard("иконки", DrawIcons)(-340)
    Log.Guard("шрифты", DrawFonts)(-420)
    Log.Guard("заклинания", DrawSpells)(-490)
    Log.Guard("заклинания", LogSpells)("сразу")
    Log.Guard("карта через API", LogMap)()
end

local function Arena(yardsPerUnit, yaw)
    return function()
        Bench.ShowArena({ yardsPerUnit = yardsPerUnit, yaw = yaw })
    end
end

local function AnimationEnd(id)
    return function()
        Bench.TimeAnimation(id, 8)
    end
end

local STEPS = {
    { "2D: конусы, иконки, шрифты, заклинания", ShowCanvas, 1.5 },
    { "арена, 1.8 ярда на единицу, поворот модели 0°", Arena(1.8, 0) },
    {
        "арена, 1.8 ярда на единицу, поворот 180° (до пула: мордой ко входу на юге?)",
        Arena(1.8, 180),
    },
    { "арена, 1.8 ярда на единицу, поворот 90°", Arena(1.8, 90) },
    {
        "арена, 1 ярд на единицу, поворот 180° (для сравнения размера)",
        Arena(1, 180),
    },
    { "чем кончается анимация 182 DragonSpit", AnimationEnd(182), 8.5 },
    { "чем кончается анимация 180 DragonTail", AnimationEnd(180), 8.5 },
}

-- config: { atlases = { name, ... }, markerFile = texture path, spells = { spellID, ... }, mapID = uiMapID }
function Checks.Setup(checksConfig)
    config = checksConfig
end

-- Plays the seven checks, a screenshot after each, and puts the bench back as it was.
function Checks.Run()
    AutoTest.Play("Проверки 2", STEPS, function()
        Log.Guard("заклинания", LogSpells)("в конце прогона")
        Bench.HideArena()
    end)
end
