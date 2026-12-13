-- Scenario for the mock client (tools/addon/smoke.mjs), the working client: open the bench, let every check run,
-- use every control, run the auto test to the end. Passing means the code paths run, not that
-- the bench looks right in the game.
Mock.Slash("/tprobe")
Mock.Advance(6)
Mock.ExpectLine("версия 1.60.1")
Mock.ExpectLine("ИТОГ карта: тайлы клиента")
Mock.ExpectLine(
    "ИТОГ PlayerModel: загружено за 0.25 с, файл модели 123465, номер модели 8570"
)
Mock.ExpectLine("всего анимаций: 6")
Mock.ExpectLine("ИТОГ ModelScene: модель загружена")
Mock.ExpectLine("габариты модели: от (-8, -20, 0) до (8, 20, 14)")
Mock.ExpectLine("FPS с открытым окном: 60")

Mock.Click("Автотест (снимки)")
Mock.Advance(40)
Mock.ExpectLine("Автотест закончен: снимков сохранено 8 из 8")
Mock.Expect(Mock.screenshots == 8, "expected 8 screenshots, got " .. Mock.screenshots)
Mock.Expect(#TacticsProbeDB.views == 8, "expected 8 recorded views, got " .. #TacticsProbeDB.views)

local function ExpectView(index, degrees, animation)
    local view = TacticsProbeDB.views[index]
    local pitch = view and math.deg(view.pitch)
    local matches = view and math.abs(pitch - degrees) < 0.001 and view.anim == animation
    Mock.Expect(
        matches,
        ("view %d should be %d° with animation %d, got %s° with %s"):format(
            index,
            degrees,
            animation,
            tostring(pitch),
            tostring(view and view.anim)
        )
    )
end

-- each step of the auto test recorded the view its title names
local steps = { { 0, 0 }, { 55, 0 }, { 90, 0 }, { 55, 0 }, { 55, 182 }, { 55, 180 }, { 55, 229 }, { 55, 100 } }
for index, step in ipairs(steps) do
    ExpectView(index, step[1], step[2])
end

-- the view that is recorded carries the animation on show, also one the model did not list
Mock.Type("1234")
Mock.Click("Записать вид")
local recorded = TacticsProbeDB.views[#TacticsProbeDB.views]
Mock.Expect(recorded.anim == 1234, "the recorded view should carry animation 1234, got " .. tostring(recorded.anim))

-- every control is there and does what its name says; the model lists animations 0, 4, 100, ...
Mock.Click("Сверху +90°")
Mock.Click("аним >")
Mock.Click("Записать вид")
ExpectView(#TacticsProbeDB.views, 90, 4)
Mock.Click("3/4 55°")
Mock.Click("< аним")
Mock.Click("Записать вид")
ExpectView(#TacticsProbeDB.views, 55, 0)
Mock.Click("Сбоку 0°")
Mock.Click("Записать вид")
ExpectView(#TacticsProbeDB.views, 0, 0)

-- the wheel and the remaining handlers run without an error reaching the journal
Mock.PokeEverything()
Mock.Advance(5)
Mock.ExpectNoFailures()

-- the slash command hides and shows the window without running the checks again
local lines = #TacticsProbeDB.log
Mock.Slash("/tprobe")
Mock.Expect(not TacticsProbeFrame:IsShown(), "second /tprobe should hide the window")
Mock.Slash("/tprobe")
Mock.Expect(TacticsProbeFrame:IsShown(), "third /tprobe should show the window")
Mock.Expect(#TacticsProbeDB.log == lines, "toggling the window must not rerun the checks")

Mock.Note(Mock.Journal())
