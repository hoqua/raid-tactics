-- Walks the bench through every view by itself and takes a screenshot at each step,
-- so that a run in the game can be judged afterwards from the Screenshots folder and the journal.
local _, ns = ...
local AutoTest = ns.lib("probe-feature-auto-test")

local Log = ns.use("shared-utils-log")
local Bench = ns.use("probe-feature-bench")

-- { title, action, seconds to wait before the screenshot (default 1.1) }
local STEPS = {
    {
        "сбоку 0°",
        function()
            Bench.SetFloor(false)
            Bench.SetMoving(false)
            Bench.PickAnimation(0)
            Bench.FitDistance(1.4)
            Bench.SetPitch(0)
        end,
    },
    {
        "три четверти 55°",
        function()
            Bench.SetPitch(55)
        end,
    },
    {
        "сверху 90°",
        function()
            Bench.SetPitch(90)
        end,
    },
    {
        "сверху 90°, карта под сценой, модель едет по кругу",
        function()
            Bench.SetFloor(true)
            Bench.SetMoving(true)
        end,
        2.2,
    },
    {
        "55°, карта под сценой, модель стоит",
        function()
            Bench.SetMoving(false)
            Bench.SetPitch(55)
        end,
    },
    {
        "55°, анимация 182 DragonSpit (дыхание)",
        function()
            Bench.SetFloor(false)
            Bench.PickAnimation(182)
        end,
        0.9,
    },
    {
        "55°, анимация 180 DragonTail (хвост)",
        function()
            Bench.PickAnimation(180)
        end,
        0.9,
    },
    {
        "55°, анимация 229 FlyStand (в воздухе)",
        function()
            Bench.PickAnimation(229)
        end,
        1.2,
    },
    {
        "55°, анимация 100 Sleep (спит до пула)",
        function()
            Bench.PickAnimation(100)
        end,
        1.2,
    },
}

local running, saved = false, 0
local watcher
local name, steps, onDone -- the run in progress

local function Finish()
    running = false
    Log.Write(
        "== %s закончен: снимков сохранено %s из %s. Набери /reload ==",
        name,
        saved,
        #steps
    )
    Bench.SetHint(name .. " закончен. Набери /reload, чтобы журнал сохранился.")
    onDone()
end

local RunStep

-- Records the view and takes the screenshot of a step, then moves on.
local function Capture(index)
    Log.Write("-- шаг %s: %s --", index, steps[index][1])
    -- a step whose record failed still gets its screenshot, and the journal says which record is missing
    local okView, viewError = pcall(Bench.LogView)
    if not okView then Log.Write("  ! шаг %s: вид не записан: %s", index, viewError) end
    Log.Write("  FPS сейчас: %.0f", GetFramerate())
    Screenshot()
    -- the screenshot is taken at the end of the frame; the pause also keeps file names a second apart
    C_Timer.After(
        0.9,
        Log.Guard(name, function()
            RunStep(index + 1)
        end)
    )
end

RunStep = function(index)
    local step = steps[index]
    if not step then return Finish() end
    -- a step that fails is reported and the run goes on: the other views are still worth having
    local ok, err = pcall(step[2])
    if not ok then Log.Write("  ! шаг %s упал: %s", index, err) end
    Bench.SetHint(("%s, шаг %d из %d: %s"):format(name, index, #steps, step[1]))
    C_Timer.After(
        step[3] or 1.1,
        Log.Guard(name, function()
            Capture(index)
        end)
    )
end

-- Plays a list of steps, each { title, action, seconds to wait before the screenshot (default 1.1) },
-- and calls whenDone() after the last. Does nothing while a run is going or before the models have loaded.
function AutoTest.Play(runName, runSteps, whenDone)
    if running then return end
    if not Bench.IsReady() then
        Log.Write(
            "! %s: модели ещё не загружены, подожди пару секунд и нажми снова",
            runName
        )
        return
    end
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:RegisterEvent("SCREENSHOT_SUCCEEDED")
        watcher:RegisterEvent("SCREENSHOT_FAILED")
        watcher:SetScript("OnEvent", function(_, event)
            if not running then return end
            if event == "SCREENSHOT_SUCCEEDED" then
                saved = saved + 1
            else
                Log.Write("  ! снимок не сохранился")
            end
        end)
    end
    running, saved = true, 0
    name, steps, onDone = runName, runSteps, whenDone
    Log.Write("== %s: %s шагов, на каждом снимок экрана ==", name, #steps)
    RunStep(1)
end

-- The bench's own tour of views and animations.
function AutoTest.Run()
    AutoTest.Play("Автотест", STEPS, function()
        Bench.SetFloor(false)
    end)
end
