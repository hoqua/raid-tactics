-- Scenario for the mock client: run 2 on a client that refuses calls. Each refusal must cost only its
-- own cell or section, reach the journal, and leave the rest of the run standing.
local function Journal()
    return table.concat(TacticsProbeDB.log or {}, "\n")
end

local function ExpectLine(text)
    Mock.Expect(Journal():find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. Journal())
end

Mock.Refuse("Texture", "SetRadialProgressBarStartOffset")
Mock.Refuse("Frame", "CreateLine")
Mock.Refuse("Texture", "SetAtlas")
Mock.Refuse("FontString", "GetFont")
C_Spell.GetSpellInfo = function()
    error("spell data refused")
end
C_Map.GetMapWorldSize = function()
    error("map size refused")
end

Mock.Slash("/tprobe")
Mock.Advance(6)

Mock.Click("Проверки 2 (снимки)")
Mock.Advance(60)

-- a refused setter is named in its cell's line; the cell's other settings are still read back
ExpectLine("! SetRadialProgressBarStartOffset: ")
ExpectLine("1. p=.25 s=0: читается назад как percent 0.25, start nil")
-- a refused line costs the four cells that draw one, each reported once, and nothing else
ExpectLine("! конус 9: ")
ExpectLine("! конус 12: ")
ExpectLine("8. p=.25 s=0 цвет, альфа, край: читается назад")
ExpectLine("! SetAtlas UI-LFG-RoleIcon-Tank: ")
ExpectLine("1. UI-LFG-RoleIcon-Tank: 64x64")
ExpectLine("! шрифты: ")
ExpectLine("! GetSpellInfo 18435: ")
ExpectLine("18435: имя нет, иконка нет")
ExpectLine("в подсказке игры строк: 3")
ExpectLine("! GetMapWorldSize: ")
ExpectLine("GetMapInfo: ничего")

ExpectLine("== Арена: 1 ярд. на единицу сцены, поворот модели 180° ==")
ExpectLine("анимация 182 за 8 с: OnAnimFinished пришёл 0 раз")
ExpectLine("Проверки 2 закончен: снимков сохранено 7 из 7")
