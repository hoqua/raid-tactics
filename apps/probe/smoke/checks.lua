-- Scenario for the mock client: run 2 of the bench on a client that lacks one of the icons and whose
-- animations never report their end. Passing means every check runs, draws and reports, and leaves
-- the bench as it found it; not that the answers are the real client's.
local function Journal()
    return table.concat(TacticsProbeDB.log or {}, "\n")
end

local function ExpectLine(text)
    Mock.Expect(Journal():find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. Journal())
end

local function Count(kind, matches)
    local count = 0
    for _, widget in ipairs(Mock.Widgets(kind)) do
        if matches(widget) then count = count + 1 end
    end
    return count
end

local function Near(value, expected)
    return type(value) == "number" and math.abs(value - expected) < 0.001
end

Mock.missingAtlases["common-icon-redx"] = true

Mock.Slash("/tprobe")
Mock.Advance(6)
local scene = Mock.Widgets("ModelScene")[1]
local actor = Mock.Widgets("ModelSceneActor")[1]
Mock.Expect(
    actor.template == "TacticsProbeStageActorTemplate",
    "the actor should be made from the addon's own template"
)

-- the auto test first: run 2 must not inherit its last animation (Sleep) or its camera
Mock.Click("Автотест (снимки)")
Mock.Advance(40)
Mock.Expect(actor.animation == 100, "the auto test should end on animation 100")

local idle = actor.OnAnimFinished
Mock.Click("Проверки 2 (снимки)")
Mock.Advance(3) -- the canvas is up and the first arena view is on: 1.8 yd per unit, model yaw 0

-- the canvas
Mock.Expect(Count("Texture", function(texture)
    return texture.radialPercent ~= nil
end) == 12, "twelve wedge cells should have a radial bar set")
Mock.Expect(Count("Texture", function(texture)
    return Near(texture.radialPercent, 1 / 3) and Near(texture.radialStart, 1 / 3)
end) == 1, "the 120° wedge to the north should be a third of the circle starting at a third")
Mock.Expect(Count("Texture", function(texture)
    return Near(texture.radialPercent, 1 / 6) and Near(texture.radialStart, 11 / 12)
end) == 1, "the 60° wedge to the south should start at 11/12 and cross zero")
Mock.Expect(#Mock.Widgets("Line") == 4, "four wedges should have a facing line")
Mock.Expect(Count("Texture", function(texture)
    return texture.atlas ~= nil
end) == 6, "six atlases should be set")
Mock.Expect(Count("FontString", function(text)
    return text.inherits == "GameFontNormalLarge" and (text.text or ""):find("Логово", 1, true) ~= nil
end) == 1, "one line should use the client's stock font")
Mock.Expect(GameTooltip.shown and GameTooltip.spellID == 18435, "the spell tooltip should show the first spell")

local function One(kind, matches, what)
    local found
    for _, widget in ipairs(Mock.Widgets(kind)) do
        if matches(widget) then found = widget end
    end
    Mock.Expect(found ~= nil, "missing: " .. what)
    return found or {}
end

Mock.Expect(Count("Texture", function(texture)
    return Near(texture.radialEnd, 0.5) or Near(texture.radialEnd, 0.75)
end) == 2, "two cells should set an end offset")
Mock.Expect(Count("Texture", function(texture)
    return texture.radialPercent and Near(texture.rotation, math.pi / 4)
end) == 1, "one wedge should be rotated by 45°")
Mock.Expect(Count("Texture", function(texture)
    return texture.radialPercent and texture.colour and Near(texture.colour[4], 0.5)
end) == 1, "one wedge should be tinted and half transparent")
One("Texture", function(texture)
    return texture.texture == "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
end, "the raid marker texture")
Mock.Expect(Count("Texture", function(texture)
    return texture.texture == 136243
end) == 6, "six spell icons should be shown")
One("FontString", function(text)
    return (text.text or ""):find("ARIALN: Логово", 1, true) ~= nil
end, "the bench font's sample line")

-- the arena view
local function At(widget, x, y, what)
    local point = widget.point or {}
    Mock.Expect(Near(point[4], x) and Near(point[5], y), what .. " should be at " .. x .. ", " .. y)
end
local wall = One("FontString", function(text)
    return text.text == "стена"
end, "the wall label").point[2]
At(wall or {}, 155, 155 + 78 * 310 / 170, "the wall dot")
local entrance = One("FontString", function(text)
    return text.text == "вход"
end, "the entrance label").point[2]
At(entrance or {}, 155 + 17 * 310 / 170, 155 - 75 * 310 / 170, "the entrance dot")
local disc = One("Texture", function(texture)
    return Near(texture.width, 40 * 310 / 170)
end, "the 20 yd disc")
At(disc, 155 + 2.2 * 310 / 170, 155 + 38.1 * 310 / 170, "the 20 yd disc")
One("Frame", function(frame)
    return Near(frame.width, 483.118 * 310 / 170)
end, "the map laid out at 310 px per 170 yd")
Mock.Expect(
    Near(scene.cameraYaw, 0) and Near(scene.cameraPitch, math.pi / 2),
    "the camera should look straight down with yaw 0"
)
Mock.Expect(actor.animation == 0, "the model should stand in the arena view")
Mock.Expect(Near(actor.yaw, 0), "model yaw should be 0 in the first arena view")
local north, west = actor:GetPosition()
Mock.Expect(
    Near(north, 38.1 / 1.8) and Near(west, -2.2 / 1.8),
    "the model should be 38.1 yd north and 2.2 yd east, in 1.8 yd units"
)
Mock.Expect(Count("FontString", function(text)
    return text.text == "стена" or text.text == "вход" or text.text == "С"
end) == 3, "the arena marks should be built")

Mock.Advance(60)
ExpectLine("скрипты шаблона актёра клиент выполняет")
Mock.Expect(actor.OnAnimFinished == idle, "the animation-end handler should be removed after the timings")
ExpectLine("== Конусы: SetRadialProgressBar... ==")
ExpectLine("9. 120° на север?: читается назад как percent 0.33")
ExpectLine("1. UI-LFG-RoleIcon-Tank: 64x64")
ExpectLine("6. common-icon-redx: в клиенте НЕТ")
ExpectLine("7. файл Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
ExpectLine("== Заклинания, сразу ==")
ExpectLine(
    "18435: имя Spell 18435, иконка 136243, данные загружены false, описание 0 символов"
)
ExpectLine("== Заклинания, в конце прогона ==")
ExpectLine(
    "18435: имя Spell 18435, иконка 136243, данные загружены true, описание 13 символов"
)
ExpectLine("в подсказке игры строк: 3")
ExpectLine("GetMapInfo: ничего")
ExpectLine("GetMapWorldSize: ничего x ничего")

-- 310 px across 170 yd; she rests 38.1 yd north and 2.2 yd east of the view's centre
ExpectLine("== Арена: 1.8 ярд. на единицу сцены, поворот модели 180° ==")
ExpectLine("== Арена: 1 ярд. на единицу сцены, поворот модели 180° ==")
ExpectLine("1.824 пикселя панели на ярд")
ExpectLine("модель: по расчёту в (159.0, 224.5) от левого низа")

ExpectLine("анимация 182 за 8 с: OnAnimFinished пришёл 0 раз (на секундах: -)")
ExpectLine("анимация 182, GetAnimation показывал: 0.")
ExpectLine("анимация 180 за 8 с: OnAnimFinished пришёл 0 раз")

ExpectLine("-- шаг 7: ")
ExpectLine("Проверки 2 закончен: снимков сохранено 7 из 7")
Mock.Expect(Mock.screenshots == 9 + 7, "expected 16 screenshots in all, got " .. Mock.screenshots)
for _, line in ipairs(TacticsProbeDB.log) do
    Mock.Expect(not line:find("!", 1, true), "journal reports a failure: " .. line)
end

-- the bench is back in its resting view, so the auto test and the manual controls work as before
Mock.Expect(Near(scene.cameraYaw, math.pi) and Near(scene.cameraPitch, 0), "the camera should be back to the side view")
local restX, restY = actor:GetPosition()
Mock.Expect(restX == 0 and restY == 0, "the model should be back at the origin")

-- a second press builds no second canvas
local frames = #Mock.frames
Mock.Click("Проверки 2 (снимки)")
Mock.Advance(3)
Mock.Expect(
    #Mock.frames == frames,
    "the canvas must be built once, frames grew from " .. frames .. " to " .. #Mock.frames
)
Mock.Note(Journal())
